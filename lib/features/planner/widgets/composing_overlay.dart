import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/photo.dart';
import '../../../data/models/trip.dart';

/// Full-screen "thinking" moment while a plan is written: likely trips flick
/// past behind a status line, then the winner holds still and flies into the
/// result page (through a [Hero] tagged [heroTag]).
class ComposingOverlay extends StatefulWidget {
  const ComposingOverlay({
    super.key,
    required this.prompt,
    required this.candidates,
    required this.lines,
    required this.onCancel,
    this.winner,
    this.heroTag,
  });

  final String prompt;

  /// Trips to flick through; the likeliest first.
  final List<Trip> candidates;

  /// Status lines, shown in turn. The last one stays up until the plan lands.
  final List<String> lines;
  final VoidCallback onCancel;

  /// Set once the plan is ready.
  final Trip? winner;
  final String? heroTag;

  @override
  State<ComposingOverlay> createState() => _ComposingOverlayState();
}

class _ComposingOverlayState extends State<ComposingOverlay> {
  Timer? _photos;
  Timer? _lines;
  int _photo = 0;
  int _line = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = Motion.of(context).reduced;
    _photos?.cancel();
    _lines?.cancel();
    if (!reduced) {
      _photos = Timer.periodic(const Duration(milliseconds: 1250), (_) => _nextPhoto());
    }
    _lines = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (_line < widget.lines.length - 1 && widget.winner == null) setState(() => _line++);
    });
    for (final trip in widget.candidates.take(3)) {
      precachePhoto(context, trip.hero, width: MediaQuery.sizeOf(context).width);
    }
  }

  void _nextPhoto() {
    if (widget.winner != null || widget.candidates.length < 2) return;
    setState(() => _photo = (_photo + 1) % widget.candidates.length);
    final ahead = widget.candidates[(_photo + 1) % widget.candidates.length];
    precachePhoto(context, ahead.hero, width: MediaQuery.sizeOf(context).width);
  }

  @override
  void dispose() {
    _photos?.cancel();
    _lines?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final winner = widget.winner;
    final trip = winner ?? (widget.candidates.isEmpty ? null : widget.candidates[_photo]);
    final gutter = context.gutter;
    final padding = MediaQuery.paddingOf(context);
    final line = winner != null ? 'Found it: ${winner.place}' : widget.lines[_line];

    Widget photo = trip == null
        ? const ColoredBox(color: Brand.night)
        : _Drift(key: ValueKey(trip.id), reduced: motion.reduced, child: Photo(trip.hero, fadeIn: false));
    if (winner != null && widget.heroTag != null) {
      photo = Hero(tag: widget.heroTag!, child: Photo(winner.hero, fadeIn: false));
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: Brand.night,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: motion(const Duration(milliseconds: 900)),
              switchInCurve: Ease.emphasized,
              child: KeyedSubtree(key: ValueKey('${trip?.id}-${winner != null}'), child: photo),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x8C07080B), Color(0x4D07080B), Color(0xE607080B)],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(gutter, padding.top + Space.lg, gutter, padding.bottom + Space.md),
              child: Column(
                children: [
                  const Spacer(flex: 5),
                  _Breathing(reduced: motion.reduced, done: winner != null),
                  const SizedBox(height: Space.lg),
                  Semantics(
                    liveRegion: true,
                    // One line leaves before the next arrives; overlapping
                    // italic lines are hard to read.
                    child: AnimatedSwitcher(
                      duration: motion.slow,
                      switchInCurve: const Interval(0.5, 1, curve: Curves.easeOut),
                      switchOutCurve: const Interval(0.5, 1, curve: Curves.easeIn),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(animation),
                          child: child,
                        ),
                      ),
                      child: Text(
                        line,
                        key: ValueKey(line),
                        textAlign: TextAlign.center,
                        style: context.text.headlineMedium!.italic.copyWith(
                          color: Colors.white,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.md),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Text(
                      '“${widget.prompt}”',
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium!.copyWith(
                        color: Colors.white.withValues(alpha: 0.7),
                        height: 1.45,
                      ),
                    ),
                  ),
                  const Spacer(flex: 4),
                  if (trip != null)
                    Eyebrow('${trip.place} · ${trip.country}', color: Colors.white.withValues(alpha: 0.6)),
                  const SizedBox(height: Space.sm),
                  AnimatedOpacity(
                    opacity: winner == null ? 1 : 0,
                    duration: motion.quick,
                    child: TextButton(
                      onPressed: winner == null ? widget.onCancel : null,
                      style: TextButton.styleFrom(foregroundColor: Colors.white),
                      child: const Text('Cancel'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A slow push-in on each photo while it's up.
class _Drift extends StatelessWidget {
  const _Drift({super.key, required this.reduced, required this.child});

  final bool reduced;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduced) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1.0, end: 1.09),
      duration: const Duration(milliseconds: 2600),
      curve: Curves.easeOutSine,
      builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
      child: child,
    );
  }
}

/// The brand mark's sun rising and setting while we wait; fully up when done.
class _Breathing extends StatefulWidget {
  const _Breathing({required this.reduced, required this.done});

  final bool reduced;
  final bool done;

  @override
  State<_Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<_Breathing> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Breathing old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.done) {
      _controller.animateTo(1, duration: const Duration(milliseconds: 400), curve: Ease.emphasized);
    } else if (widget.reduced) {
      _controller.value = 0.7;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true, min: 0.25, max: 1);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => BrandMark(size: 56, sunrise: Curves.easeInOut.transform(_controller.value)),
  );
}
