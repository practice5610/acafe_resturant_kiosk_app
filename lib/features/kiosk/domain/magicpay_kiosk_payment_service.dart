import 'dart:async';
import 'dart:developer' as developer;

import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_payment_service.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:dio/dio.dart';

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

/// The four MagicPay endpoints on the backend (device-token auth, which the
/// shared [DioClient] already carries). Never sends a terminal id: the server
/// reads it from the authenticated device row.
abstract class MagicPayApi {
  Future<MagicPayReply> start({
    required String amount,
    required String idempotencyKey,
    String? quoteId,
  });
  Future<MagicPayReply> status(String reference);
  Future<MagicPayReply> cancel(String reference);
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

/// Card payment on this device's MagicPay terminal (NMI Customer-Present
/// Cloud), behind the same [KioskPaymentService] interface the UI already
/// talks to.
///
/// [pay] starts the sale (`payment/start`), then polls `payment/status` every
/// [pollInterval] until the terminal reports a final result or [timeout]
/// passes -- a customer can legitimately take minutes at the terminal. The
/// returned `paymentRef` is the gateway transaction id, which the caller
/// passes to [placeKioskOrder] and then to [record].
///
/// [cancel] asks the backend to cancel. The gateway cancels per TERMINAL, not
/// per sale, and not once authorisation has begun, so [pay] keeps polling
/// after a cancel and reports whatever the terminal finally says -- an
/// approval that won the race is still reported as paid, never dropped.
///
/// No card data exists here: the terminal talks to the gateway directly.
class MagicPayKioskPaymentService implements KioskPaymentService {
  final MagicPayApi api;
  final Duration pollInterval;
  final Duration timeout;

  /// After a cancel (by the customer or the timeout), how long to keep
  /// polling for a sale the gateway completes anyway.
  final Duration cancelGrace;

  /// Waits between polls. Injectable so tests run without real time.
  final Future<void> Function(Duration) delay;

  MagicPayKioskPaymentService({
    required this.api,
    this.pollInterval = const Duration(seconds: 2),
    this.timeout = const Duration(minutes: 5),
    this.cancelGrace = const Duration(seconds: 30),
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

  @override
  Future<KioskPaymentResult> pay({
    required double amount,
    required String idempotencyKey,
  }) =>
      payQuoted(amount: amount, idempotencyKey: idempotencyKey);

  /// [pay] against a `kiosk/order/quote`: the server charges only the quoted
  /// total. A refused quote comes back as [KioskPaymentFailure.quoteExpired]
  /// (nothing charged: check the total again and start over).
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
    if (started.statusCode == 409 &&
        const ['quote-expired', 'amount-not-quoted']
            .contains(_errorCode(started.body))) {
      _logRaw('start refused the quote', started.errorMessage);
      return const KioskPaymentResult(KioskPaymentStatus.failed,
          definitive: true, reason: KioskPaymentFailure.quoteExpired);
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

    // Elapsed time is counted in poll steps (not wall clock) so the timeout is
    // deterministic and testable; each step waits [pollInterval].
    final int maxPolls = _steps(timeout);
    final int gracePolls = _steps(cancelGrace);
    String status = '${started.body['status'] ?? _pending}';
    Map<String, dynamic> body = started.body;
    bool timedOut = false;
    int? graceLeft;

    for (int i = 0; status == _pending; i++) {
      if (_cancelRequested) {
        // After a cancel the gateway may still complete the sale: keep asking
        // for a short grace window only.
        graceLeft ??= gracePolls;
        if (graceLeft-- <= 0) break;
      } else if (i >= maxPolls) {
        // Out of time. Ask the terminal to stand down, then watch the grace
        // window so a sale that lands anyway is caught, not lost.
        timedOut = true;
        await cancel();
        continue;
      }
      await delay(pollInterval);
      final MagicPayReply reply = await api.status(reference);
      // A failed poll (network blip, gateway hiccup) is not an outcome: keep
      // waiting on the terminal until it answers or time runs out.
      if (!reply.ok) continue;
      body = reply.body;
      status = '${body['status'] ?? _pending}';
    }

    if (status != _approved) _logRaw('sale $status', _message(body));
    switch (status) {
      case _approved:
        final String transactionId = '${body['transaction_id'] ?? ''}';
        if (transactionId.isEmpty) {
          return const KioskPaymentResult(KioskPaymentStatus.failed,
              message: 'Payment approved without a transaction id.',
              reason: KioskPaymentFailure.readerError);
        }
        if (_cancelRequested) {
          // Charged although the customer (or the timeout) cancelled. Never
          // reported as success; the caller must reconcile it.
          return KioskPaymentResult(KioskPaymentStatus.failed,
              paymentRef: transactionId,
              reason: KioskPaymentFailure.approvedAfterCancel);
        }
        return KioskPaymentResult(KioskPaymentStatus.paid,
            paymentRef: transactionId);
      case _declined:
        return KioskPaymentResult(KioskPaymentStatus.failed,
            message: _message(body),
            definitive: true,
            reason: KioskPaymentFailure.declined);
      case _canceled:
        return KioskPaymentResult(KioskPaymentStatus.canceled,
            message: _message(body),
            definitive: true,
            reason: timedOut
                ? KioskPaymentFailure.timedOut
                : KioskPaymentFailure.canceled);
      case _deviceBusy:
        return const KioskPaymentResult(KioskPaymentStatus.failed,
            definitive: true, reason: KioskPaymentFailure.readerBusy);
      case _pending:
        return const KioskPaymentResult(KioskPaymentStatus.failed,
            reason: KioskPaymentFailure.timedOut);
      default:
        return KioskPaymentResult(KioskPaymentStatus.failed,
            message: _message(body), reason: KioskPaymentFailure.readerError);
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

  @override
  Future<void> cancel() async {
    final String? reference = _reference;
    if (reference == null || _cancelRequested) return;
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
