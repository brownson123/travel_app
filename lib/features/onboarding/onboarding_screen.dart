import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/design/icons.dart';
import '../../core/design/motion.dart';
import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';
import '../../core/design/typography.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/platform/adaptive.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/photo.dart';
import '../../data/models/photo.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';

class _Scene {
  const _Scene(this.photo, this.eyebrow, this.title, this.body);

  final PhotoRef photo;
  final String eyebrow;
  final String title;
  final String body;
}

List<_Scene> _scenesFor(Catalog catalog) {
  PhotoRef scene(int i) => catalog.scenes['onboarding_$i'] ?? catalog.trips[i].hero;
  final countries = catalog.trips.map((t) => t.country).toSet().length;
  return [
    _Scene(
      scene(1),
      'Welcome to Elsewhere',
      'Go\nelsewhere.',
      '${catalog.trips.length} trips across $countries countries, each one planned day by day.',
    ),
    _Scene(
      scene(2),
      'Best time to go',
      'Know when\nto go.',
      'Five years of weather for every trip, so you land in the good month, not the rainy one.',
    ),
    _Scene(
      scene(3),
      'Trip planner',
      'Plan it in\na sentence.',
      'Say what you\'re after. The planner comes back with a trip, day by day, ready to book.',
    ),
    _Scene(
      scene(4),
      'Your trips',
      'Then count\nthe sleeps.',
      'Your ticket, a countdown and a packing list wait together in Trips.',
    ),
  ];
}

