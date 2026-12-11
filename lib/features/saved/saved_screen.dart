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
import '../../core/widgets/common.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';
import '../trip/widgets/trip_card.dart';

/// The wishlist: everything you've hearted, newest first, with a running
/// tally of where it would take you.
class SavedScreen extends ConsumerWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    final ids = ref.watch(wishlistProvider).value;
    final trips = ids == null ? null : [for (final id in ids) ?catalog.trip(id)];
    final gutter = context.gutter;
    final padding = MediaQuery.paddingOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final columns = (width / 270).floor().clamp(2, 5);
    final compact = context.windowClass.isCompact;

    return Scaffold(
      body: CustomScrollView(
        physics: adaptivePhysics(context),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, padding.top + Space.xl, gutter, Space.lg),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Eyebrow('Your wishlist'),
                  const SizedBox(height: Space.xs),
                  Semantics(header: true, child: Text('Saved', style: context.text.displaySmall)),
                  if (trips != null && trips.isNotEmpty) ...[
                    const SizedBox(height: Space.lg),
                    _Tally(trips: trips).entrance(context),
                  ],
                ],
              ),
            ),
          ),
          if (trips == null)
            _grid(
              context,
              columns: columns,
              count: 4,
              bottom: padding.bottom,
              builder: (context, i) => const Skeleton(radius: Radii.lg),
            )
          else if (trips.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(gutter, 0, gutter, padding.bottom + Space.xxl),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: EmptyState(
                      photo: catalog.scenes['empty_saved'] ?? catalog.trips.first.hero,
                      icon: AppIcons.saved,
                      title: 'Nothing saved, yet',
                      message: 'Tap the heart on any trip and it lands here, ready when you are.',
                      actionLabel: 'Find somewhere',
                      onAction: () => context.go('/explore'),
                    ).entrance(context),
                  ),
                ),
              ),
            )
          else
            _grid(
              context,
              columns: columns,
              count: trips.length,
              bottom: padding.bottom,
              builder: (context, i) => TripCard(
                key: ValueKey(trips[i].id),
                trip: trips[i],
                heroScope: 'saved',
                style: compact ? TripCardStyle.compact : TripCardStyle.portrait,
              ).entrance(context, index: i),
            ),
        ],
      ),
    );
  }

  Widget _grid(
    BuildContext context, {
    required int columns,
    required int count,
    required double bottom,
    required NullableIndexedWidgetBuilder builder,
  }) {
    final gutter = context.gutter;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(gutter, 0, gutter, bottom + Space.xxl),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: Space.sm,
          crossAxisSpacing: Space.sm,
          childAspectRatio: context.windowClass.isCompact ? 0.64 : 0.72,
        ),
        itemCount: count,
        itemBuilder: builder,
      ),
    );
  }
}

/// Trips, countries and days across the wishlist, set in the display face.
class _Tally extends StatelessWidget {
  const _Tally({required this.trips});

  final List<Trip> trips;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final countries = {for (final t in trips) t.country}.length;
    final days = trips.fold<int>(0, (sum, t) => sum + t.durationDays);
    final stats = [
      (trips.length, trips.length == 1 ? 'trip saved' : 'trips saved'),
      (countries, countries == 1 ? 'country' : 'countries'),
      (days, 'days of elsewhere'),
    ];

    return Semantics(
      label:
          '${plural(trips.length, 'trip')} saved, across ${plural(countries, 'country', 'countries')}, '
          '${plural(days, 'day')} in all',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: Space.md),
        decoration: BoxDecoration(
          color: c.surface1,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: context.scheme.outlineVariant, width: 0.8),
        ),
        child: IntrinsicHeight(
          child: Row(
            children: [
              for (final (i, (value, label)) in stats.indexed) ...[
                if (i > 0) VerticalDivider(width: 1, thickness: 0.8, color: context.scheme.outlineVariant),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$value', style: context.text.headlineLarge!.copyWith(height: 1)),
                        const SizedBox(height: 4),
                        Text(label, maxLines: 2, style: context.text.labelMedium!.copyWith(color: c.textMid)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
