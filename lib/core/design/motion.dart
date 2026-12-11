import 'package:flutter/widgets.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'tokens.dart';

/// Reduced-motion-aware access to motion tokens.
///
/// `MediaQuery.disableAnimations` is true when the user turns on Reduce
/// Motion (iOS) or Remove animations (Android), or the in-app setting, which
/// the app feeds into the same flag.
class Motion {
  const Motion._(this.reduced);

  final bool reduced;

  static Motion of(BuildContext context) => Motion._(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  /// What every duration becomes when motion is reduced. Not zero: some
  /// Flutter APIs assert on a zero duration (AnimatedSize, animateToPage),
  /// and a millisecond is over by the next frame anyway.
  static const instant = Duration(milliseconds: 1);

  Duration call(Duration base) => reduced ? instant : base;

  Duration get quick => call(Dur.quick);
  Duration get medium => call(Dur.medium);
  Duration get slow => call(Dur.slow);
  Duration get cinematic => call(Dur.cinematic);
}

extension EntranceX on Widget {
  /// The house entrance: fade up with a long emphasized settle.
  ///
  /// Use [index] to stagger siblings in a list (capped so long lists don't
  /// wait for ages before the last items appear).
  Widget entrance(BuildContext context, {int index = 0, Duration delay = Duration.zero, double dy = 0.06}) {
    if (Motion.of(context).reduced) return this;
    final stagger = Duration(milliseconds: 55 * index.clamp(0, 8));
    return animate(delay: delay + stagger)
        .fadeIn(duration: Dur.slow, curve: Ease.emphasized)
        .slideY(begin: dy, end: 0, duration: Dur.cinematic, curve: Ease.emphasized);
  }

  /// A gentle scale-in for things that pop into place (badges, pins, stamps).
  Widget popIn(BuildContext context, {Duration delay = Duration.zero}) {
    if (Motion.of(context).reduced) return this;
    return animate(
      delay: delay,
    ).fadeIn(duration: Dur.quick).scaleXY(begin: 0.85, end: 1, duration: Dur.slow, curve: Ease.softBack);
  }
}
