import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/design/icons.dart';
import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/platform/adaptive.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/map.dart';
import '../../../core/widgets/photo.dart';
import '../../../core/widgets/pressable.dart';
import '../../../data/models/trip.dart';
import '../../trip/widgets/trip_card.dart';

const _heroScope = 'explore-map';

// The map never shows past these latitudes: the far north is empty ocean at
// night, and Antarctica is a flat slab on this projection.
const _north = 82.0;
const _south = -66.0;

/// The zoom at which the band between [_north] and [_south] exactly fills
/// [height], so you can never zoom out far enough to see past the edge.
double _minZoomFor(double height) {
  double y(double lat) => math.log(math.tan(math.pi / 4 + lat * math.pi / 360));
  final band = (y(_north) - y(_south)) / (2 * math.pi);
  return math.max(1.0, math.log(height / (256 * band)) / math.ln2);
}

/// Every result on a night-time globe: price pins that cluster as you zoom
/// out, and a strip of cards that stays in step with the pins.
class ExploreMap extends ConsumerStatefulWidget {
  const ExploreMap({
    super.key,
    required this.trips,
    this.topInset = 0,
    this.bottomInset = 0,
    this.carousel = true,
  });

  final List<Trip> trips;

  /// Space covered by floating chrome, kept clear when fitting the camera.
  final double topInset;
  final double bottomInset;

  /// A swipeable strip of every result (phones). Without it, only the
  /// selected trip's card shows (tablets, where the list sits alongside).
  final bool carousel;

  /// Height of the trip cards over the map, for laying out controls above them.
  static double cardHeightOf(BuildContext context) => context.windowClass.isCompact ? 132.0 : 148.0;

  @override
  ConsumerState<ExploreMap> createState() => _ExploreMapState();
}

class _ExploreMapState extends ConsumerState<ExploreMap> with SingleTickerProviderStateMixin {
  final _map = MapController();
  late final _camera = CameraAnimator(_map, this);
  PageController? _cards;
  String? _selected;
  bool _ready = false;
  double _minZoom = 2;

