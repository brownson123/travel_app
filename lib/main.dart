import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/bootstrap.dart';
import 'data/providers.dart';

Future<void> main() async {
  final boot = await bootstrap();
  runApp(
    ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(boot.prefs),
        backendModeProvider.overrideWithValue(boot.mode),
        catalogProvider.overrideWithValue(boot.catalog),
      ],
      child: const ElsewhereApp(),
    ),
  );
}
