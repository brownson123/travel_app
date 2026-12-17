import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../models/user.dart';

/// A sign-in problem the UI can show as-is.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

abstract interface class AuthRepository {
  /// Emits the current user straight away, then on every change.
  Stream<AppUser?> watchUser();
  AppUser? get currentUser;

  Future<AppUser> signInWithEmail({required String email, required String password});
  Future<AppUser> createAccount({required String name, required String email, required String password});
  Future<AppUser> signInWithGoogle();
  Future<AppUser> signInWithApple();
  Future<AppUser> continueAsGuest();
  Future<void> updateName(String name);
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();

  /// Throws [AuthFailure] if [deleteAccount] would be refused. Call it before
  /// deleting the user's data, which can't be put back.
  void checkCanDelete();
  Future<void> deleteAccount();
}

/// Demo-mode accounts. Everything stays on the device; any password of six
/// or more characters works, and Google/Apple sign in to a sample profile.
/// Signing in from a guest account keeps the guest's id, so whatever was
/// saved or booked as a guest carries over (as linking does in Firebase).
class DemoAuthRepository implements AuthRepository {
  DemoAuthRepository(this._prefs) : _user = _read(_prefs);

  static const _key = 'auth.user';

  final SharedPreferences _prefs;
  final _changes = StreamController<AppUser?>.broadcast();
  AppUser? _user;

  static AppUser? _read(SharedPreferences prefs) {
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    return AppUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<AppUser> _set(AppUser? user) async {
    _user = user;
    if (user == null) {
      await _prefs.remove(_key);
    } else {
      await _prefs.setString(_key, jsonEncode(user.toJson()));
    }
    _changes.add(user);
    return user ?? const AppUser(uid: '', name: '');
  }

  String _newUid(String prefix) =>
      _guestUid ?? '$prefix-${math.Random.secure().nextInt(1 << 32).toRadixString(36)}';

  String? get _guestUid => _user?.isGuest == true ? _user!.uid : null;

  String _emailUid(String email) =>
      _guestUid ?? 'demo-${email.toLowerCase().hashCode.toUnsigned(32).toRadixString(36)}';

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> watchUser() async* {
    yield _user;
    yield* _changes.stream;
  }

  @override
  Future<AppUser> signInWithEmail({required String email, required String password}) async {
    _validate(email, password);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final name = email.split('@').first.replaceAll(RegExp(r'[._-]+'), ' ').trim();
    return _set(
      AppUser(
        uid: _emailUid(email),
        name: _titleCase(name.isEmpty ? 'Traveller' : name),
        email: email.trim(),
        provider: 'password',
      ),
    );
  }

  @override
  Future<AppUser> createAccount({
    required String name,
    required String email,
    required String password,
  }) async {
    _validate(email, password);
    if (name.trim().isEmpty) throw const AuthFailure('Add your name so we know what to call you.');
    await Future<void>.delayed(const Duration(milliseconds: 900));
    return _set(AppUser(uid: _emailUid(email), name: name.trim(), email: email.trim(), provider: 'password'));
  }

  @override
  Future<AppUser> signInWithGoogle() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    return _set(AppUser(uid: _newUid('demo-google'), name: 'Alex Rivers', provider: 'google.com'));
  }

  @override
  Future<AppUser> signInWithApple() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    return _set(AppUser(uid: _newUid('demo-apple'), name: 'Alex Rivers', provider: 'apple.com'));
  }

  @override
  Future<AppUser> continueAsGuest() async => _user?.isGuest == true
      ? _user!
      : _set(
          AppUser(
            uid: 'guest-${math.Random.secure().nextInt(1 << 32).toRadixString(36)}',
            name: 'Guest',
            isGuest: true,
          ),
        );

  @override
  Future<void> updateName(String name) async {
    final user = _user;
    if (user == null || name.trim().isEmpty) return;
    await _set(
      AppUser(
        uid: user.uid,
        name: name.trim(),
        email: user.email,
        isGuest: user.isGuest,
        provider: user.provider,
      ),
    );
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    if (!email.contains('@')) throw const AuthFailure('That email address doesn\'t look right.');
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }

  @override
  Future<void> signOut() => _set(null);

  @override
  void checkCanDelete() {}

  @override
  Future<void> deleteAccount() => _set(null);

  static void _validate(String email, String password) {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
      throw const AuthFailure('That email address doesn\'t look right.');
    }
    if (password.length < 6) {
      throw const AuthFailure('Passwords need at least 6 characters.');
    }
  }

  static String _titleCase(String s) =>
      s.split(' ').where((w) => w.isNotEmpty).map((w) => w[0].toUpperCase() + w.substring(1)).join(' ');
}