  /// Set while the carousel is moved by code, so its page change doesn't
  /// move the camera back.
  bool _syncing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final fraction = context.windowClass.isCompact ? 0.86 : 0.6;
    if (_cards == null || _cards!.viewportFraction != fraction) {
      _cards?.dispose();
      _cards = PageController(viewportFraction: fraction);
    }
  }

  @override
  void didUpdateWidget(ExploreMap old) {
    super.didUpdateWidget(old);
    final before = old.trips.map((t) => t.id).toList();
    final after = widget.trips.map((t) => t.id).toList();
    if (before.join() != after.join()) {
      if (!after.contains(_selected)) _selected = null;
      if (_ready && widget.trips.isNotEmpty) _fit(animated: true);
      if (_cards?.hasClients ?? false) _cards!.jumpToPage(0);
    }
  }

  @override
  void dispose() {
    _camera.dispose();
    _map.dispose();
    _cards?.dispose();
    super.dispose();
  }

  CameraFit _fitFor(List<Trip> trips) {
    final cards = widget.carousel ? ExploreMap.cardHeightOf(context) + Space.md : 0.0;
    return CameraFit.coordinates(
      coordinates: [for (final t in trips) LatLng(t.lat, t.lng)],
      padding: EdgeInsets.fromLTRB(48, widget.topInset + 48, 48, widget.bottomInset + cards + 48),
      maxZoom: 5,
      minZoom: _minZoom,
    );
  }

  void _fit({required bool animated}) {
    final target = _fitFor(widget.trips).fit(_map.camera);
    if (animated) {
      _camera.to(target.center, target.zoom, duration: Motion.of(context).cinematic);
    } else {
      _map.move(target.center, target.zoom);
    }
  }

  Future<void> _select(Trip trip, {required bool fromMap}) async {
    if (_selected != trip.id) Haptics.selection(context);
    setState(() => _selected = trip.id);
    final zoom = _map.camera.zoom < 3.2 ? 3.2 : _map.camera.zoom;
    _camera.to(LatLng(trip.lat, trip.lng), zoom, duration: Motion.of(context).slow);
    final index = widget.trips.indexOf(trip);
    if (fromMap && widget.carousel && index >= 0 && (_cards?.hasClients ?? false)) {
      _syncing = true;
      await _cards!.animateToPage(index, duration: Motion.of(context).slow, curve: Ease.emphasized);
      _syncing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final trips = widget.trips;
    final selected = trips.where((t) => t.id == _selected).firstOrNull;
    final cardHeight = ExploreMap.cardHeightOf(context);

    return Stack(
      children: [
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, constraints) {
              _minZoom = _minZoomFor(constraints.maxHeight);
              return FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: const LatLng(20, 10),
                  initialZoom: _minZoom,
                  initialCameraFit: trips.isEmpty ? null : _fitFor(trips),
                  minZoom: _minZoom,
                  cameraConstraint: const CameraConstraint.containLatitude(_north, _south),
                  maxZoom: 9,
                  backgroundColor: mapBackground(context),
                  onMapReady: () => _ready = true,
                  onTap: (_, _) => setState(() => _selected = null),
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                ),
                children: [
                  ...appTileLayers(context),
                  MarkerClusterLayerWidget(
                    options: MarkerClusterLayerOptions(
                      maxClusterRadius: 84,
                      size: const Size(46, 46),
                      padding: const EdgeInsets.all(60),
                      maxZoom: 9,
                      showPolygon: false,
                      centerMarkerOnClick: false,
                      markers: [
                        for (final trip in trips)
                          Marker(
                            key: ValueKey(trip.id),
                            point: LatLng(trip.lat, trip.lng),
                            width: 88,
                            height: 38,
                            child: _PricePin(trip: trip, selected: trip.id == _selected),
                          ),
                      ],
                      onMarkerTap: (marker) {
                        final id = (marker.key! as ValueKey<String>).value;
                        final trip = trips.firstWhere((t) => t.id == id);
                        _select(trip, fromMap: true);
                      },
                      builder: (context, markers) => _ClusterBubble(count: markers.length),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        // Top corner: the bottom of the map belongs to the cards and the
        // list/map toggle.
        Positioned(top: widget.topInset + Space.sm, right: context.gutter, child: const MapAttribution()),
        if (widget.carousel && trips.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: widget.bottomInset,
            height: cardHeight,
            child: PageView.builder(
              controller: _cards,
              padEnds: false,
              itemCount: trips.length,
              onPageChanged: (i) {
                if (!_syncing) _select(trips[i], fromMap: false);
              },
              itemBuilder: (context, i) => Padding(
                padding: EdgeInsets.only(left: i == 0 ? context.gutter : Space.xs / 2, right: Space.xs / 2),
                child: _MapTripCard(trip: trips[i], selected: trips[i].id == _selected),
              ),
            ),
          ),
        if (!widget.carousel)
          Positioned(
            left: context.gutter,
            right: context.gutter,
            bottom: widget.bottomInset + Space.md,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: AnimatedSwitcher(
                  duration: Motion.of(context).medium,
                  switchInCurve: Ease.emphasized,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.2), end: Offset.zero).animate(animation),
                      child: child,
                    ),
                  ),
                  child: selected == null
                      ? const SizedBox.shrink()
                      : SizedBox(
                          key: ValueKey(selected.id),
                          height: cardHeight,
                          child: _MapTripCard(trip: selected, selected: true),
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PricePin extends ConsumerWidget {
  const _PricePin({required this.trip, required this.selected});

  final Trip trip;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyProvider);
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: '${trip.title}, ${trip.place}, from ${money(trip.priceFrom)}',
      excludeSemantics: true,
      child: Center(
        child: AnimatedScale(
          scale: selected ? 1.12 : 1,
          duration: Motion.of(context).medium,
          curve: Ease.softBack,
          child: AnimatedContainer(
            duration: Motion.of(context).medium,
            curve: Ease.emphasized,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? null : c.bg.withValues(alpha: 0.86),
              gradient: selected ? c.sunset : null,
              borderRadius: BorderRadius.circular(Radii.pill),
              border: Border.all(color: selected ? Colors.transparent : Colors.white.withValues(alpha: 0.22)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Text(
              money.compact(trip.priceFrom),
              style: context.text.labelLarge!
                  .copyWith(fontSize: 13, color: selected ? context.scheme.onPrimary : Colors.white)
                  .tabular,
            ),
          ),
        ),
      ),
    );
  }
}

class _ClusterBubble extends StatelessWidget {
  const _ClusterBubble({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$count trips here. Zooms in.',
      excludeSemantics: true,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: context.colors.sunset,
          border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 2),
          boxShadow: [BoxShadow(color: Brand.amber.withValues(alpha: 0.45), blurRadius: 18, spreadRadius: 1)],
        ),
        child: Text(
          '$count',
          style: context.text.titleSmall!.copyWith(
            color: context.scheme.onPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// A compact horizontal card: photo on the left, the essentials on the right.
class _MapTripCard extends StatelessWidget {
  const _MapTripCard({required this.trip, required this.selected});

  final Trip trip;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tag = tripHeroTag(trip.id, _heroScope);
    return Pressable(
      onTap: () => openTrip(context, trip.id, heroTag: tag),
      borderRadius: BorderRadius.circular(Radii.md),
      semanticLabel: '${trip.title}, ${trip.place}. ${trip.durationDays} days. Opens the trip.',
      child: Glass(
        borderRadius: BorderRadius.circular(Radii.md),
        tint: c.bg.withValues(alpha: 0.82),
        padding: const EdgeInsets.all(Space.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Hero(
                tag: tag,
                flightShuttleBuilder: tripHeroShuttle,
                child: ClipRRect(borderRadius: BorderRadius.circular(Radii.sm), child: Photo(trip.hero)),
              ),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      // Length first: the place is what gives way on narrow cards.
                      '${trip.durationDays} days · ${trip.place}'.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelSmall!.eyebrow.copyWith(color: c.textMid, fontSize: 10),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      trip.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.headlineSmall!.copyWith(height: 1.05),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        RatingLabel(rating: trip.rating),
                        const Spacer(),
                        PriceFrom(trip.priceFrom),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: Space.xs),
            Icon(AppIcons.caretRight, size: 16, color: selected ? c.accent : c.textLow),
            const SizedBox(width: 2),
          ],
        ),
      ),
    );
  }
}
