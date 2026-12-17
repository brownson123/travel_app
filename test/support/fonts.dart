import 'dart:io';

import 'package:flutter/services.dart';

/// Loads the app's own fonts, so text in widget tests is measured like it is
/// on a phone rather than in the square test glyphs, which run much wider.
Future<void> loadAppFonts() async {
  const families = {
    'InstrumentSerif': ['InstrumentSerif-Regular.ttf', 'InstrumentSerif-Italic.ttf'],
    'Geist': ['Geist-Regular.ttf', 'Geist-Medium.ttf', 'Geist-SemiBold.ttf', 'Geist-Bold.ttf'],
    'GeistMono': ['GeistMono-Regular.ttf', 'GeistMono-Medium.ttf'],
    'PhosphorRegular': ['Phosphor-Regular.ttf'],
    'PhosphorFill': ['Phosphor-Fill.ttf'],
    'PhosphorBold': ['Phosphor-Bold.ttf'],
  };
  for (final MapEntry(key: family, value: files) in families.entries) {
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = File('assets/fonts/$file').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}
