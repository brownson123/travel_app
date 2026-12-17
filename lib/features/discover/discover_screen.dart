import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/design/icons.dart';
import '../../core/design/motion.dart';
import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/platform/adaptive.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/photo.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/booking.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';
import '../trip/widgets/trip_card.dart';
import 'widgets/ai_pick.dart';
import 'widgets/collection_card.dart';
import 'widgets/featured_carousel.dart';

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final size = MediaQuery.sizeOf(context);
    final window = context.windowClass;
    final heroHeight = (size.height * (window.isCompact ? 0.78 : 0.66)).clamp(540.0, 900.0);
    final gutter = context.gutter;
    final month = DateTime.now().month;
    final inSeason = catalog.trips.where((t) => t.bestMonths.contains(month)).toList()
      ..sort((a, b) => b.rating.compareTo(a.rating));
    final trending = [...catalog.trips.where((t) => !t.featured)]
      ..sort((a, b) => (b.rating * math.log(b.reviewCount)).compareTo(a.rating * math.log(a.reviewCount)));

    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverToBoxAdapter(
                child: FeaturedCarousel(trips: catalog.featured, height: heroHeight, scroll: _scroll),
              ),
              SliverToBoxAdapter(
                child: MaxWidth(
                  maxWidth: 1240,
                  child: _Intro(categories: catalog.categories, tripCount: catalog.trips.length),
                ),
              ),
              const SliverToBoxAdapter(child: _UpcomingBanner()),
              const SliverToBoxAdapter(child: AiPick()),
              _section(
                context,
                SectionHeader(
                  eyebrow: 'Curated',
                  title: 'Collections',
                  padding: EdgeInsets.symmetric(horizontal: gutter),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: window.isCompact ? 360 : 420,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: gutter),
                    itemCount: catalog.collections.length,
                    separatorBuilder: (_, _) => const SizedBox(width: Space.sm),
                    itemBuilder: (context, i) => SizedBox(
                      width: window.isCompact ? 270 : 320,
                      child: CollectionCard(collection: catalog.collections[i]),
                    ),
                  ),
                ),
              ),
              _section(
                context,
                SectionHeader(
                  eyebrow: 'Most loved',
                  title: 'Trending now',
                  actionLabel: 'See all',
                  onAction: () => context.go('/explore'),
                  padding: EdgeInsets.symmetric(horizontal: gutter),
                ),
              ),
              SliverToBoxAdapter(
                child: TripRail(
                  trips: trending.take(8).toList(),
                  heroScope: 'trending',
                  height: window.isCompact ? 340 : 400,
                  cardWidth: window.isCompact ? 250 : 300,
                  padding: EdgeInsets.symmetric(horizontal: gutter),
                ),
              ),
              if (inSeason.isNotEmpty) ...[
                _section(
                  context,
                  SectionHeader(
                    eyebrow: 'Right now',
                    title: 'At their best in ${Dates.month(month)}',
                    padding: EdgeInsets.symmetric(horizontal: gutter),
                  ),
                ),
                _InSeasonGrid(trips: inSeason.take(6).toList(), month: month),
              ],
              SliverToBoxAdapter(child: _StatsBand(catalog: catalog)),
              const SliverToBoxAdapter(child: _Credits()),
              SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 110)),
            ],
          ),
          _TopBar(scroll: _scroll, fadeAfter: heroHeight - 140),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, Widget header) => SliverToBoxAdapter(
    child: MaxWidth(
      maxWidth: double.infinity,
      child: Padding(
        padding: const EdgeInsets.only(top: Space.xxxl, bottom: Space.md),
        child: header,
      ),
    ),
  );
}

/// Wordmark and profile button over the hero. Gains a glass backdrop once
/// the hero has scrolled away.
class _TopBar extends ConsumerWidget {
  const _TopBar({required this.scroll, required this.fadeAfter});

