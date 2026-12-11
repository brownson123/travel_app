import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/photo.dart';
import '../../../core/widgets/pressable.dart';
import '../../../data/models/trip.dart';

/// A curated collection: tall cover, serif title, subtitle and trip count.
class CollectionCard extends StatelessWidget {
  const CollectionCard({super.key, required this.collection});

  final TripCollection collection;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () => openCollection(context, collection.id),
      borderRadius: Radii.cardRadius,
      semanticLabel: '${collection.title} collection, ${collection.tripIds.length} trips',
      child: ClipRRect(
        borderRadius: Radii.cardRadius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Hero(tag: 'collection-${collection.id}', child: ParallaxPhoto(collection.cover)),
            const Scrim(bottom: 0.9, bottomStart: 0.3),
            Positioned(
              top: Space.md,
              left: Space.md,
              child: PhotoTag('${collection.tripIds.length} trips'),
            ),
            Positioned(
              left: Space.lg,
              right: Space.lg,
              bottom: Space.lg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    collection.title,
                    style: context.text.headlineLarge!.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    collection.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall!.copyWith(color: Colors.white.withValues(alpha: 0.82)),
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
