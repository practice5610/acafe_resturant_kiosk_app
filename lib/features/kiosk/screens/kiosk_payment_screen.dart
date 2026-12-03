import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:acafe_customer/common/responsive/kiosk_layout.dart';
import 'package:acafe_customer/common/responsive/kiosk_responsive.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_order_quote.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_place_order.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_tap.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_ui.dart';
import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/di_container.dart' as di;
import 'package:acafe_customer/features/kiosk/domain/kiosk_payment_service.dart';
import 'package:acafe_customer/features/kiosk/domain/magicpay_kiosk_payment_service.dart';
import 'package:acafe_customer/features/coupon/providers/coupon_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_session.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_tip.dart';
import 'package:acafe_customer/helper/price_converter_helper.dart';
import 'package:acafe_customer/helper/router_helper.dart';
import 'package:acafe_customer/localization/language_constrants.dart';
import 'package:acafe_customer/utill/styles.dart';
import 'package:provider/provider.dart';

enum _Phase { checking, priceChanged, processing, canceling, submitting, failed }

/// Drives the terminal payment state machine (MagicPay, US branch):
/// checking (kiosk/order/quote: the server's total, BEFORE any charge)
///   → same total → processing (charges exactly the quoted total)
///   → new total  → priceChanged: Pay the new total / Back
/// processing → paid → place order → record payment → pop with the order
/// processing → declined/canceled → Retry / Stop(30)
/// paid → order post failed → Retry (re-submits the ORDER, never re-charges)
///
/// Reached only from the checkout confirm screens, and only on a device with a
/// MagicPay terminal (`KioskAuthProvider.magicPayEnabled`). It pops with the
/// [KioskPlaceResult] of the placed order, or null when the customer stops; the
/// confirm screen then runs its own Thank You / session-end path unchanged.
class KioskPaymentScreen extends StatefulWidget {
  /// Total to charge (cart + tip), as computed by the confirm screen. Null only
  /// when the route is opened without one; the screen then derives it from the
  /// cart exactly as the confirm screen does.
  final double? amount;
  const KioskPaymentScreen({super.key, this.amount});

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

  /// Charged although the sale was cancelled: staff must reconcile.
  bool _staffNeeded = false;

  _Phase _phase = _Phase.checking;
  double _amount = 0;

  /// The server's quote for [_amount]; payment/start charges only that.
  /// Null until checked, and again after the server refuses it (expired).
  String? _quoteId;

  /// A quote that came back with a different total, waiting for the customer.
  KioskQuote? _changedQuote;

