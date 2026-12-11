import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/design/icons.dart';
import '../../core/design/motion.dart';
import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/platform/adaptive.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/photo.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';
import 'widgets/climate_chart.dart';
import 'widgets/gallery.dart';
import 'widgets/itinerary.dart';
import 'widgets/reviews.dart';
import 'widgets/save_button.dart';
import 'widgets/trip_card.dart';
import 'widgets/trip_map.dart';
import 'widgets/trip_sections.dart';
import 'widgets/weather_card.dart';

/// One trip, told like a magazine feature: a full-bleed photo that the card
/// flew into, then the story, the route, the weather, the map and the
/// reviews, with the price and the way in always at hand.
class TripDetailScreen extends ConsumerStatefulWidget {
  const TripDetailScreen({super.key, required this.tripId, this.heroTag});

  final String tripId;

  /// The tag of the photo that opened this page, so it can fly in.
  final String? heroTag;

  @override
  ConsumerState<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends ConsumerState<TripDetailScreen> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final trip = catalog.trip(widget.tripId);
    if (trip == null) return _NotFound(catalog: catalog);

    final heroTag = widget.heroTag ?? tripHeroTag(trip.id, 'detail');
    final wide = context.windowClass.isAtLeastExpanded;
    final similar = _similarTrips(catalog, trip);

    return Scaffold(
      backgroundColor: context.colors.bg,
      body: wide
          ? _WideLayout(trip: trip, heroTag: heroTag, scroll: _scroll, similar: similar)
          : _StackedLayout(trip: trip, heroTag: heroTag, scroll: _scroll, similar: similar),
    );
  }
}

/// Trips that share the most categories, then the same region, then rating.
List<Trip> _similarTrips(Catalog catalog, Trip trip) {
  double score(Trip t) =>
      t.categories.where(trip.categories.contains).length * 10 + (t.region == trip.region ? 4 : 0) + t.rating;
  final others = catalog.trips.where((t) => t.id != trip.id).toList()
    ..sort((a, b) => score(b).compareTo(score(a)));
  return others.take(6).toList();
}

void _back(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/discover');
  }
}

Future<void> _share(BuildContext context, WidgetRef ref, Trip trip) async {
  final money = ref.read(moneyProvider);
  final box = context.findRenderObject() as RenderBox?;
  Haptics.tap(context);
  await SharePlus.instance.share(
    ShareParams(
      title: trip.title,
      subject: '${trip.title} · ${trip.place}',
      text: '${trip.title}: ${trip.durationDays} days in ${trip.place}, ${trip.country}, '
          'from ${money(trip.priceFrom)} per person.\nelsewhere://trip/${trip.id}',
      sharePositionOrigin: box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null,
    ),
  );
}

// ---------------------------------------------------------------------------
// Phones and small tablets: header, then the story, with a docked book bar.
// ---------------------------------------------------------------------------

class _StackedLayout extends StatelessWidget {
  const _StackedLayout({
    required this.trip,
    required this.heroTag,
    required this.scroll,
    required this.similar,
  });

  final Trip trip;
  final String heroTag;
  final ScrollController scroll;
  final List<Trip> similar;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final headerHeight = context.windowClass.isCompact
        ? math.min(size.height * 0.74, 700.0)
        : math.min(size.height * 0.62, 760.0);
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Stack(
      children: [
        CustomScrollView(
          controller: scroll,
          physics: adaptivePhysics(context),
          slivers: [
            SliverToBoxAdapter(
              child: _Header(trip: trip, heroTag: heroTag, height: headerHeight, scroll: scroll),
            ),
            SliverList.list(
              children: _sections(context, trip, similar, contentWidth: 760),
            ),
            SliverToBoxAdapter(child: SizedBox(height: 120 + bottom)),
          ],
        ),
        _TopBar(trip: trip, scroll: scroll, collapseAt: headerHeight - 140),
        Positioned(left: 0, right: 0, bottom: 0, child: BookBar(trip: trip)),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.trip, required this.heroTag, required this.height, required this.scroll});

