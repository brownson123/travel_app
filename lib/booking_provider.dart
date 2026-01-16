import 'package:flutter/foundation.dart';
import 'models.dart';
import 'storage_service.dart';

class BookingProvider extends ChangeNotifier {
  List<Booking> _bookings = [];
  bool _isLoading = true;

  List<Booking> get bookings => _bookings;
  bool get isLoading => _isLoading;

  BookingProvider() {
    loadBookings();
  }

  Future<void> addBooking(Trip trip, String userId, int people, bool isVip, double total) async {
  if (_isLoading) await loadBookings();

  _bookings.add(Booking(
    id: DateTime.now().millisecondsSinceEpoch.toString(),
    trip: trip,
    userId: userId,
    bookingDate: DateTime.now(),
    numberOfPeople: people, // Use the input
    isVip: isVip,           // Use the input
    totalPrice: total,      // Use the calculated total
    status: 'Confirmed',
  ));

  notifyListeners();
  await _saveBookings();
}

  Future<void> cancelBooking(String bookingId) async {
    _bookings.removeWhere((booking) => booking.id == bookingId);
    notifyListeners();
    await _saveBookings();
  }

  Future<void> _saveBookings() async {
    try {
      final List<Map<String, dynamic>> bookingsData = _bookings.map((booking) => {
        'id': booking.id,
        'tripId': booking.trip.id,
        'tripTitle': booking.trip.title,
        'tripDestination': booking.trip.destination,
        'tripPrice': booking.trip.price,
        'tripImageUrl': booking.trip.imageUrl,
        'numberOfPeople': booking.numberOfPeople,
        'isVip': booking.isVip,           
        'totalPrice': booking.totalPrice, 
        'status': booking.status,  
        'tripDuration': booking.trip.duration,
        'userId': booking.userId,
        'bookingDate': booking.bookingDate.toIso8601String(),
      }).toList();
      
      await StorageService.saveBookings(bookingsData);
    } catch (e) {
      debugPrint("Error saving bookings: $e");
    }
  }

  Future<void> loadBookings() async {
    print('DEBUG: Provider calling StorageService.loadBookings()...');
    
    try {
      // 1. Fetch raw data from the storage service
      final List<Map<String, dynamic>> data = await StorageService.loadBookings();
      print('DEBUG: Provider received ${data.length} items from storage.');

      if (data.isNotEmpty) {
        // 2. Map the JSON data back into Objects
        _bookings = data.map((item) {
          
          // Debug check for individual item health
          if (item['tripId'] == null) print('WARNING: Found a booking with null tripId');

          // Reconstruct the Trip object
          // We use fallback values ('') so a missing field doesn't crash the app
          final trip = Trip(
            id: item['tripId'] ?? '',
            title: item['tripTitle'] ?? 'Unknown Trip',
            destination: item['tripDestination'] ?? 'Unknown',
            price: (item['tripPrice'] ?? 0).toDouble(), // Ensure double conversion
            imageUrl: item['tripImageUrl'] ?? '',
            duration: item['tripDuration'] ?? '1 Day',
          );
          
          // Reconstruct the Booking object
          return Booking(
            id: item['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
            trip: trip,
            userId: item['userId'] ?? 'default_user',
            // tryParse handles bad date strings safely
            bookingDate: DateTime.tryParse(item['bookingDate'] ?? '') ?? DateTime.now(),
            numberOfPeople: item['numberOfPeople'] ?? 1,
            isVip: item['isVip'] ?? false,
            totalPrice: (item['totalPrice'] ?? 0).toDouble(),
            status: item['status'] ?? 'Pending',
          );
        }).toList();

        print('DEBUG: Provider successfully mapped ${_bookings.length} Booking objects.');
      } else {
        _bookings = [];
      }
    } catch (e, stackTrace) {
      // 3. Catch Mapping Errors (e.g., if a field type changed)
      print('❌ ERROR in Provider loadBookings: $e');
      print(stackTrace); 
      _bookings = []; // Safety reset so the app doesn't freeze
    } finally {
      // 4. Always finish loading and update UI
      _isLoading = false;
      print('🔍 DEBUG: Notifying listeners (UI should update now).');
      notifyListeners();
    }
  }

  
}