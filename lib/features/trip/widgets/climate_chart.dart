import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';
import '../../../core/platform/adaptive.dart';
import '../../../core/utils/format.dart';
import '../../../data/models/trip.dart';

/// Chart colours. An emphasis encoding: best months in amber, the rest in a
/// de-emphasis grey. Checked with the dataviz palette validator against the
/// card surface in each mode:
///   dark  #DA8240 / #5C6272 on #0F1117: band, CVD (ΔE 18.8) and contrast pass
///   light #B85A1A / #ADA598 on #FBF7F1: band and CVD (ΔE 17.0) pass; the grey
///         is 2.28:1, so every value is also in the readout and the table view.
class _ChartInk {
  const _ChartInk({
    required this.best,
    required this.other,
    required this.grid,
    required this.text,
    required this.textStrong,
    required this.highlight,
  });

  factory _ChartInk.of(BuildContext context) {
    final c = context.colors;
    return context.isDark
        ? _ChartInk(
            best: const Color(0xFFDA8240),
            other: const Color(0xFF5C6272),
            grid: const Color(0xFF232733),
            text: c.textMid,
            textStrong: c.textHigh,
            highlight: c.surface3,
          )
        : _ChartInk(
            best: const Color(0xFFB85A1A),
            other: const Color(0xFFADA598),
            grid: const Color(0xFFE8E0D3),
            text: c.textMid,
            textStrong: c.textHigh,
            highlight: c.surface3,
          );
  }

  final Color best;
  final Color other;
  final Color grid;
  final Color text;
  final Color textStrong;
  final Color highlight;
}

/// "Best time to go": two small multiples on a shared month axis, never
/// one dual-axis chart. Temperature as low→high range columns, rainfall as
/// columns. Tap or drag across either to read a month; the readout and an
/// optional table carry every value.
class ClimateChart extends ConsumerStatefulWidget {
  const ClimateChart({super.key, required this.trip});

  final Trip trip;

  @override
  ConsumerState<ClimateChart> createState() => _ClimateChartState();
}

class _ClimateChartState extends ConsumerState<ClimateChart> {
  late int _month = DateTime.now().month; // 1–12
  bool _table = false;

  void _select(int month) {
    if (month == _month) return;
    Haptics.selection(context);
    setState(() => _month = month);
  }

  @override
  Widget build(BuildContext context) {
    final units = ref.watch(unitsProvider);
    final climate = widget.trip.climate;
    final best = widget.trip.bestMonths.toSet();
    final ink = _ChartInk.of(context);
    final c = context.colors;
    final i = _month - 1;
    final isBest = best.contains(_month);
    // Plot in the traveller's units so gridlines land on round numbers.
    double temp(double celsius) => units.metric ? celsius : celsius * 9 / 5 + 32;
    double rain(double mm) => units.metric ? mm : mm / 25.4;
    final maxRain = climate.rain.reduce(math.max);

    return Container(
      padding: const EdgeInsets.fromLTRB(Space.lg, Space.lg, Space.lg, Space.md),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: context.scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Readout: values lead, labels follow.
          Semantics(
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(Dates.month(_month), style: context.text.labelLarge!.copyWith(color: c.textMid)),
                      const SizedBox(height: 4),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: units.temp(climate.high[i])),
                            TextSpan(
                              text: ' / ${units.temp(climate.low[i])}',
                              style: TextStyle(color: c.textMid),
                            ),
                          ],
                        ),
                        style: context.text.headlineLarge!.copyWith(
                          fontFamily: AppType.sans,
                          fontWeight: FontWeight.w600,
                          fontSize: 28,
                        ),
                      ),
                      Text('${units.rain(climate.rain[i])} of rain', style: context.text.bodyMedium),
                    ],
                  ),
                ),
                if (isBest)
                  _BestBadge(color: ink.best)
                else
                  Text('Off season', style: context.text.labelMedium!.copyWith(color: c.textLow)),
              ],
            ),
          ),
          const SizedBox(height: Space.lg),
          if (_table)
            _ClimateTable(trip: widget.trip, units: units, selected: _month)
          else ...[
            _ChartLabel('Average high and low'),
            const SizedBox(height: Space.xs),
            _MonthChart(
              height: 150,
              ink: ink,
              best: best,
              selected: _month,
              onSelect: _select,
              values: [for (var m = 0; m < 12; m++) (temp(climate.low[m]), temp(climate.high[m]))],
              ticks: _ticks(temp(climate.low.reduce(math.min)), temp(climate.high.reduce(math.max)), 10),
              tickLabel: (v) => '${v.round()}°',
              semanticsFor: (m) =>
                  '${Dates.month(m + 1)}: high ${units.temp(climate.high[m])}, '
                  'low ${units.temp(climate.low[m])}${best.contains(m + 1) ? ', best time to go' : ''}',
            ),
            const SizedBox(height: Space.lg),
            _ChartLabel('Rainfall'),
            const SizedBox(height: Space.xs),
            _MonthChart(
              height: 96,
              ink: ink,
              best: best,
              selected: _month,
              onSelect: _select,
              values: [for (var m = 0; m < 12; m++) (0.0, rain(climate.rain[m]))],
              ticks: _ticks(
                0,
                rain(maxRain),
                units.metric ? (maxRain > 200 ? 100 : 50) : (maxRain > 200 ? 4 : 2),
              ),
              tickLabel: (v) => '${v.round()}',
              tickUnit: units.metric ? 'mm' : 'in',
              semanticsFor: (m) => '${Dates.month(m + 1)}: ${units.rain(climate.rain[m])} of rain',
              showMonths: true,
            ),
          ],
          const SizedBox(height: Space.md),
          Row(
            children: [
              _LegendKey(color: ink.best, label: 'Best months'),
              const SizedBox(width: Space.md),
              _LegendKey(color: ink.other, label: 'Other months'),
              const Spacer(),
              TextButton(
                onPressed: () => setState(() => _table = !_table),
                child: Text(_table ? 'Show chart' : 'Show table'),
              ),
            ],
          ),
          Text(
            'Averages for 2021–2025 from the Open-Meteo archive.',
            style: context.text.bodySmall!.copyWith(color: c.textLow),
          ),
        ],
      ),
    );
  }

  /// Clean, round gridline values covering [lo]..[hi].
  static List<double> _ticks(double lo, double hi, double step) {
    final start = (lo / step).floor() * step;
    final end = (hi / step).ceil() * step;
    return [for (var v = start; v <= end + 0.001; v += step) v];
  }
}

