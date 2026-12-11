import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/platform/adaptive.dart';
import '../../core/utils/format.dart';
import '../../data/models/booking.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';
import '../../data/services/reminder_service.dart';

void _say(BuildContext context, String message, {SnackBarAction? action}) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action));
}

/// Opens the system's add-event sheet with the trip as an all-day event.
Future<void> addTripToCalendar(BuildContext context, Booking booking, Trip trip) async {
  Haptics.tap(context);
  if (kIsWeb) {
    _say(context, 'Adding to your calendar works in the iOS and Android apps.');
    return;
  }
  final added = await Add2Calendar.addEvent2Cal(
    Event(
      title: '${trip.title} · ${trip.place}',
      description:
          '${trip.durationDays} days in ${trip.place}, ${trip.country}. '
          'Elsewhere booking ${booking.reference}.',
      location: '${trip.place}, ${trip.country}',
      startDate: booking.start,
      // All-day events end at the start of the day after the last one.
      endDate: booking.end.add(const Duration(days: 1)),
      allDay: true,
      iosParams: const IOSParams(reminder: Duration(days: 1)),
    ),
  );
  if (!added && context.mounted) _say(context, 'Couldn’t open your calendar.');
}

Future<void> shareBooking(BuildContext buttonContext, Booking booking, Trip trip) async {
  final box = buttonContext.findRenderObject() as RenderBox?;
  Haptics.tap(buttonContext);
  await SharePlus.instance.share(
    ShareParams(
      title: trip.title,
      subject: 'Going elsewhere: ${trip.place}',
      text:
          'I’m going to ${trip.place}! ${trip.title}, ${Dates.range(booking.start, booking.end)}.\n'
          'elsewhere://trip/${trip.id}',
      sharePositionOrigin: box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null,
    ),
  );
}

/// Turns the week-before and day-before reminders on or off.
Future<void> setReminders(BuildContext context, WidgetRef ref, Booking booking, Trip trip, bool on) async {
  final service = ref.read(reminderServiceProvider);
  final actions = ref.read(userActionsProvider);
  Haptics.toggle(context, on: on);
  if (!service.supported) {
    _say(context, 'Reminders work in the iOS and Android apps.');
    return;
  }
  if (on) {
    final scheduled = await service.schedule(booking: booking, trip: trip);
    if (!context.mounted) return;
    if (!scheduled) {
      _say(context, 'Turn on notifications for Elsewhere in Settings to get reminders.');
      return;
    }
    _say(context, 'We’ll remind you a week before, and the day before.');
    // Asking for one trip's reminders turns the Profile switch back on.
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(notifications: true));
  } else {
    await service.cancel(booking);
  }
  await actions.putBooking(booking.copyWith(reminders: on));
}

/// The Profile switch for every trip's reminders. Off cancels what's
/// scheduled but remembers which trips wanted them, so on brings them back.
Future<void> setAllReminders(BuildContext context, WidgetRef ref, bool on) async {
  final service = ref.read(reminderServiceProvider);
  final catalog = ref.read(catalogProvider);
  Haptics.toggle(context, on: on);
  ref.read(settingsProvider.notifier).update((s) => s.copyWith(notifications: on));
  if (!service.supported) return;
  final now = DateTime.now();
  final wanted = (ref.read(bookingsProvider).value ?? const <Booking>[]).where(
    (b) => b.reminders && b.isUpcoming(now),
  );
  for (final booking in wanted) {
    final trip = catalog.trip(booking.tripId);
    if (trip == null) continue;
    if (on) {
      await service.schedule(booking: booking, trip: trip);
    } else {
      await service.cancel(booking);
    }
  }
}

/// Asks first, cancels, then offers a few seconds to undo.
Future<void> cancelBooking(BuildContext context, WidgetRef ref, Booking booking, Trip trip) async {
  final confirmed = await confirmDialog(
    context,
    title: 'Cancel this trip?',
    message: '${trip.title} (${booking.reference}) will be cancelled.',
    confirmLabel: 'Cancel trip',
    cancelLabel: 'Keep it',
    destructive: true,
  );
  if (!confirmed || !context.mounted) return;
  final actions = ref.read(userActionsProvider);
  final service = ref.read(reminderServiceProvider);
  Haptics.warning();
  await actions.putBooking(booking.copyWith(status: BookingStatus.cancelled, reminders: false));
  await service.cancel(booking);
  if (!context.mounted) return;
  _say(
    context,
    'Trip cancelled',
    action: SnackBarAction(
      label: 'Undo',
      onPressed: () async {
        await actions.putBooking(booking);
        if (booking.reminders) await service.schedule(booking: booking, trip: trip);
      },
    ),
  );
}
