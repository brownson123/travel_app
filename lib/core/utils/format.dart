import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/models/user.dart';
import '../../data/providers.dart';

/// Formats USD amounts in the traveller's chosen currency.
class Money {
  Money(this.currency)
      : _whole = NumberFormat.currency(
          symbol: currency.symbol,
          decimalDigits: 0,
          locale: 'en_US',
        ),
        _compact = NumberFormat.compactCurrency(
          symbol: currency.symbol,
          decimalDigits: 1,
          locale: 'en_US',
        );

  final Currency currency;
  final NumberFormat _whole;
  final NumberFormat _compact;

  bool get isIndicative => currency != Currency.usd;

  double convert(double usd) => usd * currency.perUsd;

  /// "$2,890", "₦4,479,500".
  String call(double usd) => _whole.format(_round(convert(usd)));

  /// "$2.9K": for tight spots like map pins.
  String compact(double usd) => _compact.format(convert(usd));

  /// Rounds converted prices to friendly steps, so ¥ and ₦ don't show
  /// false precision.
  double _round(double value) {
    if (currency == Currency.usd) return value.roundToDouble();
    final step = value >= 1000000 ? 1000 : (value >= 10000 ? 10 : 1);
    return (value / step).round() * step.toDouble();
  }
}

final moneyProvider = Provider<Money>(
  (ref) => Money(ref.watch(settingsProvider.select((s) => s.currency))),
);

/// Temperatures and distances in the traveller's units.
class Units {
  const Units({required this.metric});

  final bool metric;

  String temp(double celsius, {bool unit = false}) {
    final value = metric ? celsius : celsius * 9 / 5 + 32;
    return '${value.round()}°${unit ? (metric ? 'C' : 'F') : ''}';
  }

  String rain(double mm) => metric ? '${mm.round()} mm' : '${(mm / 25.4).toStringAsFixed(1)} in';

  String wind(double kmh) => metric ? '${kmh.round()} km/h' : '${(kmh * 0.621371).round()} mph';

  String distance(double km) =>
      metric ? '${NumberFormat.decimalPattern().format(km.round())} km' : '${NumberFormat.decimalPattern().format((km * 0.621371).round())} mi';
}

final unitsProvider = Provider<Units>(
  (ref) => Units(metric: ref.watch(settingsProvider.select((s) => s.metric))),
);

abstract final class Dates {
  static final _day = DateFormat('EEE d MMM');
  static final _short = DateFormat('d MMM');
  static final _long = DateFormat('EEEE d MMMM y');
  static final _month = DateFormat('MMMM');
  static final _monthShort = DateFormat('MMM');
  static final _time = DateFormat('HH:mm');

  /// "Fri 14 Mar"
  static String day(DateTime d) => _day.format(d);

  /// "14 Mar"
  static String short(DateTime d) => _short.format(d);

  /// "Friday 14 March 2027"
  static String long(DateTime d) => _long.format(d);

  static String month(int m) => _month.format(DateTime(2000, m));
  static String monthShort(int m) => _monthShort.format(DateTime(2000, m));
  static String time(DateTime d) => _time.format(d);

  /// "14–22 Mar 2027" or "28 Mar – 5 Apr 2027".
  static String range(DateTime start, DateTime end) {
    if (start.year == end.year && start.month == end.month) {
      return '${start.day}–${end.day} ${_monthShort.format(end)} ${end.year}';
    }
    if (start.year == end.year) {
      return '${_short.format(start)} – ${_short.format(end)} ${end.year}';
    }
    return '${_short.format(start)} ${start.year} – ${_short.format(end)} ${end.year}';
  }

  /// "Mar, Apr, May, Oct, Nov" → "Mar–May, Oct–Nov".
  static String monthSpans(List<int> months) {
    if (months.isEmpty) return 'All year';
    final sorted = [...months]..sort();
    final spans = <List<int>>[];
    for (final m in sorted) {
      if (spans.isNotEmpty && spans.last.last == m - 1) {
        spans.last.add(m);
      } else {
        spans.add([m]);
      }
    }
    // Join a December span to a January one (e.g. Dec–Feb).
    if (spans.length > 1 && spans.first.first == 1 && spans.last.last == 12) {
      spans.first.insertAll(0, spans.removeLast());
    }
    return spans
        .map((s) => s.length == 1 ? monthShort(s.first) : '${monthShort(s.first)}–${monthShort(s.last)}')
        .join(', ');
  }
}

String plural(int count, String one, [String? many]) =>
    '$count ${count == 1 ? one : (many ?? '${one}s')}';
