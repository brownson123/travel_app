import 'dart:math' as math;

import 'package:animations/animations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/design/icons.dart';
import '../../core/design/motion.dart';
import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/platform/adaptive.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/photo.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';
import 'booking_draft.dart';
import 'widgets/booking_steps.dart';
import 'widgets/hold_to_confirm.dart';
import 'widgets/trip_calendar.dart';

/// Booking in four steps: dates, travellers and rooms, extras, review. The
/// total follows every change; the last step books with a press and hold.
/// Large tablets keep the trip and the running price in a pane alongside.
class BookingFlowScreen extends ConsumerStatefulWidget {
  const BookingFlowScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends ConsumerState<BookingFlowScreen> {
  static const _steps = ['Dates', 'Travellers', 'Extras', 'Review'];
  static const _contentWidth = 640.0;

  int _step = 0;
  bool _reverse = false;
  late BookingDraft _draft;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
    final known = user != null && !user.isGuest;
    _draft = BookingDraft(leadName: known ? user.name : '', email: user?.email ?? '');
  }

  DateTime get _earliest => DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 7));

  void _go(int step) {
    if (step == _step) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _reverse = step < _step;
      _step = step;
    });
  }

  bool get _canContinue => switch (_step) {
    0 => _draft.start != null,
    3 => _draft.start != null && _draft.hasValidLead,
    _ => true,
  };

  Future<void> _confirm(Trip trip, Catalog catalog) async {
    final booking = _draft.toBooking(trip, catalog);
    await ref.read(userActionsProvider).putBooking(booking);
    if (!mounted) return;
    context.pushReplacement('/booked/${booking.id}');
  }

  void _update(BookingDraft draft) => setState(() => _draft = draft);

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final trip = catalog.trip(widget.tripId);
    if (trip == null) return const _Missing();

    final wide = context.windowClass.isAtLeastExpanded;
    final flow = Column(
      children: [
        _Header(
          trip: trip,
          step: _step,
          steps: _steps,
          onBack: _step > 0 ? () => _go(_step - 1) : null,
          onClose: () => Navigator.of(context).maybePop(),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final side = math.max(context.gutter, (constraints.maxWidth - _contentWidth) / 2);
              final padding = EdgeInsets.fromLTRB(side, Space.lg, side, Space.xxxl);
              return PageTransitionSwitcher(
                reverse: _reverse,
                duration: Motion.of(context).slow,
                transitionBuilder: (child, primary, secondary) => SharedAxisTransition(
                  animation: primary,
                  secondaryAnimation: secondary,
                  transitionType: SharedAxisTransitionType.horizontal,
                  fillColor: Colors.transparent,
                  child: child,
                ),
                child: KeyedSubtree(
                  key: ValueKey(_step),
                  child: switch (_step) {
                    0 => _DatesStep(
                      trip: trip,
                      start: _draft.start,
                      earliest: _earliest,
                      side: side,
                      onPick: (d) => _update(_draft.copyWith(start: d)),
                    ),
                    1 => TravellersStep(
                      trip: trip,
                      catalog: catalog,
                      draft: _draft,
                      padding: padding,
                      onChanged: _update,
                    ),
                    2 => ExtrasStep(
                      trip: trip,
                      catalog: catalog,
                      draft: _draft,
                      padding: padding,
                      onChanged: _update,
                    ),
                    _ => ReviewStep(
                      trip: trip,
                      catalog: catalog,
                      draft: _draft,
                      padding: padding,
                      onEdit: _go,
                      onChanged: _update,
                    ),
                  },
                ),
              );
            },
          ),
        ),
        _Footer(
          total: _draft.quote(trip, catalog).total,
          caption: _caption(trip),
          maxWidth: _contentWidth,
          hold: _step == _steps.length - 1,
          action: _step < _steps.length - 1
              ? SunsetButton(
                  label: 'Continue',
                  expand: false,
                  trailing: const Icon(AppIcons.arrowRight, size: 18),
                  onPressed: _canContinue ? () => _go(_step + 1) : null,
                )
              : HoldToConfirm(
                  label: 'Hold to book',
                  enabled: _canContinue,
                  onConfirmed: () => _confirm(trip, catalog),
                ),
        ),
      ],
    );

    return PopScope(
      // Back steps back through the flow before it closes it.
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0) _go(_step - 1);
      },
      child: Scaffold(
        body: wide
            ? Row(
                children: [
                  SizedBox(
                    width: (MediaQuery.sizeOf(context).width * 0.38).clamp(360.0, 520.0),
                    child: _SummaryPane(trip: trip, draft: _draft),
                  ),
                  Expanded(child: flow),
                ],
              )
            : flow,
      ),
    );
  }

  String _caption(Trip trip) {
    if (_step == 0) {
      final start = _draft.start;
      return start == null ? 'Pick a first day' : Dates.range(start, _draft.endFor(trip)!);
    }
    return 'Total for ${plural(_draft.travellers, 'traveller')}';
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.trip,
    required this.step,
    required this.steps,
    required this.onBack,
    required this.onClose,
  });

  final Trip trip;
  final int step;
  final List<String> steps;
  final VoidCallback? onBack;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gutter = context.gutter;
    final duration = Motion.of(context).slow;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        gutter - 8,
        MediaQuery.paddingOf(context).top + Space.xs,
        gutter - 8,
        Space.sm,
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: onBack == null ? 'Close' : 'Back',
                onPressed: onBack ?? onClose,
                icon: Icon(
                  onBack == null
                      ? AppIcons.close
                      : (context.isCupertino ? AppIcons.back : AppIcons.backAndroid),
                  color: c.textHigh,
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      trip.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelMedium!.copyWith(color: c.textMid),
                    ),
                    const SizedBox(height: 2),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        'Step ${step + 1} of ${steps.length}: ${steps[step]}',
                        style: context.text.titleMedium,
                      ),
                    ),
                  ],
                ),
              ),
              // Mirrors the leading button so the title stays centred.
              if (onBack != null)
                IconButton(
                  tooltip: 'Close',
                  onPressed: onClose,
                  icon: Icon(AppIcons.close, color: c.textHigh),
                )
              else
                const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: Space.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ExcludeSemantics(
              child: Row(
                children: [
                  for (var i = 0; i < steps.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: SizedBox(
                          height: 4,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ColoredBox(color: c.surface3),
                              AnimatedFractionallySizedBox(
                                duration: duration,
                                curve: Ease.emphasized,
                                alignment: Alignment.centerLeft,
                                widthFactor: i <= step ? 1 : 0,
                                child: DecoratedBox(decoration: BoxDecoration(gradient: c.sunset)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DatesStep extends StatelessWidget {
  const _DatesStep({
    required this.trip,
    required this.start,
    required this.earliest,
    required this.side,
    required this.onPick,
  });

  final Trip trip;
  final DateTime? start;
  final DateTime earliest;
  final double side;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    final nights = trip.durationDays - 1;
    return CustomScrollView(
      physics: adaptivePhysics(context),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(side, Space.lg, side, 0),
          sliver: SliverToBoxAdapter(
            child: StepIntro(
              title: 'When do you want to go?',
              body:
                  '${trip.durationDays} days, ${plural(nights, 'night')}. Pick your first day. '
                  'Dots mark the best time to go: ${Dates.monthSpans(trip.bestMonths)}.',
            ),
          ),
        ),
        SliverPersistentHeader(
          pinned: true,
          delegate: _WeekdaysHeader(side: side, background: context.colors.bg),
        ),
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: side),
          sliver: TripCalendar(
            start: start,
            lengthDays: trip.durationDays,
            bestMonths: trip.bestMonths,
            earliest: earliest,
            onPick: onPick,
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: Space.xxl)),
      ],
    );
  }
}

class _WeekdaysHeader extends SliverPersistentHeaderDelegate {
  const _WeekdaysHeader({required this.side, required this.background});

  final double side;
  final Color background;

  @override
  double get minExtent => 36;

  @override
  double get maxExtent => 36;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: background,
      padding: EdgeInsets.symmetric(horizontal: side),
      alignment: Alignment.center,
      child: const CalendarWeekdays(),
    );
  }

  @override
  bool shouldRebuild(_WeekdaysHeader oldDelegate) =>
      oldDelegate.side != side || oldDelegate.background != background;
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.total,
    required this.caption,
    required this.action,
    required this.maxWidth,
    required this.hold,
  });

  final double total;
  final String caption;
  final Widget action;
  final double maxWidth;

  /// The hold button takes the larger share of the row.
  final bool hold;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gutter = context.gutter;
    return Container(
      decoration: BoxDecoration(
        color: c.bg,
        border: Border(top: BorderSide(color: context.scheme.outlineVariant, width: 0.8)),
      ),
      padding: EdgeInsets.fromLTRB(gutter, Space.sm, gutter, Space.sm + MediaQuery.paddingOf(context).bottom),
      child: MaxWidth(
        maxWidth: maxWidth,
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedPrice(total, style: context.text.headlineSmall),
                  const SizedBox(height: 2),
                  Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall!.copyWith(color: c.textMid),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Space.md),
            if (hold) Expanded(flex: 2, child: action) else action,
          ],
        ),
      ),
    );
  }
}

