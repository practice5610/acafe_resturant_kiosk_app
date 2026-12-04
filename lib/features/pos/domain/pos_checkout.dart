import 'package:acafe_customer/di_container.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/coupon/providers/coupon_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_coupon_helper.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_payment_service.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_place_order.dart';
// kiosk_session re-exports kiosk_cart_totals, which is where kioskPayableTotal lives.
import 'package:acafe_customer/features/kiosk/domain/kiosk_session.dart';
import 'package:acafe_customer/features/kiosk/domain/magicpay_kiosk_payment_service.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/pos/domain/pos_sale_session.dart';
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

  const PosCheckoutResult(this.status,
      {this.orderId, this.message, this.definitive = false, this.reason});

  bool get isSuccess => status == PosCheckoutStatus.placed;
}

/// Takes payment for the current POS sale and posts the order.
///
/// Reuses the two pieces that already exist rather than inventing a POS
/// payment path:
///
///  * [KioskPaymentService] — the card-terminal abstraction registered in
///    `di_container`. Its only implementation today is the simulator, exactly
///    as the kiosk uses it; wiring a real terminal replaces that binding and
///    nothing here.
///  * [placeKioskOrder] — the same `POST /api/v1/customer/order/place` call the
///    kiosk makes, already tagging the order `order_type: 'pos'` for a POS
///    device and placing it as a guest.
///
/// Cash needs no terminal round-trip: the drawer took the money before the
/// operator pressed Confirm, so the sale goes straight to the order post.
/// [tenderedAmount] is what the customer handed over — passed through to the
/// order's `bring_change_amount`, an existing field the backend already
/// persists for `cash_on_delivery`. Change is derivable from it and the total,
/// so the tender is the figure worth keeping.
///
/// Cancelling is deliberately *not* a parameter here. A cancel arrives while
/// this future is already in flight, so it goes straight to the service —
/// [posCancelTerminalPayment] — and surfaces as a `canceled` result on the
/// same future. That keeps one path through payment rather than two.
///
/// The wire `payment_method` is left as the kiosk sends it. `OrderController`
/// branches on that string — anything other than `cash_on_delivery` posts the
/// order as already `paid` and `preparing`, skipping the `new` state the
/// kitchen app filters on — so carrying the cash/card choice to the backend is
/// an API contract change, not a field rename.
Future<PosCheckoutResult> posConfirmPayment(
  BuildContext context, {
  required PosPaymentMethod method,
  required String idempotencyKey,
  double? tenderedAmount,
  // POS tips (Family 1): the tip chosen on the payment screen, in currency.
  // Default 0 keeps `amount == payable` and passes no override to
  // placeKioskOrder — byte-identical to before. When > 0 it is added to both
  // the charged amount and the stored order total, and sent as `tip_amount`.
  double tipAmount = 0,
  // POS "Open Employee Tab": places the order without collecting any money.
  // The card terminal is skipped entirely and the order is posted with
  // payment_method 'employee_tab', so the kitchen, admin, and Z-report see a
  // normal order while no cash or card tender is recorded. Default false keeps
  // every existing cash/card checkout byte-identical.
  bool employeeTab = false,
  ValueChanged<PosCheckoutPhase>? onPhase,
}) async {
  final CartProvider cart = context.read<CartProvider>();
  final CouponProvider coupon = context.read<CouponProvider>();
  final PosSaleSession sale = PosSaleSession.instance;

  final double payable = kioskPayableTotal(cart.cartList, coupon.discount ?? 0);
  // The grand total charged and stored: payable + tip. With no tip this is
  // payable, exactly as before.
  final double tip = tipAmount > 0 ? tipAmount : 0;
  final double amount = double.parse((payable + tip).toStringAsFixed(2));

  // The order note and the customer_name field are both fed from KioskSession
  // by placeKioskOrder. Hand it the name the operator typed on the receipt so
  // the ticket the kitchen prints carries it.
  KioskSession.instance.customerName = sale.customerName.text.trim();

  String? paymentRef;
  // An employee tab collects nothing, so there is no terminal round-trip and
  // no tender: fall straight through to the order post below.
  if (!employeeTab && method == PosPaymentMethod.card) {
    onPhase?.call(PosCheckoutPhase.awaitingTerminal);
    final KioskPaymentResult payment = await posCardTerminal().pay(
      amount: amount,
      idempotencyKey: idempotencyKey,
    );
    if (payment.reason == KioskPaymentFailure.approvedAfterCancel) {
      await posReportApprovedAfterCancel(payment, amount);
    }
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
    return PosCheckoutResult(PosCheckoutStatus.orderFailed,
        message: placed.message);
  }

  // MagicPay: mark the placed order paid (payment/record), exactly as the
  // kiosk does; reconcile if that never succeeds. Simulator: nothing.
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

/// The single order post of every POS payment flow (card, cash, split, split
/// by item, invoice, stand-alone): [placeKioskOrder], unchanged.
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
/// Routes to the same [KioskPaymentService] singleton the payment is running
/// on, so the pending `pay()` future resolves `canceled` rather than being
/// orphaned. Deliberately thin: the service owns what cancelling means.
///
/// Note for whoever wires a real terminal — today's
/// `SimulatedKioskPaymentService.cancel()` only sets a flag; the `pay()` future
/// still waits out its remaining delay before reporting `canceled`. A real
/// implementation should complete the future promptly, or the operator watches
/// a disabled button for as long as the terminal takes to notice.
Future<void> posCancelTerminalPayment() => posCardTerminal().cancel();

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
    case KioskPaymentFailure.readerBusy:
      return 'The card reader is busy. Try again in a moment.';
    case KioskPaymentFailure.unreachable:
      return 'Could not reach the card reader.';
    case KioskPaymentFailure.readerError:
      return 'The card reader had a problem.';
    case KioskPaymentFailure.approvedAfterCancel:
      return 'The card was charged after the payment was cancelled. '
          'No order was placed -- refund or reconcile it.';
    case KioskPaymentFailure.stillChecking:
      return 'The card payment is not confirmed yet. Do not charge again.';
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
