import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:acafe_customer/common/responsive/kiosk_layout.dart';
import 'package:acafe_customer/common/responsive/kiosk_responsive.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_order_quote.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_place_order.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/features/kiosk/domain/payment_activity.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_tap.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_ui.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/di_container.dart' as di;
import 'package:acafe_customer/features/kiosk/domain/kiosk_payment_service.dart';
import 'package:acafe_customer/features/kiosk/domain/magicpay_kiosk_payment_service.dart';
import 'package:acafe_customer/features/coupon/providers/coupon_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_session.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_tip.dart';
import 'package:acafe_customer/helper/branch_currency.dart';
import 'package:acafe_customer/helper/price_converter_helper.dart';
import 'package:acafe_customer/helper/router_helper.dart';
import 'package:acafe_customer/utill/styles.dart';
import 'package:provider/provider.dart';

enum _Phase {
  /// Asking payment/current / kiosk/order/quote: nothing is charged yet.
  checking,

  /// The server's total (or currency) is not what the screen showed.
  priceChanged,

  /// The terminal has the sale.
  processing,

  /// Cancel sent; waiting for the terminal's final answer.
  canceling,

  /// No final answer within ~2.5 min: keep asking slowly, never re-charge.
  verifying,

  /// Paid; the order is being made (fallback path only).
  submitting,

  /// Paid; order/place said card-order-failed: waiting for the server to
  /// make the order (it always does). Never sends the customer to staff.
  finishing,
  failed,

  /// A plain notice (the result of a payment resumed after a restart).
  notice,
}

/// Drives the terminal payment state machine (MagicPay, US branch):
///
/// start → payment/current: a sale of this device still open on the terminal
///   is RESUMED (polled), never charged again (D3 / F5)
/// checking (kiosk/order/quote: the server's total, BEFORE any charge)
///   → same total + currency → processing (charges exactly the quoted total)
///   → new total or currency → priceChanged: Pay the new total / Back
/// processing → approved → the SERVER placed the order (status `order_id`):
///   pop with it. Approved without an order id: order/place + payment/record.
/// processing → declined/canceled → Retry / Stop(30)
/// processing → no answer in ~2.5 min → verifying ("Checking your payment…",
///   slow status checks, Back for staff; never charges again)
/// Cancel → payment/cancel, then wait for the final answer (may be approved).
///
/// Reached from the checkout confirm screens on a device with a MagicPay
/// terminal (`KioskAuthProvider.magicPayEnabled`), and with [resumeOnly] from
/// the welcome screen after a restart. Pops with the [KioskPlaceResult] of the
/// order, or null when nothing was placed.
class KioskPaymentScreen extends StatefulWidget {
  /// Total to charge (cart + tip), as computed by the confirm screen. Null only
  /// when the route is opened without one; the screen then derives it from the
  /// cart exactly as the confirm screen does.
  final double? amount;

  /// Opened after a restart only to finish a sale this device had started:
  /// never quotes or charges; leaves when there is nothing to resume.
  final bool resumeOnly;

  /// Seconds between status checks while verifying.
  final Duration verifyInterval;

  const KioskPaymentScreen({
    super.key,
    this.amount,
    this.resumeOnly = false,
    this.verifyInterval = const Duration(seconds: 10),
  });

  @override
  State<KioskPaymentScreen> createState() => _KioskPaymentScreenState();
}

class _KioskPaymentScreenState extends State<KioskPaymentScreen> {
  final MagicPayKioskPaymentService _payment =
      di.sl<MagicPayKioskPaymentService>();

  /// `payment/record` retries after the first attempt fails.
  static const int _recordRetries = 3;
  static const Duration _recordRetryDelay = Duration(seconds: 2);

  /// One key per charge ATTEMPT. Reused by Retry after an ambiguous outcome
  /// (timeout, network) so a late-landing sale is replayed, not charged
  /// twice; replaced only after a definitive no-charge answer (declined,
  /// canceled), so the next card gets a fresh sale. Also the gateway orderid.
  String _idempotencyKey = _newKey();
  bool _newKeyOnRetry = false;

  static final math.Random _rng = math.Random.secure();
  static String _newKey() =>
      'kiosk-${DateTime.now().millisecondsSinceEpoch}-'
      // 0x7fffffff, not 1 << 32: on web ints are JS numbers and 1 << 32 == 0.
      '${_rng.nextInt(0x7fffffff).toRadixString(16).padLeft(8, '0')}';

  /// Charged although the sale could not become an order: staff must help.
  bool _staffNeeded = false;

