import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/booking.dart';
import '../models/plan.dart';

/// A traveller's own data: saved trips, bookings and planner results.
abstract interface class UserDataRepository {
  Stream<Set<String>> watchWishlist(String uid);
  Future<void> setSaved(String uid, String tripId, {required bool saved});

  Stream<List<Booking>> watchBookings(String uid);

  /// Creates or replaces a booking.
  Future<void> putBooking(String uid, Booking booking);

  Stream<List<TripPlan>> watchPlans(String uid);
  Future<void> putPlan(String uid, TripPlan plan);
  Future<void> deletePlan(String uid, String planId);

  /// Removes everything stored for [uid]: wishlist, bookings and plans.
  Future<void> deleteAll(String uid);
}

/// Stores everything in SharedPreferences, as JSON, per user.
class LocalUserDataRepository implements UserDataRepository {
  LocalUserDataRepository(this._prefs);

  final SharedPreferences _prefs;
  final _changed = StreamController<String>.broadcast();

  String _wishlistKey(String uid) => 'data.$uid.wishlist';
  String _bookingsKey(String uid) => 'data.$uid.bookings';
  String _plansKey(String uid) => 'data.$uid.plans';

  /// Emits the value of [key] now and every time it is written.
  Stream<T> _watch<T>(String key, T Function() read) async* {
    yield read();
    yield* _changed.stream.where((k) => k == key).map((_) => read());
  }

  List<Map<String, dynamic>> _readList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return const [];
    return (jsonDecode(raw) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> _writeList(String key, List<Map<String, dynamic>> items) async {
    await _prefs.setString(key, jsonEncode(items));
    _changed.add(key);
  }

  @override
  Stream<Set<String>> watchWishlist(String uid) {
    final key = _wishlistKey(uid);
    return _watch(key, () => (_prefs.getStringList(key) ?? const []).toSet());
  }

  @override
  Future<void> setSaved(String uid, String tripId, {required bool saved}) async {
    final key = _wishlistKey(uid);
    final ids = (_prefs.getStringList(key) ?? const []).toList();
    ids.remove(tripId);
    // Newest first, so the Saved tab shows what you just saved at the top.
    if (saved) ids.insert(0, tripId);
    await _prefs.setStringList(key, ids);
    _changed.add(key);
  }

  @override
  Stream<List<Booking>> watchBookings(String uid) {
    final key = _bookingsKey(uid);
    return _watch(
      key,
      () => _readList(key).map(Booking.fromJson).toList()..sort((a, b) => a.start.compareTo(b.start)),
    );
  }

  @override
  Future<void> putBooking(String uid, Booking booking) async {
    final key = _bookingsKey(uid);
    final items = _readList(key).where((b) => b['id'] != booking.id).toList()..add(booking.toJson());
    await _writeList(key, items);
  }

  @override
  Stream<List<TripPlan>> watchPlans(String uid) {
    final key = _plansKey(uid);
    return _watch(
      key,
      () =>
          _readList(key).map(TripPlan.fromJson).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
    );
  }

  @override
  Future<void> putPlan(String uid, TripPlan plan) async {
    final key = _plansKey(uid);
    final items = _readList(key).where((p) => p['id'] != plan.id).toList()..add(plan.toJson());
    await _writeList(key, items);
  }

  @override
  Future<void> deletePlan(String uid, String planId) async {
    final key = _plansKey(uid);
    await _writeList(key, _readList(key).where((p) => p['id'] != planId).toList());
  }

  @override
  Future<void> deleteAll(String uid) async {
    for (final key in [_wishlistKey(uid), _bookingsKey(uid), _plansKey(uid)]) {
      await _prefs.remove(key);
      _changed.add(key);
    }
  }
}
