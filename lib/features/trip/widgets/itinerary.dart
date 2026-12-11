import 'package:material_ui/material_ui.dart';

import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';
import '../../../data/models/trip.dart';

/// The route, chapter by chapter, on a vertical rail. The rail fills with the
/// sunset gradient as each chapter crosses the reading line, so scrolling
/// feels like travelling the route.
class ItineraryTimeline extends StatelessWidget {
  const ItineraryTimeline({super.key, required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final chapters = trip.itinerary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < chapters.length; i++)
          _ChapterRow(chapter: chapters[i], number: i + 1, isLast: i == chapters.length - 1),
      ],
    );
  }
}

class _ChapterRow extends StatefulWidget {
  const _ChapterRow({required this.chapter, required this.number, required this.isLast});

  final ItineraryChapter chapter;
  final int number;
  final bool isLast;

  @override
  State<_ChapterRow> createState() => _ChapterRowState();
}

class _ChapterRowState extends State<_ChapterRow> {
  /// 0 before the chapter reaches the reading line, 1 once it has passed.
  final _progress = ValueNotifier<double>(0);
  ScrollPosition? _position;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _position) {
      _position?.removeListener(_update);
      _position = position?..addListener(_update);
      WidgetsBinding.instance.addPostFrameCallback((_) => _update());
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_update);
    _progress.dispose();
    super.dispose();
  }

  void _update() {
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    final viewport = Scrollable.maybeOf(context)?.context.findRenderObject() as RenderBox?;
    if (box == null || viewport == null || !box.attached || !box.hasSize || !viewport.hasSize) return;
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final readingLine = viewport.size.height * 0.62;
    _progress.value = ((readingLine - top) / box.size.height).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final chapter = widget.chapter;
    return Semantics(
      container: true,
      label: 'Chapter ${widget.number}, ${chapter.days}',
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 36,
              child: CustomPaint(
                painter: _RailPainter(
                  progress: _progress,
                  track: c.surface3,
                  node: c.bg,
                  idle: c.textLow,
                  isLast: widget.isLast,
                ),
              ),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: widget.isLast ? 0 : Space.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 2),
                    Text(chapter.days.toUpperCase(), style: context.text.labelSmall!.eyebrow.copyWith(color: c.accent)),
                    const SizedBox(height: 6),
                    Text(chapter.title, style: context.text.headlineSmall),
                    const SizedBox(height: Space.xs),
                    Text(chapter.body, style: context.text.bodyMedium!.copyWith(color: c.textMid, height: 1.55)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RailPainter extends CustomPainter {
  _RailPainter({
    required this.progress,
    required this.track,
    required this.node,
    required this.idle,
    required this.isLast,
  }) : super(repaint: progress);

  final ValueNotifier<double> progress;
  final Color track;
  final Color node;
  final Color idle;
  final bool isLast;

  static const _nodeY = 12.0;
  static const _nodeRadius = 7.0;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final t = progress.value;
    final lit = t > 0;

    if (!isLast) {
      final top = _nodeY + _nodeRadius + 4;
      final bottom = size.height + _nodeY - _nodeRadius - 4;
      final line = Paint()
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(x, top), Offset(x, bottom), line..color = track);
      if (lit) {
        final end = top + (bottom - top) * t;
        line.shader = Brand.sunset.createShader(Rect.fromLTRB(x - 1, top, x + 1, bottom));
        canvas.drawLine(Offset(x, top), Offset(x, end), line);
      }
    }

    final center = Offset(x, _nodeY);
    if (lit) {
      canvas.drawCircle(center, _nodeRadius + 5, Paint()..color = Brand.amber.withValues(alpha: 0.18 * t.clamp(0, 1)));
      canvas.drawCircle(
        center,
        _nodeRadius,
        Paint()..shader = Brand.sunset.createShader(Rect.fromCircle(center: center, radius: _nodeRadius)),
      );
    } else {
      canvas.drawCircle(center, _nodeRadius, Paint()..color = node);
      canvas.drawCircle(
        center,
        _nodeRadius - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = idle,
      );
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.track != track || old.node != node || old.idle != idle || old.isLast != isLast;
}
