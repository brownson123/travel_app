import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/design/icons.dart';
import '../../core/design/motion.dart';
import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/platform/adaptive.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/photo.dart';
import '../../data/models/booking.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';
import '../trips/trip_actions.dart';
import '../trips/widgets/ticket.dart';

/// The payoff: the trip's photo, blurred, and the trip pass printing out of
/// a slot, a few millimetres at a time, with a tick you can feel for each.
class BookingConfirmedScreen extends ConsumerStatefulWidget {
  const BookingConfirmedScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<BookingConfirmedScreen> createState() => _BookingConfirmedScreenState();
}

class _BookingConfirmedScreenState extends ConsumerState<BookingConfirmedScreen>
    with TickerProviderStateMixin {
  static const _feeds = 9;

  late final AnimationController _print = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );
  late final AnimationController _shine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  Timer? _start;
  final _scroll = ScrollController();
  int _feed = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.of(context).reduced) {
      _print.value = 1;
      return;
    }
    _print.addListener(_onFeed);
    // Let the page fade in before the printer starts.
    _start = Timer(const Duration(milliseconds: 650), () async {
      await _print.forward();
      if (!mounted) return;
      Haptics.success();
      // Bring the buttons under the ticket into view as the gloss passes.
      if (_scroll.hasClients && _scroll.position.maxScrollExtent > 0) {
        unawaited(
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 900),
            curve: Ease.emphasized,
          ),
        );
      }
      await _shine.forward();
    });
  }

  /// A light tick each time the paper feeds forward.
  void _onFeed() {
    final feed = (_print.value * _feeds).floor();
    if (feed > _feed) {
      _feed = feed;
      if (context.isCupertino) HapticFeedback.lightImpact();
    }
  }

  @override
  void dispose() {
    _start?.cancel();
    _print.dispose();
    _shine.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _done() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/trips');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookings = ref.watch(bookingsProvider).value;
    final catalog = ref.watch(catalogProvider);
    final booking = bookings?.where((b) => b.id == widget.bookingId).firstOrNull;
    final trip = booking == null ? null : catalog.trip(booking.tripId);

    if (booking == null || trip == null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: bookings == null
              ? const CircularProgressIndicator()
              : TextButton(onPressed: _done, child: const Text('Booking not found. Close')),
        ),
      );
    }

    final padding = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 40, sigmaY: 40, tileMode: TileMode.mirror),
              child: Photo(trip.hero, requestWidth: 480),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x99000000), Color(0x66000000), Color(0xCC000000)],
                ),
              ),
            ),
            SingleChildScrollView(
              controller: _scroll,
              padding: EdgeInsets.fromLTRB(
                context.gutter,
                padding.top + Space.huge,
                context.gutter,
                padding.bottom + Space.xxl,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: _Content(
                    booking: booking,
                    trip: trip,
                    tierName: catalog.roomTier(booking.roomTierId).name,
                    print: _print,
                    shine: _shine,
                    onDone: _done,
                  ),
                ),
              ),
            ),
            Positioned(
              top: padding.top + Space.xs,
              right: context.gutter - 6,
              child: GlassIconButton(icon: AppIcons.close, tooltip: 'Close', onPressed: _done),
            ),
          ],
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({
    required this.booking,
    required this.trip,
    required this.tierName,
    required this.print,
    required this.shine,
    required this.onDone,
  });

  final Booking booking;
  final Trip trip;
  final String tierName;
  final Animation<double> print;
  final Animation<double> shine;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final white = Colors.white.withValues(alpha: 0.8);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: context.colors.sunset),
            child: const Icon(AppIcons.check, color: Color(0xFF1A1210), size: 26),
          ).popIn(context, delay: const Duration(milliseconds: 200)),
        ),
        const SizedBox(height: Space.lg),
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            'You’re going\nelsewhere.',
            textAlign: TextAlign.center,
            style: context.text.displayMedium!.copyWith(color: Colors.white),
          ),
        ).entrance(context, delay: const Duration(milliseconds: 120)),
        const SizedBox(height: Space.sm),
        Text(
          booking.email.isEmpty
              ? '${trip.title} is booked. Your trip pass is below.'
              : '${trip.title} is booked. A copy is on its way to ${booking.email}.',
          textAlign: TextAlign.center,
          style: context.text.bodyLarge!.copyWith(color: white),
        ).entrance(context, delay: const Duration(milliseconds: 220)),
        const SizedBox(height: Space.xxl),
        _Printer(
          animation: print,
          child: TripTicket(booking: booking, trip: trip, tierName: tierName, shine: shine),
        ),
        const SizedBox(height: Space.xxl),
        SunsetButton(
          label: 'Open trip pass',
          icon: AppIcons.tripsOn,
          onPressed: () => context.go('/trips/${booking.id}'),
        ),
        const SizedBox(height: Space.sm),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            PillButton(
              label: 'Add to calendar',
              icon: AppIcons.calendarPlus,
              onPhoto: true,
              onPressed: () => addTripToCalendar(context, booking, trip),
            ),
            PillButton(label: 'Done', onPhoto: true, onPressed: onDone),
          ],
        ),
      ],
    );
  }
}

/// A slot the ticket feeds out of, in steps, like a thermal printer. The
/// space below grows with the paper, so everything under it moves down too.
class _Printer extends StatelessWidget {
  const _Printer({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final feed = CurvedAnimation(parent: animation, curve: const _Feed(9));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The slot.
        Container(
          height: 14,
          decoration: BoxDecoration(
            color: const Color(0xFF050608),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12), width: 0.8),
            boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 4))],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: AnimatedBuilder(
            animation: feed,
            builder: (context, child) => ClipRect(
              child: Align(alignment: Alignment.bottomCenter, heightFactor: feed.value, child: child),
            ),
            child: child,
          ),
        ),
      ],
    );
  }
}

/// Moves in [steps] quick pushes with short pauses between, the way paper
/// comes out of a printer.
class _Feed extends Curve {
  const _Feed(this.steps);

  final int steps;

  @override
  double transformInternal(double t) {
    final scaled = t * steps;
    final step = scaled.floor();
    if (step >= steps) return 1;
    // Each push takes the first 60% of its slot, then the paper rests.
    final within = ((scaled - step) / 0.6).clamp(0.0, 1.0);
    return (step + Curves.easeOutCubic.transform(within)) / steps;
  }
}
