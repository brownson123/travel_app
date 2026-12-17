import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/router.dart';
import '../../core/design/icons.dart';
import '../../core/design/motion.dart';
import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';
import '../../core/design/typography.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/platform/adaptive.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/photo.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/scroll_header.dart';
import '../../data/models/photo.dart';
import '../../data/models/plan.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';
import '../trip/widgets/trip_card.dart';
import '../trip/widgets/trip_sections.dart';
import 'composing_screen.dart';
import 'planner_controller.dart';
import 'widgets/planner_widgets.dart';

/// A plan: the headline over the top pick's photo, why each pick fits, the
/// top pick day by day, and a way to book it.
class PlanResultScreen extends ConsumerStatefulWidget {
  const PlanResultScreen({super.key, required this.planId, this.initial});

  final String planId;

  /// The plan as it was handed over, so the page can draw (and the photo
  /// can land) before the saved copy streams back.
  final TripPlan? initial;

  @override
  ConsumerState<PlanResultScreen> createState() => _PlanResultScreenState();
}

class _PlanResultScreenState extends ConsumerState<PlanResultScreen> {
  final _scroll = ScrollController();
  bool _deleting = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _delete(TripPlan plan) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete this plan?',
      message: 'It goes for good, though you can always plan it again.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    Haptics.warning();
    setState(() => _deleting = true);
    await ref.read(userActionsProvider).deletePlan(plan.id);
    if (mounted) goBack(context, fallback: '/plan');
  }

  Future<void> _share(BuildContext buttonContext, TripPlan plan) async {
    final catalog = ref.read(catalogProvider);
    final box = buttonContext.findRenderObject() as RenderBox?;
    Haptics.tap(buttonContext);
    final picks = [
      for (final p in plan.picks)
        if (catalog.trip(p.tripId) case final trip?) '• ${trip.title}, ${trip.place} (${p.match}% match)',
    ];
    await SharePlus.instance.share(
      ShareParams(
        title: plan.headline,
        subject: plan.headline,
        text:
            '${plan.headline}\n\n${plan.summary}\n\n${picks.join('\n')}\n\n'
            'elsewhere://trip/${plan.picks.first.tripId}',
        sharePositionOrigin: box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(planProvider(widget.planId));
    final loaded = ref.watch(plansProvider).hasValue;
    // Once the saved list has loaded, it's the truth: a deleted plan is gone.
    final plan = saved ?? (loaded && _deleting ? null : widget.initial);
    final catalog = ref.watch(catalogProvider);
    final top = plan == null ? null : catalog.trip(plan.picks.first.tripId);

    if (plan == null || top == null) {
      if (!loaded) return Scaffold(backgroundColor: context.colors.bg);
      return _Gone(photo: catalog.scenes['planner'] ?? catalog.trips.first.hero);
    }

    final size = MediaQuery.sizeOf(context);
    final wide = context.windowClass.isAtLeastExpanded;
    final headerHeight = wide ? math.min(size.height * 0.56, 560.0) : math.min(size.height * 0.66, 640.0);
    final bottom = MediaQuery.paddingOf(context).bottom;

    final sections = _Sections(plan: plan, top: top, onDelete: () => _delete(plan));

    return Scaffold(
      backgroundColor: context.colors.bg,
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            physics: adaptivePhysics(context),
            slivers: [
              SliverToBoxAdapter(
                child: ParallaxHeader(
                  height: headerHeight,
                  scroll: _scroll,
                  titleMaxWidth: wide ? 1120 : 760,
                  photo: Hero(
                    tag: planHeroTag(plan.id),
                    flightShuttleBuilder: tripHeroShuttle,
                    child: Photo(top.hero, semanticLabel: '${top.place}, ${top.country}'),
                  ),
                  title: _TitleBlock(plan: plan),
                ),
              ),
              SliverToBoxAdapter(
                child: MaxWidth(
                  maxWidth: wide ? 1200 : 760,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(context.gutter, Space.xl, context.gutter, 0),
                    child: wide ? sections.wide(context) : sections.stacked(context),
                  ),
                ),
              ),
              SliverToBoxAdapter(child: SizedBox(height: 132 + bottom)),
            ],
          ),
          CollapsingTopBar(
            title: plan.headline,
            scroll: _scroll,
            collapseAt: headerHeight - 140,
            onBack: () => goBack(context, fallback: '/plan'),
            actions: (context, onPhoto) => [
              Builder(
                builder: (buttonContext) => GlassIconButton(
                  icon: context.isCupertino ? AppIcons.shareIos : AppIcons.share,
                  tooltip: 'Share plan',
                  onPhoto: onPhoto,
                  onPressed: () => _share(buttonContext, plan),
                ),
              ),
            ],
          ),
          Positioned(left: 0, right: 0, bottom: 0, child: BookBar(trip: top)),
        ],
      ),
    );
  }
}

