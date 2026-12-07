import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:acafe_customer/common/models/kiosk_theme.dart';
import 'package:acafe_customer/common/responsive/kiosk_layout.dart';
import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_navigation_helper.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_trimmed_image.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_ui.dart';
import 'package:acafe_customer/helper/router_helper.dart';
import 'package:acafe_customer/utill/images.dart';
import 'package:acafe_customer/utill/styles.dart';

// ===========================================================================
// KIOSK — ITEM ADDED TO CART
// ===========================================================================
// The confirmation beat between customizing an item and returning to the menu.
// Shared by BOTH ordering experiences: Version A and Version B both finish at
// `_KioskCustomizeActions._addToCart`, which is the only thing that opens this
// screen, so the two versions cannot drift apart here.
//
// Choreography (one controller, staggered intervals — cheaper and easier to
// keep in sync than four controllers):
//
//   0.00 -> 0.30   logo settles in
//   0.08 -> 0.52   product lifts and scales up from 0.90
//   0.30           success mark starts playing over it
//   0.42 -> 0.72   title rises
//   0.52 -> 0.82   subtitle rises
//   0.62 -> 1.00   total rises and scales up from 0.94
//
// then a short hold before returning to the menu. Tapping anywhere skips
// straight to the menu — a customer adding several items should never be made
// to sit through this.
// ===========================================================================

/// How long the whole entrance takes.
const Duration _kEnterDuration = Duration(milliseconds: 1150);

/// Hold after the entrance finishes, before returning to the menu.
const Duration _kHold = Duration(milliseconds: 1050);

const Color _kLogoColor = Color(0xFF231F20);
const Color _kSubtitleColor = Color(0xFF6B6659);
const Color _kShadowColor = Color(0x40C7BFA4);

// Figma frames 2670:3278 / 2670:3253, in artboard px (multiply by the scale).
const Size _kFrame = Size(2572, 4530);
const double _kLogoTop = 136;
// Figma puts the content at 1398. It sits 10% of the frame height higher on
// request, so the logo keeps its place and everything under it moves up.
const double _kContentTop = 1398 - 4530 * 0.10;
const double _kContentWidth = 1400;
const Size _kLogo = Size(680.8, 178.5);
const Size _kStage = Size(700, 900);

/// Where the visible (trimmed) product pixels are contained, relative to the
/// stage. Wider than the stage on purpose: a food tray spills out both sides.
const Rect _kPhotoArea = Rect.fromLTWH(-277.5, 140, 1255, 756);
const Rect _kShadow = Rect.fromLTWH(50, 820, 600, 120);
const double _kShadowBlur = 30;
const double _kShimmerRadius = 35;

/// Centre of the success tick within the stage, and its diameter.
const Offset _kTickCentre = Offset(620, 780);
const double _kTickSize = 120;

/// The tick occupies 32.2% of the gif's 500x500 canvas (the rest is the
/// confetti burst), so the gif's box is sized up from the tick.
const double _kTickFraction = 0.322;

/// Landscape only (Figma has no landscape frame): how the free space is shared
/// above and below the content block.
const int _kSpaceAbove = 1084;
const int _kSpaceBelow = 1670;

/// Full-screen "Item added to cart!" confirmation.
///
/// Push it with [KioskAddedToCartScreen.route], which replaces the customize
/// screen — so dismissing lands back on the menu with the cart already updated.
class KioskAddedToCartScreen extends StatefulWidget {
  /// Already-resolved product image URL.
  final String heroImage;

  /// Already-formatted cart total AFTER this item was added.
  ///
  /// The values arrive resolved rather than being looked up here: this screen
  /// only ever REPORTS what just happened, so it holds no provider dependency,
  /// cannot mutate cart state, and can be rendered in a widget test.
  final String totalLabel;

  /// This kiosk's theme for the screen; the same one in both orientations.
  final KioskCartSuccessTheme theme;

  const KioskAddedToCartScreen({
    super.key,
    required this.heroImage,
    required this.totalLabel,
    this.theme = KioskCartSuccessTheme.none,
  });

  /// Route that replaces the customize screen, so the back stack stays
  /// [menu] -> [confirmation] and dismissing returns to the menu.
  ///
  /// Fades rather than sliding: the product photo is already on screen behind
  /// it at the same size, so a slide would break that continuity.
  static Route<void> route({
    required String heroImage,
    required String totalLabel,
    KioskCartSuccessTheme theme = KioskCartSuccessTheme.none,
  }) {
    return PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, __, ___) => KioskAddedToCartScreen(
          heroImage: heroImage, totalLabel: totalLabel, theme: theme),
      transitionsBuilder: (_, animation, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    );
  }

  @override
  State<KioskAddedToCartScreen> createState() => _KioskAddedToCartScreenState();
}

