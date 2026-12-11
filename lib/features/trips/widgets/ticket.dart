import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/design/icons.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/photo.dart';
import '../../../data/models/booking.dart';
import '../../../data/models/trip.dart';

/// The trip pass: a paper ticket with the photo, "ELS → HND", the details,
/// a perforation and a stub with the booking code and a QR code. It's paper
/// in both themes, because it's meant to read as an object, not as UI.
class TripTicket extends StatelessWidget {
  const TripTicket({
    super.key,
    required this.booking,
    required this.trip,
    required this.tierName,
    this.shine,
  });

  final Booking booking;
  final Trip trip;
  final String tierName;

  /// 0 → 1 sweeps a gloss highlight across the ticket.
  final Animation<double>? shine;

  static const _paper = Brand.paper1;
  static const _ink = Brand.ink;
  static const _inkSoft = Brand.inkSoft;
  static const _inkFaint = Brand.inkFaint;
  static const _stubHeight = 132.0;
  static const _notch = 13.0;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final travellers = [
      plural(booking.adults, 'adult'),
      if (booking.children > 0) plural(booking.children, 'child', 'children'),
    ].join(', ');

    TextStyle label() => text.labelSmall!.eyebrow.copyWith(color: _inkFaint, fontSize: 10);
    TextStyle value() => text.titleMedium!.copyWith(color: _ink);

    Widget field(String name, String content, {bool mono = false}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name.toUpperCase(), style: label()),
        const SizedBox(height: 3),
        Text(
          content,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: mono ? value().monoStyle.copyWith(fontSize: 15) : value(),
        ),
      ],
    );

    Widget row(Widget a, Widget b) => Padding(
      padding: const EdgeInsets.only(bottom: Space.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: a),
          const SizedBox(width: Space.md),
          Expanded(child: b),
        ],
      ),
    );

    final ticket = ClipPath(
      clipper: const _TicketClipper(stubHeight: _stubHeight, notch: _notch, radius: Radii.lg),
      child: ColoredBox(
        color: _paper,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The photo band.
                SizedBox(
                  height: 132,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Photo(trip.hero),
                      const Scrim(top: 0.35, bottom: 0.85, bottomStart: 0.2),
                      Positioned(
                        left: Space.lg,
                        top: Space.md,
                        child: Text(
                          'ELSEWHERE · TRIP PASS',
                          style: label().copyWith(color: Colors.white.withValues(alpha: 0.9)),
                        ),
                      ),
                      Positioned(
                        left: Space.lg,
                        right: Space.lg,
                        bottom: Space.md,
                        child: Text(
                          trip.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.headlineMedium!.copyWith(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Space.lg, Space.lg, Space.lg, Space.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Route(
                        to: trip.airport,
                        toCaption: trip.place,
                        label: label(),
                        code: text.displaySmall!.copyWith(color: _ink, height: 1),
                      ),
                      const SizedBox(height: Space.lg),
                      row(
                        field('Passenger', booking.leadName.isEmpty ? 'Lead traveller' : booking.leadName),
                        field('Travellers', travellers),
                      ),
                      row(field('Depart', Dates.day(booking.start)), field('Return', Dates.day(booking.end))),
                      row(field('Seat', booking.seat ?? '—', mono: true), field('Rooms', tierName)),
                    ],
                  ),
                ),
                const _Perforation(color: _inkFaint, inset: _notch + 6),
                SizedBox(
                  height: _stubHeight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.lg, Space.md),
                    child: Row(
                      children: [
                        QrImageView(
                          data: 'elsewhere://booking/${booking.reference}',
                          size: 104,
                          padding: const EdgeInsets.all(6),
                          semanticsLabel: 'QR code for booking ${booking.reference}',
                          eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: _ink),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(width: Space.md),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('BOOKING', style: label()),
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  booking.reference,
                                  style: text.headlineSmall!.monoStyle.copyWith(
                                    color: _ink,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text('Show this at check-in', style: text.bodySmall!.copyWith(color: _inkSoft)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (booking.isCancelled) const Positioned.fill(child: _CancelledStamp()),
            if (shine != null) Positioned.fill(child: _Shine(animation: shine!)),
          ],
        ),
      ),
    );

    return Semantics(
      container: true,
      label:
          'Trip pass. ${trip.title}, ${trip.place}. ${Dates.range(booking.start, booking.end)}. '
          '$travellers. Booking ${booking.reference}${booking.isCancelled ? '. Cancelled' : ''}.',
      child: CustomPaint(
        painter: const _TicketShadow(stubHeight: _stubHeight, notch: _notch, radius: Radii.lg),
        child: ExcludeSemantics(child: ticket),
      ),
    );
  }
}

/// "ELS ──✈── HND": Elsewhere as the point of departure.
class _Route extends StatelessWidget {
  const _Route({required this.to, required this.toCaption, required this.label, required this.code});

  final String to;
  final String toCaption;
  final TextStyle label;
  final TextStyle code;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ELS', style: code),
            const SizedBox(height: 4),
            Text('HERE', style: label),
          ],
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, 26),
            child: Row(
              children: [
                const Expanded(child: _Dashes(color: Brand.inkFaint)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  // The tilted plane points up and right; level it out.
                  child: Transform.rotate(
                    angle: math.pi / 4,
                    child: const Icon(AppIcons.plane, size: 18, color: Brand.copper),
                  ),
                ),
                const Expanded(child: _Dashes(color: Brand.inkFaint)),
              ],
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(to, style: code),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(
                toCaption.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: label,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Dashes extends StatelessWidget {
  const _Dashes({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.fromHeight(2),
    painter: _DashPainter(color: color, dash: 4, gap: 4),
  );
}

/// The dashed tear line between the ticket and its stub.
class _Perforation extends StatelessWidget {
  const _Perforation({required this.color, required this.inset});

  final Color color;
  final double inset;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: inset),
    child: CustomPaint(
      size: const Size.fromHeight(2),
      painter: _DashPainter(color: color, dash: 6, gap: 5),
    ),
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter({required this.color, required this.dash, required this.gap});

  final Color color;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.6)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + dash, size.width), y), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color || old.dash != dash || old.gap != gap;
}