/// Over the photo: whose plan it is, the headline, and what was asked.
class _TitleBlock extends ConsumerWidget {
  const _TitleBlock({required this.plan});

  final TripPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const white = Colors.white;
    final money = ref.watch(moneyProvider);
    final r = plan.request;
    const delay = Duration(milliseconds: 280);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            PhotoTag(
              plan.byClaude ? 'Planned by Claude' : 'Planned on device',
              icon: plan.byClaude ? AppIcons.sparkleFill : AppIcons.monitor,
            ),
            const SizedBox(width: Space.xs),
            Flexible(child: Eyebrow('Your plan', color: white.withValues(alpha: 0.86))),
          ],
        ).entrance(context, delay: delay),
        const SizedBox(height: Space.sm),
        Semantics(
          header: true,
          child: Text(
            plan.headline,
            style: context.text.displaySmall!.copyWith(
              color: white,
              fontSize: 48 * context.displayScale,
              height: 1,
              letterSpacing: -0.5,
            ),
          ),
        ).entrance(context, delay: delay + const Duration(milliseconds: 60)),
        const SizedBox(height: Space.md),
        Wrap(
          spacing: Space.md,
          runSpacing: Space.xs,
          children: [
            IconLabel(AppIcons.calendar, r.month == null ? 'Any time' : Dates.month(r.month!), color: white),
            if (r.days != null) IconLabel(AppIcons.clock, plural(r.days!, 'day'), color: white),
            if (r.budget != null) IconLabel(AppIcons.money, 'Under ${money(r.budget!)}', color: white),
            IconLabel(
              AppIcons.users,
              r.travellers == 1 ? 'Just you' : '${r.travellers} travellers',
              color: white,
            ),
          ],
        ).entrance(context, delay: delay + const Duration(milliseconds: 120)),
      ],
    );
  }
}

class _Sections {
  const _Sections({required this.plan, required this.top, required this.onDelete});

  final TripPlan plan;
  final Trip top;
  final VoidCallback onDelete;

  Widget stacked(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Request(plan: plan),
      const SizedBox(height: Space.xxl),
      _Picks(plan: plan),
      const SizedBox(height: Space.xxl),
      _DayByDay(plan: plan, top: top),
      if (plan.tips.isNotEmpty) ...[const SizedBox(height: Space.xxl), _Tips(tips: plan.tips)],
      const SizedBox(height: Space.xl),
      _Footer(plan: plan, onDelete: onDelete),
    ],
  );

  Widget wide(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        flex: 5,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Request(plan: plan),
            const SizedBox(height: Space.xxl),
            _Picks(plan: plan),
            if (plan.tips.isNotEmpty) ...[const SizedBox(height: Space.xxl), _Tips(tips: plan.tips)],
            const SizedBox(height: Space.xl),
            _Footer(plan: plan, onDelete: onDelete),
          ],
        ),
      ),
      const SizedBox(width: Space.giant),
      Expanded(
        flex: 6,
        child: _DayByDay(plan: plan, top: top),
      ),
    ],
  );
}

/// What was asked, in the traveller's words, and the plan's short answer.
class _Request extends StatelessWidget {
  const _Request({required this.plan});

  final TripPlan plan;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Icon(AppIcons.quote, size: 22, color: c.accent),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Text(
                plan.request.prompt,
                style: context.text.headlineSmall!.italic.copyWith(color: c.textMid, height: 1.25),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.lg),
        if (plan.summary.isNotEmpty)
          Text(plan.summary, style: context.text.bodyLarge!.copyWith(height: 1.55)),
      ],
    ).entrance(context);
  }
}

class _Picks extends ConsumerWidget {
  const _Picks({required this.plan});

  final TripPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    final picks = [
      for (final p in plan.picks)
        if (catalog.trip(p.tripId) case final trip?) (p, trip),
    ];
    final title = switch (picks.length) {
      1 => 'The one that fits',
      2 => 'Two that fit',
      _ => '${_words[picks.length] ?? picks.length} that fit',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Eyebrow('The picks'),
        const SizedBox(height: Space.xs),
        Text(title, style: context.text.headlineMedium),
        const SizedBox(height: Space.lg),
        _TopPick(pick: picks.first.$1, trip: picks.first.$2).entrance(context, index: 1),
        for (final (i, (pick, trip)) in picks.skip(1).indexed) ...[
          const SizedBox(height: Space.sm),
          _RunnerUp(plan: plan, pick: pick, trip: trip).entrance(context, index: 2 + i),
        ],
      ],
    );
  }

  static const _words = {3: 'Three', 4: 'Four', 5: 'Five'};
}

class _TopPick extends StatelessWidget {
  const _TopPick({required this.pick, required this.trip});

