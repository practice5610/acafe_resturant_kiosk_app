import 'package:flutter/material.dart';

import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/features/kiosk/landscape/landscape_metrics.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_cancel_dialog.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_popup.dart';

/// "Remove this item?" (Figma 2802:2994), asked before the product sheet is
/// closed with changes on it. Resolves true on REMOVE; KEEP ITEM, the scrim
/// and back all resolve false.
Future<bool> showLandscapeRemoveItemDialog(
  BuildContext context, {
  required String productName,
}) async {
  final double s = LandscapeMetrics.fromSize(MediaQuery.sizeOf(context)).scale;
  final String title = kioskTranslate(
      context, 'landscape_remove_item_title', 'Remove this item?');
  final bool? remove = await showLandscapePopup<bool>(
    context,
    label: title,
    builder: (context) => LandscapePopupCard(
      s: s,
      title: title,
      subtitle: kioskTranslate(context, 'landscape_remove_item_body',
              'Your choices for {product} will be lost.')
          .replaceAll('{product}', productName),
      bodyTop: 146,
      bottomPadding: 40,
      child: Row(
        children: [
          Expanded(
            child: LandscapeDialogButton(
              s: s,
              filled: false,
              label: kioskTranslate(
                  context, 'landscape_remove_item_confirm', 'REMOVE'),
              onTap: () => Navigator.of(context).pop(true),
            ),
          ),
          SizedBox(width: 16 * s),
          Expanded(
            child: LandscapeDialogButton(
              s: s,
              filled: true,
              label: kioskTranslate(
                  context, 'landscape_remove_item_keep', 'KEEP ITEM'),
              onTap: () => Navigator.of(context).pop(false),
            ),
          ),
        ],
      ),
    ),
  );
  return remove ?? false;
}
