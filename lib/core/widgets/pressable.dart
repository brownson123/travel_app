import 'package:material_ui/material_ui.dart';

import '../design/motion.dart';
import '../platform/adaptive.dart';

/// Makes anything tappable with the app's press feel: a quick sink on touch
/// and a springy release. On Android an ink ripple plays on top (painted
/// above photos, which plain InkWells can't do); on iOS it stays clean.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.borderRadius = BorderRadius.zero,
    this.pressedScale = 0.97,
    this.semanticLabel,
    this.haptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius borderRadius;
  final double pressedScale;
  final String? semanticLabel;
  final bool haptic;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final cupertino = context.isCupertino;

    return Semantics(
      label: widget.semanticLabel,
      button: enabled,
      child: AnimatedScale(
        scale: _down && !motion.reduced ? widget.pressedScale : 1,
        duration: _down ? const Duration(milliseconds: 110) : const Duration(milliseconds: 380),
        curve: _down ? Curves.easeOut : const Cubic(0.34, 1.56, 0.64, 1),
        child: Stack(
          children: [
            widget.child,
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: widget.borderRadius,
                  splashFactory: cupertino ? NoSplash.splashFactory : null,
                  highlightColor: cupertino ? Colors.black.withValues(alpha: 0.08) : null,
                  onTap: widget.onTap == null
                      ? null
                      : () {
                          if (widget.haptic) Haptics.tap(context);
                          widget.onTap!();
                        },
                  onLongPress: widget.onLongPress,
                  onTapDown: enabled ? (_) => _set(true) : null,
                  onTapUp: enabled ? (_) => _set(false) : null,
                  onTapCancel: () => _set(false),
                  onHighlightChanged: (v) {
                    if (!v) _set(false);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
