import 'package:acafe_customer/di_container.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/coupon/providers/coupon_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_coupon_helper.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_order_quote.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_payment_service.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_place_order.dart';
// kiosk_session re-exports kiosk_cart_totals, which is where kioskPayableTotal lives.
import 'package:acafe_customer/features/kiosk/domain/kiosk_session.dart';
import 'package:acafe_customer/features/kiosk/domain/magicpay_kiosk_payment_service.dart';
import 'package:acafe_customer/features/kiosk/domain/payment_activity.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/pos/domain/pos_sale_session.dart';
import 'package:acafe_customer/helper/branch_currency.dart';
import 'package:acafe_customer/helper/price_converter_helper.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Where a confirm attempt has got to.
///
/// The two halves of a card sale look identical from outside — both are "an
/// await" — but they are not the same to an operator. Waiting on the terminal
/// is the customer's turn and can be cancelled; posting the order is the
/// server's turn and cannot. The screen needs to tell them apart to render
/// Figma 1641:4203, so [posConfirmPayment] reports the boundary rather than
/// making the caller infer it from timing.
enum PosCheckoutPhase {
  /// Card only: the terminal has the amount and the customer is presenting.
  awaitingTerminal,

  /// Card only (MagicPay): no final answer within ~2.5 min. Asking slowly;
  /// never charges again. Cancel stops asking (after a terminal cancel).
  checkingPayment,

  /// Payment settled (or was never needed); the order is being posted.
  placingOrder,
}

/// What happened when the operator hit Confirm Payment.
enum PosCheckoutStatus {
  /// Charged (where a charge applies) and the order posted.
  placed,

  /// The card terminal declined or errored. Nothing was ordered.
  paymentFailed,

  /// The operator stopped the terminal payment. Nothing was ordered.
  paymentCanceled,

  /// Payment went through but `order/place` did not. Money may have moved —
  /// this is the case the operator has to be told about explicitly.
  orderFailed,

  /// MagicPay: the server's total (or currency) differs from the ticket.
  /// Nothing was charged; [PosCheckoutResult.quote] holds the new total. Ask
  /// the operator, then call [posConfirmPayment] again with `acceptedQuote`.
  priceChanged,

  /// MagicPay: something the operator must read ([PosCheckoutResult.message],
  /// with the payment reference where there is one). The ticket is untouched
  /// and nothing new was charged.
  needsAttention,
}

class PosCheckoutResult {
  final PosCheckoutStatus status;
  final String? orderId;
  final String? message;

  /// The terminal gave a FINAL no-charge answer (declined/canceled): a retry
  /// may use a new idempotency key. Never true for the simulator.
  final bool definitive;

  /// MagicPay's classification of a failed card payment; null otherwise.
  final KioskPaymentFailure? reason;

  /// [PosCheckoutStatus.priceChanged]: the server's quote.
  final KioskQuote? quote;

  /// Our MagicPay payment reference, for staff.
  final String? reference;

  const PosCheckoutResult(this.status,
      {this.orderId,
      this.message,
      this.definitive = false,
      this.reason,
      this.quote,
      this.reference});

  bool get isSuccess => status == PosCheckoutStatus.placed;
}

