import 'package:flutter/foundation.dart';
import 'models.dart';
import 'storage_service.dart';

class BookingProvider extends ChangeNotifier {
  List<Booking> _bookings = [];
  List<String> _favorites = [];
  bool _isLoading = true;

  List<Booking> get bookings => _bookings;
  bool get isLoading => _isLoading;

  BookingProvider() {
    loadBookings();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    _favorites = await StorageService.loadFavorites();
    notifyListeners();
  }

  bool isFavorite(String tripId) => _favorites.contains(tripId);

  void toggleFavorite(String tripId) {
    if (_favorites.contains(tripId)) {
      _favorites.remove(tripId);
    } else {
      _favorites.add(tripId);
    }
    notifyListeners();
    _saveFavorites();
  }

  Future<void> _saveFavorites() async {
    await StorageService.saveFavorites(_favorites);
  }

  Future<void> addBooking(Trip trip, String userId, int people, bool isVip, double total, DateTime tripDate) async {
    if (_isLoading) await loadBookings();

    _bookings.add(Booking(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      trip: trip,
      userId: userId,
      bookingDate: DateTime.now(),
      tripDate: tripDate,
      numberOfPeople: people,
      isVip: isVip,
      totalPrice: total,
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
        'tripDate': booking.tripDate.toIso8601String(),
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
      final List<Map<String, dynamic>> data = await StorageService.loadBookings();
      print('DEBUG: Provider received ${data.length} items from storage.');

      if (data.isNotEmpty) {
        _bookings = data.map((item) {
          if (item['tripId'] == null) print('WARNING: Found a booking with null tripId');

          final trip = Trip(
            id: item['tripId'] ?? '',
            title: item['tripTitle'] ?? 'Unknown Trip',
            destination: item['tripDestination'] ?? 'Unknown',
            price: (item['tripPrice'] ?? 0).toDouble(),
            imageUrl: item['tripImageUrl'] ?? '',
            duration: item['tripDuration'] ?? '1 Day',
          );
          
          return Booking(
            id: item['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
            trip: trip,
            userId: item['userId'] ?? 'default_user',
            bookingDate: DateTime.tryParse(item['bookingDate'] ?? '') ?? DateTime.now(),
            tripDate: DateTime.tryParse(item['tripDate'] ?? '') ?? DateTime.now().add(const Duration(days: 1)),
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
      print('ERROR in Provider loadBookings: $e');
      print(stackTrace); 
      _bookings = [];
    } finally {
      _isLoading = false;
      print('DEBUG: Notifying listeners (UI should update now).');
      notifyListeners();
    }
  }
}

