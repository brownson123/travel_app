import '../../models/plan.dart';
import '../../models/trip.dart';
import '../../models/user.dart';
import 'prompt_parser.dart';

/// How the planner should write prices, temperatures and months, so its
/// sentences match the rest of the app.
class PlanFormat {
  const PlanFormat({
    required this.currency,
    required this.price,
    required this.temp,
    required this.rain,
    required this.month,
    required this.monthSpans,
  });

  final Currency currency;
  final String Function(double usd) price;
  final String Function(double celsius) temp;
  final String Function(double mm) rain;
  final String Function(int month) month;
  final String Function(List<int> months) monthSpans;
}

/// The planner's answer before it's saved: everything but the id, request
/// and timestamp.
class PlanDraft {
  const PlanDraft({
    required this.headline,
    required this.summary,
    required this.picks,
    required this.days,
    required this.tips,
    required this.source,
  });

  final String headline;
  final String summary;
  final List<PlanPick> picks;
  final List<PlanDay> days;
  final List<String> tips;
  final String source;

  TripPlan toPlan({required String id, required PlanRequest request, DateTime? createdAt}) => TripPlan(
    id: id,
    createdAt: createdAt ?? DateTime.now(),
    request: request,
    headline: headline,
    summary: summary,
    picks: picks,
    days: days,
    tips: tips,
    source: source,
  );
}

/// How well one trip fits a request, and why.
class _Fit {
  _Fit(this.trip);

  final Trip trip;
  double score = 0;
  List<String> interests = const [];
  bool? inSeason;
  bool nearSeason = false;
  bool? withinBudget;
  bool named = false;

  int get match => (38 + score * 60).round().clamp(0, 99);
}

/// A rule-based planner over the catalog. It runs on the device, needs no
/// network, and answers in the same shape as the Claude planner, so demo
/// mode (and any request the server can't take) still gets a real plan.
class OfflinePlanner {
  OfflinePlanner(this.catalog) : parser = PromptParser(catalog);

  final Catalog catalog;
  final PromptParser parser;

  PlanDraft plan(PlanRequest request, PlanFormat format) {
    final parsed = parser.parse(request.prompt, currency: format.currency);
    final fits = [for (final trip in catalog.trips) _fit(trip, request, parsed)]
      ..sort((a, b) => b.score.compareTo(a.score));
    final picks = fits.take(3).toList();
    final top = picks.first;

    return PlanDraft(
      headline: _headline(request, format, top),
      summary: _summary(picks),
      picks: [
        for (final f in picks) PlanPick(tripId: f.trip.id, why: _why(f, request, format), match: f.match),
      ],
      days: _days(top.trip, request.days),
      tips: _tips(top, request, format, picks),
      source: 'offline',
    );
  }

  // Scoring -----------------------------------------------------------------