/// Takes payment for the current POS sale and posts the order.
///
/// Reuses the two pieces that already exist rather than inventing a POS
/// payment path:
///
///  * the card terminal — MagicPay ([MagicPayKioskPaymentService], exactly as
///    the kiosk uses it: quote first, charge the quoted total, the server
///    places the order on approval) on a device with a MagicPay terminal,
///    the simulator [KioskPaymentService] otherwise.
///  * [placeKioskOrder] — the same `POST /api/v1/customer/order/place` call the
///    kiosk makes, already tagging the order `order_type: 'pos'` for a POS
///    device and placing it as a guest.
///
/// Cash needs no terminal round-trip: the drawer took the money before the
/// operator pressed Confirm, so the sale goes straight to the order post.
/// [tenderedAmount] is what the customer handed over — passed through to the
/// order's `bring_change_amount`, an existing field the backend already
/// persists for `cash_on_delivery`.
///
/// Cancelling is deliberately *not* a parameter here. A cancel arrives while
/// this future is already in flight, so it goes straight to the service —
/// [posCancelTerminalPayment] — and surfaces on the same future.
///
/// The wire `payment_method` is left as the kiosk sends it. `OrderController`
/// branches on that string, so carrying the cash/card choice to the backend is
/// an API contract change, not a field rename.
Future<PosCheckoutResult> posConfirmPayment(
  BuildContext context, {
  required PosPaymentMethod method,
  required String idempotencyKey,
  double? tenderedAmount,
  // POS tips (Family 1): the tip chosen on the payment screen, in currency.
  // Added to both the charged amount and the stored order total, and sent as
  // `tip_amount`. 0 = no tip.
  double tipAmount = 0,
  // POS "Open Employee Tab": places the order without collecting any money.
  bool employeeTab = false,
  // MagicPay: a quote the operator already accepted after a price change.
  // Charged as is, without asking for another.
  KioskQuote? acceptedQuote,
  ValueChanged<PosCheckoutPhase>? onPhase,
  // MagicPay: our payment reference once the terminal has the sale.
  ValueChanged<String>? onReference,
}) async {
  final CartProvider cart = context.read<CartProvider>();
  final CouponProvider coupon = context.read<CouponProvider>();
  final PosSaleSession sale = PosSaleSession.instance;

  final double payable = kioskPayableTotal(cart.cartList, coupon.discount ?? 0);
  // The grand total charged and stored: payable + tip.
  final double tip = tipAmount > 0 ? tipAmount : 0;
  double amount = double.parse((payable + tip).toStringAsFixed(2));

  // The order note and the customer_name field are both fed from KioskSession
  // by placeKioskOrder. Hand it the name the operator typed on the receipt so
  // the ticket the kitchen prints carries it.
  KioskSession.instance.customerName = sale.customerName.text.trim();

  String? paymentRef;
  // MagicPay: the approved sale's reference, to ask for the server's order.
  String? saleReference;
  // An employee tab collects nothing, so there is no terminal round-trip and
  // no tender: fall straight through to the order post below.
  if (!employeeTab && method == PosPaymentMethod.card) {
    if (posUsesMagicPay()) {
      final Object owner = Object();
      PaymentActivity.begin(owner);
      try {
        final _MagicPaySale mpSale = await _posMagicPaySale(
          context,
          amount: amount,
          tip: tip,
          idempotencyKey: idempotencyKey,
          acceptedQuote: acceptedQuote,
          onPhase: onPhase,
          onReference: onReference,
        );
        final PosCheckoutResult? done = mpSale.result;
        if (done != null) {
          if (done.status == PosCheckoutStatus.placed) {
            // The server placed the order: same teardown as below.
            endKioskCustomerSession(
              context.mounted ? context : null,
              cart: cart,
              coupon: coupon,
            );
            sale.reset();
          }
          return done;
        }
        // Approved, but the server reported no order: post it (order/place
        // with the transaction id returns the order the server placed).
        paymentRef = mpSale.paymentRef;
        saleReference = mpSale.reference;
        amount = mpSale.amount;
      } finally {
        PaymentActivity.end(owner);
      }
    } else {
      onPhase?.call(PosCheckoutPhase.awaitingTerminal);
      final KioskPaymentResult payment = await posCardTerminal().pay(
        amount: amount,
        idempotencyKey: idempotencyKey,
      );
      switch (payment.status) {
        case KioskPaymentStatus.paid:
          paymentRef = payment.paymentRef;
        case KioskPaymentStatus.failed:
        case KioskPaymentStatus.unknown:
          return PosCheckoutResult(PosCheckoutStatus.paymentFailed,
              message: posPaymentFailureText(payment),
              definitive: payment.definitive,
              reason: payment.reason);
        case KioskPaymentStatus.canceled:
          return PosCheckoutResult(PosCheckoutStatus.paymentCanceled,
              definitive: payment.definitive);
      }
    }
  }

  if (!context.mounted) {
    return const PosCheckoutResult(PosCheckoutStatus.orderFailed);
  }

  onPhase?.call(PosCheckoutPhase.placingOrder);
  final KioskPlaceResult placed = await posPlaceOrder(
    context,
    amount: amount,
    paymentRef: paymentRef,
    bringChangeAmount: tenderedAmount,
    // Null when there is no tip, so the kiosk's session-percent path is used
    // unchanged; the explicit amount otherwise.
    tipAmountOverride: tip > 0 ? tip : null,
    // 'employee_tab' only for an employee tab; the normal 'cash_on_delivery'
    // for every cash/card sale.
    paymentMethod: employeeTab ? 'employee_tab' : 'cash_on_delivery',
  );

  if (!placed.success) {
    if (paymentRef != null && placed.cardOrderFailed) {
      // The server's own order and this order/place can cross: ask whether
      // the order exists now before showing an error.
      final int? made = await _orderMadeByServer(saleReference);
      if (made != null) {
        await sl<MagicPayKioskPaymentService>().forgetOpenReference();
        return PosCheckoutResult(PosCheckoutStatus.placed, orderId: '$made');
      }
      return const PosCheckoutResult(PosCheckoutStatus.orderFailed,
          message: 'The card was charged but the order could not be made. '
              'Check MagicPay and ask a manager. Do not charge again.');
    }
    return PosCheckoutResult(PosCheckoutStatus.orderFailed,
        message: paymentRef != null
            ? 'Payment taken but the order did not post — do not re-charge.'
            : placed.message);
  }

  // MagicPay fallback: mark the placed order paid (payment/record), exactly
  // as the kiosk does; reconcile if that never succeeds. Simulator: nothing.
  if (paymentRef != null && posUsesMagicPay()) {
    await sl<MagicPayKioskPaymentService>().recordOrReconcile(
      orderId:
          int.tryParse((placed.orderId ?? '').replaceFirst('#', '').trim()) ??
              0,
      transactionId: paymentRef,
      amount: amount,
    );
  }

  // Clears the cart, the coupon and the kiosk-side session in one call — the
  // same teardown the kiosk runs after a successful order.
  endKioskCustomerSession(
    context.mounted ? context : null,
    cart: cart,
    coupon: coupon,
  );
  // endKioskCustomerSession resets KioskSession, not the till's own ticket.
  sale.reset();

  return PosCheckoutResult(PosCheckoutStatus.placed, orderId: placed.orderId);
}