  final ScrollController scroll;
  final double fadeAfter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final top = MediaQuery.paddingOf(context).top;
    final wide = context.windowClass.isAtLeastMedium;
    return AnimatedBuilder(
      animation: scroll,
      builder: (context, _) {
        final offset = scroll.hasClients ? scroll.offset : 0.0;
        final t = ((offset - fadeAfter) / 80).clamp(0.0, 1.0);
        final onPhoto = t < 0.5;
        final bar = Padding(
          padding: EdgeInsets.fromLTRB(context.gutter, top + 10, context.gutter - 4, 10),
          child: Row(
            children: [
              if (!wide) Wordmark(size: 24, color: onPhoto ? Colors.white : null),
              const Spacer(),
              if (!wide)
                Pressable(
                  onTap: () => context.push('/profile'),
                  borderRadius: BorderRadius.circular(40),
                  semanticLabel: 'Profile and settings',
                  child: Avatar(initials: user?.initials ?? '?', size: 38),
                ),
            ],
          ),
        );
        if (wide) return const SizedBox.shrink();
        return Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: t == 0
              ? bar
              : Glass(
                  borderRadius: BorderRadius.zero,
                  tint: context.colors.bg.withValues(alpha: 0.72 * t),
                  child: bar,
                ),
        );
      },
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.categories, required this.tripCount});

  final List<TripCategory> categories;
  final int tripCount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gutter = context.gutter;
    return Container(
      color: c.bg,
      padding: const EdgeInsets.only(top: Space.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Consumer(
                  builder: (context, ref, _) {
                    final name = ref.watch(
                      currentUserProvider.select((u) => u?.isGuest == false ? u?.firstName : null),
                    );
                    return Eyebrow(name == null ? _greeting() : '${_greeting()}, $name');
                  },
                ),
                const SizedBox(height: Space.sm),
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'Where to '),
                      TextSpan(
                        text: 'next',
                        style: TextStyle(fontStyle: FontStyle.italic, color: c.accent),
                      ),
                      const TextSpan(text: '?'),
                    ],
                  ),
                  style: context.text.displaySmall!.copyWith(fontSize: 44 * context.displayScale),
                ).entrance(context),
                const SizedBox(height: Space.lg),
                _SearchPill(tripCount: tripCount).entrance(context, index: 1),
              ],
            ),
          ),
          const SizedBox(height: Space.lg),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: gutter),
              itemCount: categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: Space.xs),
              itemBuilder: (context, i) {
                final category = categories[i];
                return _CategoryChip(category: category).entrance(context, index: i + 2, dy: 0.2);
              },
            ),
          ),
        ],
      ),
    );
  }

  static String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 5) return 'Up late';
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.tripCount});

  final int tripCount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: () => context.go('/explore?search=1'),
      borderRadius: BorderRadius.circular(999),
      semanticLabel: 'Search trips',
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: Space.lg),
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: context.scheme.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(AppIcons.search, color: c.textMid, size: 20),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Text(
                'Search $tripCount trips, places and moods',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodyLarge!.copyWith(color: c.textLow),
              ),
            ),
            Icon(AppIcons.filter, color: c.textMid, size: 20),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category});

  final TripCategory category;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: () => context.go('/explore?category=${category.id}'),
      borderRadius: BorderRadius.circular(999),
      semanticLabel: '${category.label} trips',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: c.surface1,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: context.scheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.category(category.id), size: 18, color: c.accent),
            const SizedBox(width: 8),
            Text(category.label, style: context.text.labelLarge!.copyWith(fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

/// Your next trip, if you have one: a countdown and a shortcut to the pass.
class _UpcomingBanner extends ConsumerWidget {
  const _UpcomingBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final bookings = ref.watch(bookingsProvider).value ?? const <Booking>[];
    final next = bookings.where((b) => b.isUpcoming(now)).firstOrNull;
    if (next == null) return const SizedBox.shrink();
    final trip = ref.watch(catalogProvider).trip(next.tripId);
    if (trip == null) return const SizedBox.shrink();
    final days = next.start.difference(DateTime(now.year, now.month, now.day)).inDays;
    final c = context.colors;

    return MaxWidth(
      maxWidth: 1240,
      child: Padding(
        padding: EdgeInsets.fromLTRB(context.gutter, Space.xl, context.gutter, 0),
        child: Pressable(
          onTap: () => context.go('/trips/${next.id}'),
          borderRadius: BorderRadius.circular(Radii.md),
          semanticLabel: 'Your next trip, ${trip.title}, in $days days. Opens your trip pass.',
          child: Container(
            padding: const EdgeInsets.all(Space.sm),
            decoration: BoxDecoration(
              color: c.surface1,
              borderRadius: BorderRadius.circular(Radii.md),
              border: Border.all(color: c.accent.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(Radii.sm),
                  child: SizedBox.square(dimension: 64, child: Photo(trip.hero)),
                ),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Eyebrow(days <= 0 ? 'Happening now' : (days == 1 ? 'Tomorrow' : 'In $days days')),
                      const SizedBox(height: 4),
                      Text(trip.title, style: context.text.titleMedium),
                      Text(Dates.range(next.start, next.end), style: context.text.bodySmall),
                    ],
                  ),
                ),
                Icon(AppIcons.trips, color: c.accent),
                const SizedBox(width: Space.xs),
              ],
            ),
          ),
        ),
      ).entrance(context),
    );
  }
}

