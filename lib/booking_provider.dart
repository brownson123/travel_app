import 'package:flutter/foundation.dart';
import 'models.dart';

class BookingProvider extends ChangeNotifier{
  final List<Booking> _bookings = [];

  List<Booking> get bookings => _bookings;

  void addBooking(Trip trip, String userId){
    _bookings.add(Booking(
      id: DateTime.now().toString(),
      trip: trip,
      userId: userId,
      bookingDate: DateTime.now(),
      numberOfPeople: 1,
      status: 'Confirmed',
    ));
    notifyListeners();
  }

  void cancelBooking(String bookingId){
    _bookings.removeWhere((booking) => booking.id == bookingId);
    notifyListeners();
  }
}