/// The MagicPay half of a card sale. [result] is set when the checkout ends
/// here (placed by the server, price changed, refused, still checking, …);
/// otherwise the card was approved without a server order and the caller
/// posts it with [paymentRef] for [amount].
class _MagicPaySale {
  final PosCheckoutResult? result;
  final String? paymentRef;
  final double amount;
  final String? reference;
  const _MagicPaySale.done(PosCheckoutResult this.result)
      : paymentRef = null,
        amount = 0,
        reference = null;
  const _MagicPaySale.approved(this.paymentRef, this.amount, {this.reference})
      : result = null;
}

/// Seconds between status checks once polling has run out (F8).
@visibleForTesting
Duration posCheckingInterval = const Duration(seconds: 10);

/// Set by [posCancelTerminalPayment] while checking: stop asking.
bool _posStopChecking = false;

Future<_MagicPaySale> _posMagicPaySale(
  BuildContext context, {
  required double amount,
  required double tip,
  required String idempotencyKey,
  required KioskQuote? acceptedQuote,
  ValueChanged<PosCheckoutPhase>? onPhase,
  ValueChanged<String>? onReference,
}) async {
  final MagicPayKioskPaymentService mp = sl<MagicPayKioskPaymentService>();
  _posStopChecking = false;

  // D3 / F5: a sale still open on this terminal (the app restarted, the
  // network dropped) is watched to its end, never charged over.
  final current = await mp.current();
  final MagicPayCurrentPayment? open = current.payment;
  if (open != null && open.isOpen) {
    onPhase?.call(PosCheckoutPhase.awaitingTerminal);
    onReference?.call(open.reference);
    KioskPaymentResult earlier = await mp.resume(open.reference);
    earlier = await _checkUntilFinal(mp, earlier, onPhase);
    if (!earlier.definitive) {
      final String what = earlier.status == KioskPaymentStatus.paid
          ? 'An earlier card payment on this reader was approved'
              '${earlier.orderId != null ? ' (order #${earlier.orderId})' : ''}.'
          : 'An earlier card payment on this reader is not finished.';
      return _MagicPaySale.done(PosCheckoutResult(
          PosCheckoutStatus.needsAttention,
          message: '$what This ticket was not charged. '
              'Check the order list before charging again. '
              'Ref ${open.reference}',
          reference: open.reference));
    }
    // It ended with no charge: carry on with this sale.
  }
  if (!context.mounted) {
    return const _MagicPaySale.done(
        PosCheckoutResult(PosCheckoutStatus.paymentCanceled));
  }

  KioskQuote? quote = acceptedQuote;
  String key = idempotencyKey;
  for (int round = 0; round < 2; round++) {
    if (quote == null) {
      if (!context.mounted) break;
      final _Quoted q = await _posQuote(context, amount: amount, tip: tip);
      if (q.stop != null) return _MagicPaySale.done(q.stop!);
      quote = q.quote!;
    }
    onPhase?.call(PosCheckoutPhase.awaitingTerminal);
    KioskPaymentResult payment = await mp.payQuoted(
        amount: quote.total, idempotencyKey: key, quoteId: quote.quoteId);
    if (payment.reference != null) onReference?.call(payment.reference!);

    final bool quoteRefused =
        payment.reason == KioskPaymentFailure.quoteExpired ||
            payment.reason == KioskPaymentFailure.quoteUsed ||
            payment.reason == KioskPaymentFailure.currencyMismatch;
    if (quoteRefused && round == 0 && context.mounted) {
      // Nothing charged: quote again, silently, once. A used quote paid for
      // another sale, so this attempt gets its own key.
      if (payment.reason == KioskPaymentFailure.quoteUsed) key = '$key-q';
      quote = null;
      continue;
    }

    payment = await _checkUntilFinal(mp, payment, onPhase);
    return _outcome(payment, quote.total);
  }
  // Unreachable: the loop always returns on its second round.
  return const _MagicPaySale.done(PosCheckoutResult(
      PosCheckoutStatus.needsAttention,
      message: 'The order total could not be checked. Nothing was charged.'));
}

/// F8: past ~2.5 min the sale is checked every [posCheckingInterval] until it
/// ends or the operator cancels (which also asks the terminal to stop).
Future<KioskPaymentResult> _checkUntilFinal(
  MagicPayKioskPaymentService mp,
  KioskPaymentResult payment,
  ValueChanged<PosCheckoutPhase>? onPhase,
) async {
  final String? reference = payment.reference;
  if (payment.status != KioskPaymentStatus.unknown || reference == null) {
    return payment;
  }
  onPhase?.call(PosCheckoutPhase.checkingPayment);
  KioskPaymentResult r = payment;
  while (r.status == KioskPaymentStatus.unknown && !_posStopChecking) {
    await mp.delay(posCheckingInterval);
    r = await mp.check(reference);
  }
  if (r.status == KioskPaymentStatus.unknown) {
    // The operator stopped asking: one last look after their cancel.
    r = await mp.check(reference);
  }
  return r;
}

class _Quoted {
  final KioskQuote? quote;
  final PosCheckoutResult? stop;
  const _Quoted(this.quote, this.stop);
}

/// `kiosk/order/quote` for the ticket. A total (or currency) other than the
/// ticket's stops here with [PosCheckoutStatus.priceChanged].
Future<_Quoted> _posQuote(BuildContext context,
    {required double amount, required double tip}) async {
  final KioskQuote quote = await quoteKioskOrder(context,
      amount: amount, tipAmountOverride: tip > 0 ? tip : null);
  if (!quote.ok) {
    return _Quoted(
        null,
        PosCheckoutResult(PosCheckoutStatus.needsAttention,
            message: posQuoteFailureText(quote.code)));
  }
  final bool currencyChanged = BranchCurrency.differsFrom(quote.currency,
      shownSymbol: PriceConverterHelper.currencySymbol());
  if (currencyChanged) await BranchCurrency.update(code: quote.currency);
  if (currencyChanged || quote.differsFrom(amount)) {
    return _Quoted(
        null, PosCheckoutResult(PosCheckoutStatus.priceChanged, quote: quote));
  }
  return _Quoted(quote, null);
}

/// The order the server made for the open approved sale, asked up to three
/// times about 2 s apart; null when it has none (or no sale is open).
Future<int?> _orderMadeByServer(String? saleReference) async {
  if (!posUsesMagicPay()) return null;
  final MagicPayKioskPaymentService mp = sl<MagicPayKioskPaymentService>();
  final String? reference = saleReference ?? mp.openReference;
  if (reference == null) return null;
  for (int i = 0; i < 3; i++) {
    final KioskPaymentResult r = await mp.check(reference);
    if (r.orderId != null) return r.orderId;
    if (i < 2) await mp.delay(const Duration(seconds: 2));
  }
  return null;
}

Future<_MagicPaySale> _outcome(KioskPaymentResult payment, double amount) async {
  final String? ref = payment.reference;
  final String refText = ref == null ? '' : ' Ref $ref';
  if (payment.reason == KioskPaymentFailure.approvedAfterCancel) {
    await posReportApprovedAfterCancel(payment, amount);
    return _MagicPaySale.done(PosCheckoutResult(
        PosCheckoutStatus.paymentFailed,
        message: '${posPaymentFailureText(payment)}$refText',
        reason: payment.reason,
        reference: ref));
  }
  switch (payment.status) {
    case KioskPaymentStatus.paid:
      final int? orderId = payment.orderId;
      if (orderId != null) {
        // The server placed the order itself: nothing more to post.
        await sl<MagicPayKioskPaymentService>().forgetOpenReference();
        return _MagicPaySale.done(
            PosCheckoutResult(PosCheckoutStatus.placed, orderId: '$orderId'));
      }
      return _MagicPaySale.approved(payment.paymentRef, amount,
          reference: payment.reference);
    case KioskPaymentStatus.unknown:
      return _MagicPaySale.done(PosCheckoutResult(
          PosCheckoutStatus.needsAttention,
          message: 'The card payment is not confirmed yet. Do not charge '
              'again: check the order list or MagicPay first.$refText',
          reason: payment.reason,
          reference: ref));
    case KioskPaymentStatus.failed:
      return _MagicPaySale.done(PosCheckoutResult(
          PosCheckoutStatus.paymentFailed,
          message: posPaymentFailureText(payment),
          definitive: payment.definitive,
          reason: payment.reason,
          reference: ref));
    case KioskPaymentStatus.canceled:
      return _MagicPaySale.done(PosCheckoutResult(
          PosCheckoutStatus.paymentCanceled,
          definitive: payment.definitive,
          reference: ref));
  }
}

/// Operator-safe text for a quote the server refused.
String posQuoteFailureText(String? code) {
  switch (code) {
    case 'nothing-to-charge':
      return 'The total is 0, so there is nothing to charge on the card. '
          'Take it as cash.';
    case 'product-unavailable':
      return 'An item on this ticket is no longer available. Remove it and '
          'try again.';
    case 'stock':
      return 'An item on this ticket is out of stock. Change the ticket and '
          'try again.';
    case 'coupon':
      return 'The coupon can no longer be used. Remove it and try again.';
    default:
      return 'The order total could not be checked. Nothing was charged; '
          'try again.';
  }
}

/// Signature of the order post the POS payment flows make.
typedef PosPlaceOrderFn = Future<KioskPlaceResult> Function(
  BuildContext context, {
  required double amount,
  String? paymentRef,
  double? bringChangeAmount,
  double? tipAmountOverride,
  bool splitPayment,
  String paymentMethod,
});

/// Test seam for the order post. Null in production, where [posPlaceOrder] is
/// exactly [placeKioskOrder]; widget tests set it to walk the payment flows
/// without the order / auth / branch providers and the network.
@visibleForTesting
PosPlaceOrderFn? debugPosPlaceOrder;

/// The single order post of every POS payment flow (card, cash, invoice,
/// stand-alone): [placeKioskOrder], unchanged.
Future<KioskPlaceResult> posPlaceOrder(
  BuildContext context, {
  required double amount,
  String? paymentRef,
  double? bringChangeAmount,
  double? tipAmountOverride,
  bool splitPayment = false,
  String paymentMethod = 'cash_on_delivery',
}) =>
    (debugPosPlaceOrder ?? placeKioskOrder)(
      context,
      amount: amount,
      paymentRef: paymentRef,
      bringChangeAmount: bringChangeAmount,
      tipAmountOverride: tipAmountOverride,
      splitPayment: splitPayment,
      paymentMethod: paymentMethod,
    );

/// Asks the terminal to abandon the payment in flight.
///
/// Routes to the same terminal the payment is running on, so the pending
/// future resolves with the terminal's final answer rather than being
/// orphaned. While MagicPay is only being checked (F8) it also stops the
/// checking, after one last look.
Future<void> posCancelTerminalPayment() {
  _posStopChecking = true;
  return posCardTerminal().cancel();
}

/// True on a device with a MagicPay terminal (US branch). Read from the same
/// device session the kiosk gates on.
bool posUsesMagicPay() =>
    sl.isRegistered<KioskAuthProvider>() &&
    sl<KioskAuthProvider>().magicPayEnabled;

/// The card terminal for this device: MagicPay when the device has one, the
/// existing [KioskPaymentService] binding (simulator) otherwise -- that
/// binding is untouched, so a non-MagicPay till behaves exactly as before.
KioskPaymentService posCardTerminal() => posUsesMagicPay()
    ? sl<MagicPayKioskPaymentService>()
    : sl<KioskPaymentService>();

/// Operator-safe text for a failed card payment. MagicPay results carry a
/// [KioskPaymentFailure]; the raw gateway text stays in the log. The
/// simulator (no reason) keeps its own message, as before.
String? posPaymentFailureText(KioskPaymentResult r) {
  switch (r.reason) {
    case null:
      return r.message;
    case KioskPaymentFailure.declined:
      return 'Card declined. Ask for another card.';
    case KioskPaymentFailure.canceled:
      return 'The payment was cancelled.';
    case KioskPaymentFailure.timedOut:
      return 'The card reader did not respond in time.';
    case KioskPaymentFailure.stillChecking:
      return 'The card payment is not confirmed yet. Do not charge again.';
    case KioskPaymentFailure.readerBusy:
      return 'The card reader is busy. Try again in a moment.';
    case KioskPaymentFailure.unreachable:
      return 'Could not reach the card reader.';
    case KioskPaymentFailure.readerError:
      return 'The card reader had a problem.';
    case KioskPaymentFailure.approvedAfterCancel:
      return 'The card was charged after the payment was cancelled. '
          'No order was placed. Ask a manager to check MagicPay.';
    case KioskPaymentFailure.quoteExpired:
    case KioskPaymentFailure.quoteUsed:
    case KioskPaymentFailure.currencyMismatch:
      return 'The order total changed. Nothing was charged; try again.';
  }
}

/// A MagicPay sale approved although it was cancelled: no order is placed,
/// so report it for reconciliation (server log + table).
Future<void> posReportApprovedAfterCancel(
    KioskPaymentResult r, double amount) async {
  final String tx = r.paymentRef ?? '';
  if (tx.isEmpty || !posUsesMagicPay()) return;
  await sl<MagicPayKioskPaymentService>().reconcile(
      kind: 'approved_after_cancel', transactionId: tx, amount: amount);
}
