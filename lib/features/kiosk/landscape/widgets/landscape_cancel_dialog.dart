import 'package:flutter/material.dart';

import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_popup.dart';
import 'package:acafe_customer/utill/styles.dart';

// B-04 "Cancel your order?" — card 640 x 246 at design scale: the shared
// pop-up shell (`landscape_popup.dart`) with a two-button row at y 146
// (544 wide, 60 high, gap 16) and 40 below it.
const double _kButtonsTop = 146;
const double _kBottomPadding = 40;
const double _kButtonHeight = 60;
const double _kButtonGap = 16;
const double _kButtonRadius = 10;
const double _kButtonFont = 16;

/// B-04 "Cancel your order?" confirmation. Resolves `true` when the customer
/// confirms (YES, CANCEL) and `false` when they keep ordering or dismiss
/// (KEEP ORDERING, the close button, the scrim, or back).
///
/// The caller wipes the order and returns to the start screen on `true`; the
/// dialog itself owns no cart or navigation state, so it is pure and testable.
Future<bool> showLandscapeCancelOrderDialog(
  BuildContext context, {
  required double s,
  int? itemCount,
}) async {
  final bool? result = await showLandscapePopup<bool>(
    context,
    label: 'Cancel your order?',
    builder: (context) => _LandscapeCancelDialog(s: s, itemCount: itemCount),
  );
  return result ?? false;
}

class _LandscapeCancelDialog extends StatelessWidget {
  final double s;
  final int? itemCount;
  const _LandscapeCancelDialog({required this.s, this.itemCount});

  String _subtitle(BuildContext context) {
    final int? count = itemCount;
    if (count == null) {
      return kioskTranslate(
        context,
        'landscape_cancel_order_body',
        'All items will be removed and you go back to the start screen.',
      );
    }
    if (count == 1) {
      return kioskTranslate(
        context,
        'landscape_cancel_order_body_one',
        'Your item will be removed and you go back to the start screen.',
      );
    }
    return kioskTranslate(
      context,
      'landscape_cancel_order_body_count',
      'All {count} items will be removed and you go back to the start screen.',
    ).replaceAll('{count}', '$count');
  }

  @override
  Widget build(BuildContext context) {
    return LandscapeConfirmCard(
      s: s,
      title: kioskTranslate(
          context, 'landscape_cancel_order_title', 'Cancel your order?'),
      subtitle: _subtitle(context),
      confirmLabel: kioskTranslate(
          context, 'landscape_cancel_order_confirm', 'YES, CANCEL'),
      dismissLabel:
          kioskTranslate(context, 'landscape_keep_ordering', 'KEEP ORDERING'),
    );
  }
}

/// The B-04 card: close button, title, one line of text, then the outlined
/// confirm button (pops `true`) beside the filled dismiss button (pops
/// `false`, like the close button). Shared with "Log out this device?".
class LandscapeConfirmCard extends StatelessWidget {
  final double s;
  final String title;
  final String subtitle;
  final String confirmLabel;
  final String dismissLabel;
  const LandscapeConfirmCard({
    super.key,
    required this.s,
    required this.title,
    required this.subtitle,
    required this.confirmLabel,
    required this.dismissLabel,
  });

  @override
  Widget build(BuildContext context) {
    return LandscapePopupCard(
      s: s,
      title: title,
      subtitle: subtitle,
      bodyTop: _kButtonsTop,
      bottomPadding: _kBottomPadding,
      onClose: () => Navigator.of(context).pop(false),
      child: Row(
        children: [
          Expanded(
            child: LandscapeDialogButton(
              s: s,
              filled: false,
              label: confirmLabel,
              onTap: () => Navigator.of(context).pop(true),
            ),
          ),
          SizedBox(width: _kButtonGap * s),
          Expanded(
            child: LandscapeDialogButton(
              s: s,
              filled: true,
              label: dismissLabel,
              onTap: () => Navigator.of(context).pop(false),
            ),
          ),
        ],
      ),
    );
  }
}

/// Button of a two-button landscape pop-up (B-04 and "Remove this item?").
class LandscapeDialogButton extends StatelessWidget {
  final double s;
  final bool filled;
  final String label;
  final VoidCallback onTap;
  const LandscapeDialogButton({
    super.key,
    required this.s,
    required this.filled,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return LandscapePressable(
      onTap: onTap,
      child: Container(
        height: _kButtonHeight * s,
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: 12 * s),
        decoration: BoxDecoration(
          color: filled ? LandscapePopupSpec.ink : LandscapePopupSpec.card,
          borderRadius: BorderRadius.circular(_kButtonRadius * s),
          border: Border.all(
            color: LandscapePopupSpec.ink,
            width: (2 * s).clamp(1.0, 3.0),
          ),
        ),
        // Longer translations shrink to fit rather than wrap or clip.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: loewBold.copyWith(
              fontSize: _kButtonFont * s,
              height: 1.1,
              color: filled ? Colors.white : LandscapePopupSpec.ink,
            ),
          ),
        ),
      ),
    );
  }
}
