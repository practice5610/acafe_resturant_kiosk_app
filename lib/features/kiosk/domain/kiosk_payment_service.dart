import 'dart:async';

/// Result of a terminal payment attempt.
///
/// [unknown]: no final answer yet (the sale is still open on the terminal, or
/// the polling window ran out). The card MAY still be charged, so the caller
/// keeps checking and never starts another charge for it.
enum KioskPaymentStatus { paid, failed, canceled, unknown }

/// Why a payment did not complete, for a customer-safe message. Null when the
/// implementation doesn't classify (the simulator).
enum KioskPaymentFailure {
  declined,
  canceled,
  timedOut,
  readerBusy,
  unreachable,
  readerError,
  approvedAfterCancel,
  // payment/start refused the quote (expired, or not the quoted amount):
  // nothing was charged; check the total again.
  quoteExpired,
  // payment/start: this quote already paid for a sale (one quote, one sale).
  // Nothing was charged; ask for a new quote.
  quoteUsed,
  // payment/start: the quote's currency is not the branch's. Nothing charged.
  currencyMismatch,
  // No final answer within the polling window: keep checking, never re-charge.
  stillChecking,
}

class KioskPaymentResult {
  final KioskPaymentStatus status;
  final String? paymentRef;
  final String? message;

  /// True only when the gateway gave a FINAL "no charge" answer (declined,
  /// canceled, reader busy). Then a retry may safely use a new idempotency
  /// key. False for anything ambiguous (timeout, network, unknown): a retry
  /// must reuse the key, or a sale that landed late could be charged twice.
  final bool definitive;

  final KioskPaymentFailure? reason;

  /// The order the SERVER placed for an approved sale (payment/status
  /// `order_id`). When set, the caller shows that order and must not call
  /// order/place or payment/record.
  final int? orderId;

  /// Our payment reference (payment/start), for staff and for checking again.
  final String? reference;

  const KioskPaymentResult(this.status,
      {this.paymentRef,
      this.message,
      this.definitive = false,
      this.reason,
      this.orderId,
      this.reference});
}

/// Abstraction over the physical card terminal (Mollie A35).
///
/// The UI (payment screen + retry/stop modal) talks only to this interface, so
/// the real Mollie POS integration can be dropped in without touching widgets.
///
/// REAL IMPLEMENTATION TODO (wire to backend, mirror acafe_restaurant_user_web_app):
///   1. POST to your backend to create a Mollie *terminal* payment for this
///      device's MOLLIE_TERMINAL_ID with `amount` and an idempotency key.
///   2. The A35 then prompts tap/insert/swipe and shows the amount.
///   3. Poll your backend (or receive the Mollie webhook) until the payment is
///      `paid` / `failed` / `canceled` / `expired`, then complete the Future.
abstract class KioskPaymentService {
  /// Begins a terminal payment for [amount]. [idempotencyKey] must be stable
  /// across retries of the *same* checkout attempt to avoid double charges.
  Future<KioskPaymentResult> pay({
    required double amount,
    required String idempotencyKey,
  });

  /// Cancel an in-flight terminal payment (e.g. user pressed Stop).
  Future<void> cancel();
}

/// Simulated terminal for development before the Mollie integration is wired.
/// Succeeds after a short delay. Flip [forceFailure] to exercise the
/// failure → Retry / Stop flow shown in the reference screens.
class SimulatedKioskPaymentService implements KioskPaymentService {
  bool forceFailure;
  SimulatedKioskPaymentService({this.forceFailure = false});

  bool _canceled = false;

  @override
  Future<KioskPaymentResult> pay(
      {required double amount, required String idempotencyKey}) async {
    _canceled = false;
    await Future.delayed(const Duration(seconds: 4));
    if (_canceled) {
      return const KioskPaymentResult(KioskPaymentStatus.canceled);
    }
    if (forceFailure) {
      return const KioskPaymentResult(KioskPaymentStatus.failed,
          message: 'Payment failed');
    }
    return KioskPaymentResult(
      KioskPaymentStatus.paid,
      paymentRef: 'SIM-${DateTime.now().millisecondsSinceEpoch}',
    );
  }

  @override
  Future<void> cancel() async {
    _canceled = true;
  }
}
