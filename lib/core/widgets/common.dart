import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/photo.dart';
import '../design/icons.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/typography.dart';
import '../utils/format.dart';
import 'buttons.dart';
import 'photo.dart';

/// Small uppercase label above a headline.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: context.text.labelSmall!.eyebrow.copyWith(color: color ?? context.colors.accent),
      );
}

class RatingLabel extends StatelessWidget {
  const RatingLabel({super.key, required this.rating, this.count, this.color});

  final double rating;
  final int? count;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? context.colors.textHigh;
    return Semantics(
      label: 'Rated ${rating.toStringAsFixed(1)} out of 5'
          '${count == null ? '' : ' from $count reviews'}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.star, size: 14, color: context.colors.accent),
          const SizedBox(width: 4),
          Text(
            rating.toStringAsFixed(1),
            style: context.text.labelLarge!.copyWith(fontSize: 13, color: fg).tabular,
          ),
          if (count != null) ...[
            const SizedBox(width: 4),
            Text(
              '(${_thousands(count!)})',
              style: context.text.labelMedium!.copyWith(color: fg.withValues(alpha: 0.7)),
            ),
          ],
        ],
      ),
    );
  }

  static String _thousands(int n) =>
      n >= 1000 ? '${(n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1)}k' : '$n';
}

/// "from $2,890" in the traveller's currency.
class PriceFrom extends ConsumerWidget {
  const PriceFrom(this.usd, {super.key, this.color, this.large = false, this.suffix});

  final double usd;
  final Color? color;
  final bool large;
  final String? suffix;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyProvider);
    final fg = color ?? context.colors.textHigh;
    return Text.rich(
      TextSpan(children: [
        TextSpan(
          text: 'from ',
          style: context.text.labelMedium!.copyWith(color: fg.withValues(alpha: 0.72)),
        ),
        TextSpan(
          text: money(usd),
          style: (large ? context.text.titleLarge! : context.text.titleSmall!)
              .copyWith(color: fg)
              .tabular,
        ),
        if (suffix != null)
          TextSpan(
            text: ' $suffix',
            style: context.text.labelMedium!.copyWith(color: fg.withValues(alpha: 0.72)),
          ),
      ]),
    );
  }
}

class IconLabel extends StatelessWidget {
  const IconLabel(this.icon, this.text, {super.key, this.color, this.size = 16});

  final IconData icon;
  final String text;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? context.colors.textMid;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: size, color: fg),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelMedium!.copyWith(color: fg, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.actionLabel,
    this.onAction,
    this.padding,
  });

  final String title;
  final String? eyebrow;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ?? EdgeInsets.zero,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null) ...[Eyebrow(eyebrow!), const SizedBox(height: 6)],
                Semantics(
                  header: true,
                  child: Text(title, style: context.text.headlineMedium),
                ),
              ],
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(actionLabel!),
                  const SizedBox(width: 4),
                  const Icon(AppIcons.arrowRight, size: 16),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Darkens the top and/or bottom of a photo so text on it stays readable.
class Scrim extends StatelessWidget {
  const Scrim({super.key, this.top = 0, this.bottom = 0.85, this.bottomStart = 0.35});

  /// Opacity at the very top / bottom.
  final double top;
  final double bottom;

  /// Where (0..1 from the top) the bottom shade begins.
  final double bottomStart;

  @override
  Widget build(BuildContext context) {
    final scrim = context.colors.scrim;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              scrim.withValues(alpha: top),
              scrim.withValues(alpha: 0),
              scrim.withValues(alpha: 0),
              scrim.withValues(alpha: bottom * 0.55),
              scrim.withValues(alpha: bottom),
            ],
            stops: [0, top > 0 ? 0.28 : 0, bottomStart, (bottomStart + 1) / 2 + 0.1, 1],
          ),
        ),
      ),
    );
  }
}

/// Small tag on photos, e.g. "Trending".
class PhotoTag extends StatelessWidget {
  const PhotoTag(this.text, {super.key, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.42),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18), width: 0.8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: Colors.white),
              const SizedBox(width: 5),
            ],
            Text(
              text,
              style: context.text.labelMedium!.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
}

/// Full-width photo with a message, for empty lists.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.photo,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.icon,
  });

  final PhotoRef photo;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: Radii.cardRadius,
      child: AspectRatio(
        aspectRatio: 4 / 5,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Photo(photo),
            const Scrim(bottom: 0.92, bottomStart: 0.2),
            Padding(
              padding: const EdgeInsets.all(Space.xl),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: Colors.white, size: 28),
                    const SizedBox(height: Space.sm),
                  ],
                  Text(title, style: context.text.headlineLarge!.copyWith(color: Colors.white)),
                  const SizedBox(height: Space.xs),
                  Text(
                    message,
                    style: context.text.bodyMedium!.copyWith(color: Colors.white.withValues(alpha: 0.82)),
                  ),
                  if (actionLabel != null) ...[
                    const SizedBox(height: Space.lg),
                    SunsetButton(label: actionLabel!, onPressed: onAction, expand: false),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A pulsing placeholder block for content that's loading.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height = 16, this.radius = 8});

  final double? width;
  final double height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.colors.shimmer;
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(color: base, borderRadius: BorderRadius.circular(widget.radius)),
      ),
    );
  }
}
