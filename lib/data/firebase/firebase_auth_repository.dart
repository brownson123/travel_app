import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/user.dart';
import '../repositories/auth_repository.dart';

/// Firebase Authentication: email/password, Google, Apple and anonymous
/// guests. A guest who signs up or signs in with Google or Apple is linked
/// rather than replaced, so their uid (and everything saved under it) stays.
/// See README → "Connect Firebase" for the console set-up.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  bool _googleReady = false;

  static AppUser? _map(User? user) {
    if (user == null) return null;
    final provider = user.isAnonymous
        ? 'guest'
        : (user.providerData.isNotEmpty ? user.providerData.first.providerId : 'password');
    return AppUser(
      uid: user.uid,
      name: user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : (user.isAnonymous ? 'Guest' : (user.email?.split('@').first ?? 'Traveller')),
      email: user.email,
      isGuest: user.isAnonymous,
      provider: provider,
    );
  }

  Future<AppUser> _guard(Future<UserCredential> Function() action) async {
    try {
      final credential = await action();
      return _map(credential.user)!;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_message(e));
    }
  }

  User? get _guest {
    final user = _auth.currentUser;
    return user != null && user.isAnonymous ? user : null;
  }

  /// Links [credential] to the guest account, or signs in with it. If it
  /// already belongs to an account, signs in to that one instead: the
  /// guest's data stays behind, which beats refusing the sign-in.
  Future<UserCredential> _linkOrSignIn(AuthCredential credential) async {
    final guest = _guest;
    if (guest == null) return _auth.signInWithCredential(credential);
    try {
      return await guest.linkWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      if (e.code != 'credential-already-in-use') rethrow;
      return _auth.signInWithCredential(e.credential ?? credential);
    }
  }

  @override
  AppUser? get currentUser => _map(_auth.currentUser);

  @override
  Stream<AppUser?> watchUser() => _auth.userChanges().map(_map);

  @override
  Future<AppUser> signInWithEmail({required String email, required String password}) =>
      _guard(() => _auth.signInWithEmailAndPassword(email: email.trim(), password: password));

  @override
  Future<AppUser> createAccount({
    required String name,
    required String email,
    required String password,
  }) async {
    final guest = _guest;
    final user = await _guard(
      () => guest != null
          ? guest.linkWithCredential(EmailAuthProvider.credential(email: email.trim(), password: password))
          : _auth.createUserWithEmailAndPassword(email: email.trim(), password: password),
    );
    await _auth.currentUser?.updateDisplayName(name.trim());
    await _auth.currentUser?.reload();
    return _map(_auth.currentUser) ?? user;
  }

  @override
  Future<AppUser> signInWithGoogle() async {
    // Without a client ID the iOS Google SDK crashes the app instead of throwing.
    if (defaultTargetPlatform == TargetPlatform.iOS && _auth.app.options.iosClientId == null) {
      throw const AuthFailure('Google sign-in isn\'t set up yet. Use email for now.');
    }
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize();
      _googleReady = true;
    }
    try {
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw const AuthFailure('Google didn\'t return a sign-in token.');
      return await _guard(() => _linkOrSignIn(GoogleAuthProvider.credential(idToken: idToken)));
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthFailure('Google sign-in was cancelled.');
      }
      throw AuthFailure('Google sign-in failed: ${e.description ?? e.code.name}');
    }
  }

  @override
  Future<AppUser> signInWithApple() {
    final provider = AppleAuthProvider()
      ..addScope('email')
      ..addScope('name');
    final guest = _guest;
    if (guest == null) return _guard(() => _auth.signInWithProvider(provider));
    return _guard(() async {
      try {
        return await guest.linkWithProvider(provider);
      } on FirebaseAuthException catch (e) {
        if (e.code != 'credential-already-in-use') rethrow;
        final credential = e.credential;
        return credential != null
            ? _auth.signInWithCredential(credential)
            : _auth.signInWithProvider(provider);
      }
    });
  }

  @override
  Future<AppUser> continueAsGuest() async {
    final user = _map(_auth.currentUser);
    if (user != null && user.isGuest) return user;
    return _guard(_auth.signInAnonymously);
  }

  @override
  Future<void> updateName(String name) async {
    await _auth.currentUser?.updateDisplayName(name.trim());
    await _auth.currentUser?.reload();
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_message(e));
    }
  }

  @override
  Future<void> signOut() async {
    if (_googleReady) await GoogleSignIn.instance.signOut();
    await _auth.signOut();
  }

  static const _signInAgain = AuthFailure('For your security, sign in again, then delete your account.');

  /// Firebase refuses to delete an account signed in more than 5 minutes ago.
  /// The spare minute covers deleting the user's data first.
  @override
  void checkCanDelete() {
    final signedIn = _auth.currentUser?.metadata.lastSignInTime;
    if (signedIn == null || DateTime.now().difference(signedIn) > const Duration(minutes: 4)) {
      throw _signInAgain;
    }
  }

  @override
  Future<void> deleteAccount() async {
    try {
      await _auth.currentUser?.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        throw _signInAgain;
      }
      throw AuthFailure(_message(e));
    }
  }

  static String _message(FirebaseAuthException e) => switch (e.code) {
    'invalid-email' => 'That email address doesn\'t look right.',
    'user-disabled' => 'This account has been disabled.',
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' => 'That email and password don\'t match an account.',
    'email-already-in-use' => 'There\'s already an account with that email. Try signing in.',
    'weak-password' => 'Choose a stronger password (at least 6 characters).',
    'too-many-requests' => 'Too many attempts. Wait a minute and try again.',
    'network-request-failed' => 'You seem to be offline.',
    'operation-not-allowed' => 'This sign-in method isn\'t enabled in Firebase yet.',
    _ => e.message ?? 'Something went wrong signing you in.',
  };
}