  _Fit _fit(Trip trip, PlanRequest request, ParsedPrompt parsed) {
    final fit = _Fit(trip);
    final parts = <(double weight, double value)>[];

    // What they're into.
    if (request.interests.isNotEmpty) {
      fit.interests = [
        for (final i in request.interests)
          if (trip.categories.contains(i)) i,
      ];
      parts.add((0.34, fit.interests.length / request.interests.length));
    }

    // When they want to go, and whether it's warm or cold then.
    final month = request.month;
    if (month != null) {
      fit.inSeason = trip.bestMonths.contains(month);
      fit.nearSeason =
          !fit.inSeason! && trip.bestMonths.any((m) => (m - month).abs() == 1 || (m - month).abs() == 11);
      var value = fit.inSeason! ? 1.0 : (fit.nearSeason ? 0.55 : 0.1);
      final high = trip.climate.high[month - 1];
      if (parsed.warm) value *= high >= 26 ? 1 : (high >= 20 ? 0.7 : 0.25);
      if (parsed.cool) value *= high <= 8 ? 1 : (high <= 16 ? 0.7 : 0.25);
      parts.add((0.26, value));
    } else if (parsed.warm || parsed.cool) {
      final highs = [for (final m in trip.bestMonths) trip.climate.high[m - 1]];
      final best = parsed.warm
          ? highs.reduce((a, b) => a > b ? a : b)
          : highs.reduce((a, b) => a < b ? a : b);
      final value = parsed.warm ? ((best - 14) / 14).clamp(0.0, 1.0) : ((22 - best) / 18).clamp(0.0, 1.0);
      parts.add((0.2, value));
    }

    // How long.
    final days = request.days;
    if (days != null) {
      final off = (trip.durationDays - days).abs() / (days < 5 ? 5 : days);
      parts.add((0.16, (1 - off * 1.4).clamp(0.0, 1.0)));
    }

    // How much.
    final budget = request.budget;
    if (budget != null) {
      fit.withinBudget = trip.priceFrom <= budget;
      final over = (trip.priceFrom - budget) / budget;
      parts.add((0.16, fit.withinBudget! ? 1.0 : (1 - over * 2.5).clamp(0.0, 1.0)));
    }

    // Somewhere they named.
    if (parsed.places.isNotEmpty) {
      fit.named = parsed.places.contains(trip.id);
      parts.add((0.4, fit.named ? 1.0 : 0.0));
    }

    final weight = parts.fold<double>(0, (sum, p) => sum + p.$1);
    final quality = (trip.rating - 4.5).clamp(0.0, 0.5) * 0.06 + (trip.featured ? 0.01 : 0);
    // With nothing to go on, fall back to the best-loved trips.
    fit.score = weight == 0
        ? 0.55 + quality * 4
        : parts.fold<double>(0, (sum, p) => sum + p.$1 * p.$2) / weight + quality;
    fit.score = fit.score.clamp(0.0, 1.0);
    return fit;
  }

  // Writing -----------------------------------------------------------------

  static const _phrases = {
    'beaches': 'beaches',
    'cities': 'big cities',
    'culture': 'culture',
    'adventure': 'adventure',
    'wildlife': 'wildlife',
    'mountains': 'mountains',
    'food': 'good food',
    'romance': 'romance',
    'nightlife': 'late nights',
    'winter': 'snow',
  };

  static const _counts = {
    3: 'Three days', 4: 'A long weekend', 5: 'Five days', 6: 'Six days', 7: 'A week', //
    8: 'Eight days', 9: 'Nine days', 10: 'Ten days', 11: 'Eleven days', 12: 'Twelve days',
    14: 'Two weeks', 21: 'Three weeks',
  };

  static String _and(List<String> items) => switch (items.length) {
    0 => '',
    1 => items.first,
    _ => '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}',
  };

  static String _capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  /// "Two weeks of beaches and good food in March", "Ten days in Japan in
  /// April", "Where to go in May"…
  String _headline(PlanRequest r, PlanFormat f, _Fit top) {
    final what = _and([for (final i in r.interests.take(2)) _phrases[i] ?? i]);
    final length = r.days == null ? null : (_counts[r.days] ?? '${r.days} days');
    final where = top.named ? top.trip.country : null;
    final when = r.month == null ? null : 'in ${f.month(r.month!)}';
    if (what.isEmpty && length == null && where == null && when == null) return top.trip.title;
    final bare = what.isEmpty && length == null;
    final words = [
      ?length,
      if (what.isNotEmpty) length != null ? 'of $what' : what,
      if (where != null) bare ? where : 'in $where',
      if (bare && where == null) 'Where to go',
      if (what.isEmpty && length != null && where == null) 'away',
      ?when,
    ];
    return _capital(words.join(' '));
  }

  String _summary(List<_Fit> picks) {
    final top = picks.first.trip;
    // Countries read more cleanly than place lists like "Hanoi, Ha Long & Da Nang".
    final rest = {
      for (final f in picks.skip(1)) f.trip.country == top.country ? f.trip.place : f.trip.country,
    };
    final close = rest.isEmpty ? '' : ' Close behind: ${_and(rest.toList())}.';
    return 'Our pick is ${top.place}. ${top.tagline}$close';
  }

