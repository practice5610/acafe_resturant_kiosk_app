import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/utill/app_constants.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// The server's total for the cart, asked BEFORE the card is charged
/// (`POST /api/v1/kiosk/order/quote`, device-token auth). The body is the same
/// as order/place; the server prices it at this device's own branch, writes
/// nothing, and keeps the total for 10 minutes under [quoteId]. payment/start
/// then charges only that amount.
class KioskQuote {
  final bool ok;
  final double total;
  final String? quoteId;

  /// The currency the server will charge in (`currency`, e.g. "USD").
  final String? currency;

  /// Backend error code (`stock`, `product-unavailable`, `coupon`, ...); null
  /// when the server was not reached.
  final String? code;
  final String? message;

  const KioskQuote._(this.ok, this.total, this.quoteId, this.code, this.message,
      [this.currency]);

  /// A quote as the server would answer it (tests).
  @visibleForTesting
  const KioskQuote.ok(this.total, this.quoteId, {this.currency})
      : ok = true,
        code = null,
        message = null;

  factory KioskQuote.fromReply(int? statusCode, Map<String, dynamic> body) {
    final bool success =
        statusCode != null && statusCode >= 200 && statusCode < 300;
    final String quoteId = '${body['quote_id'] ?? ''}';
    if (success && quoteId.isNotEmpty) {
      final String currency = '${body['currency'] ?? ''}'.trim();
      return KioskQuote._(
          true,
          double.tryParse('${body['total'] ?? ''}') ?? 0,
          quoteId,
          null,
          null,
          currency.isEmpty ? null : currency.toUpperCase());
    }
    String? code;
    String? message;
    final dynamic errors = body['errors'];
    if (errors is List && errors.isNotEmpty && errors.first is Map) {
      final Map first = errors.first as Map;
      code = first['code'] == null ? null : '${first['code']}';
      message = first['message'] == null ? null : '${first['message']}';
    }
    return KioskQuote._(false, 0, null, code, message);
  }

  /// 422 `nothing-to-charge`: the total is 0 or less, so there is no card
  /// charge at all.
  bool get nothingToCharge => code == 'nothing-to-charge';

  /// More than rounding apart from what the kiosk worked out itself, so the
  /// customer must see the new total before anything is charged. Same
  /// tolerance as the server's check (OrderTotalCalculator::TOLERANCE).
  bool differsFrom(double localTotal) =>
      (total - localTotal).abs() > 0.02 + 0.000001;
}

/// Posts an order/place body to `kiosk/order/quote`.
class KioskQuoteApi {
  final DioClient dioClient;
  KioskQuoteApi({required this.dioClient});

  Future<KioskQuote> quote(Map<String, dynamic> orderBody) async {
    try {
      final Response response = await dioClient.post(
        AppConstants.kioskOrderQuoteUri,
        data: orderBody,
        // 4xx come back as data so the customer sees the server's reason.
        options: Options(validateStatus: (_) => true),
      );
      final dynamic data = response.data;
      return KioskQuote.fromReply(response.statusCode,
          data is Map ? Map<String, dynamic>.from(data) : const {});
    } catch (_) {
      return KioskQuote.fromReply(null, const {});
    }
  }
}