class _KioskAddedToCartScreenState extends State<KioskAddedToCartScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _exitTimer;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _kEnterDuration)
      ..forward();
    _exitTimer = Timer(_kEnterDuration + _kHold, _leave);
  }

  @override
  void dispose() {
    _exitTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// Back to the menu. Guarded so the auto-timer and a customer tap landing at
  /// the same moment cannot pop twice.
  void _leave() {
    if (_leaving || !mounted) return;
    _leaving = true;
    _exitTimer?.cancel();
    KioskNavigationHelper.popOrNavigate(
      context,
      fallback: RouterHelper.getKioskMenuRoute,
    );
  }

  /// Fade + rise, on a slice of the shared controller.
  Widget _reveal({
    required double begin,
    required double end,
    required double s,

    /// Artboard px the child travels upward into place.
    double rise = 40,
    Widget? child,
    Widget Function(double t)? builder,
  }) {
    final Animation<double> t = CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: t,
      builder: (context, inner) => Opacity(
        // Fade finishes ahead of the movement so nothing arrives still faint.
        opacity: Curves.easeOut.transform(t.value.clamp(0.0, 1.0)),
        child: Transform.translate(
          offset: Offset(0, (1 - t.value) * rise * s),
          child: builder != null ? builder(t.value) : inner,
        ),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final KioskCartSuccessTheme theme = widget.theme;
    return Scaffold(
      backgroundColor: theme.screenBg ?? KioskUI.pageBg,
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Tap anywhere to skip ahead — never trap the customer here.
          onTap: _leave,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool portrait =
                  constraints.maxHeight >= constraints.maxWidth;
              // Portrait is the Figma frame scaled as one piece to fit the
              // window, never above its own size. Deliberately without the
              // shared kiosk minimum, which enlarges everything on windows
              // narrower than 617. Landscape keeps the shared kiosk scale.
              final double s = portrait
                  ? math.min(
                      1,
                      math.min(constraints.maxWidth / _kFrame.width,
                          constraints.maxHeight / _kFrame.height))
                  : KioskLayout.scaleOf(context, constraints);
              // In landscape the stage also shrinks as one piece on short
              // viewports, so photo, shadow and tick keep their positions.
              final double stageHeight = _kStage.height * s;
              final double u = portrait
                  ? s
                  : s *
                      (_fit(
                              stageHeight,
                              constraints.maxHeight * 0.45 -
                                  _textGrowth(theme) * s) /
                          stageHeight);

              return Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: _kContentWidth * s),
                  child: Column(
                    children: [
                      SizedBox(height: _kLogoTop * s),
                      _reveal(
                        begin: 0.0,
                        end: 0.30,
                        s: s,
                        rise: 20,
                        child: SvgPicture.asset(
                          Images.kioskLogoWhiteSvg,
                          width: _kLogo.width * s,
                          height: _kLogo.height * s,
                          fit: BoxFit.contain,
                          // Artwork ships white; the kiosk uses it on cream.
                          colorFilter: ColorFilter.mode(
                            theme.logoColor(_kLogoColor),
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                      if (portrait)
                        SizedBox(
                            height:
                                (_kContentTop - _kLogoTop - _kLogo.height) * s)
                      else
                        const Spacer(flex: _kSpaceAbove),
                      _reveal(
                        begin: 0.08,
                        end: 0.52,
                        s: s,
                        rise: 56,
                        builder: (t) => Transform.scale(
                          // Settles up into place rather than popping.
                          scale: 0.90 + (0.10 * t),
                          child: _HeroWithMark(
                            image: widget.heroImage,
                            u: u,
                            controller: _controller,
                          ),
                        ),
                      ),
                      SizedBox(height: 80 * s),
                      _reveal(
                        begin: 0.42,
                        end: 0.72,
                        s: s,
                        child: _oneLine(
                            theme.title,
                            theme.title.block(Text(
                              kioskTranslate(context, 'item_added_to_cart',
                                  'Item added to cart!'),
                              textAlign: TextAlign.center,
                              style: theme.title.over(
                                  loewExtraBold.copyWith(
                                    fontSize: 96 * s,
                                    height: 1.1,
                                    letterSpacing: 0,
                                    color: Colors.black,
                                  ),
                                  KioskCartSuccessTheme.titleSize),
                            ))),
                      ),
                      SizedBox(height: 24 * s),
                      _reveal(
                        begin: 0.52,
                        end: 0.82,
                        s: s,
                        child: _oneLine(
                            theme.subtitle,
                            theme.subtitle.block(Text(
                              kioskTranslate(
                                  context,
                                  'your_total_has_been_updated',
                                  'Your total has been updated'),
                              textAlign: TextAlign.center,
                              style: theme.subtitle.over(
                                  loewMedium.copyWith(
                                    fontSize: 48 * s,
                                    height: 58 / 48,
                                    letterSpacing: 0,
                                    color: _kSubtitleColor,
                                  ),
                                  KioskCartSuccessTheme.subtitleSize),
                            ))),
                      ),
                      SizedBox(height: 80 * s),
                      _reveal(
                        begin: 0.62,
                        end: 1.0,
                        s: s,
                        rise: 30,
                        builder: (t) => Transform.scale(
                          scale: 0.94 + (0.06 * t),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: 80 * s, vertical: 30 * s),
                            child: _oneLine(
                                theme.total,
                                theme.total.block(Text(
                                  _spacedPrice(widget.totalLabel),
                                  textAlign: TextAlign.center,
                                  style: theme.total.over(
                                      loewExtraBold.copyWith(
                                        fontSize: 128 * s,
                                        height: 154 / 128,
                                        letterSpacing: 0,
                                        color: Colors.black,
                                      ),
                                      KioskCartSuccessTheme.totalSize),
                                ))),
                          ),
                        ),
                      ),
                      const Spacer(flex: _kSpaceBelow),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The design sets the currency symbol apart from the amount ("€ 12.75"). Adds
/// a non-breaking space where the formatted total has none, whichever side the
/// configured symbol is on. Display only.
String _spacedPrice(String label) => label
    .replaceFirstMapped(
        RegExp(r'^([^\d\s-]+)(?=\d)'), (m) => '${m[1]}\u00A0')
    .replaceFirstMapped(
        RegExp(r'(\d)([^\d\s.,]+)$'), (m) => '${m[1]}\u00A0${m[2]}');

/// A text with a theme size or font stays on one line, shrunk to the content
/// width if it must be. Otherwise the text is returned untouched.
Widget _oneLine(KioskTextTheme? theme, Widget text) =>
    theme?.size == null && theme?.font == null
        ? text
        : FittedBox(fit: BoxFit.scaleDown, child: text);

/// Artboard px the themed texts are taller than the design's. Landscape takes
/// it from the photo stage; portrait has the room.
double _textGrowth(KioskCartSuccessTheme t) {
  double of(KioskTextTheme? text, double reference) =>
      math.max(0, text.sizeOr(reference) - reference) * 1.25;
  return of(t.title, KioskCartSuccessTheme.titleSize) +
      of(t.subtitle, KioskCartSuccessTheme.subtitleSize) +
      of(t.total, KioskCartSuccessTheme.totalSize);
}

/// Never larger than the artboard value, never larger than the room available.
double _fit(double designed, double available) =>
    designed < available ? designed : available;

/// Product photo on its soft shadow, with the animated success mark on the
/// stage's lower-right, exactly where the design puts the tick.
class _HeroWithMark extends StatelessWidget {
  final String image;

  /// Artboard px -> logical px for everything on the stage.
  final double u;
  final AnimationController controller;

  const _HeroWithMark({
    required this.image,
    required this.u,
    required this.controller,
  });

  Rect _scaled(Rect r) =>
      Rect.fromLTWH(r.left * u, r.top * u, r.width * u, r.height * u);

  @override
  Widget build(BuildContext context) {
    final double markBox = _kTickSize / _kTickFraction * u;
    // Held back until the photo has finished arriving, so the tick reads as a
    // response to the item rather than racing it.
    final Widget mark = AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final bool started = controller.value >= 0.30;
        return Opacity(opacity: started ? 1 : 0, child: child);
      },
      child: SizedBox(
        width: markBox,
        height: markBox,
        child: Image.asset(
          Images.confirmedDeliveryAnimation,
          fit: BoxFit.contain,
          // No cacheWidth: this is a 240-frame animation, and forcing a
          // resample would run on every frame. Native 500x500 decodes one
          // frame at a time and downscales on the GPU instead.
          filterQuality: FilterQuality.medium,
        ),
      ),
    );

    // Picture-less device: drop the product photo but keep the confirmation
    // mark -- it is the point of this screen, not product imagery. The mark
    // centres in the (now photo-less) stage.
    final bool showImages = CustomImageWidget.showProductImages;

    return SizedBox(
      width: _kStage.width * u,
      height: _kStage.height * u,
      child: Stack(
        // The photo and the confetti burst overflow the stage on purpose.
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (!showImages)
            mark
          else ...[
            Positioned.fromRect(
              rect: _scaled(_kShadow),
              child: CustomPaint(painter: _ShadowPainter(_kShadowBlur * u)),
            ),
            Positioned.fromRect(
              rect: _scaled(_kPhotoArea),
              child: KioskTrimmedImage(
                key: ValueKey(image),
                image: image,
                filterQuality: FilterQuality.high,
                loading: const SizedBox.shrink(),
                reveal: const Duration(milliseconds: 260),
                // Skeleton over the part of the photo area inside the stage.
                pending: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(_kShimmerRadius * u),
                    child: CustomImageWidget.shimmerBox(
                      width: _kStage.width * u,
                      height: _kPhotoArea.height * u,
                    ),
                  ),
                ),
              ),
            ),
            // Positioned by the TICK, which sits at the gif box's centre.
            Positioned(
              left: _kTickCentre.dx * u - markBox / 2,
              top: _kTickCentre.dy * u - markBox / 2,
              child: mark,
            ),
          ],
        ],
      ),
    );
  }
}

/// The blurred ellipse the product rests on.
class _ShadowPainter extends CustomPainter {
  final double blur;

  const _ShadowPainter(this.blur);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawOval(
      Offset.zero & size,
      Paint()
        ..color = _kShadowColor
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
    );
  }

  @override
  bool shouldRepaint(_ShadowPainter old) => old.blur != blur;
}
