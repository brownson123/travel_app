import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/design/icons.dart';
import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/photo.dart';
import '../../../core/widgets/pressable.dart';
import '../../../data/models/trip.dart';
import 'save_button.dart';

/// Hero tag for a trip photo. [scope] keeps tags unique when the same trip
/// shows up in two places on one screen.
String tripHeroTag(String tripId, String scope) => 'trip-$tripId-$scope';

/// Rounds the photo's corners from the card's radius down to the header's
/// square edges while it flies, instead of snapping.
Widget tripHeroShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromContext,
  BuildContext toContext,
) {
  final hero = (direction == HeroFlightDirection.push ? toContext.widget : fromContext.widget) as Hero;
  final curve = CurvedAnimation(parent: animation, curve: Ease.emphasized);
  return AnimatedBuilder(
    animation: curve,
    builder: (context, child) =>
        ClipRRect(borderRadius: BorderRadius.circular(Radii.lg * (1 - curve.value)), child: child),
    child: hero.child,
  );
}

enum TripCardStyle { portrait, landscape, compact }

/// A trip as a photo card: place, title, rating, length and price over the
/// photo, with a save button. Tapping flies the photo into the trip page.
class TripCard extends StatelessWidget {
  const TripCard({
    super.key,
    required this.trip,
    required this.heroScope,
    this.style = TripCardStyle.portrait,
    this.parallax = false,
    this.caption,
  });

  final Trip trip;
  final String heroScope;
  final TripCardStyle style;
  final bool parallax;

  /// Replaces the tagline line, e.g. "28° highs in December".
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final tag = tripHeroTag(trip.id, heroScope);
    final titleStyle = switch (style) {
      TripCardStyle.portrait => context.text.headlineMedium,
      TripCardStyle.landscape => context.text.headlineLarge,
      TripCardStyle.compact => context.text.headlineSmall,
    }!.copyWith(color: Colors.white);
    final pad = style == TripCardStyle.compact ? Space.md : Space.lg;

    return Pressable(
      onTap: () => openTrip(context, trip.id, heroTag: tag),
      borderRadius: Radii.cardRadius,
      semanticLabel:
          '${trip.title}, ${trip.place}. ${trip.durationDays} days, '
          'rated ${trip.rating}. Opens the trip.',
      child: ClipRRect(
        borderRadius: Radii.cardRadius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Hero(
              tag: tag,
              flightShuttleBuilder: tripHeroShuttle,
              child: parallax ? ParallaxPhoto(trip.hero) : Photo(trip.hero),
            ),
            const Scrim(top: 0.25, bottom: 0.88, bottomStart: 0.38),
            Positioned(
              top: Space.sm,
              left: Space.sm,
              right: Space.sm,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // The badge gives way (ellipsis) before the save button does.
                  if (trip.badge != null)
                    Flexible(child: PhotoTag(trip.badge!, icon: AppIcons.lightning))
                  else
                    const Spacer(),
                  if (trip.badge != null) const SizedBox(width: Space.xs),
                  SaveButton(tripId: trip.id, compact: style == TripCardStyle.compact),
                ],
              ),
            ),
            Positioned(
              left: pad,
              right: pad,
              bottom: pad,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${trip.place} · ${trip.country}'.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelSmall!.copyWith(
                      color: Colors.white.withValues(alpha: 0.82),
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(trip.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle),
                  if (style == TripCardStyle.landscape) ...[
                    const SizedBox(height: 6),
                    Text(
                      caption ?? trip.tagline,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium!.copyWith(color: Colors.white.withValues(alpha: 0.82)),
                    ),
                  ],
                  SizedBox(height: style == TripCardStyle.compact ? 8 : 12),
                  _Meta(trip: trip, caption: style == TripCardStyle.landscape ? null : caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.trip, this.caption});

  final Trip trip;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        RatingLabel(rating: trip.rating, color: white),
        Text(
          caption ?? '${trip.durationDays} days',
          style: context.text.labelMedium!.copyWith(color: white.withValues(alpha: 0.86), fontSize: 13),
        ),
        PriceFrom(trip.priceFrom, color: white),
      ],
    );
  }
}

/// A horizontally scrolling rail of trip cards.
class TripRail extends StatelessWidget {
  const TripRail({
    super.key,
    required this.trips,
    required this.heroScope,
    this.height = 340,
    this.cardWidth = 250,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
    this.captionFor,
  });

  final List<Trip> trips;
  final String heroScope;
  final double height;
  final double cardWidth;
  final EdgeInsets padding;
  final String? Function(Trip trip)? captionFor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: trips.length,
        separatorBuilder: (_, _) => const SizedBox(width: Space.sm),
        itemBuilder: (context, i) => SizedBox(
          width: cardWidth,
          child: TripCard(
            trip: trips[i],
            heroScope: heroScope,
            parallax: true,
            caption: captionFor?.call(trips[i]),
          ).entrance(context, index: i, dy: 0),
        ),
      ),
    );
  }
}
