import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/design/icons.dart';
import '../../core/design/motion.dart';
import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';
import '../../core/design/typography.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/platform/adaptive.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/photo.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/plan.dart';
import '../../data/providers.dart';
import '../../data/services/planner/prompt_parser.dart';
import '../trip/widgets/trip_card.dart';
import 'composing_screen.dart';
import 'planner_controller.dart';
import 'widgets/planner_widgets.dart';

const _examples = [
  'Two weeks of street food and beaches in March, under \$4k',
  'Somewhere snowy for a long weekend in January',
  'Ten days for the two of us, somewhere warm in November',
  'A week of mountains and long hikes this summer',
  'Big cities and late nights with three friends in May',
  'Ancient ruins and good food in October, for a family of four',
  'Islands and diving, around \$2,500 each',
  'Our honeymoon: eight days, quiet and beautiful, in September',
];

/// The Plan tab: say what you're after in a sentence, nudge it with a few
/// chips, and get back a plan. Earlier plans are kept underneath (or beside,
/// on wide screens).
class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key, this.initialPrompt});

  /// Prefills the request, e.g. from "Edit request" on a saved plan.
  final String? initialPrompt;

  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  Timer? _typing;

  // What was picked by hand. 0 means "any", picked deliberately, which
  // overrides anything heard in the sentence; null defers to the sentence.
  int? _month;
  int? _days;
  double? _budget;
  int? _travellers;
  final _interests = <String>{};

  ParsedPrompt _heard = const ParsedPrompt();

  @override
  void initState() {
    super.initState();
    _text.addListener(_listen);
    _focus.addListener(() => setState(() {}));
    if (widget.initialPrompt != null) _text.text = widget.initialPrompt!;
  }

  @override
  void didUpdateWidget(PlannerScreen old) {
    super.didUpdateWidget(old);
    final prompt = widget.initialPrompt;
    if (prompt != null && prompt != old.initialPrompt) _text.text = prompt;
  }

  @override
  void dispose() {
    _typing?.cancel();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _listen() {
    final parser = ref.read(promptParserProvider);
    final heard = parser.parse(_text.text, currency: ref.read(settingsProvider).currency);
    setState(() => _heard = heard);
  }

  int? get _effectiveMonth => _month == 0 ? null : (_month ?? _heard.month);
  int? get _effectiveDays => _days == 0 ? null : (_days ?? _heard.days);
  double? get _effectiveBudget => _budget == 0 ? null : (_budget ?? _heard.budget);
  int get _effectiveTravellers => _travellers ?? _heard.travellers ?? 2;
  List<String> get _effectiveInterests => {..._interests, ..._heard.interests}.toList();

  bool get _canPlan =>
      _text.text.trim().isNotEmpty ||
      (_month ?? 0) > 0 ||
      (_days ?? 0) > 0 ||
      (_budget ?? 0) > 0 ||
      _interests.isNotEmpty;

  PlanRequest _request() {
    final text = _text.text.trim();
    return PlanRequest(
      prompt: text.isEmpty ? _describe() : text,
      month: _effectiveMonth,
      days: _effectiveDays,
      budget: _effectiveBudget,
      travellers: _effectiveTravellers,
      interests: _effectiveInterests,
    );
  }

  /// A sentence from the chips alone, for when nothing was typed.
  String _describe() {
    final catalog = ref.read(catalogProvider);
    final money = ref.read(moneyProvider);
    final parts = [
      if (_effectiveInterests.isNotEmpty) _effectiveInterests.map(catalog.categoryLabel).join(', '),
      if (_effectiveMonth != null) 'in ${Dates.month(_effectiveMonth!)}',
      if (_effectiveDays != null) 'for ${_effectiveDays!} days',
      if (_effectiveBudget != null) 'under ${money(_effectiveBudget!)} each',
    ];
    return parts.isEmpty ? 'Surprise me' : parts.join(', ');
  }

  void _plan() {
    if (!_canPlan) return;
    _typing?.cancel();
    _focus.unfocus();
    Haptics.tap(context);
    context.push('/plan/composing', extra: _request());
  }

  void _surprise() {
    Haptics.selection(context);
    final options = _examples.where((e) => e != _text.text).toList();
    final pick = options[math.Random().nextInt(options.length)];
    _typing?.cancel();
    void show(int n) => _text.value = TextEditingValue(
      text: pick.substring(0, n),
      selection: TextSelection.collapsed(offset: n),
    );
    if (Motion.of(context).reduced) return show(pick.length);
    var n = 0;
    _typing = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      n = math.min(n + 2, pick.length);
      show(n);
      if (n == pick.length) timer.cancel();
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide = context.windowClass.isAtLeastExpanded;
    final plans = ref.watch(plansProvider).value ?? const <TripPlan>[];

    final top = MediaQuery.paddingOf(context).top;
    final glow = Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: top + 420,
      child: const IgnorePointer(child: PlannerGlow()),
    );

    final form = _form(context, compact: context.windowClass.isCompact);

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            Expanded(
              flex: 6,
              child: Stack(
                children: [
                  glow,
                  _scroll(context, [
                    SliverToBoxAdapter(
                      child: MaxWidth(maxWidth: 640, alignment: Alignment.topLeft, child: form),
                    ),
                  ]),
                ],
              ),
            ),
            VerticalDivider(width: 1, thickness: 0.8, color: context.scheme.outlineVariant),
            Expanded(flex: 4, child: _PlansPane(plans: plans)),
          ],
        ),
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          glow,
          _scroll(context, [
            SliverToBoxAdapter(child: MaxWidth(maxWidth: 640, child: form)),
            if (plans.isNotEmpty)
              SliverToBoxAdapter(
                child: MaxWidth(
                  maxWidth: 640,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(context.gutter, Space.xxl, context.gutter, 0),
                    child: _PlansList(plans: plans),
                  ),
                ),
              ),
          ]),
        ],
      ),
    );
  }

  Widget _scroll(BuildContext context, List<Widget> slivers) {
    final padding = MediaQuery.paddingOf(context);
    return CustomScrollView(
      physics: adaptivePhysics(context),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(padding: EdgeInsets.only(top: padding.top + Space.xl)),
        ...slivers,
        SliverPadding(padding: EdgeInsets.only(bottom: padding.bottom + Space.giant)),
      ],
    );
  }

  Widget _form(BuildContext context, {required bool compact}) {
    final gutter = context.gutter;
    final claude = ref.watch(cloudPlannerProvider) != null;
    final c = context.colors;
    final catalog = ref.watch(catalogProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: Eyebrow('Trip planner')),
                  _EngineBadge(claude: claude),
                ],
              ),
              const SizedBox(height: Space.xs),
              Semantics(
                header: true,
                child: Text(
                  'What are you\nafter?',
                  style: context.text.displaySmall!.copyWith(
                    fontSize: 52 * context.displayScale,
                    height: 0.98,
                    letterSpacing: -0.5,
                  ),
                ),
              ).entrance(context),
              const SizedBox(height: Space.sm),
              Text(
                claude
                    ? 'Say it like you’d tell a friend. Claude reads all ${catalog.trips.length} trips and picks the ones that fit.'
                    : 'Say it like you’d tell a friend. We’ll match it to the best of our ${catalog.trips.length} trips, right on your phone.',
                style: context.text.bodyLarge!.copyWith(color: c.textMid, height: 1.4),
              ).entrance(context, index: 1),
              const SizedBox(height: Space.lg),
              _Composer(
                controller: _text,
                focus: _focus,
                heard: _heard,
                canPlan: _canPlan,
                onPlan: _plan,
                onSurprise: _surprise,
              ).entrance(context, index: 2),
            ],
          ),
        ),
        const SizedBox(height: Space.xl),
        ..._refine(context, compact: compact).indexed.map((e) => e.$2.entrance(context, index: 3 + e.$1)),
      ],
    );
  }

  List<Widget> _refine(BuildContext context, {required bool compact}) {
    final catalog = ref.watch(catalogProvider);
    final money = ref.watch(moneyProvider);
    final currency = money.currency;

    ChipState state(bool picked, bool heard) =>
        picked ? ChipState.picked : (heard ? ChipState.heard : ChipState.off);

    // Months.
    final months = [
      PlanChip(
        label: 'Any time',
        state: _month == 0 || (_month == null && _heard.month == null) ? ChipState.picked : ChipState.off,
        onTap: () => setState(() => _month = 0),
      ),
      for (var m = 1; m <= 12; m++)
        PlanChip(
          label: Dates.monthShort(m),
          state: state(_month == m, _month == null && _heard.month == m),
          onTap: () => setState(() => _month = _month == m ? null : m),
        ),
    ];

    // Lengths, plus whatever was heard if it isn't one of them.
    const lengths = [
      (4, 'Long weekend'),
      (7, 'A week'),
      (10, '10 days'),
      (14, 'Two weeks'),
      (21, 'Three weeks'),
    ];
    final heardDays = _days == null ? _heard.days : null;
    final days = [
      PlanChip(
        label: 'Any length',
        state: _days == 0 || (_days == null && _heard.days == null) ? ChipState.picked : ChipState.off,
        onTap: () => setState(() => _days = 0),
      ),
      if (heardDays != null && lengths.every((l) => l.$1 != heardDays))
        PlanChip(
          label: '$heardDays days',
          state: ChipState.heard,
          onTap: () => setState(() => _days = heardDays),
        ),
      for (final (value, label) in lengths)
        PlanChip(
          label: label,
          state: state(_days == value, heardDays == value),
          onTap: () => setState(() => _days = _days == value ? null : value),
        ),
    ];

    // Budgets: round numbers in the traveller's own currency.
    final budgets = [
      for (final usd in const [1500.0, 2500.0, 4000.0, 6000.0]) _niceLocal(usd, currency.perUsd),
    ];
    final heardBudget = _budget == null ? _heard.budget : null;
    bool near(double a, double b) => (a - b).abs() / b < 0.02;
    final budget = [
      PlanChip(
        label: 'Any budget',
        state: _budget == 0 || (_budget == null && _heard.budget == null) ? ChipState.picked : ChipState.off,
        onTap: () => setState(() => _budget = 0),
      ),
      if (heardBudget != null && budgets.every((b) => !near(b, heardBudget)))
        PlanChip(
          label: 'Under ${money(heardBudget)}',
          state: ChipState.heard,
          onTap: () => setState(() => _budget = heardBudget),
        ),
      for (final usd in budgets)
        PlanChip(
          label: 'Under ${money(usd)}',
          state: state(
            _budget != null && _budget! > 0 && near(_budget!, usd),
            heardBudget != null && near(heardBudget, usd),
          ),
          onTap: () => setState(() => _budget = _budget != null && near(_budget!, usd) ? null : usd),
        ),
    ];

    final interests = [
      for (final category in catalog.categories)
        PlanChip(
          label: category.label,
          icon: AppIcons.category(category.id),
          state: state(_interests.contains(category.id), _heard.interests.contains(category.id)),
          onTap: () => setState(() {
            if (!_interests.remove(category.id)) _interests.add(category.id);
          }),
        ),
    ];

    return [
      _RefineRow(label: 'When', icon: AppIcons.calendar, scroll: compact, children: months),
      _RefineRow(label: 'How long', icon: AppIcons.clock, scroll: compact, children: days),
      _RefineRow(label: 'Budget per person', icon: AppIcons.money, scroll: compact, children: budget),
      _RefineRow(
        label: 'Who’s going',
        icon: AppIcons.users,
        scroll: false,
        children: [
          _TravellerStepper(
            count: _effectiveTravellers,
            heard: _travellers == null && _heard.travellers != null,
            onChanged: (n) => setState(() => _travellers = n),
          ),
        ],
      ),
      _RefineRow(label: 'I’m into', icon: AppIcons.sparkleFill, scroll: false, children: interests),
    ];
  }

  /// [usd] in [perUsd] money, rounded to two significant figures, and back.
  static double _niceLocal(double usd, double perUsd) {
    final local = usd * perUsd;
    final magnitude = math.pow(10, (math.log(local) / math.ln10).floor() - 1).toDouble();
    return (local / magnitude).round() * magnitude / perUsd;
  }
}