/// Trips in season this month, with the climate that makes them so.
class _InSeasonGrid extends ConsumerWidget {
  const _InSeasonGrid({required this.trips, required this.month});

  final List<Trip> trips;
  final int month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final columns = switch (context.windowClass) {
      WindowClass.compact => 1,
      WindowClass.medium => 2,
      _ => 3,
    };
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: context.gutter),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: Space.sm,
          crossAxisSpacing: Space.sm,
          childAspectRatio: columns == 1 ? 1.18 : 0.95,
        ),
        itemCount: trips.length,
        itemBuilder: (context, i) {
          final trip = trips[i];
          final high = trip.climate.high[month - 1];
          final rain = trip.climate.rain[month - 1];
          return TripCard(
            trip: trip,
            heroScope: 'season',
            style: TripCardStyle.landscape,
            parallax: true,
            caption: '${units.temp(high)} highs · ${units.rain(rain)} of rain in ${Dates.monthShort(month)}',
          ).entrance(context, index: i % columns);
        },
      ),
    );
  }
}

class _StatsBand extends StatelessWidget {
  const _StatsBand({required this.catalog});

  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    final countries = {for (final t in catalog.trips) t.country}.length;
    final avg = catalog.trips.map((t) => t.rating).reduce((a, b) => a + b) / catalog.trips.length;
    final c = context.colors;
    Widget stat(String value, String label) => Expanded(
      child: Column(
        children: [
          Text(value, style: context.text.displaySmall!.copyWith(color: c.accent)),
          const SizedBox(height: 4),
          Text(label, textAlign: TextAlign.center, style: context.text.bodySmall),
        ],
      ),
    );
    return MaxWidth(
      maxWidth: 900,
      child: Padding(
        padding: EdgeInsets.fromLTRB(context.gutter, Space.giant, context.gutter, Space.xl),
        child: Column(
          children: [
            Text(
              'Planned around the light,\nthe season and the quiet hours.',
              textAlign: TextAlign.center,
              style: context.text.headlineMedium,
            ),
            const SizedBox(height: Space.xxl),
            Row(
              children: [
                stat('${catalog.trips.length}', 'trips'),
                stat('$countries', 'countries'),
                stat(avg.toStringAsFixed(1), 'average rating'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Credits extends ConsumerWidget {
  const _Credits();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(backendModeProvider) == BackendMode.demo;
    return Padding(
      padding: EdgeInsets.fromLTRB(context.gutter, Space.xl, context.gutter, 0),
      child: Column(
        children: [
          Divider(color: context.scheme.outlineVariant),
          const SizedBox(height: Space.lg),
          const BrandMark(size: 28),
          const SizedBox(height: Space.sm),
          Text(
            'Photos from Unsplash · Weather from Open-Meteo\n'
            'Maps © OpenStreetMap contributors, © CARTO'
            '${demo ? '\nDemo mode: your data stays on this device' : ''}',
            textAlign: TextAlign.center,
            style: context.text.bodySmall!.copyWith(color: context.colors.textLow),
          ),
          if (context.isCupertino) const SizedBox(height: Space.xs),
        ],
      ),
    );
  }
}