  final PlanPick pick;
  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(Space.lg),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: c.accent.withValues(alpha: 0.45)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            c.accent.withValues(alpha: context.isDark ? 0.12 : 0.08),
            c.surface1,
          ],
          stops: const [0, 0.6],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MatchRing(match: pick.match, size: 76),
              const SizedBox(width: Space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Eyebrow('Top pick · ${trip.country}', color: c.accent),
                    const SizedBox(height: 4),
                    Text(trip.title, style: context.text.headlineSmall!.copyWith(height: 1.1)),
                    const SizedBox(height: 2),
                    Text(trip.place, style: context.text.labelLarge!.copyWith(color: c.textMid)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.md),
          Text(pick.why, style: context.text.bodyLarge!.copyWith(height: 1.5)),
          const SizedBox(height: Space.md),
          Row(
            children: [
              PriceFrom(trip.priceFrom, suffix: 'a person'),
              const Spacer(),
              TextButton.icon(
                onPressed: () => openTrip(context, trip.id),
                iconAlignment: IconAlignment.end,
                icon: const Icon(AppIcons.arrowRight, size: 18),
                label: const Text('See the trip'),
                style: TextButton.styleFrom(foregroundColor: c.accent),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RunnerUp extends StatelessWidget {
  const _RunnerUp({required this.plan, required this.pick, required this.trip});

  final TripPlan plan;
  final PlanPick pick;
  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tag = tripHeroTag(trip.id, 'plan-${plan.id}');
    return Pressable(
      onTap: () => openTrip(context, trip.id, heroTag: tag),
      borderRadius: BorderRadius.circular(Radii.md),
      semanticLabel: '${trip.title}, ${trip.place}, ${pick.match} percent match. ${pick.why}',
      child: Container(
        padding: const EdgeInsets.all(Space.sm),
        decoration: BoxDecoration(
          color: c.surface1,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: context.scheme.outlineVariant, width: 0.8),
        ),
        child: ExcludeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(Radii.sm),
                child: SizedBox(
                  width: 92,
                  height: 116,
                  child: Hero(
                    tag: tag,
                    flightShuttleBuilder: tripHeroShuttle,
                    child: Photo(trip.hero, requestWidth: 300),
                  ),
                ),
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                trip.title,
                                style: context.text.titleMedium!.copyWith(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                '${trip.place} · ${trip.country}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.labelMedium!.copyWith(color: c.textMid),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: Space.xs),
                        MatchRing(match: pick.match, size: 44),
                      ],
                    ),
                    const SizedBox(height: Space.xs),
                    Text(
                      pick.why,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium!.copyWith(color: c.textMid, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayByDay extends StatelessWidget {
  const _DayByDay({required this.plan, required this.top});

  final TripPlan plan;
  final Trip top;

  @override
  Widget build(BuildContext context) {
    if (plan.days.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Eyebrow('Day by day'),
        const SizedBox(height: Space.xs),
        Text(top.place, style: context.text.headlineMedium),
        const SizedBox(height: Space.lg),
        DayTimeline(days: plan.days),
      ],
    );
  }
}

class _Tips extends StatelessWidget {
  const _Tips({required this.tips});

  final List<String> tips;

  static const _icons = [AppIcons.sun, AppIcons.sparkleFill, AppIcons.leaf, AppIcons.info];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Eyebrow('Good to know'),
        const SizedBox(height: Space.md),
        for (final (i, tip) in tips.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: c.accent.withValues(alpha: 0.12), shape: BoxShape.circle),
                  child: Icon(_icons[i % _icons.length], size: 18, color: c.accent),
                ),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Text(tip, style: context.text.bodyMedium!.copyWith(height: 1.5)),
                  ),
                ),
              ],
            ),
          ).entrance(context, index: i),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.plan, required this.onDelete});

  final TripPlan plan;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: Space.sm,
      runSpacing: Space.sm,
      children: [
        OutlinedButton.icon(
          onPressed: () =>
              context.go(Uri(path: '/plan', queryParameters: {'prompt': plan.request.prompt}).toString()),
          icon: const Icon(AppIcons.edit, size: 18),
          label: const Text('Edit the request'),
        ),
        TextButton.icon(
          onPressed: onDelete,
          icon: const Icon(AppIcons.trash, size: 18),
          label: const Text('Delete plan'),
          style: TextButton.styleFrom(foregroundColor: c.danger),
        ),
      ],
    );
  }
}

class _Gone extends StatelessWidget {
  const _Gone({required this.photo});

  final PhotoRef photo;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: BackButton(onPressed: () => goBack(context, fallback: '/plan')),
    ),
    body: Center(
      child: Padding(
        padding: EdgeInsets.all(context.gutter),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: EmptyState(
            photo: photo,
            icon: AppIcons.plan,
            title: 'This plan has gone elsewhere',
            message: 'It may have been deleted on another device. Plan a new one in a sentence.',
            actionLabel: 'Plan a trip',
            onAction: () => context.go('/plan'),
          ),
        ),
      ),
    ),
  );
}
