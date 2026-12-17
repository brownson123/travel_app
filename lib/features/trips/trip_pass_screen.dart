import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/design/icons.dart';
import '../../core/design/motion.dart';
import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/platform/adaptive.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/booking.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';
import 'trip_actions.dart';
import 'widgets/countdown.dart';
import 'widgets/packing_list.dart';
import 'widgets/ticket.dart';

/// Everything for one booked trip: the countdown, the pass, calendar,
/// sharing and reminders, the weather to expect, and the packing list.
/// Large tablets put the pass on the left and the rest beside it.
class TripPassScreen extends ConsumerWidget {
  const TripPassScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(bookingsProvider).value;
    final catalog = ref.watch(catalogProvider);
    final booking = bookings?.where((b) => b.id == bookingId).firstOrNull;
    final trip = booking == null ? null : catalog.trip(booking.tripId);

    if (bookings == null) return const Scaffold(body: Center(child: CircularProgressIndicator.adaptive()));
    if (booking == null || trip == null) return _NotFound(catalog: catalog);

    final wide = context.windowClass.isAtLeastExpanded;
    final gutter = context.gutter;
    final padding = MediaQuery.paddingOf(context);
    final tier = catalog.roomTier(booking.roomTierId).name;

    final pass = [
      if (!booking.isCancelled) ...[
        _CountdownBlock(booking: booking, trip: trip),
        const SizedBox(height: Space.xl),
      ],
      TripTicket(
        booking: booking,
        trip: trip,
        tierName: tier,
      ).entrance(context, delay: const Duration(milliseconds: 80)),
    ];
    final details = [
      if (booking.isCancelled)
        _Cancelled(trip: trip)
      else ...[
        _Actions(booking: booking, trip: trip),
        const SizedBox(height: Space.xl),
        _Expect(booking: booking, trip: trip),
        const SizedBox(height: Space.xxl),
        PackingList(
          items: packingFor(booking, trip),
          suggested: suggestedPacking(trip, booking.start).toSet(),
          onChanged: (items) => ref.read(userActionsProvider).putBooking(booking.copyWith(packing: items)),
        ),
        if (booking.isUpcoming(DateTime.now())) ...[
          const SizedBox(height: Space.xxl),
          Center(
            child: TextButton.icon(
              onPressed: () => cancelBooking(context, ref, booking, trip),
              style: TextButton.styleFrom(foregroundColor: context.colors.danger),
              icon: const Icon(AppIcons.trash, size: 18),
              label: const Text('Cancel this trip'),
            ),
          ),
        ],
      ],
    ];

    return Scaffold(
      body: CustomScrollView(
        physics: adaptivePhysics(context),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(gutter - 8, padding.top + Space.xs, gutter - 8, Space.sm),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => goBack(context, fallback: '/trips'),
                    icon: Icon(context.isCupertino ? AppIcons.back : AppIcons.backAndroid),
                  ),
                  Expanded(
                    child: Text('Trip pass', textAlign: TextAlign.center, style: context.text.titleMedium),
                  ),
                  Builder(
                    builder: (buttonContext) => IconButton(
                      tooltip: 'Share trip',
                      onPressed: () => shareBooking(buttonContext, booking, trip),
                      icon: Icon(context.isCupertino ? AppIcons.shareIos : AppIcons.share),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, Space.sm, gutter, padding.bottom + Space.huge),
            sliver: SliverToBoxAdapter(
              child: MaxWidth(
                maxWidth: wide ? 1080 : 520,
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: pass),
                          ),
                          const SizedBox(width: Space.huge),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: details),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ...pass,
                          const SizedBox(height: Space.xl),
                          ...details,
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CountdownBlock extends StatelessWidget {
  const _CountdownBlock({required this.booking, required this.trip});

  final Booking booking;
  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final started = !DateTime.now().isBefore(booking.start);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(started ? 'You’re in ${trip.place}' : '${trip.place} in'),
        const SizedBox(height: Space.sm),
        Countdown(start: booking.start, end: booking.end, large: true),
      ],
    ).entrance(context);
  }
}