class _ChartLabel extends StatelessWidget {
  const _ChartLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: context.text.labelMedium!.copyWith(color: context.colors.textMid));
}

class _BestBadge extends StatelessWidget {
  const _BestBadge({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      ),
      const SizedBox(width: 6),
      Text('Best time to go', style: context.text.labelLarge!.copyWith(fontSize: 13)),
    ],
  );
}

class _LegendKey extends StatelessWidget {
  const _LegendKey({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      ),
      const SizedBox(width: 6),
      Text(label, style: context.text.labelMedium!.copyWith(color: context.colors.textMid)),
    ],
  );
}

/// Twelve columns on a hairline grid. Each column spans (from, to); a
/// column from 0 is anchored to the baseline (square bottom, rounded top),
/// a floating range is rounded at both ends.
class _MonthChart extends StatelessWidget {
  const _MonthChart({
    required this.height,
    required this.ink,
    required this.best,
    required this.selected,
    required this.onSelect,
    required this.values,
    required this.ticks,
    required this.tickLabel,
    required this.semanticsFor,
    this.tickUnit,
    this.showMonths = false,
  });

  final double height;
  final _ChartInk ink;
  final Set<int> best;
  final int selected;
  final ValueChanged<int> onSelect;
  final List<(double, double)> values;
  final List<double> ticks;
  final String Function(double) tickLabel;
  final String Function(int monthIndex) semanticsFor;
  final String? tickUnit;
  final bool showMonths;

  static const _axisWidth = 34.0;
  static const _monthBand = 22.0;

