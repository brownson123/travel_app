import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_blurhash/flutter_blurhash.dart';

import '../../data/models/photo.dart';
import '../design/motion.dart';

/// Shows a [PhotoRef] the way every image in the app should load:
///
/// 1. its average colour, painted instantly,
/// 2. its BlurHash, decoded in a few milliseconds,
/// 3. the real photo from the CDN, sized for this box and this screen's
///    pixel density, then faded in.
///
/// The requested width snaps to a few buckets so the same photo shown as a
/// card, a hero and a tablet header is downloaded and decoded once.
class Photo extends StatelessWidget {
  const Photo(
    this.photo, {
    super.key,
    this.fit = BoxFit.cover,
    this.alignment,
    this.semanticLabel,
    this.overscan = 1.0,
    this.fadeIn = true,
    this.requestWidth,
    this.previewWidth,
  });

  final PhotoRef photo;
  final BoxFit fit;

  /// Defaults to the photo's focal point, so cover-crops keep the subject.
  final Alignment? alignment;
  final String? semanticLabel;

  /// Request a bigger image than the box (e.g. 1.2 for parallax or zoom).
  final double overscan;
  final bool fadeIn;

  /// Fixed CDN width. Use when the box changes size while on screen (a hero
  /// in flight), so the URL, and therefore the image, stays the same.
  final int? requestWidth;

  /// A smaller width that is probably already cached (e.g. the card this
  /// page was opened from), shown under the full-size image while it loads.
  final int? previewWidth;

  /// Off in widget tests, which have no image cache to download into. Photos
  /// then stop at their colour and BlurHash.
  @visibleForTesting
  static bool loadFromNetwork = true;

  static final Map<String, int> _shownWidths = {};

  /// The CDN width this photo was last shown at, if any.
  static int? shownWidth(PhotoRef photo) => _shownWidths[photo.id];

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final motion = Motion.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final int width;
        if (requestWidth != null) {
          width = requestWidth!;
        } else {
          final pixels = photo.coverPixels(constraints.maxWidth, constraints.maxHeight, dpr) * overscan;
          width = photo.bucketFor(pixels);
          _shownWidths[photo.id] = width;
        }
        final preview = previewWidth != null && previewWidth! < width ? previewWidth : null;
        final align = alignment ?? photo.focus;
        return Semantics(
          image: true,
          label: semanticLabel,
          excludeSemantics: true,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: photo.color),
              Image(
                image: BlurHashImage(photo.blurHash, decodingWidth: 32, decodingHeight: 32),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                excludeFromSemantics: true,
              ),
              if (preview != null && loadFromNetwork)
                CachedNetworkImage(
                  imageUrl: photo.url(preview),
                  memCacheWidth: preview,
                  fit: fit,
                  alignment: align,
                  fadeInDuration: Duration.zero,
                  fadeOutDuration: Duration.zero,
                  placeholder: (_, _) => const SizedBox.expand(),
                  errorWidget: (_, _, _) => const SizedBox.expand(),
                ),
              if (loadFromNetwork)
                CachedNetworkImage(
                  imageUrl: photo.url(width),
                  memCacheWidth: width,
                  fit: fit,
                  alignment: align,
                  fadeInDuration: fadeIn ? motion(const Duration(milliseconds: 420)) : Duration.zero,
                  fadeOutDuration: Duration.zero,
                  fadeInCurve: const Cubic(0.2, 0, 0, 1),
                  placeholder: (_, _) => const SizedBox.expand(),
                  errorWidget: (_, _, _) => const SizedBox.expand(),
                  filterQuality: FilterQuality.medium,
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Warms the image cache so a photo is ready before its screen appears
/// (the first onboarding page, a trip hero you're about to open).
Future<void> precachePhoto(BuildContext context, PhotoRef photo, {required double width}) async {
  if (!Photo.loadFromNetwork) return;
  final dpr = MediaQuery.devicePixelRatioOf(context);
  final bucket = photo.bucketFor(width * dpr);
  await precacheImage(
    CachedNetworkImageProvider(photo.url(bucket), maxWidth: bucket),
    context,
    onError: (_, _) {},
  );
}

/// A photo that drifts against the scroll direction as it moves through
/// its scrollable, for depth. Wrap it in a fixed-size box.
class ParallaxPhoto extends StatelessWidget {
  const ParallaxPhoto(this.photo, {super.key, this.depth = 0.18});

  final PhotoRef photo;

  /// How far the photo travels, as a fraction of the box height.
  final double depth;

  @override
  Widget build(BuildContext context) {
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null || Motion.of(context).reduced) return Photo(photo);
    return Flow(
      delegate: _ParallaxDelegate(scrollable: scrollable, itemContext: context, depth: depth),
      clipBehavior: Clip.hardEdge,
      children: [Photo(photo, overscan: 1 + depth)],
    );
  }
}

class _ParallaxDelegate extends FlowDelegate {
  _ParallaxDelegate({required this.scrollable, required this.itemContext, required this.depth})
    : super(repaint: scrollable.position);

  final ScrollableState scrollable;
  final BuildContext itemContext;
  final double depth;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) {
    final vertical = scrollable.position.axis == Axis.vertical;
    final size = constraints.biggest;
    return BoxConstraints.tightFor(
      width: vertical ? size.width : size.width * (1 + depth),
      height: vertical ? size.height * (1 + depth) : size.height,
    );
  }

  @override
  void paintChildren(FlowPaintingContext context) {
    final viewport = scrollable.context.findRenderObject() as RenderBox?;
    final item = itemContext.findRenderObject() as RenderBox?;
    if (viewport == null || item == null || !item.attached || !viewport.hasSize || !item.hasSize) {
      context.paintChild(0);
      return;
    }
    final vertical = scrollable.position.axis == Axis.vertical;
    final offset = item.localToGlobal(item.size.center(Offset.zero), ancestor: viewport);
    final fraction = vertical
        ? (offset.dy / viewport.size.height).clamp(0.0, 1.0)
        : (offset.dx / viewport.size.width).clamp(0.0, 1.0);
    final childSize = context.getChildSize(0)!;
    final dx = vertical ? 0.0 : -(childSize.width - context.size.width) * fraction;
    final dy = vertical ? -(childSize.height - context.size.height) * fraction : 0.0;
    context.paintChild(0, transform: Matrix4.translationValues(dx, dy, 0));
  }

  @override
  bool shouldRepaint(_ParallaxDelegate old) =>
      scrollable != old.scrollable || itemContext != old.itemContext || depth != old.depth;
}