  final Trip trip;
  final String heroTag;
  final double height;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final reduced = Motion.of(context).reduced;
    // A fixed request width keeps the image stable while the hero flies.
    final requestWidth = trip.hero.bucketFor(trip.hero.coverPixels(width, height, dpr) * 1.1);

    final photo = Hero(
      tag: heroTag,
      flightShuttleBuilder: tripHeroShuttle,
      child: Photo(
        trip.hero,
        requestWidth: requestWidth,
        previewWidth: Photo.shownWidth(trip.hero),
        semanticLabel: '${trip.place}, ${trip.country}',
      ),
    );

    return SizedBox(
      height: height,
      child: ClipRect(
        clipper: const _OpenTopClipper(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Parallax down as you scroll; stretch up when you pull past the top.
            AnimatedBuilder(
              animation: scroll,
              builder: (context, child) {
                final offset = scroll.hasClients ? scroll.offset : 0.0;
                if (reduced) return child!;
                if (offset < 0) {
                  return Transform.scale(
                    scale: (height - offset) / height,
                    alignment: Alignment.bottomCenter,
                    child: child,
                  );
                }
                return Transform.translate(offset: Offset(0, offset * 0.42), child: child);
              },
              child: photo,
            ),
            const IgnorePointer(child: Scrim(top: 0.32, bottom: 0.92, bottomStart: 0.3)),
            Positioned(
              left: context.gutter,
              right: context.gutter,
              bottom: Space.xxl,
              child: AnimatedBuilder(
                animation: scroll,
                builder: (context, child) {
                  final offset = scroll.hasClients ? math.max(0.0, scroll.offset) : 0.0;
                  final fade = (1 - offset / (height * 0.5)).clamp(0.0, 1.0);
                  return Opacity(
                    opacity: fade,
                    child: Transform.translate(offset: Offset(0, -offset * 0.12), child: child),
                  );
                },
                child: MaxWidth(
                  maxWidth: 760,
                  alignment: Alignment.bottomLeft,
                  child: _TitleBlock(trip: trip),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Clips the bottom edge only, so the stretched photo can grow upward over
/// the overscroll gap but parallax never shows below the header.
class _OpenTopClipper extends CustomClipper<Rect> {
  const _OpenTopClipper();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, -10000, size.width, size.height);

  @override
  bool shouldReclip(_OpenTopClipper oldClipper) => false;
}

class _TitleBlock extends StatelessWidget {
  const _TitleBlock({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    // Wait for the photo to land before the words arrive.
    const delay = Duration(milliseconds: 260);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (trip.badge != null) ...[
              PhotoTag(trip.badge!, icon: AppIcons.lightning),
              const SizedBox(width: Space.xs),
            ],
            Flexible(
              child: Eyebrow('${trip.place} · ${trip.country}', color: white.withValues(alpha: 0.86)),
            ),
          ],
        ).entrance(context, delay: delay),
        const SizedBox(height: Space.xs),
        Semantics(
          header: true,
          child: Text(
            trip.title,
            style: context.text.displaySmall!.copyWith(
              color: white,
              fontSize: 54 * context.displayScale,
              height: 0.98,
              letterSpacing: -0.5,
            ),
          ),
        ).entrance(context, delay: delay + const Duration(milliseconds: 60)),
        const SizedBox(height: Space.sm),
        Text(
          trip.tagline,
          style: context.text.bodyLarge!.copyWith(color: white.withValues(alpha: 0.86), height: 1.4),
        ).entrance(context, delay: delay + const Duration(milliseconds: 120)),
        const SizedBox(height: Space.md),
        Wrap(
          spacing: Space.md,
          runSpacing: Space.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            RatingLabel(rating: trip.rating, count: trip.reviewCount, color: white),
            IconLabel(AppIcons.calendar, '${trip.durationDays} days', color: white),
            IconLabel(AppIcons.plane, trip.airport.isEmpty ? trip.region : 'Arrive ${trip.airport}', color: white),
          ],
        ).entrance(context, delay: delay + const Duration(milliseconds: 180)),
      ],
    );
  }
}

/// Back, share and save float over the photo; once the photo scrolls away
/// they settle into a glass bar with the trip's name.
class _TopBar extends ConsumerWidget {
  const _TopBar({required this.trip, required this.scroll, required this.collapseAt});

  final Trip trip;
  final ScrollController scroll;
  final double collapseAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = MediaQuery.paddingOf(context).top;
    const barHeight = 56.0;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedBuilder(
        animation: scroll,
        builder: (context, _) {
          final offset = scroll.hasClients ? scroll.offset : 0.0;
          final t = ((offset - collapseAt) / 56).clamp(0.0, 1.0);
          final onPhoto = t < 0.5;
          final overlay = onPhoto || context.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlay,
            child: Stack(
              children: [
                if (t > 0)
                  Positioned.fill(
                    child: Opacity(
                      opacity: t,
                      child: Glass(
                        borderRadius: BorderRadius.zero,
                        tint: context.colors.bg.withValues(alpha: 0.72),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(context.gutter - 6, top + 6, context.gutter - 6, 6),
                  child: SizedBox(
                    height: barHeight - 12,
                    child: Row(
                      children: [
                        GlassIconButton(
                          icon: context.isCupertino ? AppIcons.back : AppIcons.backAndroid,
                          tooltip: 'Back',
                          onPhoto: onPhoto,
                          onPressed: () => _back(context),
                        ),
                        Expanded(
                          child: Opacity(
                            opacity: t,
                            child: Text(
                              trip.title,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleMedium,
                            ),
                          ),
                        ),
                        Builder(
                          builder: (buttonContext) => GlassIconButton(
                            icon: context.isCupertino ? AppIcons.shareIos : AppIcons.share,
                            tooltip: 'Share trip',
                            onPhoto: onPhoto,
                            onPressed: () => _share(buttonContext, ref, trip),
                          ),
                        ),
                        const SizedBox(width: Space.xs),
                        SaveButton(tripId: trip.id, onPhoto: onPhoto),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Large tablets, unfolded foldables: photo pane beside a scrolling story.
// ---------------------------------------------------------------------------

class _WideLayout extends ConsumerWidget {
  const _WideLayout({
    required this.trip,
    required this.heroTag,
    required this.scroll,
    required this.similar,
  });

  final Trip trip;
  final String heroTag;
  final ScrollController scroll;
  final List<Trip> similar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final padding = MediaQuery.paddingOf(context);
    return TwoPane(
      ratio: 0.46,
      start: _PhotoPane(trip: trip, heroTag: heroTag),
      end: CustomScrollView(
        controller: scroll,
        physics: adaptivePhysics(context),
        slivers: [
          SliverToBoxAdapter(child: SizedBox(height: padding.top + Space.xl)),
          SliverList.list(children: _sections(context, trip, similar, contentWidth: 820)),
          SliverToBoxAdapter(child: SizedBox(height: Space.giant + padding.bottom)),
        ],
      ),
    );
  }
}

class _PhotoPane extends ConsumerWidget {
  const _PhotoPane({required this.trip, required this.heroTag});

  final Trip trip;
  final String heroTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final padding = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: LayoutBuilder(builder: (context, constraints) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final requestWidth = trip.hero.bucketFor(
          trip.hero.coverPixels(constraints.maxWidth, constraints.maxHeight, dpr),
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            Hero(
              tag: heroTag,
              flightShuttleBuilder: tripHeroShuttle,
              child: Photo(
                trip.hero,
                requestWidth: requestWidth,
                previewWidth: Photo.shownWidth(trip.hero),
                semanticLabel: '${trip.place}, ${trip.country}',
              ),
            ),
            const IgnorePointer(child: Scrim(top: 0.3, bottom: 0.94, bottomStart: 0.28)),
            Positioned(
              top: padding.top + Space.sm,
              left: Space.xl,
              right: Space.xl,
              child: Row(
                children: [
                  GlassIconButton(
                    icon: context.isCupertino ? AppIcons.back : AppIcons.backAndroid,
                    tooltip: 'Back',
                    onPressed: () => _back(context),
                  ),
                  const Spacer(),
                  Builder(
                    builder: (buttonContext) => GlassIconButton(
                      icon: context.isCupertino ? AppIcons.shareIos : AppIcons.share,
                      tooltip: 'Share trip',
                      onPressed: () => _share(buttonContext, ref, trip),
                    ),
                  ),
                  const SizedBox(width: Space.xs),
                  SaveButton(tripId: trip.id, onPhoto: true),
                ],
              ),
            ),
            Positioned(
              left: Space.xxl,
              right: Space.xxl,
              bottom: padding.bottom + Space.xl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _TitleBlock(trip: trip),
                  const SizedBox(height: Space.xl),
                  BookBar(trip: trip, floating: true)
                      .entrance(context, delay: const Duration(milliseconds: 420)),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

// ---------------------------------------------------------------------------
// The story, shared by both layouts.
// ---------------------------------------------------------------------------

List<Widget> _sections(BuildContext context, Trip trip, List<Trip> similar, {required double contentWidth}) {
  final gutter = context.gutter;
  final gap = context.windowClass.isCompact ? Space.huge : Space.giant;

  Widget padded(Widget child) => Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: MaxWidth(maxWidth: contentWidth, alignment: Alignment.topLeft, child: child),
      );

  Widget header(String eyebrow, String title) =>
      padded(SectionHeader(eyebrow: eyebrow, title: title).entrance(context));

  return [
    SizedBox(height: Space.xl),
    padded(
      Text(
        trip.description,
        style: context.text.bodyLarge!.copyWith(fontSize: 17.5, height: 1.62, color: context.colors.textHigh),
      ).entrance(context),
    ),
    const SizedBox(height: Space.xl),
    padded(TripFacts(trip: trip)),

    SizedBox(height: gap),
    header('Highlights', 'Moments you\'ll keep'),
    const SizedBox(height: Space.md),
    padded(Highlights(trip: trip)),

    SizedBox(height: gap),
    header('In pictures', 'Through the lens'),
    const SizedBox(height: Space.lg),
    GalleryStrip(trip: trip),

    SizedBox(height: gap),
    header('The route', '${trip.durationDays} days, ${plural(trip.itinerary.length, 'chapter')}'),
    const SizedBox(height: Space.xl),
    padded(ItineraryTimeline(trip: trip)),

    SizedBox(height: gap),
    header('Live', 'The weather there now'),
    const SizedBox(height: Space.lg),
    padded(WeatherCard(trip: trip)),

    SizedBox(height: gap),
    header('Best time to visit', 'When to go'),
    const SizedBox(height: Space.lg),
    padded(ClimateChart(trip: trip)),

    SizedBox(height: gap),
    header('Where you\'ll be', '${trip.region}, ${trip.country}'),
    const SizedBox(height: Space.lg),
    padded(TripMapPreview(trip: trip)),

    SizedBox(height: gap),
    header('What\'s included', 'Taken care of'),
    const SizedBox(height: Space.lg),
    padded(IncludedList(trip: trip)),
    const SizedBox(height: Space.xl),
    padded(SignatureExtraCard(trip: trip)),

    SizedBox(height: gap),
    header('Reviews', 'From people who went'),
    const SizedBox(height: Space.lg),
    ReviewsSection(trip: trip),

    SizedBox(height: gap),
    header('More like this', 'You might also love'),
    const SizedBox(height: Space.lg),
    TripRail(
      trips: similar,
      heroScope: 'similar-${trip.id}',
      height: context.windowClass.isCompact ? 320 : 380,
      cardWidth: context.windowClass.isCompact ? 230 : 280,
      padding: EdgeInsets.symmetric(horizontal: gutter),
    ),
  ];
}

class _NotFound extends StatelessWidget {
  const _NotFound({required this.catalog});

  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    final photo = catalog.scenes['empty_saved'] ?? catalog.trips.first.hero;
    return Scaffold(
      body: EmptyState(
        photo: photo,
        icon: AppIcons.discover,
        title: 'This trip has moved on',
        message: 'We couldn\'t find it. It may have been retired from the collection.',
        actionLabel: 'Discover trips',
        onAction: () => context.go('/discover'),
      ),
    );
  }
}
