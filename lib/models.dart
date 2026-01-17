class Trip {
  final String id;
  final String title;
  final String imageUrl;
  final String duration;
  final double price;
  final String destination;

  const Trip({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.duration,
    required this.price,
    required this.destination,
  });
}

class Booking {
  final String id;
  final Trip trip;
  final String userId;
  final DateTime bookingDate;
  final DateTime tripDate;
  final int numberOfPeople;
  final bool isVip;
  final double totalPrice;
  final String status;

  Booking({
    required this.id,
    required this.trip,
    required this.userId,
    required this.bookingDate,
    required this.tripDate,
    required this.numberOfPeople,
    required this.isVip,
    required this.totalPrice,
    required this.status,
  });
}

