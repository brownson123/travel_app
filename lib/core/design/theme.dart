import 'dart:ui' show lerpDouble;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';
import 'typography.dart';

/// Brand colours that Material's [ColorScheme] has no slot for.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface1,
    required this.surface2,
    required this.surface3,
    required this.glass,
    required this.glassBorder,
    required this.textHigh,
    required this.textMid,
    required this.textLow,
    required this.accent,
    required this.accentAlt,
    required this.lagoon,
    required this.success,
    required this.danger,
    required this.scrim,
    required this.shimmer,
    required this.shadow,
    required this.blur,
  });

  /// Page background.
  final Color bg;

  /// Raised layers: cards, sheets, inputs.
  final Color surface1;
  final Color surface2;
  final Color surface3;

  /// Translucent fill and hairline for glass panels.
  final Color glass;
  final Color glassBorder;

  final Color textHigh;
  final Color textMid;
  final Color textLow;

  /// Golden-hour amber, and the terracotta it fades into.
  final Color accent;
  final Color accentAlt;
  final Color lagoon;
  final Color success;
  final Color danger;

  /// Darkens photos under text. Always dark: text on photos is always light.
  final Color scrim;
  final Color shimmer;
  final Color shadow;

  /// Backdrop blur sigma for glass. Lower in light mode, where blur reads as fog.
  final double blur;

  LinearGradient get sunset => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [accent, accentAlt],
      );

  static const dark = AppColors(
    bg: Brand.night,
    surface1: Brand.night1,
    surface2: Brand.night2,
    surface3: Brand.night3,
    glass: Color(0x1FFFFFFF),
    glassBorder: Color(0x24FFFFFF),
    textHigh: Brand.bone,
    textMid: Brand.stone,
    textLow: Brand.dust,
    accent: Brand.amber,
    accentAlt: Brand.terracotta,
    lagoon: Brand.lagoon,
    success: Color(0xFF6FD49A),
    danger: Color(0xFFFF7A6B),
    scrim: Color(0xFF050608),
    shimmer: Brand.night3,
    shadow: Color(0x66000000),
    blur: 28,
  );

  static const light = AppColors(
    bg: Brand.paper,
    surface1: Brand.paper1,
    surface2: Brand.paper2,
    surface3: Brand.paper3,
    glass: Color(0xB8FFFDF9),
    glassBorder: Color(0x1A14161C),
    textHigh: Brand.ink,
    textMid: Brand.inkSoft,
    textLow: Brand.inkFaint,
    accent: Brand.copper,
    accentAlt: Brand.brick,
    lagoon: Brand.teal,
    success: Color(0xFF2E8B57),
    danger: Color(0xFFC0392B),
    scrim: Color(0xFF050608),
    shimmer: Brand.paper3,
    shadow: Color(0x2914161C),
    blur: 22,
  );

  @override
  AppColors copyWith({Color? accent}) => AppColors(
        bg: bg,
        surface1: surface1,
        surface2: surface2,
        surface3: surface3,
        glass: glass,
        glassBorder: glassBorder,
        textHigh: textHigh,
        textMid: textMid,
        textLow: textLow,
        accent: accent ?? this.accent,
        accentAlt: accentAlt,
        lagoon: lagoon,
        success: success,
        danger: danger,
        scrim: scrim,
        shimmer: shimmer,
        shadow: shadow,
        blur: blur,
      );

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      bg: c(bg, other.bg),
      surface1: c(surface1, other.surface1),
      surface2: c(surface2, other.surface2),
      surface3: c(surface3, other.surface3),
      glass: c(glass, other.glass),
      glassBorder: c(glassBorder, other.glassBorder),
      textHigh: c(textHigh, other.textHigh),
      textMid: c(textMid, other.textMid),
      textLow: c(textLow, other.textLow),
      accent: c(accent, other.accent),
      accentAlt: c(accentAlt, other.accentAlt),
      lagoon: c(lagoon, other.lagoon),
      success: c(success, other.success),
      danger: c(danger, other.danger),
      scrim: c(scrim, other.scrim),
      shimmer: c(shimmer, other.shimmer),
      shadow: c(shadow, other.shadow),
      blur: lerpDouble(blur, other.blur, t)!,
    );
  }
}

abstract final class AppTheme {
  static ThemeData dark() => _build(Brightness.dark, AppColors.dark);
  static ThemeData light() => _build(Brightness.light, AppColors.light);

