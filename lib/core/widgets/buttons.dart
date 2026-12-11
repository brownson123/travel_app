import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import 'pressable.dart';

/// The primary call to action: a golden-hour gradient pill.
class SunsetButton extends StatelessWidget {
  const SunsetButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailing,
    this.loading = false,
    this.expand = true,
    this.height = 58,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Shown at the right edge, e.g. a price.
  final Widget? trailing;
  final bool loading;
  final bool expand;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onPressed != null && !loading;
    final fg = context.scheme.onPrimary;
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: trailing == null ? MainAxisAlignment.center : MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
              )
            else if (icon != null)
              Icon(icon, size: 20, color: fg),
            if (loading || icon != null) const SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelLarge!.copyWith(color: fg, fontSize: 16),
              ),
            ),
          ],
        ),
        if (trailing != null) ...[
          const SizedBox(width: 12),
          DefaultTextStyle.merge(
            style: context.text.labelLarge!.copyWith(color: fg, fontSize: 16),
            child: trailing!,
          ),
        ],
      ],
    );

    return Pressable(
      onTap: enabled ? onPressed : null,
      borderRadius: BorderRadius.circular(height),
      semanticLabel: label,
      child: AnimatedOpacity(
        opacity: enabled || loading ? 1 : 0.45,
        duration: const Duration(milliseconds: 200),
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            gradient: c.sunset,
            borderRadius: BorderRadius.circular(height),
            boxShadow: [
              BoxShadow(
                color: c.accent.withValues(alpha: context.isDark ? 0.28 : 0.22),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ExcludeSemantics(child: content),
        ),
      ),
    );
  }
}

/// Small rounded pill button used in toolbars ("See all", "Map", filters).
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.selected = false,
    this.onPhoto = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool selected;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = selected
        ? c.textHigh
        : onPhoto
            ? Colors.black.withValues(alpha: 0.35)
            : c.surface2;
    final fg = selected ? c.bg : (onPhoto ? Colors.white : c.textHigh);
    return Pressable(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(999),
      semanticLabel: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: const Cubic(0.2, 0, 0, 1),
        padding: EdgeInsets.fromLTRB(icon == null ? 16 : 12, 10, 16, 10),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 6),
              ],
              Text(label, style: context.text.labelLarge!.copyWith(fontSize: 14, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}