/// First launch: four full-bleed scenes. The photos drift at half the speed
/// of the swipe and the words run ahead of it; the round Next button
/// stretches into "Get started" as the last scene slides in.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> with SingleTickerProviderStateMixin {
  final _pages = PageController();

  /// A slow push-in on the photo in view, as if the camera were moving.
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  );
  late final List<_Scene> _scenes = _scenesFor(ref.read(catalogProvider));
  int _index = 0;
  bool _precached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.of(context).reduced) {
      _drift.stop();
    } else if (!_drift.isAnimating) {
      _drift.repeat(reverse: true);
    }
    if (!_precached) {
      _precached = true;
      final width = MediaQuery.sizeOf(context).longestSide;
      for (final scene in _scenes.skip(1)) {
        precachePhoto(context, scene.photo, width: width).ignore();
      }
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _drift.dispose();
    super.dispose();
  }

  bool get _last => _index == _scenes.length - 1;

  void _next() {
    if (_last) return _finish();
    Haptics.tap(context);
    if (Motion.of(context).reduced) {
      _pages.jumpToPage(_index + 1);
    } else {
      _pages.nextPage(duration: Dur.cinematic, curve: Ease.emphasized);
    }
  }

  void _finish() {
    Haptics.success();
    // The router sees the flag and moves on to sign-in (or to the link that
    // opened the app).
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(onboarded: true));
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final gutter = context.gutter;
    final wide = context.windowClass.isAtLeastMedium;
    const controlsHeight = 60.0;
    final controlsBottom = padding.bottom + (wide ? Space.xxl : Space.xl);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _pages.previousPage(duration: Motion.of(context).medium, curve: Ease.emphasized);
        },
        child: Scaffold(
          backgroundColor: Brand.night,
          body: Stack(
            children: [
              PageView.builder(
                controller: _pages,
                physics: adaptivePhysics(context),
                itemCount: _scenes.length,
                onPageChanged: (i) {
                  Haptics.selection(context);
                  setState(() => _index = i);
                },
                itemBuilder: (context, i) => _ScenePage(
                  scene: _scenes[i],
                  index: i,
                  pages: _pages,
                  drift: _drift,
                  textBottom: controlsBottom + controlsHeight + (wide ? Space.xxl : Space.xl),
                ),
              ),

              // Top bar: the wordmark, and Skip until the last scene.
              Positioned(
                left: gutter,
                right: gutter - Space.xs,
                top: padding.top + Space.sm,
                child: Row(
                  children: [
                    const Wordmark(size: 24, color: Colors.white),
                    const Spacer(),
                    AnimatedOpacity(
                      opacity: _last ? 0 : 1,
                      duration: Motion.of(context).quick,
                      child: IgnorePointer(
                        ignoring: _last,
                        child: TextButton(
                          onPressed: _finish,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            textStyle: context.text.labelLarge,
                          ),
                          child: const Text('Skip'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Bottom controls: the progress dots and the stretching button.
              Positioned(
                left: gutter,
                right: gutter,
                bottom: controlsBottom,
                height: controlsHeight,
                child: AnimatedBuilder(
                  animation: _pages,
                  builder: (context, _) {
                    final page = _pages.hasClients && _pages.position.haveDimensions
                        ? _pages.page!
                        : _index.toDouble();
                    // 0 until the second-to-last scene, 1 on the last.
                    final stretch = (page - (_scenes.length - 2)).clamp(0.0, 1.0);
                    return _Controls(
                      page: page,
                      count: _scenes.length,
                      stretch: Curves.easeInOut.transform(stretch),
                      onNext: _next,
                      isLast: _last,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScenePage extends StatelessWidget {
  const _ScenePage({
    required this.scene,
    required this.index,
    required this.pages,
    required this.drift,
    required this.textBottom,
  });

  final _Scene scene;
  final int index;
  final PageController pages;
  final Animation<double> drift;
  final double textBottom;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final gutter = context.gutter;
    final wide = context.windowClass.isAtLeastMedium;
    final text = context.text;
    final display = text.displayLarge!;

    // Built once; only the transforms below change per frame.
    final words = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: wide ? 640 : 480),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(scene.eyebrow.toUpperCase(), style: text.labelSmall!.eyebrow.copyWith(color: Brand.amber)),
          const SizedBox(height: Space.sm),
          Text(
            scene.title,
            style: display.copyWith(
              color: Colors.white,
              fontSize: math.min(display.fontSize! * context.displayScale * 1.05, 104),
              height: 0.96,
            ),
          ),
          const SizedBox(height: Space.md),
          Text(
            scene.body,
            style: text.bodyLarge!.copyWith(
              color: Colors.white.withValues(alpha: 0.84),
              fontSize: wide ? 19 : 17,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
    final photo = Photo(scene.photo, overscan: 1.15);

    return ClipRect(
      child: AnimatedBuilder(
        animation: Listenable.merge([pages, drift]),
        builder: (context, _) {
          final page = pages.hasClients && pages.position.haveDimensions ? pages.page! : index.toDouble();
          // -1..1: how far this scene is from sitting square on screen.
          final d = (page - index).clamp(-1.0, 1.0);
          final push = 1.04 + 0.06 * Curves.easeInOut.transform(drift.value);

          return Stack(
            fit: StackFit.expand,
            children: [
              // The photo travels at half the page's speed.
              Transform.translate(
                offset: Offset(d * size.width * 0.5, 0),
                child: Transform.scale(scale: push, child: photo),
              ),
              const _SceneShade(),
              // The words travel ahead of it and fade towards the edges.
              Positioned(
                left: gutter,
                right: gutter,
                bottom: textBottom,
                child: Opacity(
                  opacity: (1 - d.abs() * 1.6).clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(-d * size.width * 0.28, 0),
                    child: Align(alignment: Alignment.bottomLeft, child: words),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Darkens the top (for the status bar and Skip) and the lower half (for the
/// words), leaving the middle of the photo alone.
class _SceneShade extends StatelessWidget {
  const _SceneShade();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, 0.18, 0.42, 0.7, 1],
            colors: [
              Color(0x73000000),
              Color(0x00000000),
              Color(0x00000000),
              Color(0x8C05060A),
              Color(0xF205060A),
            ],
          ),
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.page,
    required this.count,
    required this.stretch,
    required this.onNext,
    required this.isLast,
  });

  final double page;
  final int count;

  /// 0 = round arrow button, 1 = full-width "Get started".
  final double stretch;
  final VoidCallback onNext;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Phones: the button grows over the dots to the full width. Wider
        // screens: it stops at a comfortable size in the corner.
        final compact = constraints.maxWidth < 600;
        final width = lerpDouble(60, compact ? constraints.maxWidth : 340, stretch)!;
        return Stack(
          alignment: Alignment.centerLeft,
          children: [
            Opacity(
              opacity: compact ? (1 - stretch * 1.6).clamp(0.0, 1.0) : 1,
              child: Semantics(
                label: 'Page ${page.round() + 1} of $count',
                child: _Dots(page: page, count: count),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: width,
                height: 60,
                child: _MorphButton(stretch: stretch, onPressed: onNext, isLast: isLast),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Progress dots; the current one is a pill that follows your finger.
class _Dots extends StatelessWidget {
  const _Dots({required this.page, required this.count});

  final double page;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          Builder(
            builder: (context) {
              final t = (1 - (page - i).abs()).clamp(0.0, 1.0);
              return Container(
                margin: const EdgeInsets.only(right: 8),
                width: lerpDouble(8, 28, t),
                height: 8,
                decoration: BoxDecoration(
                  color: Color.lerp(Colors.white.withValues(alpha: 0.32), Colors.white, t),
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _MorphButton extends StatelessWidget {
  const _MorphButton({required this.stretch, required this.onPressed, required this.isLast});

  final double stretch;
  final VoidCallback onPressed;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: isLast ? 'Get started' : 'Next',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: Brand.sunset,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Brand.terracotta.withValues(alpha: 0.3 + 0.15 * stretch),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(30),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (stretch > 0.45)
                  Opacity(
                    opacity: ((stretch - 0.45) / 0.55).clamp(0.0, 1.0),
                    child: Text(
                      'Get started',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      style: context.text.titleMedium!.copyWith(
                        color: Brand.ink,
                        fontFamily: AppType.sans,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                // The arrow rides out to the right edge as the button grows.
                Align(
                  alignment: Alignment.lerp(Alignment.center, const Alignment(0.86, 0), stretch)!,
                  child: Icon(AppIcons.arrowRight, color: Brand.ink, size: 24),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