  _Phase _phase = _Phase.checking;
  double _amount = 0;

  /// This customer's total, kept while an earlier sale is watched (which
  /// shows that sale's amount instead).
  double? _orderAmount;

  /// The server's quote for [_amount]; payment/start charges only that.
  /// Null until checked, and again after the server refuses it.
  String? _quoteId;

  /// A quote that came back with a different total/currency, waiting for the
  /// customer.
  KioskQuote? _changedQuote;

  /// Automatic re-quotes after a refused quote, per Pay/Retry tap.
  int _requotes = 0;

  /// True from a Pay/Retry tap until its start request has answered: a second
  /// tap while one is in flight does nothing (E1).
  bool _inFlight = false;

  Timer? _stopTimer;
  int _stopCountdown = 30;

  /// The gateway transaction id of an approved sale.
  String? _paymentRef;

  /// The approved sale's reference (payment/status), to ask the server again
  /// whether it has made the order.
  String? _saleReference;

  /// Our payment reference (payment/start), shown to staff.
  String? _reference;
  bool _failedAtSubmit = false;
  String? _errorMessage;
  String? _noticeTitle;

  Timer? _verifyTimer;
  bool _verifyBusy = false;

  @override
  void initState() {
    super.initState();
    PaymentActivity.begin(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final double? passed = widget.amount;
      if (passed != null) {
        _amount = passed;
      } else if (!widget.resumeOnly) {
        final cartList =
            Provider.of<CartProvider>(context, listen: false).cartList;
        final couponDiscount =
            Provider.of<CouponProvider>(context, listen: false).discount ?? 0;
        _amount = kioskTotalWithTip(
          kioskPayableTotal(cartList, couponDiscount),
          KioskSession.instance.tipPercentOrZero,
        );
      }
      _resumeOrStart();
    });
  }

  @override
  void dispose() {
    _stopTimer?.cancel();
    _verifyTimer?.cancel();
    PaymentActivity.end(this);
    super.dispose();
  }

  String _t(String key, String fallback) => kioskTranslate(context, key, fallback);

  /// A sale this device started may still be open on the terminal (the app
  /// restarted, or the network dropped): resume it instead of charging again.
  Future<void> _resumeOrStart() async {
    final String? stored = _payment.openReference;
    final current = await _payment.current();
    if (!mounted) return;
    final MagicPayCurrentPayment? open = current.payment;

    if (open != null && open.isOpen) {
      return _resume(open.reference, open.amount);
    }
    if (open != null &&
        open.isApproved &&
        widget.resumeOnly &&
        open.reference == stored) {
      // Approved while the app was down: show that sale's order.
      _reference = open.reference;
      if (open.amount > 0) _amount = open.amount;
      return _handle(await _payment.check(open.reference));
    }
    if (!current.reached && stored != null) {
      // The server can't be asked what happened: watch our own sale (its
      // status calls ride out the outage) rather than start another.
      return _resume(stored, _amount);
    }
    if (stored != null) await _payment.forgetOpenReference();
    if (!mounted) return;
    if (widget.resumeOnly) {
      _leave(null);
      return;
    }
    await _startPayment();
  }

  Future<void> _resume(String reference, double amount) async {
    _reference = reference;
    _orderAmount ??= _amount;
    if (amount > 0) _amount = amount;
    setState(() {
      _phase = _Phase.processing;
      _errorMessage = null;
    });
    final KioskPaymentResult result = await _payment.resume(reference);
    if (!mounted) return;
    await _handle(result, resumed: true);
  }

  /// Quote (when needed), then charge. Guarded: a second tap while a start is
  /// in flight is ignored (E1).
  Future<void> _startPayment() async {
    if (_inFlight) return;
    _inFlight = true;
    try {
      await _quoteAndCharge();
    } finally {
      _inFlight = false;
    }
  }

  Future<void> _quoteAndCharge() async {
    if (_newKeyOnRetry) {
      _idempotencyKey = _newKey();
      _newKeyOnRetry = false;
    }
    // Check the total with the server BEFORE anything is charged.
    if (_quoteId == null) {
      setState(() {
        _phase = _Phase.checking;
        _errorMessage = null;
      });
      final KioskQuote quote = await quoteKioskOrder(context, amount: _amount);
      if (!mounted) return;
      if (!quote.ok) {
        developer.log('order quote failed: ${quote.code} ${quote.message}',
            name: 'magicpay');
        if (quote.nothingToCharge) {
          // Total 0 (e.g. a 100% coupon): no card charge, just the order.
          return _submitOrder(paymentRef: null);
        }
        _errorMessage = _quoteFailureText(quote.code);
        _showFailure();
        return;
      }
      final bool currencyChanged = BranchCurrency.differsFrom(quote.currency,
          shownSymbol: PriceConverterHelper.currencySymbol());
      if (currencyChanged) {
        // The branch charges in another currency than the screen showed:
        // show the total in it and charge only after the customer agrees.
        await BranchCurrency.update(code: quote.currency);
        if (!mounted) return;
      }
      if (currencyChanged || quote.differsFrom(_amount)) {
        setState(() {
          _changedQuote = quote;
          _phase = _Phase.priceChanged;
        });
        return;
      }
      _amount = quote.total;
      _quoteId = quote.quoteId;
    }
    await _charge();
  }

  Future<void> _charge() async {
    setState(() {
      _phase = _Phase.processing;
      _errorMessage = null;
    });
    final KioskPaymentResult result = await _payment.payQuoted(
        amount: _amount, idempotencyKey: _idempotencyKey, quoteId: _quoteId);
    if (!mounted) return;
    if (result.reference != null) _reference = result.reference;

    switch (result.reason) {
      case KioskPaymentFailure.quoteExpired:
      case KioskPaymentFailure.quoteUsed:
      case KioskPaymentFailure.currencyMismatch:
        // Nothing was charged: check the total again (once) and carry on. A
        // used quote paid for another sale, so this attempt gets a new key.
        _quoteId = null;
        if (result.reason == KioskPaymentFailure.quoteUsed) {
          _idempotencyKey = _newKey();
        }
        if (_requotes++ < 1) {
          return _quoteAndCharge();
        }
      default:
        break;
    }
    await _handle(result);
  }

  /// Every outcome of a sale, however it was reached (charge, resume, the
  /// slow checks, a cancel).
  Future<void> _handle(KioskPaymentResult result, {bool resumed = false}) async {
    if (result.reference != null) _reference = result.reference;
    _newKeyOnRetry = result.definitive;
    // A quote pays for one sale only: a new attempt needs a new quote.
    if (result.definitive) _quoteId = null;
    final bool customerCanceled = _phase == _Phase.canceling;

    if (result.reason == KioskPaymentFailure.approvedAfterCancel) {
      // Charged anyway and no order was made: report it for reconciliation
      // and send the customer to staff, with the reference.
      await _reportReconcile('approved_after_cancel',
          transactionId: result.paymentRef ?? '');
      if (!mounted) return;
      _staffNeeded = true;
      _errorMessage = _t('magicpay_ask_staff',
          'Your card was charged after the payment was cancelled. '
              'Please ask a member of staff.');
      _showFailure();
      return;
    }

    switch (result.status) {
      case KioskPaymentStatus.paid:
        _stopVerifying();
        _paymentRef = result.paymentRef;
        _saleReference = result.reference;
        final int? orderId = result.orderId;
        if (orderId != null) {
          // The server placed the order itself: show it. No order/place, no
          // payment/record.
          await _payment.forgetOpenReference();
          _leave(KioskPlaceResult.placed(orderId));
          return;
        }
        await _submitOrder(paymentRef: _paymentRef);
        return;
      case KioskPaymentStatus.unknown:
        _enterVerifying();
        return;
      case KioskPaymentStatus.failed:
      case KioskPaymentStatus.canceled:
        _stopVerifying();
        if (resumed && result.definitive && !widget.resumeOnly) {
          // An earlier sale ended with no charge: now charge this order.
          _reference = null;
          _amount = _orderAmount ?? _amount;
          _orderAmount = null;
          await _startPayment();
          return;
        }
        if (widget.resumeOnly && result.definitive) {
          _leave(null);
          return;
        }
        if (customerCanceled && result.definitive) {
          // The customer asked to leave; nothing was charged.
          _exitToConfirm();
          return;
        }
        _errorMessage = _friendly(result);
        _showFailure();
        return;
    }
  }

  // ── Verifying: no answer yet ─────────────────────────────────────────────

  void _enterVerifying() {
    _stopTimer?.cancel();
    setState(() {
      _phase = _Phase.verifying;
      _errorMessage = null;
    });
    _verifyTimer?.cancel();
    _verifyTimer = Timer.periodic(widget.verifyInterval, (_) => _verifyOnce());
  }

  void _stopVerifying() {
    _verifyTimer?.cancel();
    _verifyTimer = null;
  }

  Future<void> _verifyOnce() async {
    final String? reference = _reference;
    if (reference == null || _verifyBusy || !mounted) return;
    _verifyBusy = true;
    try {
      final KioskPaymentResult result = await _payment.check(reference);
      if (!mounted || _phase != _Phase.verifying) return;
      if (result.status == KioskPaymentStatus.unknown) return;
      await _handle(result);
    } finally {
      _verifyBusy = false;
    }
  }

  /// Staff leave the "Checking your payment…" screen. Sends a cancel and asks
  /// once more; an approval that lands shows the order. Otherwise leaves
  /// WITHOUT charging: the sale stays stored, so the next payment screen
  /// picks it up again instead of starting another.
  Future<void> _leaveVerifying() async {
    final String? reference = _reference;
    _stopVerifying();
    setState(() => _phase = _Phase.canceling);
    if (reference != null) {
      await _payment.cancelReference(reference);
      final KioskPaymentResult result = await _payment.check(reference);
      if (!mounted) return;
      if (result.status == KioskPaymentStatus.paid ||
          result.reason == KioskPaymentFailure.approvedAfterCancel) {
        return _handle(result);
      }
    }
    if (!mounted) return;
    _leave(null);
  }

  // ── Messages ─────────────────────────────────────────────────────────────

  /// Customer-safe text. Raw gateway text (REFIDs, device ids) stays in the
  /// log; only the simulator (no reason) passes its own message through.
  String? _friendly(KioskPaymentResult result) {
    switch (result.reason) {
      case KioskPaymentFailure.declined:
        return _t('magicpay_declined',
            'Your card was declined. Please try another card.');
      case KioskPaymentFailure.canceled:
        return _t('magicpay_canceled', 'The payment was cancelled.');
      case KioskPaymentFailure.timedOut:
      case KioskPaymentFailure.stillChecking:
        return _t('magicpay_timed_out',
            'The card reader did not respond in time. Please try again.');
      case KioskPaymentFailure.readerBusy:
        return _t('magicpay_reader_busy',
            'The card reader is busy. Please try again in a moment.');
      case KioskPaymentFailure.unreachable:
        return _t('magicpay_unreachable',
            'We could not reach the card reader. Please try again.');
      case KioskPaymentFailure.readerError:
      case KioskPaymentFailure.approvedAfterCancel:
        return _t('magicpay_reader_error',
            'The card reader had a problem. Please try again.');
      case KioskPaymentFailure.quoteExpired:
      case KioskPaymentFailure.quoteUsed:
      case KioskPaymentFailure.currencyMismatch:
        return _t('kiosk_quote_failed',
            'We could not check your order. Please try again.');
      case null:
        return _t('payment_failed_try_again',
            'The payment did not go through. Please try again.');
    }
  }

  /// Why the server would not price the order, in plain words.
  String _quoteFailureText(String? code) {
    switch (code) {
      case 'product-unavailable':
        return _t('kiosk_quote_unavailable',
            'Something in your order is no longer available. '
                'Please go back and change your order.');
      case 'stock':
        return _t('kiosk_quote_stock',
            'Something in your order is out of stock. '
                'Please go back and change your order.');
      case 'coupon':
        return _t('kiosk_quote_coupon',
            'Your coupon can no longer be used. '
                'Please go back and remove it.');
      default:
        return _t('kiosk_quote_failed',
            'We could not check your order. Please try again.');
    }
  }

  Future<void> _cancelWaiting() async {
    if (_phase != _Phase.processing) return;
    setState(() => _phase = _Phase.canceling);
    // payQuoted()/resume() keep polling after this and resolve with the
    // final answer, which _handle shows (an approval included).
    await _payment.cancel();
  }

  /// Charge first, then create the order: only reached when the terminal has
  /// approved but the server reported no order (fallback), or when there is
  /// nothing to charge. order/place with the transaction id returns the
  /// order the server placed (idempotent), then payment/record.
  Future<void> _submitOrder({required String? paymentRef}) async {
    setState(() => _phase = _Phase.submitting);
    final String transactionId = paymentRef ?? '';
    final KioskPlaceResult placed = await placeKioskOrder(
      context,
      amount: _amount,
      paymentRef: paymentRef,
    );
    if (!mounted) return;

    if (!placed.success) {
      developer.log('magicpay order post failed: ${placed.code}',
          name: 'magicpay');
      if (paymentRef == null) {
        // Nothing was charged (total 0): an ordinary failure.
        _errorMessage = _t('order_failed', 'Order could not be placed');
        _showFailure();
        return;
      }
      if (placed.cardOrderFailed) {
        // A charged card always gets an order: the server writes one even
        // when the normal checks fail (and flags it for staff itself). Keep
        // asking until it exists, then show its number. Never "ask staff",
        // never a second charge.
        final int made = await _waitForServerOrder(paymentRef);
        if (!mounted) return;
        await _payment.forgetOpenReference();
        _leave(KioskPlaceResult.placed(made));
        return;
      }
      // The customer HAS paid. Retry re-submits the order with the same
      // transaction id; it never charges again.
      _failedAtSubmit = true;
      _errorMessage = _t('magicpay_finishing_order',
          'Your payment went through. Tap Retry to finish your order.');
      _showFailure();
      return;
    }

    await _payment.forgetOpenReference();
    if (paymentRef != null) {
      final int orderId =
          int.tryParse((placed.orderId ?? '').replaceFirst('#', '').trim()) ??
              0;
      await _recordPayment(orderId: orderId, transactionId: transactionId);
      if (!mounted) return;
    }
    // Paid and placed: hand the order to the confirm screen's Thank You path
    // even if recording failed -- the customer paid and gets their order.
    _leave(placed);
  }

  /// Paid, but order/place said card-order-failed (the server was busy or
  /// its database failed). Shows "We're finishing your order" and asks again
  /// -- payment/status for the order number, then order/place with the same
  /// transaction id, which makes the order -- until there is one. The
  /// reconcile job makes it on the server too. Returns the order id; when
  /// the screen goes away first, returns 0 (nobody is listening then).
  Future<int> _waitForServerOrder(String paymentRef) async {
    if (mounted) setState(() => _phase = _Phase.finishing);
    while (mounted) {
      final int? made = await _orderMadeByServer();
      if (made != null) return made;
      if (!mounted) break;
      await _payment.delay(const Duration(seconds: 5));
      if (!mounted) break;
      final KioskPlaceResult again =
          await placeKioskOrder(context, amount: _amount, paymentRef: paymentRef);
      final int? id = again.success
          ? int.tryParse((again.orderId ?? '').replaceFirst('#', '').trim())
          : null;
      if (id != null && id > 0) return id;
    }
    return 0;
  }

  /// The order the server made for the approved sale, asked up to three
  /// times about 2 s apart; null when it still has none.
  Future<int?> _orderMadeByServer() async {
    final String? reference = _saleReference;
    if (reference == null) return null;
    for (int i = 0; i < 3; i++) {
      final KioskPaymentResult r = await _payment.check(reference);
      if (r.orderId != null) return r.orderId;
      if (i < 2) await _payment.delay(const Duration(seconds: 2));
    }
    return null;
  }

  /// `payment/record`, retried [_recordRetries] times. Idempotent server-side,
  /// so a retry after a lost response cannot double-record. If it still fails
  /// the order reads unpaid although the card was charged: log it loudly with
  /// both ids so it can be reconciled.
  Future<void> _recordPayment({
    required int orderId,
    required String transactionId,
  }) async {
    for (int attempt = 0; attempt <= _recordRetries; attempt++) {
      if (attempt > 0) await Future<void>.delayed(_recordRetryDelay);
      final bool recorded = orderId > 0 &&
          await _payment.record(
            orderId: orderId,
            transactionId: transactionId,
            amount: _amount,
          );
      if (recorded) return;
    }
    final String line = 'MAGICPAY RECONCILE: card charged but payment NOT '
        'recorded -- order_id=$orderId transaction_id=$transactionId '
        'amount=${MagicPayKioskPaymentService.money(_amount)}';
    developer.log(line, name: 'magicpay', level: 1000);
    debugPrint(line);
    await _reportReconcile('record_failed',
        transactionId: transactionId, orderId: orderId);
  }

  /// Sends a reconciliation report to the backend (server log + table).
  /// Best effort with a few tries; the local log line above always exists.
  Future<void> _reportReconcile(String kind,
      {required String transactionId, int? orderId}) async {
    if (transactionId.isEmpty) return;
    for (int attempt = 0; attempt <= _recordRetries; attempt++) {
      if (attempt > 0) await Future<void>.delayed(_recordRetryDelay);
      if (await _payment.reconcile(
          kind: kind,
          transactionId: transactionId,
          amount: _amount,
          orderId: orderId)) {
        return;
      }
    }
  }

  void _showFailure() {
    _stopVerifying();
    setState(() => _phase = _Phase.failed);
    _stopTimer?.cancel();
    // Paid but not placed: there is nothing to stop -- leaving would abandon a
    // charged customer. No countdown, no Stop; only Retry (the order post).
    if (_failedAtSubmit || _staffNeeded) return;
    _stopCountdown = 30;
    _stopTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _stopCountdown--);
      if (_stopCountdown <= 0) {
        t.cancel();
        _stop();
      }
    });
  }

  /// The customer accepted the server's new total/currency: charge that.
  Future<void> _payNewTotal() async {
    if (_inFlight) return;
    final KioskQuote? quote = _changedQuote;
    if (quote == null) return;
    _changedQuote = null;
    _amount = quote.total;
    _quoteId = quote.quoteId;
    _requotes = 0;
    _inFlight = true;
    try {
      await _charge();
    } finally {
      _inFlight = false;
    }
  }

  void _retry() {
    if (_inFlight) return;
    _stopTimer?.cancel();
    _requotes = 0;
    if (_failedAtSubmit) {
      // Already paid — only the order post failed; re-submit, don't re-charge.
      _failedAtSubmit = false;
      _submitOrder(paymentRef: _paymentRef);
    } else {
      _startPayment();
    }
  }

  Future<void> _stop() async {
    _stopTimer?.cancel();
    if (!_staffNeeded) await _payment.cancel();
    _exitToConfirm();
  }

  void _exitToConfirm() => _leave(null);

  /// Leaves the screen with [result] (null = no order was placed: back to
  /// the order summary with the cart intact). In [KioskPaymentScreen.resumeOnly]
  /// a placed order is shown here first, as there is no checkout under it.
  void _leave(KioskPlaceResult? result) {
    if (!mounted) return;
    _stopVerifying();
    _stopTimer?.cancel();
    if (widget.resumeOnly && result != null && result.success) {
      final String number = (result.orderId ?? '').replaceFirst('#', '');
      setState(() {
        _phase = _Phase.notice;
        _noticeTitle = _t('order_paid_title', 'Your order is paid');
        _errorMessage = number.isEmpty
            ? null
            : '${_t('order_number', 'Order number')} #$number';
      });
      return;
    }
    PaymentActivity.end(this);
    final NavigatorState navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop(result);
    } else {
      RouterHelper.goKioskMenu();
    }
  }

  void _closeNotice() {
    PaymentActivity.end(this);
    final NavigatorState navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      RouterHelper.goKioskMenu();
    }
  }

  /// "Ref …" under staff-facing messages, so staff can find the payment.
  String? get _referenceLine {
    final String? ref = _reference;
    if (ref == null || ref.isEmpty) return null;
    return '${_t('payment_reference', 'Payment reference')}: $ref';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KioskUI.pageBg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double s = KioskLayout.scaleOf(context, constraints);
            final bool modal = _phase == _Phase.failed ||
                _phase == _Phase.priceChanged ||
                _phase == _Phase.notice;
            return Stack(
              children: [
                Center(
                  child: modal ? const SizedBox() : _processingView(s),
                ),
                if (_phase == _Phase.priceChanged && _changedQuote != null)
                  _PriceChangedModal(
                    s: s,
                    maxWidth: constraints.maxWidth,
                    newTotal: _changedQuote!.total,
                    onPay: _payNewTotal,
                    onBack: _exitToConfirm,
                  ),
                if (_phase == _Phase.failed)
                  _FailureModal(
                    s: s,
                    maxWidth: constraints.maxWidth,
                    countdown: _stopCountdown,
                    message: _errorMessage,
                    reference: _failedAtSubmit || _staffNeeded
                        ? _referenceLine
                        : null,
                    paymentTaken: _failedAtSubmit,
                    staffNeeded: _staffNeeded,
                    onRetry: _staffNeeded ? null : _retry,
                    onStop: _failedAtSubmit ? null : _stop,
                  ),
                if (_phase == _Phase.notice)
                  _FailureModal(
                    s: s,
                    maxWidth: constraints.maxWidth,
                    countdown: 0,
                    title: _noticeTitle,
                    message: _errorMessage,
                    paymentTaken: true,
                    onStop: _closeNotice,
                    stopLabel: _t('done', 'Done'),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _processingView(double s) {
    final String title;
    switch (_phase) {
      case _Phase.submitting:
        title = _t('placing_your_order', 'Placing your order…');
      case _Phase.finishing:
        title = _t('magicpay_finishing_your_order',
            'Your payment went through. We are finishing your order…');
      case _Phase.checking:
        title = _t('kiosk_checking_order', 'Checking your order…');
      case _Phase.verifying:
        title = _t('magicpay_checking_payment', 'Checking your payment…');
      default:
        title = _t('follow_instructions_on_reader',
            'Follow the instructions on the card reader');
    }
    final bool verifying = _phase == _Phase.verifying;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 86 * s),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 140 * s,
            height: 140 * s,
            child: CircularProgressIndicator(
              strokeWidth: (8 * s).clamp(4.0, 8.0),
              color: KioskUI.dark,
            ),
          ),
          SizedBox(height: 48 * s),
          Text(
            title,
            textAlign: TextAlign.center,
            style: loewExtraBold.copyWith(
              fontSize: 64 * s,
              height: 1.15,
              color: KioskUI.dark,
            ),
          ),
          SizedBox(height: 28 * s),
          if (_amount > 0)
            Text(
              PriceConverterHelper.convertPrice(_amount),
              style: loewExtraBold.copyWith(
                fontSize: 96 * s,
                color: KioskUI.dark,
              ),
            ),
          if (verifying) ...[
            SizedBox(height: 16 * s),
            Text(
              _t('magicpay_checking_hint',
                  'Please wait. Do not pay again. A member of staff can help.'),
              textAlign: TextAlign.center,
              style: loewMedium.copyWith(fontSize: 32 * s, color: KioskUI.text),
            ),
            if (_referenceLine != null) ...[
              SizedBox(height: 8 * s),
              Text(
                _referenceLine!,
                textAlign: TextAlign.center,
                style:
                    loewMedium.copyWith(fontSize: 24 * s, color: KioskUI.text),
              ),
            ],
          ],
          if (_phase == _Phase.processing ||
              _phase == _Phase.canceling ||
              verifying) ...[
            SizedBox(height: 64 * s),
            SizedBox(
              width: kioskBounded(640 * s, min: 200, max: 640 * s),
              child: _Btn(
                s: s,
                label: _phase == _Phase.canceling
                    ? _t('magicpay_canceling', 'Cancelling…')
                    : verifying
                        ? _t('back', 'Back')
                        : _t('cancel', 'Cancel'),
                filled: false,
                onTap: verifying ? _leaveVerifying : _cancelWaiting,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FailureModal extends StatelessWidget {
  final double s;
  final double maxWidth;
  final int countdown;
  final String? message;

  /// Overrides the title (a notice rather than a failure).
  final String? title;

  /// "Payment reference: …" for staff, under the message.
  final String? reference;

  /// The card was charged (the order post failed, or a notice of a paid
  /// order).
  final bool paymentTaken;

  /// Charged but no order: no retry, staff must help.
  final bool staffNeeded;

  /// Null hides Retry.
  final VoidCallback? onRetry;

  /// Null hides Stop (the customer has paid; the only way out is Retry).
  final VoidCallback? onStop;

  /// Overrides the Stop button's label.
  final String? stopLabel;
  const _FailureModal({
    required this.s,
    required this.maxWidth,
    required this.countdown,
    this.message,
    this.title,
    this.reference,
    this.paymentTaken = false,
    this.staffNeeded = false,
    this.onRetry,
    this.onStop,
    this.stopLabel,
  });

  @override
  Widget build(BuildContext context) {
    String t(String key, String fallback) =>
        kioskTranslate(context, key, fallback);
    final double cardWidth = kioskBounded(
      1640 * s,
      min: math.min(320.0, maxWidth * 0.86),
      max: maxWidth * 0.86,
    );
    return Container(
      color: const Color(0xFF1E1E1E).withValues(alpha: 0.45),
      alignment: Alignment.center,
      child: Container(
        width: cardWidth,
        margin: EdgeInsets.all(48 * s),
        padding: EdgeInsets.all(88 * s),
        decoration: BoxDecoration(
          color: KioskUI.pageBg,
          borderRadius: BorderRadius.circular(48 * s),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
                staffNeeded
                    ? Icons.support_agent
                    : (paymentTaken
                        ? Icons.check_circle_outline
                        : Icons.error_outline),
                size: 96 * s,
                color: KioskUI.dark),
            SizedBox(height: 32 * s),
            Text(
              title ??
                  (staffNeeded
                      ? t('magicpay_staff_title', 'Please ask a member of staff')
                      : paymentTaken
                          ? t('magicpay_payment_taken',
                              'Payment taken – finishing your order')
                          : t('payment_failed', 'Payment failed…')),
              textAlign: TextAlign.center,
              style: loewExtraBold.copyWith(
                fontSize: 56 * s,
                color: KioskUI.dark,
              ),
            ),
            if (message != null && message!.isNotEmpty) ...[
              SizedBox(height: 16 * s),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: loewMedium.copyWith(
                  fontSize: 32 * s,
                  color: KioskUI.text,
                ),
              ),
            ],
            if (reference != null) ...[
              SizedBox(height: 12 * s),
              Text(
                reference!,
                textAlign: TextAlign.center,
                style: loewMedium.copyWith(
                  fontSize: 24 * s,
                  color: KioskUI.text,
                ),
              ),
            ],
            SizedBox(height: 48 * s),
            Row(
              children: [
                if (onRetry != null)
                  Expanded(
                    child: _Btn(
                      s: s,
                      label: t('retry', 'Retry'),
                      filled: true,
                      onTap: onRetry!,
                    ),
                  ),
                if (onStop != null) ...[
                  if (onRetry != null) SizedBox(width: 24 * s),
                  Expanded(
                    child: _Btn(
                      s: s,
                      label: stopLabel ??
                          (staffNeeded
                              ? t('ok', 'OK')
                              : '${t('stop', 'Stop')} ($countdown)'),
                      filled: stopLabel != null,
                      onTap: onStop!,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The server priced the order differently from the kiosk (a price changed
/// since the menu loaded, or the branch charges in another currency). Nothing
/// has been charged; the customer either pays the new total or goes back to
/// the order. Same card as [_FailureModal].
class _PriceChangedModal extends StatelessWidget {
  final double s;
  final double maxWidth;
  final double newTotal;
  final VoidCallback onPay;
  final VoidCallback onBack;
  const _PriceChangedModal({
    required this.s,
    required this.maxWidth,
    required this.newTotal,
    required this.onPay,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    String t(String key, String fallback) =>
        kioskTranslate(context, key, fallback);
    final double cardWidth = kioskBounded(
      1640 * s,
      min: math.min(320.0, maxWidth * 0.86),
      max: maxWidth * 0.86,
    );
    final String total = PriceConverterHelper.convertPrice(newTotal);
    final String newTotalText = t('kiosk_new_total', 'Your new total is');
    final String payText = t('pay', 'Pay');
    return Container(
      color: const Color(0xFF1E1E1E).withValues(alpha: 0.45),
      alignment: Alignment.center,
      child: Container(
        width: cardWidth,
        margin: EdgeInsets.all(48 * s),
        padding: EdgeInsets.all(88 * s),
        decoration: BoxDecoration(
          color: KioskUI.pageBg,
          borderRadius: BorderRadius.circular(48 * s),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.info_outline, size: 96 * s, color: KioskUI.dark),
            SizedBox(height: 32 * s),
            Text(
              t('kiosk_prices_updated', 'Prices have been updated'),
              textAlign: TextAlign.center,
              style: loewExtraBold.copyWith(
                fontSize: 56 * s,
                color: KioskUI.dark,
              ),
            ),
            SizedBox(height: 16 * s),
            Text(
              '$newTotalText $total',
              textAlign: TextAlign.center,
              style: loewMedium.copyWith(
                fontSize: 32 * s,
                color: KioskUI.text,
              ),
            ),
            SizedBox(height: 48 * s),
            Row(
              children: [
                Expanded(
                  child: _Btn(
                    s: s,
                    label: '$payText $total',
                    filled: true,
                    onTap: onPay,
                  ),
                ),
                SizedBox(width: 24 * s),
                Expanded(
                  child: _Btn(
                    s: s,
                    label: t('back', 'Back'),
                    filled: false,
                    onTap: onBack,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  final double s;
  final String label;
  final bool filled;
  final VoidCallback onTap;
  const _Btn({
    required this.s,
    required this.label,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? KioskUI.dark : Colors.transparent,
      borderRadius: BorderRadius.circular(30 * s),
      clipBehavior: Clip.antiAlias,
      child: KioskTap(
        onTap: onTap,
        child: Container(
          height: 140 * s,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30 * s),
            border: filled
                ? null
                : Border.all(color: KioskUI.dark, width: (4 * s).clamp(1.5, 4.0)),
          ),
          child: Text(
            label,
            style: loewExtraBold.copyWith(
              fontSize: 40 * s,
              color: filled ? const Color(0xFFF3F3DD) : KioskUI.dark,
            ),
          ),
        ),
      ),
    );
  }
}
