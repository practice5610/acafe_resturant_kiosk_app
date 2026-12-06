import 'dart:async';
import 'dart:developer' as developer;

import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_payment_service.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One reply from a `/kiosk/payment/*` endpoint: the HTTP status (null when
/// the request never reached the server) and the decoded JSON body.
class MagicPayReply {
  final int? statusCode;
  final Map<String, dynamic> body;
  const MagicPayReply(this.statusCode, this.body);

  bool get ok => statusCode != null && statusCode! >= 200 && statusCode! < 300;

  /// `errors[0].message` from the backend's error shape, if any.
  String? get errorMessage {
    final dynamic errors = body['errors'];
    if (errors is List && errors.isNotEmpty && errors.first is Map) {
      final dynamic message = (errors.first as Map)['message'];
      if (message != null && '$message'.isNotEmpty) return '$message';
    }
    final dynamic message = body['message'];
    return message == null || '$message'.isEmpty ? null : '$message';
  }
}

/// The MagicPay endpoints on the backend (device-token auth, which the shared
/// [DioClient] already carries). Never sends a terminal id: the server reads
/// it from the authenticated device row.
abstract class MagicPayApi {
  Future<MagicPayReply> start({
    required String amount,
    required String idempotencyKey,
    String? quoteId,
  });
  Future<MagicPayReply> status(String reference);
  Future<MagicPayReply> cancel(String reference);

  /// `payment/current`: this device's latest open (or just approved) sale.
  Future<MagicPayReply> current();
  Future<MagicPayReply> record({
    required int orderId,
    required String transactionId,
    required String amount,
  });
  Future<MagicPayReply> reconcile({
    required String kind,
    required String transactionId,
    required String amount,
    int? orderId,
  });
}

class DioMagicPayApi implements MagicPayApi {
  final DioClient dioClient;
  DioMagicPayApi({required this.dioClient});

  // 4xx/5xx come back as data (not exceptions) so the caller can read the
  // backend's `errors` message; only transport failures yield a null status.
  static final Options _options = Options(validateStatus: (_) => true);

  @override
  Future<MagicPayReply> start({
    required String amount,
    required String idempotencyKey,
    String? quoteId,
  }) =>
      _send(() => dioClient.post(AppConstants.kioskPaymentStartUri,
          data: {
            'amount': amount,
            'idempotency_key': idempotencyKey,
            if (quoteId != null) 'quote_id': quoteId,
          },
          options: _options));

  @override
  Future<MagicPayReply> status(String reference) =>
      _send(() => dioClient.get(AppConstants.kioskPaymentStatusUri,
          queryParameters: {'reference': reference}, options: _options));

  @override
  Future<MagicPayReply> cancel(String reference) =>
      _send(() => dioClient.post(AppConstants.kioskPaymentCancelUri,
          data: {'reference': reference}, options: _options));

  @override
  Future<MagicPayReply> current() => _send(() =>
      dioClient.get(AppConstants.kioskPaymentCurrentUri, options: _options));

  @override
  Future<MagicPayReply> record({
    required int orderId,
    required String transactionId,
    required String amount,
  }) =>
      _send(() => dioClient.post(AppConstants.kioskPaymentRecordUri,
          data: {
            'order_id': orderId,
            'transaction_id': transactionId,
            'amount': amount,
          },
          options: _options));

  @override
  Future<MagicPayReply> reconcile({
    required String kind,
    required String transactionId,
    required String amount,
    int? orderId,
  }) =>
      _send(() => dioClient.post(AppConstants.kioskPaymentReconcileUri,
          data: {
            'kind': kind,
            'transaction_id': transactionId,
            'amount': amount,
            if (orderId != null && orderId > 0) 'order_id': orderId,
          },
          options: _options));

  static Future<MagicPayReply> _send(Future<Response> Function() call) async {
    try {
      final Response response = await call();
      final dynamic data = response.data;
      return MagicPayReply(
        response.statusCode,
        data is Map ? Map<String, dynamic>.from(data) : const {},
      );
    } catch (_) {
      return const MagicPayReply(null, {});
    }
  }
}

/// This device's latest card sale as `payment/current` reports it.
class MagicPayCurrentPayment {
  final String reference;

  /// pending | approved | declined | canceled | device_busy.
  final String status;
  final double amount;
  final String? currency;
  final String? transactionId;
  final int? orderId;

  const MagicPayCurrentPayment({
    required this.reference,
    required this.status,
    required this.amount,
    this.currency,
    this.transactionId,
    this.orderId,
  });

  /// Still open on the terminal (or unknown): it may yet be charged.
  bool get isOpen => status == 'pending';
  bool get isApproved => status == 'approved';

  static MagicPayCurrentPayment? fromBody(Map<String, dynamic> body) {
    final dynamic p = body['payment'];
    if (p is! Map) return null;
    final String reference = '${p['reference'] ?? ''}';
    if (reference.isEmpty) return null;
    return MagicPayCurrentPayment(
      reference: reference,
      status: '${p['status'] ?? 'pending'}',
      amount: double.tryParse('${p['amount'] ?? ''}') ?? 0,
      currency: _blank(p['currency']),
      transactionId: _blank(p['transaction_id']),
      orderId: int.tryParse('${p['order_id'] ?? ''}'),
    );
  }

  static String? _blank(dynamic v) {
    final String t = '${v ?? ''}'.trim();
    return t.isEmpty || t == 'null' ? null : t;
  }
}

/// Card payment on this device's MagicPay terminal (NMI Customer-Present
/// Cloud), behind the same [KioskPaymentService] interface the UI already
/// talks to.
///
/// [payQuoted] starts the sale (`payment/start`, always against a
/// `kiosk/order/quote`), then polls `payment/status` every [pollInterval]
/// until the terminal reports a final result or [timeout] (~2.5 min) passes.
/// Past that it returns [KioskPaymentStatus.unknown] /
/// [KioskPaymentFailure.stillChecking]: the caller keeps asking at a slower
/// pace ([check]) and NEVER starts another charge for it.
///
/// When a sale is approved the SERVER places the order itself and status
/// reports its `order_id`; the result carries it, so the caller just shows
/// that order. Only an approval without an order id falls back to
/// order/place + [record].
///
/// [cancel] asks the backend to cancel. The gateway cancels per TERMINAL, not
/// per sale, and not once authorisation has begun, so polling continues after
/// a cancel and reports whatever the terminal finally says -- an approval
/// that won the race is still reported, never dropped.
///
/// The reference of a started sale is kept (in SharedPreferences when
/// [prefs] is given) until a final answer arrives, so a restart can resume it
/// instead of charging again (D3 / F5): see [openReference].
///
/// No card data exists here: the terminal talks to the gateway directly.
class MagicPayKioskPaymentService implements KioskPaymentService {
  final MagicPayApi api;
  final Duration pollInterval;
  final Duration timeout;

  /// After a cancel, how long to keep polling for the final answer.
  final Duration cancelGrace;

  /// Waits between polls. Injectable so tests run without real time.
  final Future<void> Function(Duration) delay;

  /// Where the open sale's reference survives a restart. Optional (tests).
  final SharedPreferences? prefs;

  MagicPayKioskPaymentService({
    required this.api,
    this.pollInterval = const Duration(seconds: 2),
    this.timeout = const Duration(seconds: 150),
    this.cancelGrace = const Duration(seconds: 30),
    this.prefs,
    Future<void> Function(Duration)? delay,
  }) : delay = delay ?? Future<void>.delayed;

  String? _reference;
  bool _cancelRequested = false;

  /// Gateway sale statuses the backend reports (KioskPaymentController).
  static const String _pending = 'pending';
  static const String _approved = 'approved';
  static const String _declined = 'declined';
  static const String _canceled = 'canceled';
  static const String _deviceBusy = 'device_busy';

  /// The sale this device started and has not had a final answer for, as
  /// stored for a restart. Null when there is none (or no [prefs]).
  String? get openReference =>
      prefs?.getString(AppConstants.kioskOpenPaymentRef);

  /// Forget the stored open sale (its outcome has been handled).
  Future<void> forgetOpenReference() async {
    await prefs?.remove(AppConstants.kioskOpenPaymentRef);
  }

  /// Unquoted [pay]: payment/start now requires a quote id, so the server
  /// refuses this. Kept only for the [KioskPaymentService] interface.
  @override
  Future<KioskPaymentResult> pay({
    required double amount,
    required String idempotencyKey,
  }) =>
      payQuoted(amount: amount, idempotencyKey: idempotencyKey);

  /// [pay] against a `kiosk/order/quote`: the server charges only the quoted
  /// total. A refused quote comes back as [KioskPaymentFailure.quoteExpired]
  /// or [KioskPaymentFailure.quoteUsed] (nothing charged: quote again).
  Future<KioskPaymentResult> payQuoted({
    required double amount,
    required String idempotencyKey,
    String? quoteId,
  }) async {
    _reference = null;
    _cancelRequested = false;

    final MagicPayReply started = await api.start(
      amount: money(amount),
      idempotencyKey: idempotencyKey,
      quoteId: quoteId,
    );
    final String reference = '${started.body['reference'] ?? ''}';
    if (started.statusCode == 409) {
      final String? code = _errorCode(started.body);
      final KioskPaymentFailure? refused = switch (code) {
        'quote-expired' || 'amount-not-quoted' =>
          KioskPaymentFailure.quoteExpired,
        'quote-used' => KioskPaymentFailure.quoteUsed,
        'currency-mismatch' => KioskPaymentFailure.currencyMismatch,
        _ => null,
      };
      if (refused != null) {
        _logRaw('start refused ($code)', started.errorMessage);
        return KioskPaymentResult(KioskPaymentStatus.failed,
            definitive: true, reason: refused);
      }
      if (code == 'magicpay-busy') {
        // Another start for this same checkout is still in flight (a double
        // tap or a lost reply): not an outcome. Retrying with the same key
        // replays that sale rather than charging twice.
        _logRaw('start busy', started.errorMessage);
        return const KioskPaymentResult(KioskPaymentStatus.failed,
            reason: KioskPaymentFailure.readerBusy);
      }
    }
    if (!started.ok || reference.isEmpty) {
      _logRaw('start failed http=${started.statusCode}', started.errorMessage);
      // Never definitive: the backend may have reached the gateway before the
      // reply was lost, so a retry must reuse the key.
      return KioskPaymentResult(
        KioskPaymentStatus.failed,
        message: started.errorMessage,
        reason: started.statusCode == null
            ? KioskPaymentFailure.unreachable
            : KioskPaymentFailure.readerError,
      );
    }
    _reference = reference;
    await prefs?.setString(AppConstants.kioskOpenPaymentRef, reference);
    return _poll(reference, started.body);
  }

  /// Picks up a sale started earlier (after a restart, or one still open
  /// when the payment screen opens): polls it exactly like [payQuoted] does,
  /// without starting anything.
  Future<KioskPaymentResult> resume(String reference) async {
    _reference = reference;
    _cancelRequested = false;
    await prefs?.setString(AppConstants.kioskOpenPaymentRef, reference);
    return _poll(reference, const {'status': _pending});
  }

  /// One status check of [reference] (the slow "checking your payment"
  /// loop). A failed request is [KioskPaymentStatus.unknown], never an
  /// outcome.
  Future<KioskPaymentResult> check(String reference) async {
    final MagicPayReply reply = await api.status(reference);
    if (!reply.ok) {
      return KioskPaymentResult(KioskPaymentStatus.unknown,
          reference: reference, reason: KioskPaymentFailure.stillChecking);
    }
    return _finish(reference, reply.body);
  }

  /// `payment/current`. [reached] is false when the server could not be
  /// asked: then nothing is known and nothing may be assumed.
  Future<({bool reached, MagicPayCurrentPayment? payment})> current() async {
    final MagicPayReply reply = await api.current();
    if (!reply.ok) return (reached: false, payment: null);
    return (
      reached: true,
      payment: MagicPayCurrentPayment.fromBody(reply.body),
    );
  }

  Future<KioskPaymentResult> _poll(
      String reference, Map<String, dynamic> first) async {
    // Elapsed time is counted in poll steps (not wall clock) so the timeout is
    // deterministic and testable; each step waits [pollInterval].
    final int maxPolls = _steps(timeout);
    final int gracePolls = _steps(cancelGrace);
    String status = '${first['status'] ?? _pending}';
    Map<String, dynamic> body = first;
    int? graceLeft;

    for (int i = 0; status == _pending; i++) {
      if (_cancelRequested) {
        // After a cancel the gateway may still complete the sale: keep asking
        // for a short grace window only.
        graceLeft ??= gracePolls;
        if (graceLeft-- <= 0) break;
      } else if (i >= maxPolls) {
        // Out of time. Not an outcome: the caller keeps checking slowly.
        break;
      }
      await delay(pollInterval);
      final MagicPayReply reply = await api.status(reference);
      // A failed poll (network blip, gateway hiccup) is not an outcome: keep
      // waiting on the terminal until it answers or time runs out.
      if (!reply.ok) continue;
      body = reply.body;
      status = '${body['status'] ?? _pending}';
    }
    return _finish(reference, body);
  }

  /// A status body as a result. A final answer forgets the open reference.
  Future<KioskPaymentResult> _finish(
      String reference, Map<String, dynamic> body) async {
    final String status = '${body['status'] ?? _pending}';
    if (status == _pending) {
      return KioskPaymentResult(KioskPaymentStatus.unknown,
          reference: reference, reason: KioskPaymentFailure.stillChecking);
    }
    if (status != _approved) _logRaw('sale $status', _message(body));
    final KioskPaymentResult result = _resultOf(reference, status, body);
    if (result.definitive || result.status == KioskPaymentStatus.paid) {
      await forgetOpenReference();
    }
    return result;
  }

  KioskPaymentResult _resultOf(
      String reference, String status, Map<String, dynamic> body) {
    switch (status) {
      case _approved:
        final String transactionId = '${body['transaction_id'] ?? ''}';
        final int? orderId = int.tryParse('${body['order_id'] ?? ''}');
        if (orderId != null && orderId > 0) {
          // The server placed the order: show it, whatever happened on screen
          // (including a cancel that lost the race).
          return KioskPaymentResult(KioskPaymentStatus.paid,
              paymentRef: transactionId.isEmpty ? null : transactionId,
              orderId: orderId,
              reference: reference);
        }
        if (transactionId.isEmpty) {
          return KioskPaymentResult(KioskPaymentStatus.failed,
              message: 'Payment approved without a transaction id.',
              reason: KioskPaymentFailure.readerError,
              reference: reference);
        }
        if (_cancelRequested) {
          // Charged although the customer cancelled, and no order was made:
          // never reported as success; staff must sort it out.
          return KioskPaymentResult(KioskPaymentStatus.failed,
              paymentRef: transactionId,
              reason: KioskPaymentFailure.approvedAfterCancel,
              reference: reference);
        }
        return KioskPaymentResult(KioskPaymentStatus.paid,
            paymentRef: transactionId, reference: reference);
      case _declined:
        return KioskPaymentResult(KioskPaymentStatus.failed,
            message: _message(body),
            definitive: true,
            reason: KioskPaymentFailure.declined,
            reference: reference);
      case _canceled:
        return KioskPaymentResult(KioskPaymentStatus.canceled,
            message: _message(body),
            definitive: true,
            reason: KioskPaymentFailure.canceled,
            reference: reference);
      case _deviceBusy:
        return KioskPaymentResult(KioskPaymentStatus.failed,
            definitive: true,
            reason: KioskPaymentFailure.readerBusy,
            reference: reference);
      default:
        return KioskPaymentResult(KioskPaymentStatus.failed,
            message: _message(body),
            reason: KioskPaymentFailure.readerError,
            reference: reference);
    }
  }

  int _steps(Duration d) =>
      (d.inMilliseconds / pollInterval.inMilliseconds).ceil();

  /// Raw gateway/backend text goes to the log only, never to the customer.
  static void _logRaw(String what, String? raw) =>
      developer.log('magicpay $what${raw == null ? '' : ': $raw'}',
          name: 'magicpay');

  /// True while a cancel has been requested for the running sale.
  bool get cancelRequested => _cancelRequested;

  /// Reports money taken but not settled into an order (`payment/reconcile`)
  /// so it lands in the server log and the reconciliation table. True once
  /// the server has stored it.
  Future<bool> reconcile({
    required String kind,
    required String transactionId,
    required double amount,
    int? orderId,
  }) async {
    final MagicPayReply reply = await api.reconcile(
      kind: kind,
      transactionId: transactionId,
      amount: money(amount),
      orderId: orderId,
    );
    return reply.ok;
  }

  /// Asks the terminal to stop the running sale. Not guaranteed: the running
  /// [payQuoted] / [resume] keeps polling and reports the final answer, which
  /// may still be an approval.
  @override
  Future<void> cancel() async {
    final String? reference = _reference;
    if (reference == null || _cancelRequested) return;
    _cancelRequested = true;
    await api.cancel(reference);
  }

  /// Cancel for a sale that is no longer being polled (the slow "checking"
  /// loop). The answer still comes from [check].
  Future<void> cancelReference(String reference) async {
    _cancelRequested = true;
    await api.cancel(reference);
  }

  /// Records an approved sale against the placed order (`payment/record`).
  /// Idempotent server-side, so retrying is safe. True once recorded.
  Future<bool> record({
    required int orderId,
    required String transactionId,
    required double amount,
  }) async {
    final MagicPayReply reply = await api.record(
      orderId: orderId,
      transactionId: transactionId,
      amount: money(amount),
    );
    return reply.ok && reply.body['payment_status'] == 'paid';
  }

  /// [record] with retries; if it still fails, report the sale for
  /// reconciliation (server log + table). True once recorded.
  Future<bool> recordOrReconcile({
    required int orderId,
    required String transactionId,
    required double amount,
    int retries = 3,
    Duration retryDelay = const Duration(seconds: 2),
  }) async {
    for (int attempt = 0; attempt <= retries; attempt++) {
      if (attempt > 0) await delay(retryDelay);
      if (orderId > 0 &&
          await record(
              orderId: orderId, transactionId: transactionId, amount: amount)) {
        return true;
      }
    }
    developer.log(
        'MAGICPAY RECONCILE: card charged but payment NOT recorded -- '
        'order_id=$orderId transaction_id=$transactionId '
        'amount=${money(amount)}',
        name: 'magicpay',
        level: 1000);
    for (int attempt = 0; attempt <= retries; attempt++) {
      if (attempt > 0) await delay(retryDelay);
      if (await reconcile(
          kind: 'record_failed',
          transactionId: transactionId,
          amount: amount,
          orderId: orderId)) {
        break;
      }
    }
    return false;
  }

  /// Amount on the wire: always two decimals, as the gateway expects.
  static String money(double amount) => amount.toStringAsFixed(2);

  static String? _errorCode(Map<String, dynamic> body) {
    final dynamic errors = body['errors'];
    if (errors is List && errors.isNotEmpty && errors.first is Map) {
      final dynamic code = (errors.first as Map)['code'];
      return code == null ? null : '$code';
    }
    return null;
  }

  static String? _message(Map<String, dynamic> body) {
    final dynamic message = body['message'];
    return message == null || '$message'.isEmpty ? null : '$message';
  }
}
