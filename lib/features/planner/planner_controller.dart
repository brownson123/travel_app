import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/format.dart';
import '../../data/firebase/cloud_planner.dart';
import '../../data/models/plan.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';
import '../../data/services/planner/offline_planner.dart';
import '../../data/services/planner/prompt_parser.dart';

final promptParserProvider = Provider<PromptParser>((ref) => PromptParser(ref.watch(catalogProvider)));

final offlinePlannerProvider = Provider<OfflinePlanner>((ref) => OfflinePlanner(ref.watch(catalogProvider)));

/// Build with `--dart-define=CLAUDE_PLANNER=true` once planTrip is deployed.
const _claudePlanner = bool.fromEnvironment('CLAUDE_PLANNER');

/// Claude, through the planTrip function. Null plans on the device.
final cloudPlannerProvider = Provider<CloudPlanner?>(
  (ref) => _claudePlanner && ref.watch(backendModeProvider) == BackendMode.firebase
      ? CloudPlanner(ref.watch(catalogProvider))
      : null,
);

final planFormatProvider = Provider<PlanFormat>((ref) {
  final money = ref.watch(moneyProvider);
  final units = ref.watch(unitsProvider);
  return PlanFormat(
    currency: money.currency,
    price: money.call,
    temp: units.temp,
    rain: units.rain,
    month: Dates.month,
    monthSpans: Dates.monthSpans,
  );
});

class PlanOutcome {
  const PlanOutcome(this.plan, {this.notice});

  final TripPlan plan;

  /// Set when Claude couldn't answer and the device planned it instead.
  final String? notice;
}

class PlannerActions {
  PlannerActions(this._ref);

  final Ref _ref;
  final _random = math.Random();

  /// Plans [request] (without saving it). Never fails for want of a
  /// network: the device planner steps in.
  Future<PlanOutcome> plan(PlanRequest request) async {
    final format = _ref.read(planFormatProvider);
    final cloud = _ref.read(cloudPlannerProvider);
    PlanDraft? draft;
    String? notice;
    if (cloud != null) {
      try {
        draft = await cloud.plan(request, currency: format.currency);
      } on CloudPlanFailure catch (e) {
        debugPrint('Claude planner: $e');
        notice = switch (e.code) {
          'resource-exhausted' =>
            '${e.message ?? 'That’s today’s planning done.'} This one was planned on your device.',
          _ => 'Claude couldn’t be reached, so this one was planned on your device.',
        };
      } catch (e) {
        debugPrint('Claude planner: $e');
        notice = 'Claude couldn’t be reached, so this one was planned on your device.';
      }
    }
    draft ??= _ref.read(offlinePlannerProvider).plan(request, format);

    return PlanOutcome(
      draft.toPlan(id: _newId(), request: request),
      notice: notice,
    );
  }

  /// The likeliest trips for [request], for the composing screen to flick
  /// through while the real plan is written.
  List<Trip> candidates(PlanRequest request, {int count = 6}) {
    final draft = _ref.read(offlinePlannerProvider).plan(request, _ref.read(planFormatProvider));
    final catalog = _ref.read(catalogProvider);
    final ids = {...draft.picks.map((p) => p.tripId), ...catalog.featured.map((t) => t.id)};
    return [for (final id in ids.take(count)) ?catalog.trip(id)];
  }

  String _newId() =>
      'plan-${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${_random.nextInt(1 << 20).toRadixString(36)}';
}

final plannerActionsProvider = Provider<PlannerActions>(PlannerActions.new);

/// One saved plan, or null while loading or once deleted.
final planProvider = Provider.family<TripPlan?, String>((ref, id) {
  final plans = ref.watch(plansProvider).value;
  if (plans == null) return null;
  for (final p in plans) {
    if (p.id == id) return p;
  }
  return null;
});