/// Large tablets: the trip and the live price beside the steps.
class _SummaryPane extends ConsumerWidget {
  const _SummaryPane({required this.trip, required this.draft});

  final Trip trip;
  final BookingDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    final c = context.colors;
    final start = draft.start;
    return ColoredBox(
      color: c.surface1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Photo(trip.hero, semanticLabel: '${trip.place}, ${trip.country}'),
                const Scrim(top: 0.2, bottom: 0.9, bottomStart: 0.3),
                Positioned(
                  left: Space.xl,
                  right: Space.xl,
                  bottom: Space.xl,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Eyebrow('${trip.place} · ${trip.country}', color: Colors.white.withValues(alpha: 0.85)),
                      const SizedBox(height: 6),
                      Text(trip.title, style: context.text.displaySmall!.copyWith(color: Colors.white)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 6,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                Space.xl,
                Space.xl,
                Space.xl,
                Space.xl + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                IconLabel(
                  AppIcons.calendar,
                  start == null ? 'Dates not picked yet' : Dates.range(start, draft.endFor(trip)!),
                ),
                const SizedBox(height: Space.xs),
                IconLabel(AppIcons.users, plural(draft.travellers, 'traveller')),
                const SizedBox(height: Space.xs),
                IconLabel(AppIcons.bed, '${catalog.roomTier(draft.tierId).name} rooms'),
                const SizedBox(height: Space.lg),
                PriceBreakdown(quote: draft.quote(trip, catalog), dense: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Missing extends ConsumerWidget {
  const _Missing();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(context.gutter),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: EmptyState(
                photo: catalog.scenes['empty_trips'] ?? catalog.trips.first.hero,
                icon: AppIcons.warning,
                title: 'That trip isn’t available',
                message: 'It may have been retired. There are plenty more to choose from.',
                actionLabel: 'Close',
                onAction: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
