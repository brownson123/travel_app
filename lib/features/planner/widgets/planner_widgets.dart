import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';
import '../../../core/platform/adaptive.dart';
import '../../../core/widgets/pressable.dart';
import '../../../data/models/plan.dart';

/// How a choice chip reads: off, picked by the traveller, or heard in what
/// they typed (outlined, so it's clear the app filled it in).
enum ChipState { off, picked, heard }

/// A pill for the planner's refine rows.
class PlanChip extends StatelessWidget {
  const PlanChip({super.key, required this.label, required this.state, required this.onTap, this.icon});

  final String label;
  final ChipState state;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = Motion.of(context);
    final picked = state == ChipState.picked;
    final heard = state == ChipState.heard;
    final fg = picked ? context.scheme.onPrimary : (heard ? c.accent : c.textHigh);

    return Semantics(
      selected: state != ChipState.off,
      hint: heard ? 'Heard in your request' : null,
      child: Pressable(
        onTap: () {
          Haptics.selection(context);
          onTap();
        },
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: motion.quick,
          curve: Ease.emphasizedDecelerate,
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: picked ? c.accent : (heard ? c.accent.withValues(alpha: 0.12) : c.surface1),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: picked
                  ? c.accent
                  : (heard ? c.accent.withValues(alpha: 0.7) : context.scheme.outlineVariant),
              width: heard ? 1.2 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 17, color: picked ? fg : c.accent),
                const SizedBox(width: 7),
              ],
              Text(
                label,
                style: context.text.labelLarge!.copyWith(
                  fontSize: 14,
                  color: fg,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "92% match" as a ring that fills when it first appears.
class MatchRing extends StatelessWidget {
  const MatchRing({super.key, required this.match, this.size = 64, this.onPhoto = false});

  final int match;
  final double size;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = Motion.of(context);
    final fg = onPhoto ? Colors.white : c.textHigh;
    final track = onPhoto ? Colors.white.withValues(alpha: 0.22) : c.surface3;

    return Semantics(
      label: '$match percent match',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: motion.reduced ? match / 100 : 0, end: match / 100),
        duration: motion(const Duration(milliseconds: 1100)),
        curve: Ease.emphasizedDecelerate,
        builder: (context, t, _) => CustomPaint(
          painter: _RingPainter(progress: t, track: track, stroke: size * 0.085),
          child: SizedBox.square(
            dimension: size,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${(t * 100).round()}',
                    style: context.text.titleLarge!
                        .copyWith(color: fg, fontSize: size * 0.32, height: 1, fontWeight: FontWeight.w600)
                        .tabular,
                  ),
                  if (size >= 56)
                    Text(
                      '% match',
                      style: context.text.labelSmall!.copyWith(
                        color: fg.withValues(alpha: 0.7),
                        fontSize: size * 0.13,
                        height: 1.2,
                      ),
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

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.track, required this.stroke});

  final double progress;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    canvas.drawArc(
      arc,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (progress <= 0) return;
    final sweep = math.pi * 2 * progress.clamp(0.0, 1.0);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        colors: const [Brand.amber, Brand.terracotta, Brand.amber],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(arc, -math.pi / 2, sweep, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.track != track || old.stroke != stroke;
}

/// Slow-moving light behind the planner's header: three soft blooms in the
/// brand colours drifting on their own loops. Still when motion is reduced.
class PlannerGlow extends StatefulWidget {
  const PlannerGlow({super.key, this.strength = 1});

  final double strength;

  @override
  State<PlannerGlow> createState() => _PlannerGlowState();
}

class _PlannerGlowState extends State<PlannerGlow> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.of(context).reduced) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final alpha = (context.isDark ? 0.34 : 0.2) * widget.strength;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _GlowPainter(animation: _controller, alpha: alpha),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _GlowPainter extends CustomPainter {
  _GlowPainter({required this.animation, required this.alpha}) : super(repaint: animation);

  final Animation<double> animation;
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value * math.pi * 2;
    final r = size.shortestSide;
    final blooms = [
      (Brand.amber, Offset(0.18 + 0.1 * math.sin(t), 0.22 + 0.08 * math.cos(t * 2)), 0.9),
      (Brand.terracotta, Offset(0.82 + 0.08 * math.cos(t), 0.12 + 0.1 * math.sin(t)), 0.75),
      (Brand.lagoon, Offset(0.62 + 0.12 * math.sin(t + 2), 0.62 + 0.08 * math.cos(t + 1)), 0.7),
    ];
    for (final (color, centre, scale) in blooms) {
      final c = Offset(centre.dx * size.width, centre.dy * size.height);
      canvas.drawCircle(
        c,
        r * scale,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r * scale)),
      );
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) => old.alpha != alpha;
}

/// The day-by-day sketch: day labels down the left, a thread of dots and
/// lines through the middle, the plan on the right.
class DayTimeline extends StatelessWidget {
  const DayTimeline({super.key, required this.days});

  final List<PlanDay> days;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, day) in days.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 74,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          day.endDay != null && day.endDay! > day.day ? 'DAYS' : 'DAY',
                          style: context.text.labelSmall!.eyebrow.copyWith(color: c.textLow),
                        ),
                        Text(
                          day.endDay != null && day.endDay! > day.day
                              ? '${day.day}–${day.endDay}'
                              : '${day.day}',
                          // Sans, not the serif: its 1s read as ls at this size.
                          style: context.text.titleLarge!
                              .copyWith(fontWeight: FontWeight.w600, height: 1.15)
                              .tabular,
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: 28,
                  child: CustomPaint(
                    painter: _ThreadPainter(
                      first: i == 0,
                      last: i == days.length - 1,
                      dot: c.accent,
                      line: context.scheme.outlineVariant,
                      halo: c.bg,
                    ),
                  ),
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: i == days.length - 1 ? 0 : Space.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          day.title,
                          style: context.text.titleMedium!.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          day.detail,
                          style: context.text.bodyMedium!.copyWith(color: c.textMid, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ).entrance(context, index: i),
      ],
    );
  }
}

class _ThreadPainter extends CustomPainter {
  _ThreadPainter({
    required this.first,
    required this.last,
    required this.dot,
    required this.line,
    required this.halo,
  });

  final bool first;
  final bool last;
  final Color dot;
  final Color line;
  final Color halo;

  @override
  void paint(Canvas canvas, Size size) {
    const y = 12.0;
    final x = size.width / 2;
    final stroke = Paint()
      ..color = line
      ..strokeWidth = 1.5;
    if (!first) canvas.drawLine(Offset(x, 0), Offset(x, y), stroke);
    if (!last) canvas.drawLine(Offset(x, y), Offset(x, size.height), stroke);
    canvas.drawCircle(Offset(x, y), 7, Paint()..color = halo);
    canvas.drawCircle(Offset(x, y), 5, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_ThreadPainter old) =>
      old.first != first || old.last != last || old.dot != dot || old.line != line || old.halo != halo;
}