/// Which brain is planning: Claude when Firebase is connected, otherwise
/// the on-device planner.
class _EngineBadge extends StatelessWidget {
  const _EngineBadge({required this.claude});

  final bool claude;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: claude ? 'Plans are written by Claude' : 'Plans are made on your phone, so they work offline',
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: c.surface1.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: context.scheme.outlineVariant, width: 0.8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(claude ? AppIcons.sparkleFill : AppIcons.monitor, size: 14, color: c.accent),
            const SizedBox(width: 6),
            Text(
              claude ? 'Claude' : 'On device',
              style: context.text.labelMedium!.copyWith(color: c.textMid),
            ),
          ],
        ),
      ),
    );
  }
}

/// The request box: a sentence, what the app heard in it, and the buttons.
class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focus,
    required this.heard,
    required this.canPlan,
    required this.onPlan,
    required this.onSurprise,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final ParsedPrompt heard;
  final bool canPlan;
  final VoidCallback onPlan;
  final VoidCallback onSurprise;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = Motion.of(context);
    final style = context.text.titleLarge!.copyWith(height: 1.35, fontWeight: FontWeight.w400);

    return AnimatedContainer(
      duration: motion.quick,
      padding: const EdgeInsets.fromLTRB(Space.md, Space.md, Space.sm, Space.sm),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(
          color: focus.hasFocus ? c.accent.withValues(alpha: 0.8) : context.scheme.outlineVariant,
          width: focus.hasFocus ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: (focus.hasFocus ? c.accent : Colors.black).withValues(alpha: context.isDark ? 0.18 : 0.08),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: Space.xs),
            child: Stack(
              children: [
                if (controller.text.isEmpty)
                  IgnorePointer(
                    child: _TypingHint(style: style.copyWith(color: c.textLow)),
                  ),
                TextField(
                  controller: controller,
                  focusNode: focus,
                  style: style,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 600,
                  textCapitalization: TextCapitalization.sentences,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => onPlan(),
                  cursorColor: c.accent,
                  // The theme's filled, outlined fields don't belong inside the card.
                  decoration: const InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    counterText: '',
                    hintText: 'Describe your trip',
                    hintStyle: TextStyle(color: Colors.transparent),
                  ),
                ),
              ],
            ),
          ),
          _HeardLine(heard: heard),
          const SizedBox(height: Space.sm),
          Row(
            children: [
              TextButton.icon(
                onPressed: onSurprise,
                icon: const Icon(AppIcons.shuffle, size: 18),
                label: const Text('Surprise me'),
                style: TextButton.styleFrom(foregroundColor: c.textMid),
              ),
              const Spacer(),
              SunsetButton(
                label: 'Plan it',
                icon: AppIcons.sparkleFill,
                expand: false,
                height: 48,
                onPressed: canPlan ? onPlan : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Example requests typed out and erased in turn, as the empty box's hint.
class _TypingHint extends StatefulWidget {
  const _TypingHint({required this.style});

  final TextStyle style;

  @override
  State<_TypingHint> createState() => _TypingHintState();
}

class _TypingHintState extends State<_TypingHint> {
  Timer? _timer;
  int _example = 0;
  int _length = 0;
  bool _erasing = false;
  int _hold = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    if (Motion.of(context).reduced) {
      _length = _examples.first.length;
      return;
    }
    _timer = Timer.periodic(const Duration(milliseconds: 45), (_) => _tick());
  }

  void _tick() {
    final text = _examples[_example];
    setState(() {
      if (_hold > 0) {
        _hold--;
      } else if (!_erasing) {
        _length++;
        if (_length >= text.length) {
          _erasing = true;
          _hold = 50;
        }
      } else {
        _length = math.max(0, _length - 3);
        if (_length == 0) {
          _erasing = false;
          _hold = 6;
          _example = (_example + 1) % _examples.length;
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _examples[_example];
    return ExcludeSemantics(
      child: Text(text.substring(0, _length.clamp(0, text.length)), style: widget.style),
    );
  }
}

/// What the app understood from the sentence, as small tokens that appear
/// while you type.
class _HeardLine extends ConsumerWidget {
  const _HeardLine({required this.heard});

  final ParsedPrompt heard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final money = ref.watch(moneyProvider);
    final catalog = ref.watch(catalogProvider);
    final places = {for (final id in heard.places) ?catalog.trip(id)?.country}.take(2);
    final tokens = [
      if (heard.month != null) Dates.month(heard.month!),
      if (heard.days != null) plural(heard.days!, 'day'),
      if (heard.budget != null) 'under ${money(heard.budget!)}',
      if (heard.travellers != null) heard.travellers == 1 ? 'solo' : '${heard.travellers} travellers',
      ...places,
      for (final i in heard.interests) catalog.categoryLabel(i).toLowerCase(),
      if (heard.warm) 'warm',
      if (heard.cool) 'cool',
    ];

    return AnimatedSize(
      duration: Motion.of(context).medium,
      curve: Ease.emphasized,
      alignment: Alignment.topLeft,
      child: tokens.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: Space.sm, right: Space.xs),
              child: Semantics(
                label: 'Heard: ${tokens.join(', ')}',
                excludeSemantics: true,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(AppIcons.check, size: 14, color: c.accent),
                    Text('Heard', style: context.text.labelMedium!.copyWith(color: c.accent)),
                    for (final token in tokens)
                      Container(
                        key: ValueKey(token),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: c.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(Radii.xs),
                        ),
                        child: Text(token, style: context.text.labelMedium!.copyWith(color: c.textHigh)),
                      ).popIn(context),
                  ],
                ),
              ),
            ),
    );
  }
}

