import 'dart:convert';
import 'dart:io';

import 'package:elsewhere/data/firebase/gemini_advisor.dart';
import 'package:elsewhere/data/models/trip.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = Catalog.fromJson(
    jsonDecode(File('assets/data/catalog.json').readAsStringSync()) as Map<String, dynamic>,
  );

  test('reads a suggestion for a real trip', () {
    final pick = Recommendation.parse('{"tripId":"santorini","reason":" the sunsets are long."}', catalog);
    expect(pick.trip.country, 'Greece');
    expect(pick.reason, 'the sunsets are long.');
  });

  test('refuses made-up trips and empty or broken replies', () {
    for (final reply in [
      '{"tripId":"atlantis","reason":"it sank."}',
      '{"tripId":"santorini","reason":" "}',
      '{"tripId":"santorini"}',
      'not json',
      null,
    ]) {
      expect(() => Recommendation.parse(reply, catalog), throwsFormatException, reason: '$reply');
    }
  });
}
