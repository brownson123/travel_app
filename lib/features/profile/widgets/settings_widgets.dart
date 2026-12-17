import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoSwitch;
import 'package:material_ui/material_ui.dart';

import '../../../core/design/icons.dart';
import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';
import '../../../core/platform/adaptive.dart';

/// A titled group of settings rows on one rounded card, the way both iOS
/// (inset grouped lists) and Android (Material 3 settings) arrange them.
class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key, required this.title, required this.children, this.footer});

  final String title;
  final List<Widget> children;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: Space.xs, bottom: Space.xs),
          child: Semantics(
            header: true,
            child: Text(
              title.toUpperCase(),
              style: context.text.labelSmall!.eyebrow.copyWith(color: c.textLow),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface1,
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(color: context.scheme.outlineVariant.withValues(alpha: 0.5), width: 0.8),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Radii.md),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        thickness: 0.6,
                        indent: 56,
                        color: context.scheme.outlineVariant.withValues(alpha: 0.7),
                      ),
                    children[i],
                  ],
                ],
              ),
            ),
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.xs, Space.xs, Space.xs, 0),
            child: Text(footer!, style: context.text.bodySmall!.copyWith(color: c.textLow)),
          ),
      ],
    );
  }
}

/// One settings row: icon, title, optional subtitle and a trailing control.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.navigates = false,
    this.below,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;

  /// Opens something: iOS shows a chevron for these, Android doesn't.
  final bool navigates;

  /// A full-width control under the title (e.g. a segmented picker).
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = destructive ? c.danger : c.textHigh;
    final showChevron = navigates && context.isCupertino;
    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              Haptics.selection(context);
              onTap!();
            },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.md, Space.md, Space.md, Space.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: (destructive ? c.danger : c.accent).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 17, color: destructive ? c.danger : c.accent),
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: context.text.titleSmall!.copyWith(fontSize: 15, color: fg)),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: context.text.bodySmall!.copyWith(color: c.textMid)),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: Space.sm), trailing!],
                if (showChevron) ...[
                  const SizedBox(width: Space.xs),
                  Icon(AppIcons.caretRight, size: 16, color: c.textLow),
                ],
              ],
            ),
            if (below != null) ...[const SizedBox(height: Space.sm), below!],
          ],
        ),
      ),
    );
  }
}

/// A row with the platform's own switch.
class SettingsSwitch extends StatelessWidget {
  const SettingsSwitch({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final toggle = context.isCupertino
        ? CupertinoSwitch(value: value, onChanged: onChanged, activeTrackColor: c.accent)
        : Switch(value: value, onChanged: onChanged);
    return MergeSemantics(
      child: SettingsRow(
        icon: icon,
        title: title,
        subtitle: subtitle,
        onTap: () => onChanged(!value),
        trailing: toggle,
      ),
    );
  }
}

/// Two or three choices with a sliding thumb, for settings with a handful
/// of exclusive values (theme, units).
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
    this.icon,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) label;
  final IconData Function(T value)? icon;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final index = values.indexOf(selected);
    final motion = Motion.of(context);
    return Container(
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(Radii.pill)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segment = constraints.maxWidth / values.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: motion.medium,
                curve: Ease.emphasized,
                left: segment * index,
                top: 0,
                bottom: 0,
                width: segment,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.surface3,
                    borderRadius: BorderRadius.circular(Radii.pill),
                    boxShadow: const [
                      BoxShadow(color: Color(0x26000000), blurRadius: 6, offset: Offset(0, 2)),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (final value in values)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: value == selected,
                        label: label(value),
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (value == selected) return;
                            Haptics.selection(context);
                            onChanged(value);
                          },
                          child: Center(
                            child: AnimatedDefaultTextStyle(
                              duration: motion.quick,
                              style: context.text.labelLarge!.copyWith(
                                fontSize: 14,
                                color: value == selected ? c.textHigh : c.textMid,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (icon != null) ...[
                                    Icon(
                                      icon!(value),
                                      size: 16,
                                      color: value == selected ? c.accent : c.textMid,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Flexible(
                                    child: Text(label(value), maxLines: 1, overflow: TextOverflow.fade),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
