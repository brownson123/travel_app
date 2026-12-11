import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/icons.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/platform/adaptive.dart';

/// A press-and-hold button for the one action that spends money. The sunset
/// fills it from the left while held (the label changes colour as the fill
/// passes under it), with a haptic tick each quarter. Letting go early
/// drains it. Screen reader users confirm with a plain double tap.
class HoldToConfirm extends StatefulWidget {
  const HoldToConfirm({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.enabled = true,
    this.holdFor = const Duration(milliseconds: 1200),
  });

  final String label;
  final Future<void> Function() onConfirmed;
  final bool enabled;
  final Duration holdFor;

  @override
  State<HoldToConfirm> createState() => _HoldToConfirmState();
}

class _HoldToConfirmState extends State<HoldToConfirm> with SingleTickerProviderStateMixin {
  late final AnimationController _hold = AnimationController(vsync: this, duration: widget.holdFor)
    ..addListener(_tick)
    ..addStatusListener(_status);
  Offset? _origin;
  int _quarter = 0;
  bool _busy = false;

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent event) {
    if (!widget.enabled || _busy) return;
    _origin = event.position;
    _quarter = 0;
    _hold.forward();
  }

  void _move(PointerMoveEvent event) {
    if (_origin != null && (event.position - _origin!).distance > 24) _release();
  }

  void _release([PointerEvent? _]) {
    _origin = null;
    if (_busy || _hold.isCompleted) return;
    _hold.animateBack(0, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
  }

  void _tick() {
    if (_hold.status != AnimationStatus.forward) return;
    final quarter = (_hold.value * 4).floor();
    if (quarter > _quarter && quarter < 4) {
      _quarter = quarter;
      HapticFeedback.selectionClick();
    }
  }

  void _status(AnimationStatus status) {
    if (status == AnimationStatus.completed) _confirm();
  }

  Future<void> _confirm() async {
    if (_busy || !widget.enabled) return;
    setState(() => _busy = true);
    _hold.value = 1;
    Haptics.success();
    try {
      await widget.onConfirmed();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _hold.value = 0;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(Radii.pill);
    const height = 58.0;

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.label,
      onTap: widget.enabled && !_busy ? _confirm : null,
      excludeSemantics: true,
      child: Listener(
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _release,
        onPointerCancel: _release,
        child: AnimatedBuilder(
          animation: _hold,
          builder: (context, _) {
            final t = _hold.value;
            final label = _busy ? 'Booking…' : (t > 0 ? 'Keep holding' : widget.label);
            Widget content(Color color) => Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_busy)
                  SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.2, color: color),
                  )
                else
                  Icon(AppIcons.lock, size: 18, color: color),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: context.text.labelLarge!.copyWith(
                    color: color,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            );

            return Transform.scale(
              scale: 1 - 0.025 * t,
              child: Opacity(
                opacity: widget.enabled ? 1 : 0.5,
                child: Container(
                  height: height,
                  decoration: BoxDecoration(
                    color: c.surface3,
                    borderRadius: radius,
                    border: Border.all(color: c.accent.withValues(alpha: 0.5), width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: c.accent.withValues(alpha: 0.35 * t),
                        blurRadius: 28 * t,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: radius,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        content(c.textHigh),
                        // The filled part, with the label redrawn in dark ink
                        // so it stays legible as the sunset passes under it.
                        ClipRect(
                          clipper: _FillClipper(t),
                          child: DecoratedBox(
                            decoration: BoxDecoration(gradient: c.sunset),
                            child: content(const Color(0xFF1A1210)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FillClipper extends CustomClipper<Rect> {
  const _FillClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * fraction, size.height);

  @override
  bool shouldReclip(_FillClipper oldClipper) => oldClipper.fraction != fraction;
}