/// A labelled row of chips; scrolls sideways on phones, wraps elsewhere.
class _RefineRow extends StatelessWidget {
  const _RefineRow({required this.label, required this.icon, required this.scroll, required this.children});

  final String label;
  final IconData icon;
  final bool scroll;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final gutter = context.gutter;
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: Row(
              children: [
                Icon(icon, size: 15, color: c.textLow),
                const SizedBox(width: 6),
                Text(label.toUpperCase(), style: context.text.labelSmall!.eyebrow.copyWith(color: c.textLow)),
              ],
            ),
          ),
          const SizedBox(height: Space.xs),
          if (scroll)
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: adaptivePhysics(context),
                padding: EdgeInsets.symmetric(horizontal: gutter),
                itemCount: children.length,
                separatorBuilder: (_, _) => const SizedBox(width: Space.xs),
                itemBuilder: (_, i) => children[i],
              ),
            )
          else
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: Wrap(spacing: Space.xs, runSpacing: Space.xs, children: children),
            ),
        ],
      ),
    );
  }
}

class _TravellerStepper extends StatelessWidget {
  const _TravellerStepper({required this.count, required this.heard, required this.onChanged});

  final int count;
  final bool heard;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget button(IconData icon, String tooltip, int? next) => IconButton(
      tooltip: tooltip,
      onPressed: next == null
          ? null
          : () {
              Haptics.selection(context);
              onChanged(next);
            },
      icon: Icon(icon, size: 18),
      style: IconButton.styleFrom(
        backgroundColor: c.surface2,
        disabledBackgroundColor: c.surface1,
        fixedSize: const Size.square(40),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: heard ? c.accent.withValues(alpha: 0.7) : context.scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(AppIcons.minus, 'Fewer travellers', count > 1 ? count - 1 : null),
          SizedBox(
            width: 128,
            child: Semantics(
              liveRegion: true,
              child: Text(
                count == 1 ? 'Just me' : '$count travellers',
                textAlign: TextAlign.center,
                style: context.text.titleSmall!.copyWith(color: heard ? c.accent : c.textHigh).tabular,
              ),
            ),
          ),
          button(AppIcons.plus, 'More travellers', count < 12 ? count + 1 : null),
        ],
      ),
    );
  }
}

