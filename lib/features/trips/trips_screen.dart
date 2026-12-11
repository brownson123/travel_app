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
import '../../data/models/booking.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';
import 'widgets/countdown.dart';

/// Booked trips: the next one large with a live countdown, the rest below,
/// and past or cancelled trips one tap away.
class TripsScreen extends ConsumerStatefulWidget {
  const TripsScreen({super.key});

  @override
  ConsumerState<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends ConsumerState<TripsScreen> {
  bool _past = false;

  @override
  Widget build(BuildContext context) {
    final bookings = ref.watch(bookingsProvider).value;
    final catalog = ref.watch(catalogProvider);
    final now = DateTime.now();
    final upcoming = [...?bookings?.where((b) => b.isUpcoming(now))]
      ..sort((a, b) => a.start.compareTo(b.start));
    final past = [...?bookings?.where((b) => !b.isUpcoming(now))]..sort((a, b) => b.start.compareTo(a.start));
    final shown = _past ? past : upcoming;
    final gutter = context.gutter;
    final padding = MediaQuery.paddingOf(context);

    Trip? tripOf(Booking b) => catalog.trip(b.tripId);

    return Scaffold(
      body: CustomScrollView(
        physics: adaptivePhysics(context),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, padding.top + Space.xl, gutter, Space.lg),
            sliver: SliverToBoxAdapter(
              child: MaxWidth(
                maxWidth: 760,
                alignment: Alignment.topLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Eyebrow('Your journeys'),
                    const SizedBox(height: Space.xs),
                    Semantics(header: true, child: Text('Trips', style: context.text.displaySmall)),
                    if (bookings != null && bookings.isNotEmpty) ...[
                      const SizedBox(height: Space.lg),
                      Row(
                        children: [
                          PillButton(
                            label: 'Upcoming · ${upcoming.length}',
                            selected: !_past,
                            onPressed: () => setState(() => _past = false),
                          ),
                          const SizedBox(width: Space.xs),
                          PillButton(
                            label: 'Past · ${past.length}',
                            selected: _past,
                            onPressed: () => setState(() => _past = true),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (bookings == null)
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              sliver: const SliverToBoxAdapter(child: Skeleton(height: 420, radius: Radii.lg)),
            )
          else if (bookings.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(gutter, 0, gutter, padding.bottom + Space.xxl),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: EmptyState(
                      photo: catalog.scenes['empty_trips'] ?? catalog.trips.first.hero,
                      icon: AppIcons.trips,
                      title: 'Nothing booked, yet',
                      message: 'Book a trip and its pass lives here, with a countdown and a packing list.',
                      actionLabel: 'Find a trip',
                      onAction: () => context.go('/explore'),
                    ).entrance(context),
                  ),
                ),
              ),
            )
          else if (shown.isEmpty)
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              sliver: SliverToBoxAdapter(
                child: _Quiet(
                  message: _past ? 'Trips you’ve taken will show up here.' : 'Nothing coming up. Where next?',
                  action: _past ? null : () => context.go('/explore'),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(gutter, 0, gutter, padding.bottom + Space.xxl),
              sliver: SliverList.list(
                children: [
                  for (final (i, booking) in shown.indexed)
                    if (tripOf(booking) case final trip?)
                      MaxWidth(
                        maxWidth: 760,
                        alignment: Alignment.topLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: Space.sm),
                          child:
                              (i == 0 && !_past
                                      ? _NextTrip(booking: booking, trip: trip)
                                      : _BookingRow(booking: booking, trip: trip, now: now))
                                  .entrance(context, index: i),
                        ),
                      ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

void _openPass(BuildContext context, Booking booking) => context.push('/trips/${booking.id}');

/// The next trip, big, with the countdown over its photo.
class _NextTrip extends StatelessWidget {
  const _NextTrip({required this.booking, required this.trip});

  final Booking booking;
  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final compact = context.windowClass.isCompact;
    final white = Colors.white.withValues(alpha: 0.82);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.md),
      child: Pressable(
        onTap: () => _openPass(context, booking),
        borderRadius: Radii.cardRadius,
        semanticLabel:
            'Next trip: ${trip.title}, ${Dates.range(booking.start, booking.end)}. Opens the trip pass.',
        child: ClipRRect(
          borderRadius: Radii.cardRadius,
          child: AspectRatio(
            aspectRatio: compact ? 0.8 : 1.5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Photo(trip.hero),
                const Scrim(top: 0.3, bottom: 0.94, bottomStart: 0.2),
                const Positioned(
                  top: Space.md,
                  left: Space.md,
                  child: PhotoTag('Next up', icon: AppIcons.plane),
                ),
                Positioned(
                  left: Space.lg,
                  right: Space.lg,
                  bottom: Space.lg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Eyebrow('${trip.place} · ${Dates.range(booking.start, booking.end)}', color: white),
                      const SizedBox(height: 6),
                      Text(trip.title, style: context.text.displaySmall!.copyWith(color: Colors.white)),
                      const SizedBox(height: Space.lg),
                      Countdown(start: booking.start, end: booking.end, onPhoto: true),
                      const SizedBox(height: Space.lg),
                      Row(
                        children: [
                          Text(
                            booking.reference,
                            style: context.text.labelLarge!.monoStyle.copyWith(color: white),
                          ),
                          const Spacer(),
                          Text('Trip pass', style: context.text.labelLarge!.copyWith(color: Colors.white)),
                          const SizedBox(width: 4),
                          const Icon(AppIcons.arrowRight, size: 16, color: Colors.white),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BookingRow extends StatelessWidget {
  const _BookingRow({required this.booking, required this.trip, required this.now});

  final Booking booking;
  final Trip trip;
  final DateTime now;

  static const _greyscale = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final status = booking.isCancelled
        ? ('Cancelled', c.danger)
        : booking.isUpcoming(now)
        ? ('In ${plural(booking.start.difference(now).inDays.clamp(0, 9999), 'day')}', c.accent)
        : ('Completed', c.textMid);
    final photo = Photo(trip.hero, requestWidth: 240);

    return Pressable(
      onTap: () => _openPass(context, booking),
      borderRadius: BorderRadius.circular(Radii.md),
      semanticLabel:
          '${trip.title}, ${Dates.range(booking.start, booking.end)}. ${status.$1}. Opens the trip pass.',
      child: Container(
        padding: const EdgeInsets.all(Space.sm),
        decoration: BoxDecoration(
          color: c.surface1,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: context.scheme.outlineVariant, width: 0.8),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(Radii.sm),
              child: SizedBox.square(
                dimension: 76,
                child: booking.isCancelled ? ColorFiltered(colorFilter: _greyscale, child: photo) : photo,
              ),
            ),
            const SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trip.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.headlineSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${trip.country} · ${Dates.range(booking.start, booking.end)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall!.copyWith(color: c.textMid),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        booking.reference,
                        style: context.text.labelMedium!.monoStyle.copyWith(color: c.textMid),
                      ),
                      const SizedBox(width: Space.sm),
                      Text(status.$1, style: context.text.labelMedium!.copyWith(color: status.$2)),
                    ],
                  ),
                ],
              ),
            ),
            Icon(AppIcons.caretRight, size: 16, color: c.textLow),
            const SizedBox(width: Space.xs),
          ],
        ),
      ),
    );
  }
}

class _Quiet extends StatelessWidget {
  const _Quiet({required this.message, this.action});

  final String message;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: context.text.headlineSmall!.copyWith(color: context.colors.textMid)),
          if (action != null) ...[
            const SizedBox(height: Space.lg),
            SunsetButton(label: 'Explore trips', expand: false, onPressed: action),
          ],
        ],
      ).entrance(context),
    );
  }
}
