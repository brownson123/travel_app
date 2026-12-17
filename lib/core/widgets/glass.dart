import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';

/// Frosted glass: blurred backdrop, a translucent tint, a hairline border
/// and a faint top highlight, in the spirit of iOS's Liquid Glass.
///
/// Set [onPhoto] when the panel sits on photography: it switches to a dark
/// tint so light text stays readable whatever the photo does.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(999)),
    this.padding = EdgeInsets.zero,
    this.onPhoto = false,
    this.blur = true,
    this.tint,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;
  final bool onPhoto;
  final bool blur;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = tint ?? (onPhoto ? const Color(0x47101216) : c.glass);
    final border = onPhoto ? const Color(0x33FFFFFF) : c.glassBorder;
    final sigma = onPhoto ? 22.0 : c.blur;

    // Fill, then a soft top highlight, then the content. The hairline is
    // painted in front so the edge stays crisp over anything.
    Widget panel = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(color: border, width: 0.8),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(color: fill, borderRadius: borderRadius),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: onPhoto || context.isDark ? 0.07 : 0.3),
                Colors.white.withValues(alpha: 0),
              ],
              stops: const [0, 0.55],
            ),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    if (blur) {
      panel = BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.mirror),
        child: panel,
      );
    }
    return ClipRRect(borderRadius: borderRadius, child: panel);
  }
}

/// A round glass button for use over photos (back, share, save).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.size = 44,
    this.iconColor,
    this.onPhoto = true,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final double size;
  final Color? iconColor;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final color = iconColor ?? (onPhoto ? Colors.white : context.colors.textHigh);
    return Semantics(
      button: true,
      label: tooltip,
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip,
        child: SizedBox.square(
          dimension: size,
          child: Glass(
            onPhoto: onPhoto,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onPressed,
                customBorder: const CircleBorder(),
                child: Center(
                  child: Icon(icon, size: size * 0.45, color: color),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
