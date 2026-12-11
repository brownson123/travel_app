import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/typography.dart';

/// The Elsewhere mark: a low sun on a horizon, with its reflection
/// breaking into two lines on the water. Drawn in code so it is crisp at any
/// size and can animate (the sun rises on the splash and sign-in screens).
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 48, this.sunrise = 1, this.plain = false});

  final double size;

  /// 0 = sun below the horizon, 1 = resting position.
  final double sunrise;

  /// Draw only the white glyph, without the gradient tile.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Elsewhere',
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _MarkPainter(sunrise: sunrise, plain: plain)),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.sunrise, required this.plain});

  final double sunrise;
  final bool plain;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final tile = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(s * 0.28));
    if (!plain) {
      canvas.drawRRect(
        tile,
        Paint()..shader = Brand.sunset.createShader(Offset.zero & size),
      );
    }
    canvas.save();
    canvas.clipRRect(tile);

    final white = Paint()..color = Colors.white;
    final horizon = s * 0.6;
    final radius = s * 0.2;
    final sunY = horizon + radius * 1.1 - (radius * 1.1 + radius * 0.25) * sunrise.clamp(0, 1);

    // Sun, clipped at the horizon.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, s, horizon - s * 0.035));
    canvas.drawCircle(Offset(s / 2, sunY), radius, white);
    canvas.restore();

    // Horizon and reflections.
    final stroke = s * 0.07;
    final line = Paint()
      ..color = Colors.white
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(s * 0.22, horizon), Offset(s * 0.78, horizon), line);
    canvas.drawLine(
      Offset(s * 0.34, horizon + s * 0.13),
      Offset(s * 0.66, horizon + s * 0.13),
      line..color = Colors.white.withValues(alpha: 0.85),
    );
    canvas.drawLine(
      Offset(s * 0.43, horizon + s * 0.245),
      Offset(s * 0.57, horizon + s * 0.245),
      line..color = Colors.white.withValues(alpha: 0.7),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.sunrise != sunrise || old.plain != plain;
}

/// "Elsewhere" set in Instrument Serif, with the mark.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 28, this.color, this.showMark = true});

  final double size;
  final Color? color;
  final bool showMark;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? context.colors.textHigh;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showMark) ...[
          BrandMark(size: size * 1.05),
          SizedBox(width: size * 0.32),
        ],
        Text(
          'Elsewhere',
          style: TextStyle(
            fontFamily: AppType.serif,
            fontSize: size,
            height: 1,
            letterSpacing: -0.4,
            color: fg,
          ),
        ),
      ],
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.initials, this.size = 40});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [context.colors.lagoon, context.colors.accent],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.2),
      ),
      child: Text(
        initials,
        style: TextStyle(
          fontFamily: AppType.sans,
          fontWeight: FontWeight.w600,
          fontSize: size * 0.38,
          color: Colors.white,
          height: 1,
        ),
      ),
    );
  }
}
