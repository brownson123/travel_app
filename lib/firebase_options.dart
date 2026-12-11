// Placeholder. Elsewhere runs in demo mode (everything stored on the device)
// until you connect your own Firebase project:
//
//   dart pub global activate flutterfire_cli
//   flutterfire configure
//
// `flutterfire configure` overwrites this file with your project's settings,
// and the app switches to Firebase on the next launch. See README.md.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
        'Firebase is not configured yet. Run `flutterfire configure`, '
        'or keep using demo mode.',
      );
}
