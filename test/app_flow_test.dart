import 'dart:convert';
import 'dart:io';

import 'package:elsewhere/app/app.dart';
import 'package:elsewhere/app/router.dart';
import 'package:elsewhere/core/widgets/buttons.dart';
import 'package:elsewhere/core/widgets/photo.dart';
import 'package:elsewhere/data/models/trip.dart';
import 'package:elsewhere/data/models/user.dart';
import 'package:elsewhere/data/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fonts.dart';

/// The whole app in demo mode on a phone-sized screen. Reduced motion is on,
/// which also guards against animations that break when it is (AnimatedSize
/// used to assert on the zero durations it got).
void main() {
  late Catalog catalog;

  setUpAll(() async {
    await loadAppFonts();
    Photo.loadFromNetwork = false;
    final json = jsonDecode(File('assets/data/catalog.json').readAsStringSync()) as Map<String, dynamic>;
    catalog = Catalog.fromJson(json);
  });

  Future<ProviderContainer> startApp(WidgetTester tester, {required bool signedIn}) async {
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode(AppSettings(onboarded: signedIn, reduceMotion: true).toJson()),
      if (signedIn)
        'auth.user': jsonEncode(const AppUser(uid: 'test-traveller', name: 'Test Traveller').toJson()),
    });
    final prefs = await SharedPreferences.getInstance();
    tester.view
      ..physicalSize = const Size(393, 852) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        backendModeProvider.overrideWithValue(BackendMode.demo),
        catalogProvider.overrideWithValue(catalog),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const ElsewhereApp()));
    await tester.pump(const Duration(seconds: 1));
    return container;
  }

  GoRouter routerOf(ProviderContainer container) => container.read(routerProvider);

  String location(ProviderContainer container) => routerOf(container).state.uri.toString();

  testWidgets('a link opened before onboarding waits for it, then opens', (tester) async {
    final app = await startApp(tester, signedIn: false);
    expect(location(app), startsWith('/onboarding'));

    routerOf(app).go('elsewhere://plan?prompt=Japan%20in%20May');
    await tester.pump(const Duration(seconds: 1));
    final gate = routerOf(app).state.uri;
    expect(gate.path, '/onboarding');
    expect(gate.queryParameters['next'], '/plan?prompt=Japan%20in%20May');

    app.read(settingsProvider.notifier).update((s) => s.copyWith(onboarded: true));
    await tester.pump(const Duration(seconds: 1));
    expect(routerOf(app).state.uri.path, '/sign-in');

    final guest = app.read(authRepositoryProvider).continueAsGuest();
    await tester.pump(const Duration(seconds: 2));
    await guest;
    await tester.pump(const Duration(seconds: 1));

    expect(location(app), '/plan?prompt=Japan%20in%20May');
    expect(find.text('Japan in May'), findsOneWidget);
  });

  testWidgets('the planner hears a typed trip and plans it on the device', (tester) async {
    final app = await startApp(tester, signedIn: true);
    routerOf(app).go('/plan');
    await tester.pump(const Duration(seconds: 1));

    await tester.enterText(
      find.byType(EditableText),
      r'Two weeks of street food and beaches in March, under $4k for the two of us',
    );
    await tester.pump(const Duration(milliseconds: 500));
    for (final token in ['14 days', r'under $4,000']) {
      expect(find.text(token), findsOneWidget, reason: 'heard "$token"');
    }
    // Heard, and set on the traveller stepper.
    expect(find.text('2 travellers'), findsNWidgets(2));

    await tester.tap(find.ancestor(of: find.text('Plan it'), matching: find.byType(SunsetButton)));
    await tester.pump();
    expect(location(app), '/plan/composing');

    // Composing takes at least 900 ms with reduced motion, then hands over.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(location(app), startsWith('/plan/result/'));
    expect(find.text('Planned on device'), findsOneWidget);

    final plans = app.read(plansProvider).value ?? const [];
    expect(plans, hasLength(1));
    expect(plans.single.request.days, 14);
  });
}
