import 'package:flutter/widgets.dart';

/// Soft top edge for a scrolling area that sits directly under fixed chrome
/// (the landscape menu grid under the filter pills).
///
/// The gap above the first row is scroll padding, so it scrolls away with the
/// content and the viewport's hard clip edge would cut cards flush against the
/// chrome above. This paints the page colour over the top of [child]:
/// a solid band of [solidHeight] (the gap, kept permanently) that then
/// dissolves over [fadeHeight].
///
/// It is fully transparent at scroll offset 0 — the resting layout is left
/// exactly as designed — and ramps in over the first [solidHeight] px of
/// scroll. It never takes pointer events.
class LandscapeScrollTopFade extends StatefulWidget {
  static const Key fadeKey = ValueKey<String>('landscape_scroll_top_fade');

  final Color color;
  final double solidHeight;
  final double fadeHeight;
  final Widget child;

  const LandscapeScrollTopFade({
    super.key,
    required this.color,
    required this.solidHeight,
    required this.fadeHeight,
    required this.child,
  });

  @override
  State<LandscapeScrollTopFade> createState() => _LandscapeScrollTopFadeState();
}

class _LandscapeScrollTopFadeState extends State<LandscapeScrollTopFade> {
  final ValueNotifier<double> _opacity = ValueNotifier<double>(0);

  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }

  void _track(ScrollMetrics metrics) {
    if (metrics.axis != Axis.vertical) return;
    final double ramp = widget.solidHeight;
    final double offset = metrics.pixels - metrics.minScrollExtent;
    _opacity.value =
        ramp <= 0 ? (offset > 0 ? 1.0 : 0.0) : (offset / ramp).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final double total = widget.solidHeight + widget.fadeHeight;
    final double solidStop =
        total <= 0 ? 0 : (widget.solidHeight / total).clamp(0.0, 1.0);
    return Stack(
      children: [
        Positioned.fill(
          // Scroll updates cover dragging; metrics notifications cover the
          // content changing under a kept position (category / filter switch).
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) {
              if (n.depth == 0) _track(n.metrics);
              return false;
            },
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.depth == 0) _track(n.metrics);
                return false;
              },
              child: widget.child,
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: total,
          child: IgnorePointer(
            child: ValueListenableBuilder<double>(
              valueListenable: _opacity,
              builder: (context, value, child) => Opacity(
                key: LandscapeScrollTopFade.fadeKey,
                opacity: value,
                child: child,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, solidStop, 1],
                    colors: [
                      widget.color,
                      widget.color,
                      widget.color.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
