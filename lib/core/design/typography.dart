import 'package:material_ui/material_ui.dart';

/// Type system.
///
/// * Instrument Serif: big editorial headlines (display + headline roles).
/// * Geist: every piece of UI text (title, body, label roles).
/// * Geist Mono: codes and numbers that should line up (ticket, countdown).
abstract final class AppType {
  static const serif = 'InstrumentSerif';
  static const sans = 'Geist';
  static const mono = 'GeistMono';

  static TextTheme textTheme({required Color high, required Color mid}) {
    TextStyle serifStyle(double size, double height, double tracking) => TextStyle(
          fontFamily: serif,
          fontSize: size,
          height: height,
          letterSpacing: tracking,
          fontWeight: FontWeight.w400,
          color: high,
        );
    TextStyle sansStyle(double size, FontWeight weight, double height, double tracking,
            [Color? color]) =>
        TextStyle(
          fontFamily: sans,
          fontSize: size,
          height: height,
          letterSpacing: tracking,
          fontWeight: weight,
          color: color ?? high,
        );

    return TextTheme(
      displayLarge: serifStyle(64, 0.95, -1.6),
      displayMedium: serifStyle(48, 1.0, -1.1),
      displaySmall: serifStyle(38, 1.04, -0.6),
      headlineLarge: serifStyle(32, 1.08, -0.4),
      headlineMedium: serifStyle(28, 1.12, -0.3),
      headlineSmall: serifStyle(24, 1.16, -0.2),
      titleLarge: sansStyle(20, FontWeight.w600, 1.25, -0.3),
      titleMedium: sansStyle(16, FontWeight.w600, 1.3, -0.1),
      titleSmall: sansStyle(14, FontWeight.w600, 1.3, 0),
      bodyLarge: sansStyle(16, FontWeight.w400, 1.55, -0.1, mid),
      bodyMedium: sansStyle(14, FontWeight.w400, 1.5, 0, mid),
      bodySmall: sansStyle(12, FontWeight.w400, 1.45, 0.1, mid),
      labelLarge: sansStyle(15, FontWeight.w600, 1.2, 0),
      labelMedium: sansStyle(12, FontWeight.w500, 1.2, 0.2),
      labelSmall: sansStyle(11, FontWeight.w600, 1.2, 1.1, mid),
    );
  }
}

extension TextStyleX on TextStyle {
  /// Small uppercase "eyebrow" label above headlines.
  TextStyle get eyebrow => copyWith(letterSpacing: 1.6, fontWeight: FontWeight.w600);

  /// Tabular figures so prices and countdowns don't jitter as digits change.
  TextStyle get tabular => copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  TextStyle get italic => copyWith(fontStyle: FontStyle.italic);

  TextStyle get monoStyle => copyWith(fontFamily: AppType.mono, letterSpacing: 0.5);
}
