import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:acafe_customer/utill/styles.dart';

// ===========================================================================
// Shared landscape pop-up shell — the pattern B-00a "Select language" and
// B-04 "Cancel your order?" have in common. Values are the handover spec's,
// authored at the 1366x1024 landscape base and multiplied by `s`.
//
//   scrim   rgba(0,0,0,0.5), full screen, fades in
//   card    640 wide, #fbf8ef, radius 24, centred (x 363 at design scale)
//   close   51 circle at (40, 30), thin ink outline + X
//   title   Loew ExtraBold 26, ink, centred, y 40
//   sub     Swiss 721 Light 18, #73736e, centred, y 96, max width 544
//   body    starts at `bodyTop` (142 language rows, 146 cancel buttons)
//
// The card is centred rather than pinned to the frame's y: both frames are
// vertically centred already (217 = (1024-590)/2, 389 = (1024-246)/2), and
// centring keeps that true when the row count or a wrapped subtitle changes
// the height.
// ===========================================================================

class LandscapePopupSpec {
  LandscapePopupSpec._();

  static const double cardWidth = 640;
  static const double cardRadius = 24;
  static const double sidePadding = 48;
  static const double contentWidth = 544;

  static const double closeSize = 51;
  static const double closeLeft = 40;
  static const double closeTop = 30;

  static const double titleTop = 40;
  static const double titleSize = 26;
  static const double subtitleTop = 96;
  static const double subtitleSize = 18;

  /// Smallest tap target, in logical px, whatever the scale.
  static const double minTap = 48;

  static const Color scrim = Color(0x80000000);
  static const Color card = Color(0xFFFBF8EF);
  static const Color ink = Color(0xFF0D0D0D);
  static const Color muted = Color(0xFF73736E);
  static const Color borderSoft = Color(0xFFDED8C6);

  static const Duration duration = Duration(milliseconds: 300);
}

/// Opens [builder]'s card over the current screen: the scrim fades in while
/// the card scales 0.94 → 1 and rises a little (ease out); closing plays the
/// same motion backwards.
///
/// A tap on the scrim and the hardware / on-screen back both pop with `null`,
/// i.e. "nothing changes"; [barrierDismissible] false ignores the scrim. The route owns its focus scope, so keyboard focus
/// stays inside the pop-up while it is open.
Future<T?> showLandscapePopup<T>(
  BuildContext context, {
  required String label,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: label,
    barrierColor: LandscapePopupSpec.scrim,
    transitionDuration: LandscapePopupSpec.duration,
    pageBuilder: (ctx, _, __) => SafeArea(
      child: Center(
        child: SingleChildScrollView(
          child: FocusTraversalGroup(child: builder(ctx)),
        ),
      ),
    ),
    transitionBuilder: (ctx, animation, _, child) {
      // `drive`, not a CurvedAnimation: one built here would be re-created on
      // every rebuild and leak a status listener on the route animation.
      final Animation<double> t =
          animation.drive(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: t,
        child: AnimatedBuilder(
          animation: t,
          child: child,
          builder: (_, child) => Transform.translate(
            offset: Offset(0, 16 * (1 - t.value)),
            child: Transform.scale(
              scale: 0.94 + 0.06 * t.value,
              child: child,
            ),
          ),
        ),
      );
    },
  );
}

/// The card: close button, title, subtitle, then [child] at [bodyTop].
class LandscapePopupCard extends StatelessWidget {
  static const Key closeKey = ValueKey<String>('landscape-popup-close');

  final double s;
  final String title;
  final String subtitle;

  /// Design-scale y of [child] when the subtitle fits on one line. A subtitle
  /// that wraps (longer translations) pushes [child] down instead of
  /// overlapping it.
  final double bodyTop;

  /// Design-scale gap between [child] and the card's bottom edge.
  final double bottomPadding;

  /// Null draws no close button, for a pop-up whose own buttons are the only
  /// way out (besides the scrim).
  final VoidCallback? onClose;
  final Widget child;