  String _why(_Fit fit, PlanRequest r, PlanFormat f) {
    final t = fit.trip;
    final labels = [for (final i in fit.interests) catalog.categoryLabel(i).toLowerCase()];
    final lead = labels.isNotEmpty
        ? '${_capital(_and(labels))}${fit.named ? ' in ${t.country}' : ''}'
        : t.tagline.replaceAll(RegExp(r'\.$'), '');
    final month = r.month == null ? null : f.month(r.month!);
    final season = switch (fit.inSeason) {
      null => 'best ${f.monthSpans(t.bestMonths)}',
      true => 'at its best in $month',
      false when fit.nearSeason => 'quieter in $month, just outside its best months',
      false => 'though $month is off-season there',
    };
    final money = switch (fit.withinBudget) {
      null => '',
      true => ', inside your budget',
      false => ', above your ${f.price(r.budget!)}',
    };
    final highlight = t.highlights.isEmpty
        ? ''
        : ' Don’t miss: ${t.highlights.first.replaceAll(RegExp(r'\.$'), '')}.';
    return '$lead, $season.$highlight ${t.durationDays} days from ${f.price(t.priceFrom)} a person$money.';
  }

  static final _range = RegExp(r'(\d+)(?:\s*[–-]\s*(\d+))?');

  List<PlanDay> _days(Trip trip, int? wanted) {
    final days = <PlanDay>[];
    for (final chapter in trip.itinerary) {
      final m = _range.firstMatch(chapter.days);
      if (m == null) continue;
      final start = int.parse(m.group(1)!);
      final end = m.group(2) == null ? null : int.parse(m.group(2)!);
      days.add(PlanDay(day: start, endDay: end, title: chapter.title, detail: chapter.body));
    }
    if (wanted != null && wanted > trip.durationDays) {
      final extra = wanted - trip.durationDays;
      days.add(
        PlanDay(
          day: trip.durationDays + 1,
          endDay: extra > 1 ? wanted : null,
          title: 'Stay on',
          detail:
              'The trip runs ${trip.durationDays} days, so keep the last hotel for ${extra == 1 ? 'one more night' : '$extra more nights'} '
              'and fly home later. Ask us and we\'ll move the flight.',
        ),
      );
    }
    return days;
  }

  List<String> _tips(_Fit top, PlanRequest r, PlanFormat f, List<_Fit> picks) {
    final t = top.trip;
    final tips = <String>[];
    final month = r.month;
    if (month == null) {
      tips.add('Go ${f.monthSpans(t.bestMonths)} for the best weather and fewer crowds.');
    } else {
      final weather =
          'highs around ${f.temp(t.climate.high[month - 1])} and ${f.rain(t.climate.rain[month - 1])} of rain';
      tips.add(
        top.inSeason!
            ? 'Expect $weather in ${f.month(month)}.'
            : '${f.month(month)} brings $weather. For the best of it, go ${f.monthSpans(t.bestMonths)}.',
      );
    }
    tips.add('Worth adding: ${t.signatureExtra.name}. ${t.signatureExtra.description}');
    if (r.days != null && r.days! < t.durationDays - 1) {
      tips.add(
        'It runs ${t.durationDays} days, ${t.durationDays - r.days!} more than you asked for, but the last few are the easiest to trim.',
      );
    } else if (top.withinBudget == false) {
      final cheaper = picks.skip(1).where((p) => p.withinBudget ?? false).map((p) => p.trip).firstOrNull;
      tips.add(
        cheaper != null
            ? 'Over budget? ${cheaper.place} is ${f.price(cheaper.priceFrom)} a person and close in spirit.'
            : 'Classic rooms keep it at ${f.price(t.priceFrom)} a person; travelling just outside peak months often costs less.',
      );
    } else if (t.pace == 'Challenging') {
      tips.add('Train for it: the pace is challenging, with long days on foot.');
    } else if (catalog.roomTiers.length > 1) {
      final tier = catalog.roomTiers[1];
      tips.add(
        '${tier.name} rooms add about ${((tier.multiplier - 1) * 100).round()}%: ${tier.description.toLowerCase()}',
      );
    }
    return tips;
  }
}
