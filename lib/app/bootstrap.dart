import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/firebase/firestore_repositories.dart';
import '../data/models/trip.dart';
import '../data/providers.dart';
import '../data/repositories/catalog_repository.dart';
import '../firebase_options.dart';

/// Everything the app needs before its first frame.
class Bootstrap {
  const Bootstrap({required this.prefs, required this.mode, required this.catalog});

  final SharedPreferences prefs;
  final BackendMode mode;
  final Catalog catalog;
}

/// Set with `--dart-define=DEMO_MODE=true` to skip Firebase even when it's
/// configured (handy for screenshots and offline demos).
const _forceDemo = bool.fromEnvironment('DEMO_MODE');

Future<Bootstrap> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Draw behind the status and navigation bars on Android; iOS already does.
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));

  // Many Android phones default Flutter to 60 Hz even on 90/120 Hz panels.
  // iOS gets ProMotion through CADisableMinimumFrameDurationOnPhone.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      await FlutterDisplayMode.setHighRefreshRate();
    } catch (_) {
      // Older devices without display-mode APIs: stay at the default.
    }
  }

  LicenseRegistry.addLicense(_fontLicenses);

  final prefs = await SharedPreferences.getInstance();
  final mode = await _connectFirebase();

  Catalog catalog;
  try {
    catalog = mode == BackendMode.firebase
        ? await FirestoreCatalogRepository().load().timeout(const Duration(seconds: 6))
        : await const AssetCatalogRepository().load();
  } catch (e) {
    debugPrint('Catalog: using the bundled copy ($e)');
    catalog = await const AssetCatalogRepository().load();
  }

  return Bootstrap(prefs: prefs, mode: mode, catalog: catalog);
}

Future<BackendMode> _connectFirebase() async {
  if (_forceDemo) return BackendMode.demo;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    debugPrint('Elsewhere is running in demo mode: $e');
    return BackendMode.demo;
  }
  await _activateAppCheck();
  return BackendMode.firebase;
}

/// Proves to Firebase that Gemini requests come from this app, so nobody else
/// can use up its quota. Debug builds print a token to register in Firebase.
Future<void> _activateAppCheck() async {
  // shortcut: no Gemini on the web, add a reCAPTCHA key when the web app ships.
  if (kIsWeb) return;
  try {
    await FirebaseAppCheck.instance.activate(
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      providerAndroid: kDebugMode ? const AndroidDebugProvider() : const AndroidPlayIntegrityProvider(),
    );
  } catch (e) {
    debugPrint('App Check: $e');
  }
}

Stream<LicenseEntry> _fontLicenses() async* {
  for (final (family, file) in [
    ('Instrument Serif', 'InstrumentSerif-OFL.txt'),
    ('Geist', 'Geist-OFL.txt'),
    ('Phosphor Icons', 'Phosphor-MIT.txt'),
  ]) {
    final text = await rootBundle.loadString('assets/fonts/licenses/$file');
    yield LicenseEntryWithLineBreaks([family], text);
  }
}
