import 'package:flutter/material.dart';

import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_cancel_dialog.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_popup.dart';

/// "Log out this device?" — the same card as B-04 "Cancel your order?", with
/// LOG OUT and CANCEL. Resolves `true` only on LOG OUT.
///
/// Unlike B-04 a tap beside the card does not close it: it opens on a rapid
/// triple tap, and a fourth tap would otherwise dismiss it straight away.
Future<bool> showLandscapeLogoutDialog(
  BuildContext context, {
  required double s,
}) async {
  final bool? result = await showLandscapePopup<bool>(
    context,
    label: 'Log out this device?',
    barrierDismissible: false,
    builder: (context) => LandscapeConfirmCard(
      s: s,
      title: kioskTranslate(
          context, 'landscape_logout_title', 'Log out this device?'),
      subtitle: kioskTranslate(context, 'landscape_logout_body',
          'You will need to sign back in to use this device.'),
      confirmLabel:
          kioskTranslate(context, 'landscape_logout_confirm', 'LOG OUT'),
      dismissLabel:
          kioskTranslate(context, 'landscape_logout_cancel', 'CANCEL'),
    ),
  );
  return result ?? false;
}
