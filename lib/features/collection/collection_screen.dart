import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/router.dart';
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
import '../../core/widgets/scroll_header.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';
import '../trip/widgets/trip_card.dart';

/// A curated collection, laid out like a numbered magazine list: the cover
/// the card flew into, then every trip in order.
class CollectionScreen extends ConsumerStatefulWidget {
  const CollectionScreen({super.key, required this.collectionId});

  final String collectionId;

  @override
  ConsumerState<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends ConsumerState<CollectionScreen> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _share(BuildContext buttonContext, TripCollection collection) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    Haptics.tap(buttonContext);
    await SharePlus.instance.share(
      ShareParams(
        title: collection.title,
        subject: '${collection.title} · Elsewhere',
        text: '${collection.title}: ${collection.subtitle}\nelsewhere://collection/${collection.id}',
        sharePositionOrigin: box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final collection = catalog.collection(widget.collectionId);
    if (collection == null) return const _NotFound();

    final trips = catalog.tripsIn(collection);
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final gutter = context.gutter;
    final headerHeight = context.windowClass.isCompact
        ? math.min(size.height * 0.64, 620.0)
        : math.min(size.height * 0.56, 680.0);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final requestWidth = collection.cover.bucketFor(
      collection.cover.coverPixels(size.width, headerHeight, dpr),
    );
    final heroScope = 'collection-${collection.id}';

    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            physics: adaptivePhysics(context),
            slivers: [
              SliverToBoxAdapter(
                child: ParallaxHeader(
                  height: headerHeight,
                  scroll: _scroll,
                  titleMaxWidth: 640,
                  photo: Hero(
                    tag: 'collection-${collection.id}',
                    flightShuttleBuilder: tripHeroShuttle,
                    child: Photo(
                      collection.cover,
                      requestWidth: requestWidth,
                      previewWidth: Photo.shownWidth(collection.cover),
                      semanticLabel: collection.title,
                    ),
                  ),
                  title: _Title(collection: collection, trips: trips),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(gutter, Space.xxl, gutter, padding.bottom + Space.huge),
                // Sized from the space the list actually gets, which on
                // tablets is narrower than the screen (the navigation rail).
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.crossAxisExtent;
                    final columns = width >= 900 ? 3 : (width >= 520 ? 2 : 1);
                    Widget entry(int i) =>
                        _NumberedTrip(index: i, trip: trips[i], heroScope: heroScope).entrance(
                          context,
                          index: i % columns,
                          delay: i < columns ? const Duration(milliseconds: 280) : Duration.zero,
                        );
                    if (columns == 1) {
                      return SliverList.separated(
                        itemCount: trips.length,
                        itemBuilder: (context, i) => entry(i),
                        separatorBuilder: (context, i) => const SizedBox(height: Space.xxl),
                      );
                    }
                    const spacing = Space.lg;
                    final cell = (width - spacing * (columns - 1)) / columns;
                    return SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: Space.xxl,
                        crossAxisSpacing: spacing,
                        mainAxisExtent: _NumberedTrip.labelHeight + cell / _NumberedTrip.aspect,
                      ),
                      itemCount: trips.length,
                      itemBuilder: (context, i) => entry(i),
                    );
                  },
                ),
              ),
            ],
          ),
          CollapsingTopBar(
            title: collection.title,
            scroll: _scroll,
            collapseAt: headerHeight - 140,
            onBack: () => goBack(context),
            actions: (context, onPhoto) => [
              Builder(
                builder: (buttonContext) => GlassIconButton(
                  icon: context.isCupertino ? AppIcons.shareIos : AppIcons.share,
                  tooltip: 'Share collection',
                  onPhoto: onPhoto,
                  onPressed: () => _share(buttonContext, collection),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Title extends ConsumerWidget {
  const _Title({required this.collection, required this.trips});

  final TripCollection collection;
  final List<Trip> trips;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyProvider);
    final countries = {for (final t in trips) t.country}.length;
    final from = trips.isEmpty ? null : trips.map((t) => t.priceFrom).reduce(math.min);
    final white = Colors.white.withValues(alpha: 0.84);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Eyebrow('Collection', color: white),
        const SizedBox(height: Space.xs),
        Semantics(
          header: true,
          child: Text(
            collection.title,
            style: context.text.displayMedium!.copyWith(color: Colors.white, height: 0.95),
          ),
        ),
        const SizedBox(height: Space.sm),
        Text(collection.subtitle, style: context.text.bodyLarge!.copyWith(color: white)),
        const SizedBox(height: Space.md),
        Text(
          [
            plural(trips.length, 'trip'),
            plural(countries, 'country', 'countries'),
            if (from != null) 'from ${money(from)}',
          ].join('  ·  '),
          style: context.text.labelLarge!.copyWith(color: Colors.white),
        ),
      ],
    ).entrance(context, delay: const Duration(milliseconds: 220));
  }
}

/// "01" and a hairline over a landscape trip card.
class _NumberedTrip extends StatelessWidget {
  const _NumberedTrip({required this.index, required this.trip, required this.heroScope});

  final int index;
  final Trip trip;
  final String heroScope;

  static const labelHeight = 52.0;
  static const aspect = 1.18;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: labelHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ExcludeSemantics(
                child: Text(
                  (index + 1).toString().padLeft(2, '0'),
                  style: context.text.headlineLarge!.copyWith(color: c.accent, height: 1),
                ),
              ),
              const SizedBox(width: Space.md),
              Expanded(child: Divider(height: 1, thickness: 0.8, color: context.scheme.outlineVariant)),
              const SizedBox(width: Space.md),
              Text(
                '${trip.durationDays} days · ${trip.country}',
                style: context.text.labelMedium!.copyWith(color: c.textMid),
              ),
            ],
          ),
        ),
        AspectRatio(
          aspectRatio: aspect,
          child: TripCard(trip: trip, heroScope: heroScope, style: TripCardStyle.landscape),
        ),
      ],
    );
  }
}

class _NotFound extends ConsumerWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(context.gutter),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: EmptyState(
                photo: catalog.scenes['empty_saved'] ?? catalog.trips.first.hero,
                icon: AppIcons.warning,
                title: 'That collection has moved on',
                message: 'It may have been retired. There are plenty more on Discover.',
                actionLabel: 'Back to Discover',
                onAction: () => goBack(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
