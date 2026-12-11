import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/booking.dart';
import '../models/plan.dart';
import '../models/trip.dart';
import '../repositories/catalog_repository.dart';
import '../repositories/user_data_repository.dart';

/// Reads the catalog from Firestore:
///
/// * `catalog/meta`: categories, room tiers, global extras and scene photos
/// * `trips/{id}`: one document per trip
/// * `collections/{id}`: one document per collection
///
/// Falls back to the bundled catalog until the database has been seeded.
class FirestoreCatalogRepository implements CatalogRepository {
  FirestoreCatalogRepository({FirebaseFirestore? db, CatalogRepository? fallback})
    : _db = db ?? FirebaseFirestore.instance,
      _fallback = fallback ?? const AssetCatalogRepository();

  final FirebaseFirestore _db;
  final CatalogRepository _fallback;

  @override
  Future<Catalog> load() async {
    final results = await Future.wait([
      _db.collection('catalog').doc('meta').get(),
      _db.collection('trips').orderBy('order').get(),
      _db.collection('collections').orderBy('order').get(),
    ]);
    final meta = results[0] as DocumentSnapshot<Map<String, dynamic>>;
    final trips = results[1] as QuerySnapshot<Map<String, dynamic>>;
    final collections = results[2] as QuerySnapshot<Map<String, dynamic>>;
    if (!meta.exists || trips.docs.isEmpty) return _fallback.load();
    return Catalog.fromJson({
      ...meta.data()!,
      'trips': trips.docs.map((d) => d.data()).toList(),
      'collections': collections.docs.map((d) => d.data()).toList(),
    });
  }

  /// Uploads [catalog] (normally the bundled one). Firestore rules only allow
  /// this for users listed in the `admins` collection.
  Future<int> seed(Catalog catalog) async {
    final json = catalog.toJson();
    final batch = _db.batch();
    batch.set(_db.collection('catalog').doc('meta'), {
      'version': 1,
      'categories': json['categories'],
      'roomTiers': json['roomTiers'],
      'globalExtras': json['globalExtras'],
      'scenes': json['scenes'],
      'updatedAt': FieldValue.serverTimestamp(),
    });
    var order = 0;
    for (final trip in catalog.trips) {
      batch.set(_db.collection('trips').doc(trip.id), {...trip.toJson(), 'order': order++});
    }
    order = 0;
    for (final collection in catalog.collections) {
      batch.set(_db.collection('collections').doc(collection.id), {...collection.toJson(), 'order': order++});
    }
    await batch.commit();
    return 1 + catalog.trips.length + catalog.collections.length;
  }
}

/// Per-user data under `users/{uid}`: the wishlist is an array on the user
/// document; bookings and plans are subcollections.
class FirestoreUserDataRepository implements UserDataRepository {
  FirestoreUserDataRepository({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _user(String uid) => _db.collection('users').doc(uid);

  @override
  Stream<Set<String>> watchWishlist(String uid) => _user(uid).snapshots().map(
    // arrayUnion appends, so reverse to list the newest save first.
    (doc) => ((doc.data()?['wishlist'] as List?) ?? const []).cast<String>().reversed.toSet(),
  );

  @override
  Future<void> setSaved(String uid, String tripId, {required bool saved}) => _user(uid).set({
    'wishlist': saved ? FieldValue.arrayUnion([tripId]) : FieldValue.arrayRemove([tripId]),
  }, SetOptions(merge: true));

  @override
  Stream<List<Booking>> watchBookings(String uid) => _user(uid)
      .collection('bookings')
      .orderBy('start')
      .snapshots()
      .map((q) => q.docs.map((d) => Booking.fromJson(d.data())).toList());

  @override
  Future<void> putBooking(String uid, Booking booking) =>
      _user(uid).collection('bookings').doc(booking.id).set(booking.toJson());

  @override
  Stream<List<TripPlan>> watchPlans(String uid) => _user(uid)
      .collection('plans')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((q) => q.docs.map((d) => TripPlan.fromJson(d.data())).toList());

  @override
  Future<void> putPlan(String uid, TripPlan plan) =>
      _user(uid).collection('plans').doc(plan.id).set(plan.toJson());

  @override
  Future<void> deletePlan(String uid, String planId) => _user(uid).collection('plans').doc(planId).delete();

  @override
  Future<void> deleteAll(String uid) async {
    final user = _user(uid);
    for (final name in ['bookings', 'plans']) {
      final docs = (await user.collection(name).get()).docs;
      // A write batch takes at most 500 operations.
      for (var i = 0; i < docs.length; i += 450) {
        final batch = _db.batch();
        for (final doc in docs.skip(i).take(450)) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    }
    await user.delete();
  }
}

/// Whether [uid] may publish the catalog: true when `admins/{uid}` exists.
/// The Firestore rules check the same document, so this only decides
/// whether to show the button.
Future<bool> isFirestoreAdmin(String uid, {FirebaseFirestore? db}) async {
  final doc = await (db ?? FirebaseFirestore.instance).collection('admins').doc(uid).get();
  return doc.exists;
}