String _when(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return Dates.short(d);
}

/// Saved plans, newest first. Swipe one away to delete it.
class _PlansList extends StatelessWidget {
  const _PlansList({required this.plans});

  final List<TripPlan> plans;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Eyebrow('Your plans'),
        const SizedBox(height: Space.xs),
        Text(plural(plans.length, 'plan'), style: context.text.headlineSmall),
        const SizedBox(height: Space.md),
        for (final (i, plan) in plans.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.sm),
            child: PlanTile(key: ValueKey(plan.id), plan: plan).entrance(context, index: i),
          ),
      ],
    );
  }
}

/// The right-hand pane on wide screens: saved plans, or a note about them.
class _PlansPane extends ConsumerWidget {
  const _PlansPane({required this.plans});

  final List<TripPlan> plans;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final padding = MediaQuery.paddingOf(context);
    final catalog = ref.watch(catalogProvider);
    if (plans.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(context.gutter),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: EmptyState(
              photo: catalog.scenes['planner'] ?? catalog.trips.first.hero,
              icon: AppIcons.plan,
              title: 'Your plans land here',
              message: 'Every plan is kept, so you can come back to it, share it or book from it.',
            ),
          ),
        ),
      );
    }
    return ListView(
      physics: adaptivePhysics(context),
      padding: EdgeInsets.fromLTRB(Space.lg, padding.top + Space.xl, Space.lg, padding.bottom + Space.xxl),
      children: [_PlansList(plans: plans)],
    );
  }
}

