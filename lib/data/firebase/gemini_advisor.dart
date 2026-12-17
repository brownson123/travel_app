import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';

import '../models/trip.dart';

/// One trip from the catalog and why this traveller might like it.
class Recommendation {
  const Recommendation(this.trip, this.reason);

  /// Reads Gemini's JSON reply. The schema asks for a real trip id, but the
  /// reply is still checked: a made-up trip would open an empty page.
  factory Recommendation.parse(String? reply, Catalog catalog) {
    final json = jsonDecode(reply ?? '');
    if (json case {'tripId': final String id, 'reason': final String reason} when reason.trim().isNotEmpty) {
      if (catalog.trip(id) case final trip?) return Recommendation(trip, reason.trim());
    }
    throw FormatException('Unusable recommendation', reply);
  }

  final Trip trip;

  /// Finishes the sentence "{place} would be an awesome place to visit, because…".
  final String reason;
}

/// Asks Gemini, through Firebase AI Logic, which trip to suggest. Firebase
/// holds the Gemini key, so there isn't one in the app.
class GeminiAdvisor {
  GeminiAdvisor(this.catalog);

  final Catalog catalog;

  Future<Recommendation> recommend({required Set<String> saved, required Set<String> shown}) async {
    final fresh = catalog.trips.where((t) => !saved.contains(t.id) && !shown.contains(t.id)).toList();
    final options = fresh.isEmpty ? catalog.trips : fresh;
    final model = FirebaseAI.googleAI().generativeModel(
      // Free, and answers in about 4 seconds. gemini-4-hydrogen timed out here.
      model: 'gemini-3.8-flash',
      systemInstruction: Content.system(
        'You recommend one trip from a travel catalog. Use only facts from the catalog, '
        'never invented reviews, quotes or statistics. The reason completes the sentence '
        '"<place> would be an awesome place to visit, because ..." so start it in lower case '
        '(names and months keep their capital), do not repeat that opening, and keep it under '
        '40 words. Sound like a well-travelled friend. If the traveller has saved trips, say what this one shares with them.',
      ),
      generationConfig: GenerationConfig(
        thinkingConfig: ThinkingConfig.withThinkingLevel(ThinkingLevel.low),
        responseMimeType: 'application/json',
        responseSchema: Schema.object(
          properties: {
            'tripId': Schema.enumString(enumValues: [for (final t in options) t.id]),
            'reason': Schema.string(),
          },
        ),
      ),
    );
    final response = await model
        .generateContent([
          Content.text(
            jsonEncode({
              'month': DateTime.now().month,
              'savedTrips': [for (final id in saved) ?catalog.trip(id)?.title],
              'catalog': [
                for (final t in options)
                  {
                    'tripId': t.id,
                    'place': '${t.place}, ${t.country}',
                    'about': t.description,
                    'highlights': t.highlights,
                    'categories': t.categories,
                    'bestMonths': t.bestMonths,
                  },
              ],
            }),
          ),
        ])
        .timeout(const Duration(seconds: 30));
    return Recommendation.parse(response.text, catalog);
  }
}
