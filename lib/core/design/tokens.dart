import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

/// Raw brand colours. Widgets read colours from the theme
/// (`context.colors` / `Theme.of(context).colorScheme`), never from here, so
/// light and dark mode stay in sync.
abstract final class Brand {
  // Golden hour: the accent across both modes.
  static const amber = Color(0xFFF4A259);
  static const terracotta = Color(0xFFE2725B);
  static const lagoon = Color(0xFF5CC8C0);
  static const lagoonDeep = Color(0xFF3FA7A3);

  // Dark ("night") surfaces.
  static const night = Color(0xFF07080B);
  static const night1 = Color(0xFF0F1117);
  static const night2 = Color(0xFF161922);
  static const night3 = Color(0xFF1E2230);
  static const night4 = Color(0xFF262B3A);
  static const bone = Color(0xFFF5F1EA);
  static const stone = Color(0xFFB3ADA3);
  static const dust = Color(0xFF7C776F);

  // Light ("paper") surfaces.
  static const paper = Color(0xFFF6F1E9);
  static const paper1 = Color(0xFFFBF7F1);
  static const paper2 = Color(0xFFF0E9DE);
  static const paper3 = Color(0xFFE9E1D4);
  static const paper4 = Color(0xFFE2D8C9);
  static const ink = Color(0xFF14161C);
  static const inkSoft = Color(0xFF5B5750);
  static const inkFaint = Color(0xFF8C867C);
  static const copper = Color(0xFFC8661F);
  static const teal = Color(0xFF1F7A77);
  static const brick = Color(0xFFB5523E);

  /// The signature gradient used on primary calls to action and the logo.
  static const sunset = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [amber, terracotta],
  );
}

/// Spacing scale, in logical pixels.
abstract final class Space {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;
  static const double huge = 56;
  static const double giant = 72;
}

/// Corner radii. Cards are generous, controls are pills.
abstract final class Radii {
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 20;
  static const double lg = 28;
  static const double xl = 36;
  static const double pill = 999;

  static const BorderRadius cardRadius = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius sheetRadius = BorderRadius.vertical(top: Radius.circular(xl));
}

/// Motion tokens. Durations are the base values; widgets go through
/// `Motion.of(context)` so reduced-motion users get instant transitions.
abstract final class Dur {
  static const instant = Duration(milliseconds: 90);
  static const quick = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 450);
  static const cinematic = Duration(milliseconds: 700);
  static const epic = Duration(milliseconds: 1100);
}

abstract final class Ease {
  /// Material 3 "emphasized": fast out, long gentle settle.
  static const emphasized = Cubic(0.2, 0, 0, 1);
  static const emphasizedDecelerate = Cubic(0.05, 0.7, 0.1, 1);
  static const emphasizedAccelerate = Cubic(0.3, 0, 0.8, 0.15);

  /// A soft overshoot for things that "land" (pins, chips, the ticket stamp).
  static const softBack = Cubic(0.34, 1.36, 0.64, 1);
}
