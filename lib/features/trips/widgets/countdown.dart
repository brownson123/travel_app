import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';

/// Days, hours and minutes until [start], ticking over once a minute. Each
/// digit group rolls up as it changes. During the trip it says so; after
/// [end] it says the trip is done.
class Countdown extends StatefulWidget {
  const Countdown({
    super.key,
    required this.start,
    required this.end,
    this.large = false,
    this.onPhoto = false,
  });

  final DateTime start;
  final DateTime end;
  final bool large;

  /// White text, for use over a photo.
  final bool onPhoto;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    // Tick on the minute boundary, then every minute.
    final first = Duration(seconds: 60 - _now.second);
    _timer = Timer(first, () {
      _tick();
      _timer = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
    });
  }

  void _tick() {
    if (mounted) setState(() => _now = DateTime.now());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = widget.onPhoto ? Colors.white : c.textHigh;
    final mid = widget.onPhoto ? Colors.white.withValues(alpha: 0.78) : c.textMid;
    final number = (widget.large ? context.text.displayMedium : context.text.headlineLarge)!
        .copyWith(color: fg, height: 1)
        .tabular;
    final unit = context.text.labelMedium!.copyWith(color: mid);

    final lastDay = DateTime(widget.end.year, widget.end.month, widget.end.day, 23, 59);
    if (!_now.isBefore(lastDay)) {
      return Text('Trip complete', style: context.text.titleLarge!.copyWith(color: fg));
    }
    if (!_now.isBefore(widget.start)) {
      final day = _now.difference(widget.start).inDays + 1;
      final total = widget.end.difference(widget.start).inDays + 1;
      return Text('Day $day of $total', style: number);
    }

    final left = widget.start.difference(_now);
    final parts = [
      (left.inDays, left.inDays == 1 ? 'day' : 'days'),
      (left.inHours % 24, left.inHours % 24 == 1 ? 'hour' : 'hours'),
      (left.inMinutes % 60, 'min'),
    ];
    return Semantics(
      label: 'Starts in ${parts.map((p) => '${p.$1} ${p.$2}').join(', ')}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, (value, label)) in parts.indexed) ...[
            if (i > 0) SizedBox(width: widget.large ? Space.lg : Space.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _Roll(value: i == 0 ? '$value' : value.toString().padLeft(2, '0'), style: number),
                const SizedBox(height: 4),
                Text(label, style: unit),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// A number that rolls up when it changes.
class _Roll extends StatelessWidget {
  const _Roll({required this.value, required this.style});

  final String value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedSwitcher(
        duration: Motion.of(context).slow,
        switchInCurve: Ease.emphasized,
        switchOutCurve: Ease.emphasized,
        transitionBuilder: (child, animation) {
          final incoming = child.key == ValueKey(value);
          final offset = Tween<Offset>(
            begin: incoming ? const Offset(0, 0.6) : const Offset(0, -0.6),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: offset, child: child),
          );
        },
        child: Text(value, key: ValueKey(value), style: style),
      ),
    );
  }
}
