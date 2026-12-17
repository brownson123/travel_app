import 'package:material_ui/material_ui.dart';

import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/platform/adaptive.dart';

/// Months of days to pick a departure from, as a sliver. Trips have a fixed
/// length, so one tap picks the whole stay, drawn as a band across the days.
/// Days in the trip's best months carry a small dot.
class TripCalendar extends StatelessWidget {
  const TripCalendar({
    super.key,
    required this.start,
    required this.lengthDays,
    required this.bestMonths,
    required this.earliest,
    required this.onPick,
    this.months = 12,
  });

  final DateTime? start;
  final int lengthDays;
  final List<int> bestMonths;

  /// The first day that can be picked.
  final DateTime earliest;
  final ValueChanged<DateTime> onPick;
  final int months;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(earliest.year, earliest.month);
    final end = start?.add(Duration(days: lengthDays - 1));
    return SliverList.builder(
      itemCount: months,
      itemBuilder: (context, i) {
        final month = DateTime(first.year, first.month + i);
        return _Month(
          year: month.year,
          month: month.month,
          start: start,
          end: end,
          best: bestMonths.contains(month.month),
          earliest: earliest,
          onPick: onPick,
        );
      },
    );
  }
}

/// The row of weekday initials, in the order the locale starts its week.
class CalendarWeekdays extends StatelessWidget {
  const CalendarWeekdays({super.key});

  @override
  Widget build(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    final style = context.text.labelMedium!.copyWith(color: context.colors.textMid);
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Text(
                loc.narrowWeekdays[(loc.firstDayOfWeekIndex + i) % 7],
                textAlign: TextAlign.center,
                style: style,
              ),
            ),
        ],
      ),
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({
    required this.year,
    required this.month,
    required this.start,
    required this.end,
    required this.best,
    required this.earliest,
    required this.onPick,
  });

  final int year;
  final int month;
  final DateTime? start;
  final DateTime? end;
  final bool best;
  final DateTime earliest;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    final c = context.colors;
    final first = DateTime(year, month);
    final offset = (first.weekday % 7 - loc.firstDayOfWeekIndex + 7) % 7;
    final days = DateUtils.getDaysInMonth(year, month);
    final rows = ((offset + days) / 7).ceil();
    final today = DateUtils.dateOnly(DateTime.now());

    return Padding(
      padding: const EdgeInsets.only(bottom: Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.xs, Space.md, Space.xs, Space.sm),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(loc.formatMonthYear(first), style: context.text.titleLarge),
                  ),
                ),
                if (best) const _BestBadge(),
              ],
            ),
          ),
          for (var r = 0; r < rows; r++)
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final index = r * 7 + col - offset;
                        if (index < 0 || index >= days) return const SizedBox(height: _Day.height);
                        final date = DateTime(year, month, index + 1);
                        return _Day(
                          date: date,
                          enabled: !date.isBefore(earliest),
                          start: start,
                          end: end,
                          best: best,
                          today: DateUtils.isSameDay(date, today),
                          roundLeft: col == 0 || index == 0,
                          roundRight: col == 6 || index == days - 1,
                          onPick: onPick,
                          accent: c.accent,
                        );
                      },
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _BestBadge extends StatelessWidget {
  const _BestBadge();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.lagoon.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Text(
        'Best time to go',
        style: context.text.labelSmall!.copyWith(color: c.lagoon, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.enabled,
    required this.start,
    required this.end,
    required this.best,
    required this.today,
    required this.roundLeft,
    required this.roundRight,
    required this.onPick,
    required this.accent,
  });

  static const height = 48.0;

  final DateTime date;
  final bool enabled;
  final DateTime? start;
  final DateTime? end;
  final bool best;
  final bool today;
  final bool roundLeft;
  final bool roundRight;
  final ValueChanged<DateTime> onPick;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = MaterialLocalizations.of(context);
    final isStart = start != null && DateUtils.isSameDay(date, start);
    final isEnd = end != null && DateUtils.isSameDay(date, end);
    final inRange = start != null && end != null && !date.isBefore(start!) && !date.isAfter(end!);
    final endpoint = isStart || isEnd;
    final duration = Motion.of(context).medium;
    const radius = Radius.circular(height / 2);

    return Semantics(
      button: enabled,
      enabled: enabled,
      selected: inRange,
      label: [
        loc.formatFullDate(date),
        if (isStart) 'departure',
        if (isEnd) 'last day',
        if (best && enabled) 'best time to go',
      ].join(', '),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                Haptics.selection(context);
                onPick(date);
              }
            : null,
        child: SizedBox(
          height: height,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // The band behind the trip's days.
              Positioned.fill(
                top: 4,
                bottom: 4,
                child: AnimatedContainer(
                  duration: duration,
                  curve: Ease.emphasized,
                  decoration: BoxDecoration(
                    color: inRange ? accent.withValues(alpha: 0.16) : accent.withValues(alpha: 0),
                    borderRadius: BorderRadius.horizontal(
                      left: isStart || roundLeft ? radius : Radius.zero,
                      right: isEnd || roundRight ? radius : Radius.zero,
                    ),
                  ),
                ),
              ),
              AnimatedScale(
                scale: endpoint ? 1 : 0.6,
                duration: duration,
                curve: Ease.softBack,
                child: AnimatedOpacity(
                  opacity: endpoint ? 1 : 0,
                  duration: Motion.of(context).quick,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: c.sunset),
                  ),
                ),
              ),
              if (today && !endpoint)
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: c.textLow, width: 1),
                  ),
                ),
              Text(
                '${date.day}',
                style: context.text.titleSmall!.copyWith(
                  color: endpoint ? Colors.white : (enabled ? c.textHigh : c.textLow.withValues(alpha: 0.5)),
                  fontWeight: endpoint ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (best && enabled && !endpoint)
                Positioned(
                  bottom: 7,
                  child: Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(color: c.lagoon, shape: BoxShape.circle),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
