import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../design/icons.dart';
import '../design/motion.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../layout/breakpoints.dart';
import '../platform/adaptive.dart';
import 'common.dart';
import 'glass.dart';

/// A full-bleed photo header for the top of a scroll view. The photo drifts
/// down slower than the page as you scroll (parallax), stretches when you
/// pull past the top, and the title over it fades out on the way up.
class ParallaxHeader extends StatelessWidget {
  const ParallaxHeader({
    super.key,
    required this.photo,
    required this.height,
    required this.scroll,
    required this.title,
    this.titleMaxWidth = 760,
  });

  /// Usually a [Hero] around a photo.
  final Widget photo;
  final double height;
  final ScrollController scroll;

  /// Sits at the bottom left, over the scrim.
  final Widget title;
  final double titleMaxWidth;

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.of(context).reduced;
    return SizedBox(
      height: height,
      child: ClipRect(
        clipper: const _OpenTopClipper(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: scroll,
              builder: (context, child) {
                final offset = scroll.hasClients ? scroll.offset : 0.0;
                if (reduced) return child!;
                if (offset < 0) {
                  return Transform.scale(
                    scale: (height - offset) / height,
                    alignment: Alignment.bottomCenter,
                    child: child,
                  );
                }
                return Transform.translate(offset: Offset(0, offset * 0.42), child: child);
              },
              child: photo,
            ),
            const IgnorePointer(child: Scrim(top: 0.32, bottom: 0.92, bottomStart: 0.3)),
            Positioned(
              left: context.gutter,
              right: context.gutter,
              bottom: Space.xxl,
              child: AnimatedBuilder(
                animation: scroll,
                builder: (context, child) {
                  final offset = scroll.hasClients ? math.max(0.0, scroll.offset) : 0.0;
                  final fade = (1 - offset / (height * 0.5)).clamp(0.0, 1.0);
                  return Opacity(
                    opacity: fade,
                    child: Transform.translate(offset: Offset(0, -offset * 0.12), child: child),
                  );
                },
                child: MaxWidth(maxWidth: titleMaxWidth, alignment: Alignment.bottomLeft, child: title),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Clips the bottom edge only, so the stretched photo can grow upward over
/// the overscroll gap but parallax never shows below the header.
class _OpenTopClipper extends CustomClipper<Rect> {
  const _OpenTopClipper();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, -10000, size.width, size.height);

  @override
  bool shouldReclip(_OpenTopClipper oldClipper) => false;
}

/// The bar over a [ParallaxHeader]: glass buttons on the photo, then, once
/// the photo has scrolled away, a frosted bar with the page's title. It also
/// switches the status bar between light and dark icons to match.
class CollapsingTopBar extends StatelessWidget {
  const CollapsingTopBar({
    super.key,
    required this.title,
    required this.scroll,
    required this.collapseAt,
    required this.onBack,
    this.actions,
  });

  final String title;
  final ScrollController scroll;

  /// Scroll offset at which the bar starts to frost over.
  final double collapseAt;
  final VoidCallback onBack;

  /// Trailing buttons. [onPhoto] is true while they sit over the photo.
  final List<Widget> Function(BuildContext context, bool onPhoto)? actions;

  static const height = 56.0;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedBuilder(
        animation: scroll,
        builder: (context, _) {
          final offset = scroll.hasClients ? scroll.offset : 0.0;
          final t = ((offset - collapseAt) / 56).clamp(0.0, 1.0);
          final onPhoto = t < 0.5;
          final overlay = onPhoto || context.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlay,
            child: Stack(
              children: [
                if (t > 0)
                  Positioned.fill(
                    child: Opacity(
                      opacity: t,
                      child: Glass(
                        borderRadius: BorderRadius.zero,
                        tint: context.colors.bg.withValues(alpha: 0.72),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(context.gutter - 6, top + 6, context.gutter - 6, 6),
                  child: SizedBox(
                    height: height - 12,
                    child: Row(
                      children: [
                        GlassIconButton(
                          icon: context.isCupertino ? AppIcons.back : AppIcons.backAndroid,
                          tooltip: 'Back',
                          onPhoto: onPhoto,
                          onPressed: onBack,
                        ),
                        Expanded(
                          child: ExcludeSemantics(
                            excluding: t < 0.5,
                            child: Opacity(
                              opacity: t,
                              child: Text(
                                title,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.titleMedium,
                              ),
                            ),
                          ),
                        ),
                        ...?actions?.call(context, onPhoto),
                        // Keeps the title centred when there are no actions.
                        if (actions == null) const SizedBox(width: 44),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
