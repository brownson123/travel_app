import 'package:flutter/foundation.dart';

import '../../data/models/booking.dart';
import '../../data/models/trip.dart';

/// What the traveller has picked so far in the booking flow.
@immutable
class BookingDraft {
  const BookingDraft({
    this.start,
    this.adults = 2,
    this.children = 0,
    this.tierId = 'classic',
    this.extraIds = const {},
    this.leadName = '',
    this.email = '',
  });

  final DateTime? start;
  final int adults;
  final int children;
  final String tierId;
  final Set<String> extraIds;
  final String leadName;
  final String email;

  static const maxAdults = 8;
  static const maxChildren = 6;

  int get travellers => adults + children;

  /// The last day of the trip (trips are a fixed number of days).
  DateTime? endFor(Trip trip) => start?.add(Duration(days: trip.durationDays - 1));

  /// Every extra on offer for [trip]: its signature experience first.
  static List<Extra> extrasFor(Trip trip, Catalog catalog) => [trip.signatureExtra, ...catalog.globalExtras];

  Quote quote(Trip trip, Catalog catalog) => Pricing.quote(
    trip: trip,
    tier: catalog.roomTier(tierId),
    extras: [
      for (final e in extrasFor(trip, catalog))
        if (extraIds.contains(e.id)) e,
    ],
    adults: adults,
    children: children,
  );

  bool get hasValidLead => leadName.trim().length >= 2 && _email.hasMatch(email.trim());

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  Booking toBooking(Trip trip, Catalog catalog, {DateTime? now}) {
    final reference = Booking.newReference();
    return Booking(
      // The reference doubles as the id, so a booking link can carry it.
      id: reference,
      reference: reference,
      tripId: trip.id,
      createdAt: now ?? DateTime.now(),
      start: start!,
      end: endFor(trip)!,
      adults: adults,
      children: children,
      roomTierId: tierId,
      extraIds: [
        for (final e in extrasFor(trip, catalog))
          if (extraIds.contains(e.id)) e.id,
      ],
      total: quote(trip, catalog).total,
      leadName: leadName.trim(),
      email: email.trim(),
      seat: Booking.newSeat(),
    );
  }

  BookingDraft copyWith({
    DateTime? start,
    int? adults,
    int? children,
    String? tierId,
    Set<String>? extraIds,
    String? leadName,
    String? email,
  }) => BookingDraft(
    start: start ?? this.start,
    adults: adults ?? this.adults,
    children: children ?? this.children,
    tierId: tierId ?? this.tierId,
    extraIds: extraIds ?? this.extraIds,
    leadName: leadName ?? this.leadName,
    email: email ?? this.email,
  );
}