  const LandscapePopupCard({
    super.key,
    required this.s,
    required this.title,
    required this.subtitle,
    required this.bodyTop,
    required this.bottomPadding,
    this.onClose,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    const spec = LandscapePopupSpec.subtitleTop;
    // Keep the title clear of the close button on both sides so it stays
    // centred on the card.
    final double titleWidth = (LandscapePopupSpec.cardWidth -
            2 *
                (LandscapePopupSpec.closeLeft +
                    LandscapePopupSpec.closeSize +
                    12)) *
        s;

    return Material(
      color: LandscapePopupSpec.card,
      borderRadius: BorderRadius.circular(LandscapePopupSpec.cardRadius * s),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: LandscapePopupSpec.cardWidth * s,
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                LandscapePopupSpec.sidePadding * s,
                LandscapePopupSpec.titleTop * s,
                LandscapePopupSpec.sidePadding * s,
                bottomPadding * s,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: (spec - LandscapePopupSpec.titleTop) * s,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: titleWidth,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: loewExtraBold.copyWith(
                              fontSize: LandscapePopupSpec.titleSize * s,
                              height: 1.2,
                              color: LandscapePopupSpec.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  ConstrainedBox(
                    constraints:
                        BoxConstraints(minHeight: (bodyTop - spec) * s),
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 12 * s),
                      child: Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: swiss721Light.copyWith(
                          fontSize: LandscapePopupSpec.subtitleSize * s,
                          height: 1.3,
                          color: LandscapePopupSpec.muted,
                        ),
                      ),
                    ),
                  ),
                  child,
                ],
              ),
            ),
            if (onClose != null)
              Positioned(
                left: LandscapePopupSpec.closeLeft * s,
                top: LandscapePopupSpec.closeTop * s,
                child: LandscapePopupClose(s: s, onTap: onClose!),
              ),
          ],
        ),
      ),
    );
  }
}

/// The pop-ups' close button: a 51 circle with a thin ink outline and an X.
/// The drawn circle scales with the screen; the tap target never drops
/// under 48. Carries [LandscapePopupCard.closeKey].
class LandscapePopupClose extends StatelessWidget {
  final double s;
  final VoidCallback onTap;
  const LandscapePopupClose({super.key, required this.s, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final double close = LandscapePopupSpec.closeSize * s;
    return LandscapePressable(
      key: LandscapePopupCard.closeKey,
      semanticLabel: MaterialLocalizations.of(context).closeButtonLabel,
      onTap: onTap,
      child: SizedBox(
        width: math.max(close, LandscapePopupSpec.minTap),
        height: math.max(close, LandscapePopupSpec.minTap),
        child: Align(
          alignment: Alignment.topLeft,
          child: Container(
            width: close,
            height: close,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: LandscapePopupSpec.ink,
                width: (1.5 * s).clamp(1.0, 2.0),
              ),
            ),
            child: Center(
              child: CustomPaint(
                size: Size.square(16 * s),
                painter: _CrossPainter(
                  color: LandscapePopupSpec.ink,
                  stroke: (1.5 * s).clamp(1.0, 2.0),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The close button's X: two thin strokes, the same weight as its outline.
/// Painted rather than an icon glyph so it never depends on an icon font.
class _CrossPainter extends CustomPainter {
  final Color color;
  final double stroke;
  const _CrossPainter({required this.color, required this.stroke});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset.zero, Offset(size.width, size.height), paint);
    canvas.drawLine(Offset(size.width, 0), Offset(0, size.height), paint);
  }

  @override
  bool shouldRepaint(_CrossPainter old) =>
      old.color != color || old.stroke != stroke;
}

/// Tap target with soft press / hover feedback and keyboard focus: dips to
/// 97% while pressed, eases back on release. No ink splash, like `KioskTap`.
class LandscapePressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;

  const LandscapePressable({
    super.key,
    required this.child,
    required this.onTap,
    this.semanticLabel,
  });

  @override
  State<LandscapePressable> createState() => _LandscapePressableState();
}

class _LandscapePressableState extends State<LandscapePressable> {
  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;

  void _setPressed(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onTap != null;
    if (!enabled) return widget.child;

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (v) => setState(() => _hovered = v),
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _pressed ? 0.97 : 1,
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOut,
            child: AnimatedOpacity(
              opacity: _pressed
                  ? 0.8
                  : (_hovered || _focused)
                      ? 0.9
                      : 1,
              duration: const Duration(milliseconds: 110),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
