import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/design/motion.dart';
import '../../core/platform/adaptive.dart';
import '../../core/utils/format.dart';
import '../../data/models/plan.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';
import 'planner_controller.dart';
import 'widgets/composing_overlay.dart';

/// Hero tag shared by a plan's photo wherever it shows.
String planHeroTag(String planId) => 'plan-hero-$planId';

/// The moment between asking and answering: runs the planner, holds the
/// winner on screen for a beat, then hands over to the result page.
class ComposingScreen extends ConsumerStatefulWidget {
  const ComposingScreen({super.key, required this.request});

  final PlanRequest request;

  @override
  ConsumerState<ComposingScreen> createState() => _ComposingScreenState();
}

class _ComposingScreenState extends ConsumerState<ComposingScreen> {
  late final List<Trip> _candidates;
  late final List<String> _lines;
  Trip? _winner;
  String? _heroTag;
  bool _cancelled = false;

  @override
  void initState() {
    super.initState();
    final actions = ref.read(plannerActionsProvider);
    _candidates = actions.candidates(widget.request);
    _lines = _statusLines();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  List<String> _statusLines() {
    final r = widget.request;
    final catalog = ref.read(catalogProvider);
    final money = ref.read(moneyProvider);
    final claude = ref.read(cloudPlannerProvider) != null;
    return [
      'Reading your request',
      r.month == null
          ? 'Checking the weather, month by month'
          : 'Checking the weather in ${Dates.month(r.month!)}',
      'Weighing ${catalog.trips.length} trips',
      r.budget == null ? 'Comparing prices' : 'Keeping it under ${money(r.budget!)}',
      'Sketching it day by day',
      if (claude) 'Claude is writing your plan',
    ];
  }

  Future<void> _run() async {
    final reduced = Motion.of(context).reduced;
    // Long enough for the moment to register, even when the answer is instant.
    final minimum = Future<void>.delayed(Duration(milliseconds: reduced ? 900 : 2300));
    final outcome = await ref.read(plannerActionsProvider).plan(widget.request);
    await minimum;
    if (!mounted || _cancelled) return;

    final plan = outcome.plan;
    await ref.read(userActionsProvider).putPlan(plan);
    if (!mounted || _cancelled) return;

    Haptics.success();
    setState(() {
      _winner = ref.read(catalogProvider).trip(plan.picks.first.tripId);
      _heroTag = planHeroTag(plan.id);
    });
    await Future<void>.delayed(Duration(milliseconds: reduced ? 250 : 750));
    if (!mounted || _cancelled) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    context.pushReplacement('/plan/result/${plan.id}', extra: plan);
    if (outcome.notice != null) {
      messenger?.showSnackBar(SnackBar(content: Text(outcome.notice!)));
    }
  }

  void _cancel() {
    _cancelled = true;
    Haptics.tap(context);
    goBack(context, fallback: '/plan');
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _winner == null,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _cancelled = true;
    },
    child: ComposingOverlay(
      prompt: widget.request.prompt,
      candidates: _candidates,
      lines: _lines,
      winner: _winner,
      heroTag: _heroTag,
      onCancel: _cancel,
    ),
  );
}
