import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/platform/adaptive.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/photo.dart';
import '../../../data/models/trip.dart';
import '../../trip/widgets/save_button.dart';

/// Full-bleed featured trips. Each slide drifts slowly (Ken Burns), slides
/// parallax against each other as you swipe, and the whole block sinks and
/// fades as the page scrolls. Auto-advances like stories; touch to pause.
class FeaturedCarousel extends StatefulWidget {
  const FeaturedCarousel({super.key, required this.trips, required this.height, required this.scroll});

  final List<Trip> trips;
  final double height;

  /// The page's scroll position, for the scroll-driven parallax.
  final ScrollController scroll;

  @override
  State<FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<FeaturedCarousel> with TickerProviderStateMixin {
  static const _slideTime = Duration(seconds: 7);

  late final PageController _pages = PageController();
  late final AnimationController _progress = AnimationController(vsync: this, duration: _slideTime)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _next();
    });
  late final AnimationController _kenBurns = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );
  int _index = 0;
  bool _held = false;

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _restart());
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_onScroll);
    _pages.dispose();
    _progress.dispose();
    _kenBurns.dispose();
    super.dispose();
  }

  /// Muted tickers keep counting time, so a trip page left open would
  /// finish the slide underneath it. Pause while another page covers us.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled) {
      _progress.stop();
      _kenBurns.stop();
    } else if (_kenBurns.value > 0 && !_kenBurns.isAnimating) {
      _kenBurns.forward();
      _onScroll();
    }
  }

  bool get _autoplay => mounted && !Motion.of(context).reduced && widget.trips.length > 1;

  void _restart() {
    if (!mounted) return;
    _kenBurns.forward(from: 0);
    if (_autoplay) {
      _progress.forward(from: 0);
    } else {
      _progress.value = 0;
    }
  }

  void _next() {
    if (!_pages.hasClients || widget.trips.isEmpty) return;
    final next = (_index + 1) % widget.trips.length;
    _pages.animateToPage(next, duration: Dur.cinematic, curve: Ease.emphasized);
  }

  /// Pause while the carousel is scrolled away or held.
  void _onScroll() {
    final hidden = widget.scroll.offset > widget.height * 0.6;
    if (hidden && _progress.isAnimating) {
      _progress.stop();
    } else if (!hidden && !_held && !_progress.isAnimating && _autoplay) {
      _progress.forward();
    }
  }

  void _hold(bool held) {
    _held = held;
    if (held) {
      _progress.stop();
    } else if (_autoplay) {
      _progress.forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    final trips = widget.trips;
    return SizedBox(
      height: widget.height,
      child: AnimatedBuilder(
        animation: widget.scroll,
        builder: (context, child) {
          final offset = widget.scroll.hasClients ? math.max(0.0, widget.scroll.offset) : 0.0;
          final t = (offset / widget.height).clamp(0.0, 1.0);
          return ClipRect(
            child: Transform.translate(
              // Sinks at 40% of scroll speed: the content above glides over it.
              offset: Offset(0, offset * 0.4),
              child: Opacity(opacity: 1 - t * 0.6, child: child),
            ),
          );
        },
        child: Listener(
          onPointerDown: (_) => _hold(true),
          onPointerUp: (_) => _hold(false),
          onPointerCancel: (_) => _hold(false),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _pages,
                itemCount: trips.length,
                physics: adaptivePhysics(context),
                onPageChanged: (i) {
                  setState(() => _index = i);
                  Haptics.selection(context);
                  _restart();
                },
                itemBuilder: (context, i) =>
                    _Slide(trip: trips[i], pages: _pages, index: i, kenBurns: _kenBurns, active: i == _index),
              ),
              Positioned(
                left: context.gutter,
                right: context.gutter,
                bottom: Space.lg,
                child: _StoryBars(count: trips.length, index: _index, progress: _progress),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({
    required this.trip,
    required this.pages,
    required this.index,
    required this.kenBurns,
    required this.active,
  });

  final Trip trip;
  final PageController pages;
  final int index;
  final Animation<double> kenBurns;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scale = context.displayScale;
    final width = MediaQuery.sizeOf(context).width;

    return AnimatedBuilder(
      animation: pages,
      builder: (context, child) {
        // -1..1: how far this slide is from the centre.
        final page = pages.hasClients && pages.position.haveDimensions ? pages.page ?? 0 : 0.0;
        final delta = (index - page).clamp(-1.0, 1.0);
        return Stack(
          fit: StackFit.expand,
          children: [
            ClipRect(
              child: Transform.translate(
                offset: Offset(-delta * width * 0.35, 0),
                child: AnimatedBuilder(
                  animation: kenBurns,
                  builder: (context, photo) => Transform.scale(
                    scale: 1.04 + (active ? kenBurns.value * 0.08 : 0),
                    alignment: trip.hero.focus,
                    child: photo,
                  ),
                  // No Hero here: the slide is already the full-bleed photo the
                  // trip page opens on, and a flight back would hide this
                  // slide's text and land on a zoomed Ken Burns frame.
                  child: Photo(trip.hero, overscan: 1.12),
                ),
              ),
            ),
            const Scrim(top: 0.55, bottom: 0.94, bottomStart: 0.3),
            Opacity(opacity: (1 - delta.abs() * 1.6).clamp(0.0, 1.0), child: child),
          ],
        );
      },
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(context.gutter, 0, context.gutter, 56),
          child: Align(
            alignment: Alignment.bottomLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Eyebrow('Featured · ${trip.country}', color: Colors.white.withValues(alpha: 0.85)),
                  const SizedBox(height: Space.sm),
                  Text(
                    trip.title,
                    style: context.text.displayMedium!.copyWith(color: Colors.white, fontSize: 50 * scale),
                  ),
                  const SizedBox(height: Space.sm),
                  Text(
                    trip.tagline,
                    style: context.text.bodyLarge!.copyWith(color: Colors.white.withValues(alpha: 0.86)),
                  ),
                  const SizedBox(height: Space.md),
                  Wrap(
                    spacing: 14,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      RatingLabel(rating: trip.rating, count: trip.reviewCount, color: Colors.white),
                      Text(
                        '${trip.durationDays} days · ${trip.place}',
                        style: context.text.labelMedium!.copyWith(color: Colors.white, fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.lg),
                  Row(
                    children: [
                      Flexible(
                        child: SunsetButton(
                          label: 'Explore trip',
                          expand: false,
                          trailing: PriceFrom(trip.priceFrom, color: context.scheme.onPrimary),
                          onPressed: () => openTrip(context, trip.id),
                        ),
                      ),
                      const SizedBox(width: Space.sm),
                      SaveButton(tripId: trip.id),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Instagram-style progress segments: past slides full, the current one
/// filling, upcoming ones empty.
class _StoryBars extends StatelessWidget {
  const _StoryBars({required this.count, required this.index, required this.progress});

  final int count;
  final int index;
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Featured trip ${index + 1} of $count',
      child: Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  height: 2.5,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: Colors.white.withValues(alpha: 0.28)),
                      if (i < index)
                        const ColoredBox(color: Colors.white)
                      else if (i == index)
                        AnimatedBuilder(
                          animation: progress,
                          builder: (context, _) => FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: Motion.of(context).reduced ? 1 : progress.value,
                            child: const ColoredBox(color: Colors.white),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
