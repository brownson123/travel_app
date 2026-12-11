import 'dart:convert';
import 'dart:io';

import 'package:elsewhere/data/models/plan.dart';
import 'package:elsewhere/data/models/trip.dart';
import 'package:elsewhere/data/models/user.dart';
import 'package:elsewhere/data/services/planner/offline_planner.dart';
import 'package:elsewhere/data/services/planner/prompt_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Catalog catalog;
  late PromptParser parser;

  setUpAll(() {
    final json = jsonDecode(File('assets/data/catalog.json').readAsStringSync()) as Map<String, dynamic>;
    catalog = Catalog.fromJson(json);
    parser = PromptParser(catalog);
  });

  ParsedPrompt parse(String text, [Currency currency = Currency.usd]) =>
      parser.parse(text, currency: currency, now: DateTime(2026, 12, 11));

  group('PromptParser', () {
    test('reads month, length, budget and interests from one sentence', () {
      final p = parse('Two weeks of street food and beaches in March, under \$4k');
      expect(p.month, 3);
      expect(p.days, 14);
      expect(p.budget, 4000);
      expect(p.interests, containsAll(['food', 'beaches']));
    });

    test('lengths in words, nights and weekends', () {
      expect(parse('ten days in Japan').days, 10);
      expect(parse('7 nights somewhere quiet').days, 8);
      expect(parse('a long weekend away').days, 4);
      expect(parse('a fortnight of hiking').days, 14);
    });

    test('budgets in other currencies come back in USD', () {
      expect(parse('around £3,000 each').budget, closeTo(3000 / 0.79, 0.01));
      expect(parse('3000 euros max').budget, closeTo(3000 / 0.92, 0.01));
      // A bare number uses the traveller's own currency.
      expect(parse('under 2,500', Currency.gbp).budget, closeTo(2500 / 0.79, 0.01));
    });

    test('a total budget is split between travellers', () {
      expect(parse('\$6,000 total for the two of us').budget, 3000);
    });

    test("doesn't mistake years, counts or verbs for budgets or months", () {
      final p = parse('We may go in 2027 with 4 friends');
      expect(p.budget, isNull);
      expect(p.month, isNull);
      expect(p.travellers, 4);
      expect(parse('a shoulder season trip').interests, isNot(contains('beaches')));
    });

    test('company', () {
      expect(parse('solo trip').travellers, 1);
      expect(parse('our honeymoon').travellers, 2);
      expect(parse('family of four').travellers, 4);
    });

    test('places by country, city, region or nickname', () {
      expect(parse('somewhere in Japan').places, contains('tokyo-kyoto'));
      expect(parse('Machu Picchu please').places, contains('peru'));
      expect(parse('anywhere in Africa').places, containsAll(['kenya', 'morocco', 'cape-town']));
    });

    test('seasons and holidays', () {
      expect(parse('winter sun').month, 1);
      expect(parse('winter sun').warm, isTrue);
      expect(parse('over Christmas').month, 12);
      expect(parse('next month').month, 1);
    });
  });

  group('OfflinePlanner', () {
    final format = PlanFormat(
      currency: Currency.usd,
      price: (usd) => '\$${usd.round()}',
      temp: (c) => '${c.round()}°',
      rain: (mm) => '${mm.round()} mm',
      month: (m) =>
          const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][m - 1],
      monthSpans: (months) => months.join(','),
    );

    TripPlan plan(PlanRequest request) =>
        OfflinePlanner(catalog).plan(request, format).toPlan(id: 'test', request: request);

    test('food and beaches in March under \$4k picks a trip that fits all of it', () {
      final result = plan(
        const PlanRequest(
          prompt: 'Two weeks of street food and beaches in March, under \$4k',
          month: 3,
          days: 14,
          budget: 4000,
          interests: ['food', 'beaches'],
        ),
      );
      final top = catalog.trip(result.picks.first.tripId)!;
      expect(top.categories, containsAll(['food', 'beaches']));
      expect(top.bestMonths, contains(3));
      expect(top.priceFrom, lessThanOrEqualTo(4000));
      expect(result.picks, hasLength(3));
      expect(result.picks.map((p) => p.tripId).toSet(), hasLength(3));
      expect(result.picks.first.match, greaterThanOrEqualTo(result.picks.last.match));
      expect(result.headline, 'Two weeks of good food and beaches in Mar');
    });

    test('a named place wins, and the headline says where', () {
      final result = plan(const PlanRequest(prompt: 'Somewhere in Japan in April', month: 4, days: 10));
      expect(result.picks.first.tripId, 'tokyo-kyoto');
      expect(result.headline, 'Ten days in Japan in Apr');
      expect(plan(const PlanRequest(prompt: 'Japan in May', month: 5)).headline, 'Japan in May');
    });

    test('each pick says why in its own words', () {
      final result = plan(const PlanRequest(prompt: 'mountains', interests: ['mountains']));
      expect(result.picks.map((p) => p.why).toSet(), hasLength(result.picks.length));
    });

    test('snow in January leans cold', () {
      final result = plan(const PlanRequest(prompt: 'somewhere snowy', month: 1, interests: ['winter']));
      final top = catalog.trip(result.picks.first.tripId)!;
      expect(top.categories, contains('winter'));
    });

    test('day-by-day follows the trip and adds the extra days asked for', () {
      final result = plan(const PlanRequest(prompt: 'Japan for two weeks', days: 14));
      final top = catalog.trip(result.picks.first.tripId)!;
      expect(top.id, 'tokyo-kyoto');
      expect(result.days.first.day, 1);
      expect(result.days.last.title, 'Stay on');
      expect(result.days.last.endDay, 14);
      expect(result.days.last.label, 'Days ${top.durationDays + 1}–14');
    });

    test('with nothing to go on, still answers', () {
      final result = plan(const PlanRequest(prompt: 'surprise me'));
      expect(result.picks, isNotEmpty);
      expect(result.tips, isNotEmpty);
      expect(result.source, 'offline');
    });

    test('plans survive a JSON round trip', () {
      final original = plan(const PlanRequest(prompt: 'Japan for two weeks', days: 14));
      final copy = TripPlan.fromJson(jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>);
      expect(copy.days.last.endDay, original.days.last.endDay);
      expect(copy.picks.first.tripId, original.picks.first.tripId);
      expect(copy.request.days, 14);
    });
  });
}