  /// Automatic re-checks after an expired quote, per Pay/Retry tap.
  int _requotes = 0;
  Timer? _stopTimer;
  int _stopCountdown = 30;
  String? _paymentRef;
  bool _failedAtSubmit = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final double? passed = widget.amount;
      if (passed != null) {
        _amount = passed;
      } else {
        final cartList =
            Provider.of<CartProvider>(context, listen: false).cartList;
        final couponDiscount =
            Provider.of<CouponProvider>(context, listen: false).discount ?? 0;
        _amount = kioskTotalWithTip(
          kioskPayableTotal(cartList, couponDiscount),
          KioskSession.instance.tipPercentOrZero,
        );
      }
      _startPayment();
    });
  }

  @override
  void dispose() {
    _stopTimer?.cancel();
    super.dispose();
  }

  Future<void> _startPayment() async {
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
        _errorMessage = quote.code == null
            ? (getTranslated('kiosk_quote_failed', context) ??
                'We could not check your order. Please try again.')
            : quote.message;
        _showFailure();
        return;
      }
      if (quote.differsFrom(_amount)) {
        setState(() {
          _changedQuote = quote;
          _phase = _Phase.priceChanged;
        });
        return;
      }
      _amount = quote.total;
      _quoteId = quote.quoteId;
    }
    setState(() {
      _phase = _Phase.processing;
      _errorMessage = null;
    });
    final result = await _payment.payQuoted(
        amount: _amount, idempotencyKey: _idempotencyKey, quoteId: _quoteId);
    if (!mounted) return;
    if (result.reason == KioskPaymentFailure.quoteExpired) {
      // Nothing was charged: check the total again (once) and carry on.
      _quoteId = null;
      if (_requotes++ < 1) {
        await _startPayment();
        return;
      }
    }
    _newKeyOnRetry = result.definitive;
    final bool customerCanceled = _phase == _Phase.canceling;

    if (result.reason == KioskPaymentFailure.approvedAfterCancel) {
      // Charged anyway. Never shown as success, no order placed: report it
      // for reconciliation and send the customer to staff.
      await _reportReconcile('approved_after_cancel',
          transactionId: result.paymentRef ?? '');
      if (!mounted) return;
      _staffNeeded = true;
      _errorMessage = _staffMessage();
      _showFailure();
      return;
    }

    switch (result.status) {
      case KioskPaymentStatus.paid:
        _paymentRef = result.paymentRef;
        await _submitOrder();
        break;
      case KioskPaymentStatus.failed:
      case KioskPaymentStatus.canceled:
        if (customerCanceled) {
          // The customer asked to leave; nothing was charged.
          _exitToConfirm();
          return;
        }
        _errorMessage = _friendly(result);
        _showFailure();
        break;
    }
  }

  /// Customer-safe text. Raw gateway text (REFIDs, device ids) stays in the
  /// log; only the simulator (no reason) passes its own message through.
  String? _friendly(KioskPaymentResult result) {
    String t(String key, String fallback) =>
        getTranslated(key, context) ?? fallback;
    switch (result.reason) {
      case KioskPaymentFailure.declined:
        return t('magicpay_declined',
            'Your card was declined. Please try another card.');
      case KioskPaymentFailure.canceled:
        return t('magicpay_canceled', 'The payment was cancelled.');
      case KioskPaymentFailure.timedOut:
        return t('magicpay_timed_out',
            'The card reader did not respond in time. Please try again.');
      case KioskPaymentFailure.readerBusy:
        return t('magicpay_reader_busy',
            'The card reader is busy. Please try again in a moment.');
      case KioskPaymentFailure.unreachable:
        return t('magicpay_unreachable',
            'We could not reach the card reader. Please try again.');
      case KioskPaymentFailure.readerError:
      case KioskPaymentFailure.approvedAfterCancel:
        return t('magicpay_reader_error',
            'The card reader had a problem. Please try again.');
      case KioskPaymentFailure.quoteExpired:
        return t('kiosk_quote_failed',
            'We could not check your order. Please try again.');
      case null:
        return result.message;
    }
  }

  String _staffMessage() =>
      getTranslated('magicpay_ask_staff', context) ??
      'Your card was charged after the payment was cancelled. '
          'Please ask a member of staff.';

  Future<void> _cancelWaiting() async {
    if (_phase != _Phase.processing) return;
    setState(() => _phase = _Phase.canceling);
    // pay() keeps polling briefly after this and resolves with the outcome.
    await _payment.cancel();
  }

  /// Charge first, then create the order: only reached once the terminal has
  /// approved. Posts through the shared [placeKioskOrder] with the gateway
  /// transaction id as `transaction_reference`, then records the payment.
  Future<void> _submitOrder() async {
    setState(() => _phase = _Phase.submitting);
    final String transactionId = _paymentRef ?? '';
    final KioskPlaceResult placed = await placeKioskOrder(
      context,
      amount: _amount,
      paymentRef: transactionId,
    );
    if (!mounted) return;

    if (!placed.success) {
      // The customer HAS paid. Retry re-submits the order with the same
      // transaction id; it never charges again.
      _failedAtSubmit = true;
      _errorMessage = getTranslated('magicpay_finishing_order', context) ??
          'Your payment went through. Tap Retry to finish your order.';
      developer.log('magicpay order post failed: ${placed.message}',
          name: 'magicpay');
      _showFailure();
      return;
    }

    final int orderId =
        int.tryParse((placed.orderId ?? '').replaceFirst('#', '').trim()) ?? 0;
    await _recordPayment(orderId: orderId, transactionId: transactionId);
    if (!mounted) return;
    // Paid and placed: hand the order to the confirm screen's Thank You path
    // even if recording failed -- the customer paid and gets their order.
    Navigator.of(context).pop(placed);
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

  /// The customer accepted the server's new total: charge that.
  void _payNewTotal() {
    final KioskQuote? quote = _changedQuote;
    if (quote == null) return;
    _changedQuote = null;
    _amount = quote.total;
    _quoteId = quote.quoteId;
    _requotes = 0;
    _startPayment();
  }

  void _retry() {
    _stopTimer?.cancel();
    _requotes = 0;
    if (_failedAtSubmit) {
      // Already paid — only the order post failed; re-submit, don't re-charge.
      _failedAtSubmit = false;
      _submitOrder();
    } else {
      _startPayment();
    }
  }

  Future<void> _stop() async {
    _stopTimer?.cancel();
    if (!_staffNeeded) await _payment.cancel();
    _exitToConfirm();
  }

  void _exitToConfirm() {
    // Back to the order summary with the cart intact so the customer can
    // retry or adjust. Null result = no order was placed.
    if (!mounted) return;
    final NavigatorState navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      RouterHelper.goKioskMenu();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KioskUI.pageBg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double s = KioskLayout.scaleOf(context, constraints);
            return Stack(
              children: [
                Center(
                  child: _phase == _Phase.failed ||
                          _phase == _Phase.priceChanged
                      ? const SizedBox()
                      : _processingView(s),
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
                    paymentTaken: _failedAtSubmit,
                    staffNeeded: _staffNeeded,
                    onRetry: _staffNeeded ? null : _retry,
                    onStop: _failedAtSubmit ? null : _stop,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _processingView(double s) {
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
            _phase == _Phase.submitting
                ? (getTranslated('placing_your_order', context) ??
                    'Placing your order…')
                : _phase == _Phase.checking
                    ? (getTranslated('kiosk_checking_order', context) ??
                        'Checking your order…')
                    : (getTranslated('follow_instructions_on_reader',
                            context) ??
                        'Follow the instructions on the card reader'),
            textAlign: TextAlign.center,
            style: loewExtraBold.copyWith(
              fontSize: 64 * s,
              height: 1.15,
              color: KioskUI.dark,
            ),
          ),
          SizedBox(height: 28 * s),
          Text(
            PriceConverterHelper.convertPrice(_amount),
            style: loewExtraBold.copyWith(
              fontSize: 96 * s,
              color: KioskUI.dark,
            ),
          ),
          if (_phase == _Phase.processing || _phase == _Phase.canceling) ...[
            SizedBox(height: 64 * s),
            SizedBox(
              width: kioskBounded(640 * s, min: 200, max: 640 * s),
              child: _Btn(
                s: s,
                label: _phase == _Phase.canceling
                    ? (getTranslated('magicpay_canceling', context) ??
                        'Cancelling…')
                    : (getTranslated('cancel', context) ?? 'Cancel'),
                filled: false,
                onTap: _cancelWaiting,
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

  /// The card was charged; only the order post failed.
  final bool paymentTaken;

  /// Charged after a cancel: no retry, staff must reconcile.
  final bool staffNeeded;

  /// Null hides Retry.
  final VoidCallback? onRetry;

  /// Null hides Stop (the customer has paid; the only way out is Retry).
  final VoidCallback? onStop;
  const _FailureModal({
    required this.s,
    required this.maxWidth,
    required this.countdown,
    this.message,
    this.paymentTaken = false,
    this.staffNeeded = false,
    this.onRetry,
    this.onStop,
  });

  @override
  Widget build(BuildContext context) {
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
                paymentTaken
                    ? Icons.check_circle_outline
                    : (staffNeeded
                        ? Icons.support_agent
                        : Icons.error_outline),
                size: 96 * s,
                color: KioskUI.dark),
            SizedBox(height: 32 * s),
            Text(
              paymentTaken
                  ? (getTranslated('magicpay_payment_taken', context) ??
                      'Payment taken – finishing your order')
                  : staffNeeded
                      ? (getTranslated('magicpay_staff_title', context) ??
                          'Please ask a member of staff')
                      : (getTranslated('payment_failed', context) ??
                          'Payment failed…'),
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
            SizedBox(height: 48 * s),
            Row(
              children: [
                if (onRetry != null)
                  Expanded(
                    child: _Btn(
                      s: s,
                      label: getTranslated('retry', context) ?? 'Retry',
                      filled: true,
                      onTap: onRetry!,
                    ),
                  ),
                if (onStop != null) ...[
                  if (onRetry != null) SizedBox(width: 24 * s),
                  Expanded(
                    child: _Btn(
                      s: s,
                      label: staffNeeded
                          ? (getTranslated('ok', context) ?? 'OK')
                          : '${getTranslated('stop', context) ?? 'Stop'} ($countdown)',
                      filled: false,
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
/// since the menu loaded). Nothing has been charged; the customer either pays
/// the new total or goes back to the order. Same card as [_FailureModal].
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
    final double cardWidth = kioskBounded(
      1640 * s,
      min: math.min(320.0, maxWidth * 0.86),
      max: maxWidth * 0.86,
    );
    final String total = PriceConverterHelper.convertPrice(newTotal);
    final String newTotalText =
        getTranslated('kiosk_new_total', context) ?? 'Your new total is';
    final String payText = getTranslated('pay', context) ?? 'Pay';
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
              getTranslated('kiosk_prices_updated', context) ??
                  'Prices have been updated',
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
                    label: getTranslated('back', context) ?? 'Back',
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
