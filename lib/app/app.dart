import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design/theme.dart';
import '../core/design/tokens.dart';
import '../data/models/user.dart';
import '../data/providers.dart';
import 'router.dart';

/// Preview the other platform's look anywhere (e.g. iOS styling in a web
/// build): `--dart-define=PLATFORM=ios` or `android`.
const _platformOverride = String.fromEnvironment('PLATFORM');

TargetPlatform? get platformOverride => switch (_platformOverride) {
      'ios' => TargetPlatform.iOS,
      'android' => TargetPlatform.android,
      _ => null,
    };

class ElsewhereApp extends ConsumerWidget {
  const ElsewhereApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final router = ref.watch(routerProvider);
    final platform = platformOverride;

    ThemeData withPlatform(ThemeData theme) =>
        platform == null ? theme : theme.copyWith(platform: platform);

    return MaterialApp.router(
      title: 'Elsewhere',
      debugShowCheckedModeBanner: false,
      theme: withPlatform(AppTheme.light()),
      darkTheme: withPlatform(AppTheme.dark()),
      themeMode: switch (settings.themeMode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.dark => ThemeMode.dark,
        AppThemeMode.light => ThemeMode.light,
      },
      themeAnimationDuration: Dur.slow,
      themeAnimationCurve: Ease.emphasized,
      routerConfig: router,
      scrollBehavior: const _AppScrollBehavior(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            // The in-app "Reduce motion" switch joins the system setting.
            disableAnimations: media.disableAnimations || settings.reduceMotion,
            // Respect large text, but stop the editorial headlines from
            // breaking layouts at the extreme end of the scale.
            textScaler: media.textScaler.clamp(minScaleFactor: 1, maxScaleFactor: 1.6),
          ),
          child: child!,
        );
      },
    );
  }
}

/// Lets mouse and trackpad drag lists too (tablets with keyboards, web previews).
class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}
