import 'package:acafe_customer/di_container.dart' as di;
import 'package:acafe_customer/features/kiosk/domain/magicpay_kiosk_payment_service.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/helper/router_helper.dart';
import 'package:flutter/widgets.dart';

bool _checkedThisRun = false;

/// D3 / F5: once per app start, ask the server whether this kiosk has a card
/// sale still open on its terminal (or one approved while the app was down
/// that it never showed). If so, open the payment screen in resume mode so
/// the sale is watched to its end and its order shown -- never charged again.
///
/// Does nothing on a device without a MagicPay terminal, on a till, or when
/// the server can't be reached (the payment screen asks again before any new
/// charge anyway).
Future<void> resumeOpenKioskPaymentOnce(BuildContext context) async {
  if (_checkedThisRun) return;
  _checkedThisRun = true;
  if (!di.sl.isRegistered<MagicPayKioskPaymentService>() ||
      !di.sl.isRegistered<KioskAuthProvider>()) {
    return;
  }
  final KioskAuthProvider auth = di.sl<KioskAuthProvider>();
  if (!auth.magicPayEnabled || auth.isPosDevice) return;

  final MagicPayKioskPaymentService payment =
      di.sl<MagicPayKioskPaymentService>();
  final String? stored = payment.openReference;
  final current = await payment.current();
  final MagicPayCurrentPayment? sale = current.payment;
  final bool resume = (sale != null && sale.isOpen) ||
      (sale != null && sale.isApproved && sale.reference == stored) ||
      (!current.reached && stored != null);
  if (!resume) {
    if (stored != null && current.reached) await payment.forgetOpenReference();
    return;
  }
  if (!context.mounted) return;
  await RouterHelper.openKioskPaymentResume(context);
}

@visibleForTesting
void debugResetKioskPaymentResume() => _checkedThisRun = false;
