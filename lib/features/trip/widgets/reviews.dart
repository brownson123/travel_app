import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/design/phosphor.dart';

import '../../../core/design/icons.dart';
import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/brand.dart';
import '../../../data/models/trip.dart';

final _reviewDate = DateFormat('MMMM y');
final _count = NumberFormat.decimalPattern();

/// Five stars filled to [rating], in halves.
class Stars extends StatelessWidget {
  const Stars({super.key, required this.rating, this.size = 14, this.color});

  final double rating;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? context.colors.accent;
    final halves = (rating * 2).round();
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 5; i++)
            Icon(
              halves >= (i + 1) * 2
                  ? PhosphorIconsFill.star
                  : halves == i * 2 + 1
                  ? PhosphorIconsFill.starHalf
                  : PhosphorIconsRegular.star,
              size: size,
              color: fg,
            ),
        ],
      ),
    );
  }
}

/// The trip's score, then the reviews as editorial quotes: a swipeable rail
/// on phones, a grid on wider screens.
class ReviewsSection extends StatelessWidget {
  const ReviewsSection({super.key, required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final gutter = context.gutter;
    final compact = context.windowClass.isCompact;
    final reviews = trip.reviews;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: _Score(trip: trip),
        ),
        const SizedBox(height: Space.lg),
        if (compact)
          SizedBox(
            height: 250,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: gutter),
              itemCount: reviews.length,
              separatorBuilder: (_, _) => const SizedBox(width: Space.sm),
              itemBuilder: (context, i) => SizedBox(
                width: MediaQuery.sizeOf(context).width * 0.8,
                child: _ReviewCard(review: reviews[i], fill: true).entrance(context, index: i, dy: 0),
              ),
            ),
          )
        else
          Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth > 900 ? 3 : 2;
                final width = (constraints.maxWidth - Space.sm * (columns - 1)) / columns;
                return Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  children: [
                    for (var i = 0; i < reviews.length; i++)
                      SizedBox(
                        width: width,
                        child: _ReviewCard(review: reviews[i]).entrance(context, index: i),
                      ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

class _Score extends StatelessWidget {
  const _Score({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: 'Rated ${trip.rating} out of 5 from ${_count.format(trip.reviewCount)} reviews',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            trip.rating.toStringAsFixed(1),
            style: context.text.displayMedium!.copyWith(height: 1, color: c.textHigh),
          ),
          const SizedBox(width: Space.md),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stars(rating: trip.rating, size: 18),
              const SizedBox(height: 6),
              Text(
                '${_count.format(trip.reviewCount)} verified reviews',
                style: context.text.bodySmall!.copyWith(color: c.textMid),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review, this.fill = false});

  final Review review;

  /// Fill a fixed height, keeping the author at the bottom (rail cards).
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initials = review.author
        .split(' ')
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    return Semantics(
      container: true,
      label:
          '${review.author} from ${review.from}, ${review.rating.round()} stars, '
          '${_reviewDate.format(review.date)}. ${review.text}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(Space.lg),
        decoration: BoxDecoration(
          color: c.surface1,
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(color: context.scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(AppIcons.quote, size: 22, color: c.accent),
                const Spacer(),
                Stars(rating: review.rating, size: 13),
              ],
            ),
            const SizedBox(height: Space.sm),
            Text(
              review.text,
              maxLines: fill ? 4 : 6,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleLarge!.copyWith(
                fontFamily: AppType.serif,
                fontWeight: FontWeight.w400,
                fontSize: 21,
                height: 1.3,
                letterSpacing: 0,
              ),
            ),
            if (fill) const Spacer() else const SizedBox(height: Space.md),
            Row(
              children: [
                Avatar(initials: initials, size: 32),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        review.author,
                        style: context.text.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${review.from} · ${_reviewDate.format(review.date)}',
                        style: context.text.bodySmall!.copyWith(color: c.textMid),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