/// A saved plan: the top pick's photo, the headline, when, and the match.
class PlanTile extends ConsumerWidget {
  const PlanTile({super.key, required this.plan});

  final TripPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final catalog = ref.watch(catalogProvider);
    final top = catalog.trip(plan.picks.first.tripId);
    if (top == null) return const SizedBox.shrink();

    final tile = Pressable(
      onTap: () => context.push('/plan/result/${plan.id}', extra: plan),
      borderRadius: BorderRadius.circular(Radii.md),
      semanticLabel: '${plan.headline}. Top pick ${top.place}, ${plan.picks.first.match} percent match',
      child: Container(
        padding: const EdgeInsets.all(Space.xs + 2),
        decoration: BoxDecoration(
          color: c.surface1,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: context.scheme.outlineVariant, width: 0.8),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(Radii.sm),
              child: SizedBox(
                width: 64,
                height: 80,
                child: Hero(
                  tag: planHeroTag(plan.id),
                  flightShuttleBuilder: tripHeroShuttle,
                  child: Photo(top.hero, requestWidth: 200),
                ),
              ),
            ),
            const SizedBox(width: Space.md),
            Expanded(
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.headline,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium!.copyWith(fontWeight: FontWeight.w600, height: 1.25),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          plan.byClaude ? AppIcons.sparkleFill : AppIcons.monitor,
                          size: 13,
                          color: c.textLow,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            '${top.place} · ${_when(plan.createdAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.labelMedium!.copyWith(color: c.textMid),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: Space.sm),
            MatchRing(match: plan.picks.first.match, size: 44),
            const SizedBox(width: Space.xs),
          ],
        ),
      ),
    );

    return Dismissible(
      key: ValueKey('dismiss-${plan.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: Space.lg),
        decoration: BoxDecoration(
          color: c.danger.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(Radii.md),
        ),
        child: Icon(AppIcons.trash, color: c.danger),
      ),
      onDismissed: (_) {
        Haptics.warning();
        final actions = ref.read(userActionsProvider);
        actions.deletePlan(plan.id);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: const Text('Plan deleted'),
              action: SnackBarAction(label: 'Undo', onPressed: () => actions.putPlan(plan)),
            ),
          );
      },
      child: tile,
    );
  }
}
