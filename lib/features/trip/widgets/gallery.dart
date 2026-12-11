import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/icons.dart';
import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/platform/adaptive.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/photo.dart';
import '../../../core/widgets/pressable.dart';
import '../../../data/models/photo.dart';
import '../../../data/models/trip.dart';

/// Grows a gallery photo's corners from rounded to square while it flies to
/// full screen, using the full-size viewer photo in both directions.
Widget _galleryShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromContext,
  BuildContext toContext,
) {
  final hero = (direction == HeroFlightDirection.push ? toContext.widget : fromContext.widget) as Hero;
  final curve = CurvedAnimation(parent: animation, curve: Ease.emphasized);
  return AnimatedBuilder(
    animation: curve,
    builder: (context, child) => ClipRRect(
      borderRadius: BorderRadius.circular(Radii.md * (1 - curve.value)),
      child: child,
    ),
    child: hero.child,
  );
}

/// A horizontal strip of the trip's photos at their own shapes. Each one
/// opens the full-screen viewer.
class GalleryStrip extends StatelessWidget {
  const GalleryStrip({super.key, required this.trip});

  final Trip trip;

  String _tag(int i) => 'gallery-${trip.id}-$i';

  @override
  Widget build(BuildContext context) {
    final photos = trip.gallery;
    final height = context.windowClass.isCompact ? 230.0 : 300.0;
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: context.gutter),
        itemCount: photos.length,
        separatorBuilder: (_, _) => const SizedBox(width: Space.xs),
        itemBuilder: (context, i) {
          final photo = photos[i];
          return SizedBox(
            width: height * photo.aspectRatio.clamp(0.68, 1.55),
            child: Pressable(
              borderRadius: BorderRadius.circular(Radii.md),
              semanticLabel: 'Photo ${i + 1} of ${photos.length} from ${trip.place}. Opens the gallery.',
              onTap: () => openGallery(
                context,
                photos: photos,
                initialIndex: i,
                heroTag: _tag,
                title: trip.place,
              ),
              child: Hero(
                tag: _tag(i),
                flightShuttleBuilder: _galleryShuttle,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(Radii.md),
                  child: Photo(photo),
                ),
              ),
            ),
          ).entrance(context, index: i, dy: 0);
        },
      ),
    );
  }
}

/// Opens [photos] full screen at [initialIndex]. Pushed on the current
/// navigator so the photo can fly from the thumbnail that opened it.
Future<void> openGallery(
  BuildContext context, {
  required List<PhotoRef> photos,
  required int initialIndex,
  required String Function(int index) heroTag,
  String? title,
}) {
  Haptics.tap(context);
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: Dur.slow,
      reverseTransitionDuration: Dur.medium,
      pageBuilder: (_, _, _) => GalleryViewer(
        photos: photos,
        initialIndex: initialIndex,
        heroTag: heroTag,
        title: title,
      ),
      // The viewer fades its own backdrop and chrome; the photo flies.
      transitionsBuilder: (_, _, _, child) => child,
    ),
  );
}

class GalleryViewer extends StatefulWidget {
  const GalleryViewer({
    super.key,
    required this.photos,
    required this.initialIndex,
    required this.heroTag,
    this.title,
  });

  final List<PhotoRef> photos;
  final int initialIndex;
  final String Function(int index) heroTag;
  final String? title;

  @override
  State<GalleryViewer> createState() => _GalleryViewerState();
}

class _GalleryViewerState extends State<GalleryViewer> with SingleTickerProviderStateMixin {
  late final _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  bool _zoomed = false;
  bool _chrome = true;

  /// Vertical offset while the photo is dragged to dismiss.
  final _drag = ValueNotifier<double>(0);
  late final AnimationController _settle = AnimationController(vsync: this, duration: Dur.medium)
    ..addListener(() => _drag.value = _settleFrom * (1 - Ease.emphasized.transform(_settle.value)));
  double _settleFrom = 0;

  @override
  void dispose() {
    _pages.dispose();
    _drag.dispose();
    _settle.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    _settle.stop();
    _drag.value += d.primaryDelta ?? 0;
  }