  @override
  Widget build(BuildContext context) {
    final labelStyle = context.text.labelSmall!
        .copyWith(color: ink.text, letterSpacing: 0, fontWeight: FontWeight.w500, fontSize: 10.5)
        .tabular;
    final total = height + (showMonths ? _monthBand : 0);

    return SizedBox(
      height: total,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final plotWidth = constraints.maxWidth - _axisWidth;
          final slot = plotWidth / 12;

          int monthAt(double dx) => ((dx - _axisWidth) / slot).floor().clamp(0, 11) + 1;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => onSelect(monthAt(d.localPosition.dx)),
            onHorizontalDragUpdate: (d) => onSelect(monthAt(d.localPosition.dx)),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _MonthChartPainter(
                      ink: ink,
                      best: best,
                      selected: selected,
                      values: values,
                      ticks: ticks,
                      tickLabel: tickLabel,
                      tickUnit: tickUnit,
                      labelStyle: labelStyle,
                      monthStyle: labelStyle,
                      monthStrong: labelStyle.copyWith(color: ink.textStrong, fontWeight: FontWeight.w700),
                      plotHeight: height,
                      axisWidth: _axisWidth,
                      showMonths: showMonths,
                      textDirection: Directionality.of(context),
                    ),
                  ),
                ),
                // One accessible node per month, so screen readers and
                // keyboard users get every value without dragging.
                for (var m = 0; m < 12; m++)
                  Positioned(
                    left: _axisWidth + slot * m,
                    width: slot,
                    top: 0,
                    bottom: 0,
                    child: Semantics(
                      button: true,
                      selected: m + 1 == selected,
                      label: semanticsFor(m),
                      onTap: () => onSelect(m + 1),
                      child: const SizedBox.expand(),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MonthChartPainter extends CustomPainter {
  _MonthChartPainter({
    required this.ink,
    required this.best,
    required this.selected,
    required this.values,
    required this.ticks,
    required this.tickLabel,
    required this.tickUnit,
    required this.labelStyle,
    required this.monthStyle,
    required this.monthStrong,
    required this.plotHeight,
    required this.axisWidth,
    required this.showMonths,
    required this.textDirection,
  });

  final _ChartInk ink;
  final Set<int> best;
  final int selected;
  final List<(double, double)> values;
  final List<double> ticks;
  final String Function(double) tickLabel;
  final String? tickUnit;
  final TextStyle labelStyle;
  final TextStyle monthStyle;
  final TextStyle monthStrong;
  final double plotHeight;
  final double axisWidth;
  final bool showMonths;
  final TextDirection textDirection;

  static const _initials = ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];

  @override
  void paint(Canvas canvas, Size size) {
    final lo = ticks.first;
    final hi = ticks.last;
    const top = 6.0;
    final bottom = plotHeight - 2;
    double y(double v) => bottom - (v - lo) / (hi - lo) * (bottom - top);
    final plotWidth = size.width - axisWidth;
    final slot = plotWidth / 12;
    final barWidth = math.min(16.0, slot * 0.56);

    // Selected month: a soft band behind its column (the "lift").
    final selLeft = axisWidth + slot * (selected - 1);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(selLeft + 1, 0, slot - 2, plotHeight), const Radius.circular(8)),
      Paint()..color = ink.highlight.withValues(alpha: 0.7),
    );

    // Hairline grid and tick labels.
    final grid = Paint()
      ..color = ink.grid
      ..strokeWidth = 1;
    for (final t in ticks) {
      final ty = y(t).roundToDouble() + 0.5;
      canvas.drawLine(Offset(axisWidth, ty), Offset(size.width, ty), grid);
      final isTop = t == ticks.last && tickUnit != null;
      _text(
        canvas,
        isTop ? '${tickLabel(t)} $tickUnit' : tickLabel(t),
        labelStyle,
        Offset(0, ty - 7),
        axisWidth - 6,
      );
    }

    // Columns.
    for (var m = 0; m < 12; m++) {
      final (from, to) = values[m];
      final cx = axisWidth + slot * m + slot / 2;
      final isBest = best.contains(m + 1);
      var color = isBest ? ink.best : ink.other;
      if (m + 1 == selected) color = Color.lerp(color, Colors.white, 0.12)!;
      final top = y(to);
      final bottomY = from <= lo ? bottom : y(from);
      final h = math.max(2.0, bottomY - top);
      final rect = Rect.fromLTWH(cx - barWidth / 2, bottomY - h, barWidth, h);
      const r = Radius.circular(4);
      final anchored = from <= lo;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: r,
          topRight: r,
          bottomLeft: anchored ? Radius.zero : r,
          bottomRight: anchored ? Radius.zero : r,
        ),
        Paint()..color = color,
      );
    }

    if (showMonths) {
      for (var m = 0; m < 12; m++) {
        final cx = axisWidth + slot * m + slot / 2;
        final style = m + 1 == selected ? monthStrong : monthStyle;
        _text(canvas, _initials[m], style, Offset(cx - 10, plotHeight + 6), 20, align: TextAlign.center);
      }
    }
  }

  void _text(
    Canvas canvas,
    String text,
    TextStyle style,
    Offset at,
    double width, {
    TextAlign align = TextAlign.right,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: align,
      textDirection: textDirection,
      maxLines: 1,
    )..layout(minWidth: width, maxWidth: width);
    painter.paint(canvas, at);
    painter.dispose();
  }

  @override
  bool shouldRepaint(_MonthChartPainter old) =>
      old.selected != selected || old.ink.best != ink.best || old.values != values || old.ticks != ticks;
}

/// The same numbers as a table, for anyone who'd rather read than scan.
class _ClimateTable extends StatelessWidget {
  const _ClimateTable({required this.trip, required this.units, required this.selected});

  final Trip trip;
  final Units units;
  final int selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final head = context.text.labelMedium!.copyWith(color: c.textMid);
    final cell = context.text.bodyMedium!.copyWith(color: c.textHigh).tabular;
    TableRow row(List<String> cells, {TextStyle? style, bool strong = false}) => TableRow(
      decoration: strong ? BoxDecoration(color: c.surface3, borderRadius: BorderRadius.circular(6)) : null,
      children: [
        for (var k = 0; k < cells.length; k++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
            child: Text(
              cells[k],
              textAlign: k == 0 ? TextAlign.left : TextAlign.right,
              style: (style ?? cell).copyWith(fontWeight: strong ? FontWeight.w600 : null),
            ),
          ),
      ],
    );
    return Table(
      columnWidths: const {0: FlexColumnWidth(1.4)},
      children: [
        row(['Month', 'High', 'Low', 'Rain'], style: head),
        for (var m = 0; m < 12; m++)
          row([
            '${Dates.monthShort(m + 1)}${trip.bestMonths.contains(m + 1) ? ' ★' : ''}',
            units.temp(trip.climate.high[m]),
            units.temp(trip.climate.low[m]),
            units.rain(trip.climate.rain[m]),
          ], strong: m + 1 == selected),
      ],
    );
  }
}
