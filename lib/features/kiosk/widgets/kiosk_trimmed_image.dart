// Product photo that fills its box by its VISIBLE content, not its canvas.
//
// The product files (rembg + WebP import pipeline) are 667×1000 / 800×1000
// canvases with wide transparent margins: a drink fills ~50% × 65% of the file,
// a poffertjes tray ~77% × 32%. BoxFit.contain fits the whole canvas, so the
// visible photo came out at roughly half the card's image area. This widget
// finds the opaque bounds once per URL (cached for the session) and lays the
// full-resolution image out so those bounds are "contained" in the box —
// tall drinks touch top and bottom, wide trays touch left and right.
//
// Purely visual: same URL, same CustomImageWidget (cache, placeholder,
// shimmer, picture-less mode). If the bounds cannot be read, it falls back to
// plain BoxFit.contain.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:acafe_customer/common/widgets/custom_image_widget.dart';
import 'package:acafe_customer/utill/images.dart';

/// Opaque bounds as fractions of the image (left, top, right, bottom).
class _Bounds {
  final double l, t, r, b, aspect; // aspect = image width / height
  const _Bounds(this.l, this.t, this.r, this.b, this.aspect);
}

class KioskTrimmedImage extends StatefulWidget {
  final String image;

  /// Optional (null = existing look; landscape passes none). Forwarded to
  /// CustomImageWidget: [loading] while downloading / measuring, [fallback]
  /// for a missing or broken file, [filterQuality] for the draw.
  final Widget? loading;
  final Widget? fallback;
  final FilterQuality filterQuality;

  /// Optional. When set, a photo that is still downloading or being measured
  /// shows [pending] in its box and then cross-fades/scales in over this
  /// duration, instead of showing the untrimmed canvas first and jumping to the
  /// trimmed size.
  final Duration? reveal;

  /// What fills the box until then. Only used with [reveal].
  final Widget pending;

  /// Optional. Called when this photo's bounds have just been read, so a
  /// parent that lays itself out by [visibleAspect] can rebuild.
  final VoidCallback? onMeasured;

  const KioskTrimmedImage({
    super.key,
    required this.image,
    this.loading,
    this.fallback,
    this.filterQuality = FilterQuality.low,
    this.reveal,
    this.pending = const SizedBox.shrink(),
    this.onMeasured,
  });

  /// Width / height of the visible photo; null until it has been measured.
  static double? visibleAspect(String url) {
    final _Bounds? b = _cache[url];
    if (b == null || b.b <= b.t) return null;
    return (b.r - b.l) * b.aspect / (b.b - b.t);
  }

  /// url → bounds (null = could not be read; use plain contain).
  static final Map<String, _Bounds?> _cache = <String, _Bounds?>{};

  /// [url] names a real file this device is allowed to show.
  static bool isMeasurable(String url) =>
      CustomImageWidget.showProductImages &&
      url.isNotEmpty &&
      !CustomImageWidget.isDefaultImage(url) &&
      !url.endsWith('/') &&
      !url.endsWith('/null');

  /// Decoded and measured: the photo paints on the first frame, at its final
  /// size, with no shimmer.
  static bool isReady(String url) {
    if (!_cache.containsKey(url)) return false;
    final ImageCacheStatus status = PaintingBinding.instance.imageCache
        .statusForKey(CustomImageWidget.provider(url));
    return status.tracked && !status.pending;
  }

  /// Download and decode [url] ahead of time and, with [measure], read its
  /// visible bounds. Returns the decoded size in bytes, or null when it failed;
  /// a failure is not remembered, so showing the photo later tries again.
  static Future<int?> warm(String url, {bool measure = true}) {
    final Completer<int?> done = Completer<int?>();
    final ImageStream stream =
        CustomImageWidget.provider(url).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (ImageInfo info, bool _) async {
        stream.removeListener(listener);
        final int bytes = info.sizeBytes;
        if (measure && !_cache.containsKey(url)) {
          _cache[url] = await _KioskTrimmedImageState._measure(info.image);
        }
        info.dispose();
        if (!done.isCompleted) done.complete(bytes);
      },
      onError: (Object _, StackTrace? __) {
        stream.removeListener(listener);
        if (!done.isCompleted) done.complete(null);
      },
    );
    stream.addListener(listener);
    return done.future;
  }

  @override
  State<KioskTrimmedImage> createState() => _KioskTrimmedImageState();
}

class _KioskTrimmedImageState extends State<KioskTrimmedImage> {
  ImageStream? _stream;
  ImageStreamListener? _listener;

  bool get _known => KioskTrimmedImage._cache.containsKey(widget.image);

  /// There is a file whose bounds can be read.
  bool get _measurable => KioskTrimmedImage.isMeasurable(widget.image);