  static ThemeData _build(Brightness brightness, AppColors c) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: isDark ? const Color(0xFF1C1006) : Colors.white,
      primaryContainer: c.accent.withValues(alpha: 0.18),
      onPrimaryContainer: c.accent,
      secondary: c.lagoon,
      onSecondary: isDark ? const Color(0xFF03201E) : Colors.white,
      secondaryContainer: c.lagoon.withValues(alpha: 0.18),
      onSecondaryContainer: c.lagoon,
      tertiary: c.accentAlt,
      onTertiary: Colors.white,
      error: c.danger,
      onError: Colors.white,
      surface: c.bg,
      onSurface: c.textHigh,
      onSurfaceVariant: c.textMid,
      surfaceContainerLowest: c.bg,
      surfaceContainerLow: c.surface1,
      surfaceContainer: c.surface1,
      surfaceContainerHigh: c.surface2,
      surfaceContainerHighest: c.surface3,
      surfaceTint: Colors.transparent,
      outline: isDark ? const Color(0xFF3A3F4E) : const Color(0xFFCFC5B5),
      outlineVariant: isDark ? Brand.night4 : Brand.paper4,
      inverseSurface: c.textHigh,
      onInverseSurface: c.bg,
      inversePrimary: isDark ? Brand.copper : Brand.amber,
      shadow: c.shadow,
      scrim: c.scrim,
    );
    final text = AppType.textTheme(high: c.textHigh, mid: c.textMid);
    const pill = StadiumBorder();
    final buttonText = text.labelLarge!.copyWith(fontSize: 16);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      fontFamily: AppType.sans,
      textTheme: text,
      extensions: [c],
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      splashFactory: InkSparkle.splashFactory,
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: c.textHigh, size: 22),
      appBarTheme: AppBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: c.textHigh,
        titleTextStyle: text.titleMedium!.copyWith(fontSize: 17),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: c.surface3,
          disabledForegroundColor: c.textLow,
          minimumSize: const Size(64, 56),
          padding: const EdgeInsets.symmetric(horizontal: Space.xl),
          shape: pill,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.textHigh,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: Space.lg),
          side: BorderSide(color: scheme.outline),
          shape: pill,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accent,
          shape: pill,
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: c.textHigh),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface2,
        selectedColor: c.accent,
        side: BorderSide.none,
        shape: pill,
        labelStyle: text.labelLarge!.copyWith(fontSize: 14, color: c.textHigh),
        secondaryLabelStyle: text.labelLarge!.copyWith(fontSize: 14, color: scheme.onPrimary),
        padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: Space.xs),
        showCheckmark: false,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: c.surface2,
        hintStyle: text.bodyLarge!.copyWith(color: c.textLow),
        labelStyle: text.bodyMedium,
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide(color: c.danger, width: 1.5),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface1,
        modalBackgroundColor: c.surface1,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: c.textLow,
        shape: const RoundedRectangleBorder(borderRadius: Radii.sheetRadius),
        clipBehavior: Clip.antiAlias,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface2,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
        titleTextStyle: text.headlineSmall,
        contentTextStyle: text.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.textHigh,
        contentTextStyle: text.bodyMedium!.copyWith(color: c.bg, fontWeight: FontWeight.w500),
        actionTextColor: isDark ? Brand.copper : Brand.amber,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
        elevation: 0,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? scheme.onPrimary : c.textMid,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.accent : c.surface3,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: c.accent,
        inactiveTrackColor: c.surface3,
        thumbColor: c.accent,
        overlayColor: c.accent.withValues(alpha: 0.16),
        trackHeight: 4,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: c.textLow, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.accent : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(scheme.onPrimary),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.accent,
        linearTrackColor: c.surface3,
        circularTrackColor: Colors.transparent,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.textMid,
        textColor: c.textHigh,
        titleTextStyle: text.titleSmall!.copyWith(fontSize: 15),
        subtitleTextStyle: text.bodySmall,
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.lg),
        minVerticalPadding: Space.sm,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: c.surface2,
          foregroundColor: c.textMid,
          selectedBackgroundColor: c.accent,
          selectedForegroundColor: scheme.onPrimary,
          side: BorderSide.none,
          shape: pill,
          textStyle: text.labelLarge!.copyWith(fontSize: 14),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: Colors.transparent,
        indicatorColor: c.accent.withValues(alpha: 0.18),
        selectedIconTheme: IconThemeData(color: c.accent),
        unselectedIconTheme: IconThemeData(color: c.textMid),
        selectedLabelTextStyle: text.labelMedium!.copyWith(color: c.accent),
        unselectedLabelTextStyle: text.labelMedium!.copyWith(color: c.textMid),
        useIndicator: true,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: c.textHigh,
          borderRadius: BorderRadius.circular(Radii.xs),
        ),
        textStyle: text.labelMedium!.copyWith(color: c.bg),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.accent,
        selectionColor: c.accent.withValues(alpha: 0.3),
        selectionHandleColor: c.accent,
      ),
      cupertinoOverrideTheme: NoDefaultCupertinoThemeData(
        brightness: brightness,
        primaryColor: c.accent,
        scaffoldBackgroundColor: c.bg,
        barBackgroundColor: c.surface1.withValues(alpha: 0.8),
      ),
    );
  }
}

extension ThemeContextX on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get scheme => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}