class _Actions extends ConsumerWidget {
  const _Actions({required this.booking, required this.trip});

  final Booking booking;
  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _Action(
            icon: AppIcons.calendarPlus,
            label: 'Calendar',
            onTap: () => addTripToCalendar(context, booking, trip),
          ),
        ),
        Expanded(
          child: Builder(
            builder: (buttonContext) => _Action(
              icon: context.isCupertino ? AppIcons.shareIos : AppIcons.share,
              label: 'Share',
              onTap: () => shareBooking(buttonContext, booking, trip),
            ),
          ),
        ),
        Expanded(
          child: Consumer(
            builder: (context, ref, _) {
              // The Profile switch overrides each trip's own choice.
              final on = booking.reminders && ref.watch(settingsProvider.select((s) => s.notifications));
              return _Action(
                icon: on ? AppIcons.bellOn : AppIcons.bell,
                label: on ? 'Reminders on' : 'Reminders',
                active: on,
                onTap: () => setReminders(context, ref, booking, trip, !on),
              );
            },
          ),
        ),
        Expanded(
          child: _Action(
            icon: AppIcons.arrowUpRight,
            label: 'Trip details',
            onTap: () => context.push('/trips/trip/${trip.id}'),
          ),
        ),
      ],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap, this.active = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final duration = Motion.of(context).medium;
    return Semantics(
      button: true,
      toggled: label.startsWith('Reminders') ? active : null,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        haptic: false,
        borderRadius: BorderRadius.circular(Radii.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.xs),
          child: Column(
            children: [
              AnimatedContainer(
                duration: duration,
                curve: Ease.emphasized,
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active ? null : c.surface2,
                  gradient: active ? c.sunset : null,
                  border: active ? null : Border.all(color: context.scheme.outlineVariant, width: 0.8),
                ),
                child: Icon(icon, size: 22, color: active ? const Color(0xFF1A1210) : c.textHigh),
              ),
              const SizedBox(height: Space.xs),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelMedium!.copyWith(color: active ? c.accent : c.textMid),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The weather that month, from the trip's climate averages.
class _Expect extends ConsumerWidget {
  const _Expect({required this.booking, required this.trip});

  final Booking booking;
  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final c = context.colors;
    final m = booking.start.month - 1;
    final high = trip.climate.high[m];
    final low = trip.climate.low[m];
    final rain = trip.climate.rain[m];
    final best = trip.bestMonths.contains(booking.start.month);

    Widget stat(String value, String label) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: context.text.headlineMedium),
          const SizedBox(height: 2),
          Text(label, style: context.text.labelMedium!.copyWith(color: c.textMid)),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(Space.lg),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: context.scheme.outlineVariant, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(AppIcons.thermometer, size: 18, color: c.accent),
              const SizedBox(width: Space.xs),
              Expanded(
                child: Text(
                  '${trip.place} in ${Dates.month(booking.start.month)}',
                  style: context.text.titleMedium,
                ),
              ),
              if (best)
                Text(
                  'Best time to go',
                  style: context.text.labelMedium!.copyWith(color: c.lagoon, fontWeight: FontWeight.w600),
                ),
            ],
          ),
          const SizedBox(height: Space.md),
          Row(
            children: [
              stat(units.temp(high), 'average high'),
              stat(units.temp(low), 'average low'),
              stat(units.rain(rain), 'rain that month'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Cancelled extends StatelessWidget {
  const _Cancelled({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('This trip was cancelled.', style: context.text.headlineMedium),
        const SizedBox(height: Space.xs),
        Text(
          'Nothing more to do. If plans change again, it’s still on offer.',
          style: context.text.bodyMedium!.copyWith(color: context.colors.textMid),
        ),
        const SizedBox(height: Space.lg),
        SunsetButton(
          label: 'Book it again',
          expand: false,
          onPressed: () => context.push('/book/${trip.id}'),
        ),
      ],
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound({required this.catalog});

  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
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
                title: 'We can’t find that booking',
                message: 'It may belong to another account. Your trips are all in the Trips tab.',
                actionLabel: 'Go to Trips',
                onAction: () => context.go('/trips'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
