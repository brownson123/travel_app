import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';

const _gibs = 'https://gibs.earthdata.nasa.gov/wmts/epsg3857/best';

/// The map's tile layers, bottom to top: NASA's Earth at night in dark mode
/// (city lights against a black planet), Blue Marble shaded relief in light
/// mode, then coastlines and place names. NASA imagery is public domain and
/// needs no API key. Spread into a [FlutterMap]'s children.
List<Widget> appTileLayers(BuildContext context) {
  final reduced = Motion.of(context).reduced;
  final display = reduced
      ? const TileDisplay.instantaneous()
      : const TileDisplay.fadeIn(duration: Duration(milliseconds: 220));
  const agent = 'com.brownson.elsewhere';
  return [
    TileLayer(
      urlTemplate: context.isDark
          ? '$_gibs/VIIRS_Black_Marble/default/2016-01-01/GoogleMapsCompatible_Level8/{z}/{y}/{x}.png'
          : '$_gibs/BlueMarble_ShadedRelief_Bathymetry/default/GoogleMapsCompatible_Level8/{z}/{y}/{x}.jpeg',
      maxNativeZoom: 8,
      userAgentPackageName: agent,
      tileDisplay: display,
    ),
    TileLayer(
      urlTemplate: '$_gibs/Coastlines_15m/default/GoogleMapsCompatible_Level13/{z}/{y}/{x}.png',
      maxNativeZoom: 13,
      userAgentPackageName: agent,
      tileDisplay: display,
    ),
    TileLayer(
      urlTemplate: '$_gibs/Reference_Labels_15m/default/GoogleMapsCompatible_Level13/{z}/{y}/{x}.png',
      maxNativeZoom: 13,
      userAgentPackageName: agent,
      tileDisplay: display,
    ),
  ];
}

/// The ocean colour of the basemap, shown behind tiles while they load.
Color mapBackground(BuildContext context) =>
    context.isDark ? const Color(0xFF02040A) : const Color(0xFF0B2A4A);

/// Credit for the imagery and labels. flutter_map's own attribution widgets
/// depend on the legacy Material library, so the app draws its own.
class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  static final _gibsPage = Uri.parse('https://www.earthdata.nasa.gov/engage/open-data-services-software/earthdata-developer-portal/gibs-api');

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      label: 'Imagery from NASA GIBS, labels from OpenStreetMap contributors. Opens the data source.',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => launchUrl(_gibsPage, mode: LaunchMode.externalApplication),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(Radii.pill),
          ),
          child: Text(
            'NASA GIBS · © OpenStreetMap contributors',
            style: context.text.labelSmall!.copyWith(
              fontSize: 9.5,
              color: Colors.white.withValues(alpha: 0.8),
              letterSpacing: 0.1,
            ),
          ),
        ),
      ),
    );
  }
}

/// A map pin: a solid dot with a ring that pulses outward, like a live
/// location. Static when the user has asked for reduced motion.
class MapPin extends StatefulWidget {
  const MapPin({super.key, this.color, this.size = 16, this.pulse = true});

  final Color? color;
  final double size;
  final bool pulse;

  @override
  State<MapPin> createState() => _MapPinState();
}

class _MapPinState extends State<MapPin> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = widget.pulse && !Motion.of(context).reduced;
    if (animate && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!animate) {
      _pulse
        ..stop()
        ..value = 0.35;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.colors.accent;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _PinPainter(progress: _pulse, color: color, dot: widget.size),
        size: Size.square(widget.size * 3.4),
      ),
    );
  }
}

class _PinPainter extends CustomPainter {
  _PinPainter({required this.progress, required this.color, required this.dot}) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;
  final double dot;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final t = Curves.easeOutCubic.transform(progress.value);
    final maxRing = size.shortestSide / 2;
    canvas.drawCircle(
      center,
      dot / 2 + (maxRing - dot / 2) * t,
      Paint()..color = color.withValues(alpha: 0.38 * (1 - t)),
    );
    canvas.drawCircle(center, dot / 2 + 3, Paint()..color = Colors.white);
    canvas.drawCircle(center, dot / 2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PinPainter old) => old.color != color || old.dot != dot;
}

/// Moves a [MapController] smoothly instead of jumping. Owned by a [State]
/// that disposes it.
class CameraAnimator {
  CameraAnimator(this.map, TickerProvider vsync) : _controller = AnimationController(vsync: vsync);

  final MapController map;
  final AnimationController _controller;
  VoidCallback? _listener;

  Future<void> to(LatLng center, double zoom, {Duration duration = Dur.cinematic}) async {
    _controller.stop();
    if (_listener != null) _controller.removeListener(_listener!);
    if (duration == Duration.zero) {
      map.move(center, zoom);
      return;
    }
    final start = map.camera;
    final lat = Tween(begin: start.center.latitude, end: center.latitude);
    final lng = Tween(begin: start.center.longitude, end: center.longitude);
    final z = Tween(begin: start.zoom, end: zoom);
    final curve = CurvedAnimation(parent: _controller, curve: Ease.emphasized);
    _listener = () => map.move(LatLng(lat.evaluate(curve), lng.evaluate(curve)), z.evaluate(curve));
    _controller
      ..duration = duration
      ..addListener(_listener!);
    try {
      await _controller.forward(from: 0).orCancel;
    } on TickerCanceled {
      // Interrupted by a newer move or by disposal.
    }
  }

  void dispose() => _controller.dispose();
}

/// Opens the place in the platform's maps app: Apple Maps on iOS, whatever
/// handles `geo:` on Android, Google Maps on the web or as a fallback.
Future<void> openInMaps({required double lat, required double lng, required String label}) async {
  final q = Uri.encodeComponent(label);
  final google = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
  Uri? native;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    native = Uri.parse('https://maps.apple.com/?ll=$lat,$lng&q=$q');
  } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    native = Uri.parse('geo:$lat,$lng?q=$lat,$lng($q)');
  }
  if (native != null) {
    try {
      if (await launchUrl(native, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // No app handles it; fall through to the web.
    }
  }
  await launchUrl(google, mode: LaunchMode.externalApplication);
}

/// "35.01° N, 135.77° E".
String formatCoordinates(double lat, double lng) {
  final ns = lat >= 0 ? 'N' : 'S';
  final ew = lng >= 0 ? 'E' : 'W';
  return '${lat.abs().toStringAsFixed(2)}° $ns, ${lng.abs().toStringAsFixed(2)}° $ew';
}
