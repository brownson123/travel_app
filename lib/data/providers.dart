import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase/firebase_auth_repository.dart';
import 'firebase/firestore_repositories.dart';
import 'models/booking.dart';
import 'models/plan.dart';
import 'models/trip.dart';
import 'models/user.dart';
import 'repositories/auth_repository.dart';
import 'repositories/user_data_repository.dart';
import 'services/weather_service.dart';

/// Demo keeps everything on the device; Firebase is used once the project
/// has been connected with `flutterfire configure`.
enum BackendMode { demo, firebase }

// Overridden in main() once start-up work is done.
final prefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('prefsProvider is overridden in main()'),
);
final backendModeProvider = Provider<BackendMode>((ref) => BackendMode.demo);
final catalogProvider = Provider<Catalog>(
  (ref) => throw UnimplementedError('catalogProvider is overridden in main()'),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => switch (ref.watch(backendModeProvider)) {
    BackendMode.firebase => FirebaseAuthRepository(),
    BackendMode.demo => DemoAuthRepository(ref.watch(prefsProvider)),
  },
);

final userDataRepositoryProvider = Provider<UserDataRepository>(
  (ref) => switch (ref.watch(backendModeProvider)) {
    BackendMode.firebase => FirestoreUserDataRepository(),
    BackendMode.demo => LocalUserDataRepository(ref.watch(prefsProvider)),
  },
);

final authStateProvider = StreamProvider<AppUser?>((ref) => ref.watch(authRepositoryProvider).watchUser());

/// The signed-in user, or null. Never "loading": falls back to the
/// repository's cached user while the stream warms up.
final currentUserProvider = Provider<AppUser?>((ref) {
  final state = ref.watch(authStateProvider);
  return state.hasValue ? state.value : ref.watch(authRepositoryProvider).currentUser;
});

final _uidProvider = Provider<String?>((ref) => ref.watch(currentUserProvider)?.uid);

final wishlistProvider = StreamProvider<Set<String>>((ref) {
  final uid = ref.watch(_uidProvider);
  if (uid == null) return Stream.value(const <String>{});
  return ref.watch(userDataRepositoryProvider).watchWishlist(uid);
});

final isSavedProvider = Provider.family<bool, String>(
  (ref, tripId) => ref.watch(wishlistProvider).value?.contains(tripId) ?? false,
);

final bookingsProvider = StreamProvider<List<Booking>>((ref) {
  final uid = ref.watch(_uidProvider);
  if (uid == null) return Stream.value(const <Booking>[]);
  return ref.watch(userDataRepositoryProvider).watchBookings(uid);
});

final plansProvider = StreamProvider<List<TripPlan>>((ref) {
  final uid = ref.watch(_uidProvider);
  if (uid == null) return Stream.value(const <TripPlan>[]);
  return ref.watch(userDataRepositoryProvider).watchPlans(uid);
});

/// Writes to the signed-in user's data, creating a guest account first if
/// nobody is signed in yet (so saving a trip never hits a dead end).
class UserActions {
  UserActions(this._ref);

  final Ref _ref;

  Future<String> _uid() async {
    final user = _ref.read(currentUserProvider);
    if (user != null) return user.uid;
    return (await _ref.read(authRepositoryProvider).continueAsGuest()).uid;
  }

  UserDataRepository get _repo => _ref.read(userDataRepositoryProvider);

  Future<bool> toggleSaved(String tripId) async {
    final saved = !(_ref.read(wishlistProvider).value?.contains(tripId) ?? false);
    await _repo.setSaved(await _uid(), tripId, saved: saved);
    return saved;
  }

  Future<void> putBooking(Booking booking) async => _repo.putBooking(await _uid(), booking);

  Future<void> putPlan(TripPlan plan) async => _repo.putPlan(await _uid(), plan);

  Future<void> deletePlan(String planId) async => _repo.deletePlan(await _uid(), planId);
}

final userActionsProvider = Provider<UserActions>(UserActions.new);

/// Whether the signed-in user may publish the catalog. Only ever true with
/// Firebase, for users listed in the `admins` collection.
final isAdminProvider = FutureProvider<bool>((ref) async {
  final uid = ref.watch(_uidProvider);
  if (uid == null || ref.watch(backendModeProvider) != BackendMode.firebase) return false;
  try {
    return await isFirestoreAdmin(uid);
  } catch (_) {
    return false;
  }
});

class SettingsController extends Notifier<AppSettings> {
  static const _key = 'settings';

  @override
  AppSettings build() {
    final raw = ref.watch(prefsProvider).getString(_key);
    if (raw == null) return const AppSettings();
    return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  void update(AppSettings Function(AppSettings current) change) {
    state = change(state);
    unawaited(ref.read(prefsProvider).setString(_key, jsonEncode(state.toJson())));
  }
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

final weatherServiceProvider = Provider<WeatherService>((ref) => WeatherService());

/// Live weather for a trip's destination, cached for 20 minutes.
final forecastProvider = FutureProvider.autoDispose.family<Forecast, String>((ref, tripId) async {
  final trip = ref.watch(catalogProvider).trip(tripId);
  if (trip == null) throw WeatherException('Unknown trip $tripId');
  final link = ref.keepAlive();
  final timer = Timer(const Duration(minutes: 20), link.close);
  ref.onDispose(timer.cancel);
  return ref.watch(weatherServiceProvider).forecast(trip.lat, trip.lng);
}, retry: (count, error) => count < 2 ? Duration(seconds: 2 << count) : null);

/// Ticks every second, for countdowns and destination clocks.
final clockProvider = StreamProvider.autoDispose<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(seconds: 1), (_) => DateTime.now());
});
