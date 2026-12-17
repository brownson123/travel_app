import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';

import '../models/plan.dart';
import '../models/trip.dart';
import '../models/user.dart';
import '../services/planner/offline_planner.dart';

/// Why the Claude planner couldn't answer. The app falls back to the
/// on-device planner either way; [message] says why, when it's worth saying.
class CloudPlanFailure implements Exception {
  const CloudPlanFailure(this.code, [this.message]);

  final String code;
  final String? message;

  @override
  String toString() => 'CloudPlanFailure($code${message == null ? '' : ': $message'})';
}

/// Plans with Claude through the `planTrip` callable function (see
/// functions/src/index.ts). The API key lives on the server, never here.
class CloudPlanner {
  CloudPlanner(this.catalog, {this.functions});

  final Catalog catalog;

  /// Defaults to the default app's instance; tests pass their own.
  final FirebaseFunctions? functions;

  Future<PlanDraft> plan(PlanRequest request, {required Currency currency}) async {
    final callable = (functions ?? FirebaseFunctions.instance).httpsCallable(
      'planTrip',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 90)),
    );
    final now = DateTime.now();
    final Object? data;
    try {
      final result = await callable.call<Object?>({
        ...request.toJson(),
        'currency': currency.code,
        'perUsd': currency.perUsd,
        'today': '${now.year}-${_two(now.month)}-${_two(now.day)}',
      });
      data = result.data;
    } on FirebaseFunctionsException catch (e) {
      throw CloudPlanFailure(e.code, e.message);
    }

    // Platform channels hand back loosely typed maps; a JSON round trip
    // gives plain Map<String, dynamic> all the way down.
    final json = jsonDecode(jsonEncode(data));
    if (json is! Map<String, dynamic>) throw const CloudPlanFailure('bad-response');

    final picks = [
      for (final p in (json['picks'] as List? ?? const []).cast<Map<String, dynamic>>())
        if (catalog.trip(p['tripId'] as String? ?? '') != null) PlanPick.fromJson(p),
    ];
    if (picks.isEmpty) throw const CloudPlanFailure('no-picks');

    return PlanDraft(
      headline: json['headline'] as String? ?? 'Your trip, planned',
      summary: json['summary'] as String? ?? '',
      picks: picks,
      days: [
        for (final d in (json['days'] as List? ?? const []).cast<Map<String, dynamic>>()) PlanDay.fromJson(d),
      ],
      tips: (json['tips'] as List? ?? const []).cast<String>(),
      source: 'claude',
    );
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
}
