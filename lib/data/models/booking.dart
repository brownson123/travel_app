import 'dart:math' as math;

import 'trip.dart';

enum BookingStatus { confirmed, cancelled }

/// One line of a price breakdown.
class PriceLine {
  const PriceLine(this.label, this.amount, {this.detail});

  final String label;
  final String? detail;
  final double amount;
}

class Quote {
  const Quote({required this.lines, required this.taxes, required this.total});

  final List<PriceLine> lines;
  final double taxes;
  final double total;

  double get subtotal => total - taxes;
}

/// Prices a trip. Kept pure so the booking flow, the review step, tests and
/// the AI planner all agree on the numbers.
abstract final class Pricing {
  static const childRate = 0.6;
  static const taxRate = 0.07;

  static Quote quote({
    required Trip trip,
    required RoomTier tier,
    required List<Extra> extras,
    required int adults,
    required int children,
  }) {
    final travellers = adults + children;
    final lines = <PriceLine>[
      PriceLine(
        '${trip.durationDays}-day trip',
        trip.priceFrom * adults,
        detail: '$adults adult${adults == 1 ? '' : 's'}',
      ),
      if (children > 0)
        PriceLine(
          'Children',
          trip.priceFrom * childRate * children,
          detail: '$children × ${(childRate * 100).round()}% of the adult price',
        ),
    ];
    final base = lines.fold<double>(0, (sum, l) => sum + l.amount);
    if (tier.multiplier != 1) {
      lines.add(PriceLine('${tier.name} rooms', base * (tier.multiplier - 1)));
    }
    for (final extra in extras) {
      lines.add(PriceLine(
        extra.name,
        extra.price * travellers,
        detail: travellers > 1 ? 'for $travellers travellers' : null,
      ));
    }
    final subtotal = lines.fold<double>(0, (sum, l) => sum + l.amount);
    final taxes = (subtotal * taxRate).roundToDouble();
    return Quote(lines: lines, taxes: taxes, total: subtotal.roundToDouble() + taxes);
  }
}

class Booking {
  const Booking({
    required this.id,
    required this.reference,
    required this.tripId,
    required this.createdAt,
    required this.start,
    required this.end,
    required this.adults,
    required this.children,
    required this.roomTierId,
    required this.extraIds,
    required this.total,
    required this.leadName,
    required this.email,
    this.status = BookingStatus.confirmed,
    this.packing = const {},
    this.reminders = false,
    this.seat,
  });

  factory Booking.fromJson(Map<String, dynamic> json) => Booking(
        id: json['id'] as String,
        reference: json['reference'] as String,
        tripId: json['tripId'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        start: DateTime.parse(json['start'] as String),
        end: DateTime.parse(json['end'] as String),
        adults: (json['adults'] as num).toInt(),
        children: (json['children'] as num?)?.toInt() ?? 0,
        roomTierId: json['roomTierId'] as String,
        extraIds: (json['extraIds'] as List? ?? const []).cast<String>(),
        total: (json['total'] as num).toDouble(),
        leadName: json['leadName'] as String? ?? '',
        email: json['email'] as String? ?? '',
        status: BookingStatus.values.byName(json['status'] as String? ?? 'confirmed'),
        packing: Map<String, bool>.from(json['packing'] as Map? ?? const {}),
        reminders: json['reminders'] as bool? ?? false,
        seat: json['seat'] as String?,
      );

  final String id;

  /// Human-friendly booking code, e.g. "ELS-7Q4K2".
  final String reference;
  final String tripId;
  final DateTime createdAt;
  final DateTime start;
  final DateTime end;
  final int adults;
  final int children;
  final String roomTierId;
  final List<String> extraIds;
  final double total;
  final String leadName;
  final String email;
  final BookingStatus status;

  /// Packing checklist: item → packed.
  final Map<String, bool> packing;
  final bool reminders;

  /// Cosmetic seat shown on the trip pass, e.g. "4A".
  final String? seat;

  int get travellers => adults + children;
  bool get isCancelled => status == BookingStatus.cancelled;

  bool isUpcoming(DateTime now) => !isCancelled && end.isAfter(now);

  Booking copyWith({
    BookingStatus? status,
    Map<String, bool>? packing,
    bool? reminders,
  }) =>
      Booking(
        id: id,
        reference: reference,
        tripId: tripId,
        createdAt: createdAt,
        start: start,
        end: end,
        adults: adults,
        children: children,
        roomTierId: roomTierId,
        extraIds: extraIds,
        total: total,
        leadName: leadName,
        email: email,
        status: status ?? this.status,
        packing: packing ?? this.packing,
        reminders: reminders ?? this.reminders,
        seat: seat,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'reference': reference,
        'tripId': tripId,
        'createdAt': createdAt.toIso8601String(),
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'adults': adults,
        'children': children,
        'roomTierId': roomTierId,
        'extraIds': extraIds,
        'total': total,
        'leadName': leadName,
        'email': email,
        'status': status.name,
        'packing': packing,
        'reminders': reminders,
        'seat': seat,
      };

  /// Booking codes avoid look-alike characters (0/O, 1/I/L, 5/S, 8/B).
  static String newReference([math.Random? random]) {
    const alphabet = 'ACDEFGHJKMNPQRTUVWXY234679';
    final r = random ?? math.Random.secure();
    return 'ELS-${List.generate(5, (_) => alphabet[r.nextInt(alphabet.length)]).join()}';
  }

  static String newSeat([math.Random? random]) {
    final r = random ?? math.Random();
    return '${2 + r.nextInt(30)}${'ACDF'[r.nextInt(4)]}';
  }
}