/// A rounded ticket with a half-circle bitten out of each side at the tear
/// line, [stubHeight] up from the bottom.
class _TicketClipper extends CustomClipper<Path> {
  const _TicketClipper({required this.stubHeight, required this.notch, required this.radius});

  final double stubHeight;
  final double notch;
  final double radius;

  @override
  Path getClip(Size size) {
    final y = size.height - stubHeight;
    final body = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    final bites = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, y), radius: notch))
      ..addOval(Rect.fromCircle(center: Offset(size.width, y), radius: notch));
    return Path.combine(PathOperation.difference, body, bites);
  }

  @override
  bool shouldReclip(_TicketClipper old) =>
      old.stubHeight != stubHeight || old.notch != notch || old.radius != radius;
}

/// The ticket's drop shadow. It falls mostly below the ticket, as if lit from
/// above, and is wiped out of the two notches so they read as holes on a
/// light page instead of grey half-moons.
class _TicketShadow extends CustomPainter {
  const _TicketShadow({required this.stubHeight, required this.notch, required this.radius});

  final double stubHeight;
  final double notch;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.saveLayer(box.inflate(96), Paint());
    canvas.drawRRect(
      RRect.fromRectAndRadius(box.deflate(14).shift(const Offset(0, 24)), Radius.circular(radius)),
      Paint()
        ..color = const Color(0x57000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );
    final y = size.height - stubHeight;
    final wipe = Paint()
      ..blendMode = BlendMode.dstOut
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas
      ..drawCircle(Offset(0, y), notch + 4, wipe)
      ..drawCircle(Offset(size.width, y), notch + 4, wipe)
      ..restore();
  }

  @override
  bool shouldRepaint(_TicketShadow old) =>
      old.stubHeight != stubHeight || old.notch != notch || old.radius != radius;
}

class _CancelledStamp extends StatelessWidget {
  const _CancelledStamp();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ColoredBox(
        color: Brand.paper1.withValues(alpha: 0.45),
        child: Center(
          child: Transform.rotate(
            angle: -0.22,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              decoration: BoxDecoration(
                border: Border.all(color: Brand.brick, width: 3),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'CANCELLED',
                style: Theme.of(context).textTheme.headlineMedium!.monoStyle.copyWith(
                  color: Brand.brick,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 4,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A diagonal band of light that sweeps across once.
class _Shine extends StatelessWidget {
  const _Shine({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final t = animation.value;
          if (t <= 0 || t >= 1) return const SizedBox.expand();
          return LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              return Transform.translate(
                offset: Offset(-w + 2 * w * t, 0),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(-1, -0.4),
                      end: Alignment(1, 0.4),
                      colors: [Color(0x00FFFFFF), Color(0x66FFFFFF), Color(0x00FFFFFF)],
                      stops: [0.3, 0.5, 0.7],
                    ),
                  ),
                  child: SizedBox.expand(),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
