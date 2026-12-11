import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/design/phosphor.dart';

import '../../../core/design/icons.dart';
import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/platform/adaptive.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/map.dart';
import '../../../core/widgets/pressable.dart';
import '../../../data/models/trip.dart';

const _previewZoom = 4.6;
const _pageZoom = 6.0;

/// A still map of where the trip goes. Tapping it opens a full-screen map
/// that the preview grows into.
class TripMapPreview extends StatelessWidget {
  const TripMapPreview({super.key, required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final tag = 'map-${trip.id}';
    final preview = _StillMap(trip: trip);
    return Pressable(
      onTap: () {
        Haptics.tap(context);
        Navigator.of(context).push(_MapRoute(TripMapPage(trip: trip, heroTag: tag, preview: preview)));
      },
      borderRadius: Radii.cardRadius,
      semanticLabel: 'Map of ${trip.place}, ${trip.country}. Opens a full-screen map.',
      child: AspectRatio(
        aspectRatio: context.windowClass.isCompact ? 4 / 3 : 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Hero(
              tag: tag,
              flightShuttleBuilder: (_, animation, _, _, _) => _ShuttleMap(animation: animation, child: preview),
              child: ClipRRect(borderRadius: Radii.cardRadius, child: preview),
            ),
            Positioned(left: Space.sm, bottom: Space.sm, child: _CoordinatesChip(trip: trip)),
            const Positioned(right: Space.sm, bottom: Space.sm, child: _ExpandHint()),
            const Positioned(top: Space.xs, right: Space.xs, child: MapAttribution()),
          ],
        ),
      ),
    );
  }
}

/// The preview map: no gestures, so it never fights the page's scroll.
class _StillMap extends StatelessWidget {
  const _StillMap({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(trip.lat, trip.lng);
    return IgnorePointer(
      child: FlutterMap(
        options: MapOptions(
          initialCenter: point,
          initialZoom: _previewZoom,
          backgroundColor: mapBackground(context),
          interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
        ),
        children: [
          ...appTileLayers(context),
          MarkerLayer(markers: [
            Marker(point: point, width: 60, height: 60, child: const MapPin(size: 14)),
          ]),
        ],
      ),
    );
  }
}

/// Rounds the corners away as the map grows to full screen (and back).
class _ShuttleMap extends StatelessWidget {
  const _ShuttleMap({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: animation, curve: Ease.emphasized);
    return AnimatedBuilder(
      animation: curve,
      builder: (context, child) => ClipRRect(
        borderRadius: BorderRadius.circular(Radii.lg * (1 - curve.value)),
        child: child,
      ),
      child: child,
    );
  }
}

class _CoordinatesChip extends StatelessWidget {
  const _CoordinatesChip({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Glass(
      borderRadius: BorderRadius.circular(Radii.sm),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(trip.place, style: context.text.titleSmall),
          const SizedBox(height: 2),
          Text(
            formatCoordinates(trip.lat, trip.lng),
            style: context.text.labelSmall!.monoStyle.copyWith(color: c.textMid),
          ),
        ],
      ),
    );
  }
}

class _ExpandHint extends StatelessWidget {
  const _ExpandHint();

  @override
  Widget build(BuildContext context) {
    return Glass(
      padding: const EdgeInsets.all(10),
      child: Icon(PhosphorIconsRegular.arrowsOut, size: 18, color: context.colors.textHigh),
    );
  }
}

/// Fades the page's chrome in while the map flies to full screen.
class _MapRoute extends PageRouteBuilder<void> {
  _MapRoute(Widget page)
      : super(
          transitionDuration: Dur.slow,
          reverseTransitionDuration: Dur.medium,
          pageBuilder: (_, _, _) => page,
          transitionsBuilder: (context, animation, _, child) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: const Interval(0.2, 1, curve: Curves.easeOut)),
            child: child,
          ),
        );
}

/// A full-screen, pannable map of the trip with a way out to the platform's
/// maps app.
class TripMapPage extends StatefulWidget {
  const TripMapPage({super.key, required this.trip, required this.heroTag, required this.preview});

  final Trip trip;
  final String heroTag;

  /// The preview's map, reused for the flight so only one live map exists.
  final Widget preview;

  @override
  State<TripMapPage> createState() => _TripMapPageState();
}

class _TripMapPageState extends State<TripMapPage> with SingleTickerProviderStateMixin {
  final _map = MapController();
  late final _camera = CameraAnimator(_map, this);

  LatLng get _point => LatLng(widget.trip.lat, widget.trip.lng);

  @override
  void dispose() {
    _camera.dispose();
    _map.dispose();
    super.dispose();
  }

  void _recenter() {
    Haptics.tap(context);
    _camera.to(_point, _pageZoom, duration: Motion.of(context).slow);
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final padding = MediaQuery.paddingOf(context);
    final gutter = context.gutter;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: context.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: mapBackground(context),
        body: Stack(
          children: [
            Positioned.fill(
              child: Hero(
                tag: widget.heroTag,
                flightShuttleBuilder: (_, animation, _, _, _) =>
                    _ShuttleMap(animation: animation, child: widget.preview),
                child: FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: _point,
                    initialZoom: _pageZoom,
                    minZoom: 2,
                    maxZoom: 10,
                    backgroundColor: mapBackground(context),
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                  ),
                  children: [
                    ...appTileLayers(context),
                    MarkerLayer(markers: [
                      Marker(point: _point, width: 72, height: 72, child: const MapPin(size: 18)),
                    ]),
                  ],
                ),
              ),
            ),
            Positioned(
              top: padding.top + Space.xs,
              left: gutter - 4,
              right: gutter - 4,
              child: Row(
                children: [
                  GlassIconButton(
                    icon: context.isCupertino ? AppIcons.close : AppIcons.backAndroid,
                    tooltip: context.isCupertino ? 'Close map' : 'Back',
                    onPhoto: false,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const Spacer(),
                  GlassIconButton(
                    icon: AppIcons.crosshair,
                    tooltip: 'Recentre on ${trip.place}',
                    onPhoto: false,
                    onPressed: _recenter,
                  ),
                ],
              ),
            ),
            Positioned(
              left: gutter,
              right: gutter,
              bottom: padding.bottom + Space.md,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const MapAttribution(),
                      const SizedBox(height: Space.xs),
                      Glass(
                        borderRadius: BorderRadius.circular(Radii.md),
                        padding: const EdgeInsets.all(Space.md),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    trip.place,
                                    style: context.text.headlineSmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${trip.country} · ${formatCoordinates(trip.lat, trip.lng)}',
                                    style: context.text.bodySmall!.copyWith(color: context.colors.textMid),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: Space.sm),
                            PillButton(
                              label: 'Open in Maps',
                              icon: AppIcons.arrowUpRight,
                              onPressed: () => openInMaps(
                                lat: trip.lat,
                                lng: trip.lng,
                                label: '${trip.place}, ${trip.country}',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
