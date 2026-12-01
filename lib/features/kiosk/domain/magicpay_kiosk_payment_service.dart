import 'dart:async';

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
  });
  Future<MagicPayReply> status(String reference);
  Future<MagicPayReply> cancel(String reference);
  Future<MagicPayReply> record({
    required int orderId,
    required String transactionId,
    required String amount,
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
  }) =>
      _send(() => dioClient.post(AppConstants.kioskPaymentStartUri,
          data: {'amount': amount, 'idempotency_key': idempotencyKey},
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

  /// Waits between polls. Injectable so tests run without real time.
  final Future<void> Function(Duration) delay;

  MagicPayKioskPaymentService({
    required this.api,
    this.pollInterval = const Duration(seconds: 2),
    this.timeout = const Duration(minutes: 5),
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
  }) async {
    _reference = null;
    _cancelRequested = false;

    final MagicPayReply started = await api.start(
      amount: money(amount),
      idempotencyKey: idempotencyKey,
    );
    final String reference = '${started.body['reference'] ?? ''}';
    if (!started.ok || reference.isEmpty) {
      return KioskPaymentResult(
        KioskPaymentStatus.failed,
        message: started.errorMessage ??
            (started.statusCode == null
                ? 'Could not reach the payment server.'
                : 'The card reader could not start the payment.'),
      );
    }
    _reference = reference;

    // Elapsed time is counted in poll steps (not wall clock) so the timeout is
    // deterministic and testable; each step waits [pollInterval].
    final int maxPolls =
        (timeout.inMilliseconds / pollInterval.inMilliseconds).ceil();
    String status = '${started.body['status'] ?? _pending}';
    Map<String, dynamic> body = started.body;

    for (int i = 0; i < maxPolls && status == _pending; i++) {
      await delay(pollInterval);
      final MagicPayReply reply = await api.status(reference);
      // A failed poll (network blip, gateway hiccup) is not an outcome: keep
      // waiting on the terminal until it answers or time runs out.
      if (!reply.ok) continue;
      body = reply.body;
      status = '${body['status'] ?? _pending}';
    }

    switch (status) {
      case _approved:
        final String transactionId = '${body['transaction_id'] ?? ''}';
        if (transactionId.isEmpty) {
          return const KioskPaymentResult(KioskPaymentStatus.failed,
              message: 'Payment approved without a transaction id.');
        }
        return KioskPaymentResult(KioskPaymentStatus.paid,
            paymentRef: transactionId);
      case _declined:
        return KioskPaymentResult(KioskPaymentStatus.failed,
            message: _message(body) ?? 'Card declined.');
      case _canceled:
        return KioskPaymentResult(KioskPaymentStatus.canceled,
            message: _message(body));
      case _deviceBusy:
        return const KioskPaymentResult(KioskPaymentStatus.failed,
            message: 'The card reader is busy with another payment.');
      case _pending:
        // Out of time. Ask the terminal to stand down so it does not keep
        // prompting a customer who has been told the payment failed.
        unawaited(api.cancel(reference));
        return const KioskPaymentResult(KioskPaymentStatus.failed,
            message: 'The payment timed out. Please try again.');
      default:
        return KioskPaymentResult(KioskPaymentStatus.failed,
            message: _message(body) ?? 'Payment failed.');
    }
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

  /// Amount on the wire: always two decimals, as the gateway expects.
  static String money(double amount) => amount.toStringAsFixed(2);

  static String? _message(Map<String, dynamic> body) {
    final dynamic message = body['message'];
    return message == null || '$message'.isEmpty ? null : '$message';
  }
}