  void _onDragEnd(DragEndDetails d) {
    final velocity = d.primaryVelocity ?? 0;
    if (_drag.value.abs() > 110 || velocity.abs() > 900) {
      Haptics.tap(context);
      Navigator.of(context).pop();
    } else {
      _settleFrom = _drag.value;
      _settle.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context)!;
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final fade = CurvedAnimation(parent: route.animation!, curve: Curves.easeOut);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        children: [
          // Backdrop: fades with the route and with the dismiss drag.
          Positioned.fill(
            child: FadeTransition(
              opacity: fade,
              child: ValueListenableBuilder<double>(
                valueListenable: _drag,
                builder: (_, dy, _) => ColoredBox(
                  color: Colors.black.withValues(alpha: (1 - dy.abs() / (size.height * 0.6)).clamp(0.0, 1.0)),
                ),
              ),
            ),
          ),
          GestureDetector(
            onTap: () => setState(() => _chrome = !_chrome),
            onVerticalDragUpdate: _zoomed ? null : _onDragUpdate,
            onVerticalDragEnd: _zoomed ? null : _onDragEnd,
            child: PageView.builder(
              controller: _pages,
              physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
              itemCount: widget.photos.length,
              onPageChanged: (i) {
                Haptics.selection(context);
                setState(() => _index = i);
              },
              itemBuilder: (context, i) => ValueListenableBuilder<double>(
                valueListenable: _drag,
                builder: (context, dy, child) {
                  if (i != _index || dy == 0) return child!;
                  final scale = 1 - (dy.abs() / size.height).clamp(0.0, 1.0) * 0.25;
                  return Transform.translate(
                    offset: Offset(0, dy),
                    child: Transform.scale(scale: scale, child: child),
                  );
                },
                child: _ZoomablePhoto(
                  photo: widget.photos[i],
                  heroTag: widget.heroTag(i),
                  onZoomChanged: (zoomed) {
                    if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
                  },
                ),
              ),
            ),
          ),
          // Chrome: close, counter and credit.
          Positioned(
            top: padding.top + Space.xs,
            left: context.gutter - 4,
            right: context.gutter - 4,
            child: _Chrome(
              visible: _chrome,
              animation: fade,
              child: Row(
                children: [
                  GlassIconButton(
                    icon: AppIcons.close,
                    tooltip: 'Close gallery',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  Glass(
                    onPhoto: true,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Text(
                      '${_index + 1} / ${widget.photos.length}',
                      style: context.text.labelLarge!.copyWith(color: Colors.white).tabular,
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(width: 44),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: padding.bottom + Space.md,
            child: _Chrome(
              visible: _chrome,
              animation: fade,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Dots(count: widget.photos.length, index: _index),
                  const SizedBox(height: Space.sm),
                  Text(
                    [if (widget.title != null) widget.title!, 'Photo via Unsplash'].join(' · '),
                    style: context.text.labelSmall!.copyWith(color: Colors.white.withValues(alpha: 0.7)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chrome extends StatelessWidget {
  const _Chrome({required this.visible, required this.animation, required this.child});

  final bool visible;
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: animation,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: Motion.of(context).quick,
        child: IgnorePointer(ignoring: !visible, child: child),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: Motion.of(context).medium,
            curve: Ease.emphasized,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == index ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: i == index ? 0.95 : 0.4),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    );
  }
}

/// One photo, fitted to the screen, with pinch and double-tap zoom.
class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({required this.photo, required this.heroTag, required this.onZoomChanged});

  final PhotoRef photo;
  final String heroTag;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto> with SingleTickerProviderStateMixin {
  final _transform = TransformationController();
  late final _zoom = AnimationController(vsync: this, duration: Dur.medium);
  Animation<Matrix4>? _zoomAnimation;
  Offset _doubleTapAt = Offset.zero;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_reportZoom);
    _zoom.addListener(() {
      if (_zoomAnimation != null) _transform.value = _zoomAnimation!.value;
    });
  }

  @override
  void dispose() {
    _transform.dispose();
    _zoom.dispose();
    super.dispose();
  }

  void _reportZoom() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed != _zoomed) {
      _zoomed = zoomed;
      widget.onZoomChanged(zoomed);
    }
  }

  void _toggleZoom() {
    Haptics.tap(context);
    final Matrix4 target;
    if (_zoomed) {
      target = Matrix4.identity();
    } else {
      const scale = 2.5;
      final p = _doubleTapAt;
      target = Matrix4.identity()
        ..translateByDouble(-p.dx * (scale - 1), -p.dy * (scale - 1), 0, 1)
        ..scaleByDouble(scale, scale, 1, 1);
    }
    _zoomAnimation = Matrix4Tween(begin: _transform.value, end: target)
        .animate(CurvedAnimation(parent: _zoom, curve: Ease.emphasized));
    _zoom
      ..duration = Motion.of(context).medium
      ..forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final shownWidth = math.min(size.width, size.height * photo.aspectRatio);
    return GestureDetector(
      onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
      onDoubleTap: _toggleZoom,
      child: InteractiveViewer(
        transformationController: _transform,
        minScale: 1,
        maxScale: 4,
        panEnabled: _zoomed,
        child: Center(
          child: Hero(
            tag: widget.heroTag,
            flightShuttleBuilder: _galleryShuttle,
            child: AspectRatio(
              aspectRatio: photo.aspectRatio,
              child: Photo(
                photo,
                requestWidth: photo.bucketFor(shownWidth * dpr * 1.5),
                previewWidth: Photo.shownWidth(photo),
                semanticLabel: 'Photo',
              ),
            ),
          ),
        ),
      ),
    );
  }
}