  /// [KioskTrimmedImage.pending] was shown, so the photo has to be revealed.
  bool _waited = false;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant KioskTrimmedImage old) {
    super.didUpdateWidget(old);
    if (old.image != widget.image) {
      _stop();
      _waited = false;
      _resolve();
    }
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  void _stop() {
    if (_listener != null) _stream?.removeListener(_listener!);
    _stream = null;
    _listener = null;
  }

  void _resolve() {
    if (_known || !_measurable) return;
    final String url = widget.image;
    final ImageStream stream =
        CustomImageWidget.provider(url).resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (ImageInfo info, bool _) {
        // This listener owns [info]; undisposed it would pin the decoded photo
        // in memory for good.
        _measure(info.image).then((bounds) {
          info.dispose();
          KioskTrimmedImage._cache[url] = bounds;
          if (mounted && widget.image == url) {
            setState(() {});
            widget.onMeasured?.call();
          }
        });
        _stop();
      },
      onError: (Object _, StackTrace? __) {
        KioskTrimmedImage._cache[url] = null;
        if (mounted) setState(() {});
        _stop();
      },
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  static Future<_Bounds?> _measure(ui.Image img) async {
    try {
      final int w = img.width, h = img.height;
      final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null || w == 0 || h == 0) return null;
      // Sample every 2nd pixel (coarser on very large files, so one oversized
      // upload cannot stall the screen); alpha > 16 counts as content.
      final int step = math.max(2, math.max(w, h) ~/ 600);
      int minX = w, minY = h, maxX = -1, maxY = -1;
      for (int y = 0; y < h; y += step) {
        final int row = y * w * 4;
        for (int x = 0; x < w; x += step) {
          if (data.getUint8(row + x * 4 + 3) > 16) {
            if (x < minX) minX = x;
            if (x > maxX) maxX = x;
            if (y < minY) minY = y;
            if (y > maxY) maxY = y;
          }
        }
      }
      if (maxX < 0) return null; // fully transparent / opaque-less: no trim
      return _Bounds(
        minX / w,
        minY / h,
        ((maxX + step).clamp(0, w)) / w,
        ((maxY + step).clamp(0, h)) / h,
        w / h,
      );
    } catch (_) {
      return null;
    }
  }

  Widget _plain() => CustomImageWidget(
        emptyWhenMissing: true,
        placeholder: Images.placeholderImage,
        image: widget.image,
        fit: BoxFit.contain,
        useShimmer: true,
        loading: widget.loading,
        fallback: widget.fallback,
        filterQuality: widget.filterQuality,
      );

  @override
  Widget build(BuildContext context) {
    final Duration? reveal = widget.reveal;
    if (reveal == null) return _photo();
    if (!_known && _measurable) {
      _waited = true;
      return SizedBox.expand(child: widget.pending);
    }
    if (!_waited) return _photo();
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: reveal,
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          // Same slot either way, so the photo is never remounted.
          t < 1
              ? Opacity(opacity: 1 - t, child: widget.pending)
              : const SizedBox.shrink(),
          Opacity(
            opacity: t,
            child: Transform.scale(scale: 0.90 + 0.10 * t, child: child),
          ),
        ],
      ),
      child: _photo(),
    );
  }

  Widget _photo() {
    if (!_known) {
      // Still measuring (or nothing to measure): the plain contained image,
      // which also owns the loading shimmer and the missing-file placeholder.
      return _plain();
    }
    final _Bounds? b = KioskTrimmedImage._cache[widget.image];
    if (b == null) return _plain();
    return LayoutBuilder(
      builder: (context, box) {
        final double bw = box.maxWidth, bh = box.maxHeight;
        // Content size per unit of displayed image height.
        final double contentW = (b.r - b.l) * b.aspect;
        final double contentH = b.b - b.t;
        if (contentW <= 0 || contentH <= 0) return _plain();
        // Displayed image height so the content is "contained" in the box.
        final double dispH =
            (bw / contentW) < (bh / contentH) ? bw / contentW : bh / contentH;
        final double dispW = dispH * b.aspect;
        final double left = bw / 2 - (b.l + b.r) / 2 * dispW;
        final double top = bh / 2 - (b.t + b.b) / 2 * dispH;
        // No clip: only transparent canvas margin extends past the box, so
        // the visible photo is never cut.
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: left,
              top: top,
              width: dispW,
              height: dispH,
              child: CustomImageWidget(
                emptyWhenMissing: true,
                placeholder: Images.placeholderImage,
                image: widget.image,
                width: dispW,
                height: dispH,
                fit: BoxFit.fill,
                loading: widget.loading,
                fallback: widget.fallback,
                filterQuality: widget.filterQuality,
              ),
            ),
          ],
        );
      },
    );
  }
}
