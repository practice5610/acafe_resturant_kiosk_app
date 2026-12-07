import 'package:acafe_customer/common/models/api_response_model.dart';
import 'package:acafe_customer/common/models/cart_model.dart';
import 'package:acafe_customer/data/datasource/remote/dio/dio_client.dart';
import 'package:acafe_customer/data/datasource/remote/exception/api_error_handler.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_place_order.dart';

/// The `lines` body of save-changes: each line's add-ons and their quantities,
/// its picks (in
/// checkout's own `cart.*.variations` shape) and its note.
///
/// Every line is sent whole. The server leaves a line whose picks did not
/// change un-repriced, and `instruction` is always present so a note cleared
/// in the editor is cleared on the order rather than left as it was.
List<Map<String, dynamic>> posReceiptSaveLines(List<CartModel> editLines) {
  return [
    for (final CartModel line in editLines)
      {
        'add_on_ids': [
          for (final AddOn addOn in line.addOnIds ?? const <AddOn>[])
            if (addOn.id != null) addOn.id!,
        ],
        'add_on_qtys': [
          for (final AddOn addOn in line.addOnIds ?? const <AddOn>[])
            if (addOn.id != null) addOn.quantity ?? 1,
        ],
        'variations': [
          for (final variation in kioskOrderVariations(line)) variation.toJson(),
        ],
        'instruction': line.instruction,
      },
  ];
}

/// Tells the server this till prices free items itself the way the server
/// does, so it may reopen and change a receipt that was sold with them. A till
/// that does not send this is refused, with a message, on such a receipt.
const Map<String, dynamic> posReceiptCapabilities = {
  'supports_complimentary': true,
};

/// The sentence the server sends when it refuses a request, and only that: no
/// code, no wrapper. Null for any other failure, which keeps its own wording.
String? posReceiptRefusalText(dynamic error) {
  if (error is! Map) return null;
  final errors = error['errors'];
  if (errors is! List || errors.isEmpty) return null;
  final first = errors.first;
  if (first is! Map) return null;
  final message = first['message'];
  return message is String && message.trim().isNotEmpty ? message.trim() : null;
}

/// POST /api/v1/kiosk/manager/transactions/{id}/save-changes
///
/// Applies edited add-ons, option picks and notes to the order's detail rows,
/// recomputes the order total, closes the edit session, and writes an audit
/// log entry. Additive — does not alter payment integration or order_status.
class PosReceiptSaveChangesRepo {
  final DioClient dioClient;

  const PosReceiptSaveChangesRepo({required this.dioClient});

  /// [editLines] must be in the same positional order as the original receipt
  /// lines (index 0 = first order_detail by id ASC), matching how the detail
  /// endpoint returns them.
  Future<ApiResponseModel> saveChanges({
    required int orderId,
    required List<CartModel> editLines,
  }) async {
    try {
      final response = await dioClient.post(
        '/api/v1/kiosk/manager/transactions/$orderId/save-changes',
        data: {'lines': posReceiptSaveLines(editLines), ...posReceiptCapabilities},
      );
      return ApiResponseModel.withSuccess(response);
    } catch (e) {
      return ApiResponseModel.withError(ApiErrorHandler.getMessage(e));
    }
  }

  /// The total [saveChanges] would store for these lines, computed by the
  /// server and writing nothing. The till never works this figure out itself.
  Future<ApiResponseModel> previewChanges({
    required int orderId,
    required List<CartModel> editLines,
  }) async {
    try {
      final response = await dioClient.post(
        '/api/v1/kiosk/manager/transactions/$orderId/save-changes/preview',
        data: {'lines': posReceiptSaveLines(editLines), ...posReceiptCapabilities},
      );
      return ApiResponseModel.withSuccess(response);
    } catch (e) {
      return ApiResponseModel.withError(ApiErrorHandler.getMessage(e));
    }
  }
}
