import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/icons.dart';
import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/platform/adaptive.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/glass.dart';
import '../../../data/models/trip.dart';

/// Opens the booking flow for [trip].
void startBooking(BuildContext context, Trip trip) {
  Haptics.tap(context);
  context.push('/book/${trip.id}');
}

/// Length, pace, group size and the best months, as four quiet tiles.
class TripFacts extends StatelessWidget {
  const TripFacts({super.key, required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final facts = [
      _Fact(AppIcons.calendar, '${trip.durationDays} days', '${trip.nights} nights'),
      _Fact(AppIcons.pace, trip.pace, 'Pace'),
      _Fact(AppIcons.group, 'Up to ${trip.groupSize}', 'Small group'),
      // One span per line: "Mar–May" / "Oct–Nov" never breaks mid-span.
      _Fact(AppIcons.sun, Dates.monthSpans(trip.bestMonths).replaceAll(', ', '\n'), 'Best time'),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 460 ? 4 : 2;
        // Rows of equal-height tiles, so a two-line value doesn't leave its
        // neighbours short.
        return Column(
          children: [
            for (var start = 0; start < facts.length; start += columns) ...[
              if (start > 0) const SizedBox(height: Space.xs),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = start; i < start + columns && i < facts.length; i++) ...[
                      if (i > start) const SizedBox(width: Space.xs),
                      Expanded(
                        child: _FactTile(fact: facts[i]).entrance(context, index: i),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Fact {
  const _Fact(this.icon, this.value, this.label);

  final IconData icon;
  final String value;
  final String label;
}

class _FactTile extends StatelessWidget {
  const _FactTile({required this.fact});

  final _Fact fact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: '${fact.label}: ${fact.value}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(Space.md),
        decoration: BoxDecoration(
          color: c.surface1,
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: context.scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(fact.icon, size: 20, color: c.accent),
            const SizedBox(height: Space.sm),
            Text(fact.value, style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
            const Spacer(),
            const SizedBox(height: 2),
            Text(fact.label, style: context.text.labelSmall!.copyWith(color: c.textLow)),
          ],
        ),
      ),
    );
  }
}

/// The trip's moments, numbered like chapters in a magazine.
class Highlights extends StatelessWidget {
  const Highlights({super.key, required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = trip.highlights;
    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: Space.md),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: context.scheme.outlineVariant)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 48,
                  child: Text(
                    (i + 1).toString().padLeft(2, '0'),
                    style: context.text.headlineSmall!.copyWith(color: c.accent, height: 1.1),
                  ),
                ),
                Expanded(child: Text(items[i], style: context.text.bodyLarge!.copyWith(height: 1.45))),
              ],
            ),
          ).entrance(context, index: i),
      ],
    );
  }
}

/// What the price covers, with a check against each line.
class IncludedList extends StatelessWidget {
  const IncludedList({super.key, required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 2 : 1;
        final width = (constraints.maxWidth - Space.lg * (columns - 1)) / columns;
        return Wrap(
          spacing: Space.lg,
          runSpacing: Space.sm,
          children: [
            for (final item in trip.included)
              SizedBox(
                width: width,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: c.lagoon.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(AppIcons.check, size: 12, color: c.lagoon),
                    ),
                    const SizedBox(width: Space.sm),
                    Expanded(child: Text(item, style: context.text.bodyMedium!.copyWith(height: 1.45))),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The one add-on that only this trip has.
class SignatureExtraCard extends ConsumerWidget {
  const SignatureExtraCard({super.key, required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyProvider);
    final c = context.colors;
    final extra = trip.signatureExtra;
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(Radii.lg), gradient: Brand.sunset),
      padding: const EdgeInsets.all(1.2),
      child: Container(
        padding: const EdgeInsets.all(Space.lg),
        decoration: BoxDecoration(color: c.surface1, borderRadius: BorderRadius.circular(Radii.lg - 1.2)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: Brand.sunset,
                borderRadius: BorderRadius.circular(Radii.sm),
              ),
              child: Icon(AppIcons.extra(extra.icon), color: Colors.white, size: 24),
            ),
            const SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('SIGNATURE EXTRA', style: context.text.labelSmall!.eyebrow.copyWith(color: c.accent)),
                  const SizedBox(height: 4),
                  Text(extra.name, style: context.text.headlineSmall),
                  const SizedBox(height: 6),
                  Text(
                    extra.description,
                    style: context.text.bodyMedium!.copyWith(color: c.textMid, height: 1.45),
                  ),
                  const SizedBox(height: Space.sm),
                  Text(
                    '+${money(extra.price)} per traveller · add it when you book',
                    style: context.text.labelMedium!.copyWith(color: c.textHigh).tabular,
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

/// The price and the way in. Docked to the bottom of phone layouts; a
/// floating glass panel over the photo on wide ones.
class BookBar extends ConsumerWidget {
  const BookBar({super.key, required this.trip, this.floating = false});

  final Trip trip;
  final bool floating;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyProvider);
    final c = context.colors;
    final fg = floating ? Colors.white : c.textHigh;
    final soft = floating ? Colors.white.withValues(alpha: 0.72) : c.textMid;

    final content = Row(
      children: [
        Expanded(
          child: Semantics(
            label: 'From ${money(trip.priceFrom)} per person, ${trip.durationDays} days',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('From', style: context.text.labelSmall!.copyWith(color: soft)),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: money(trip.priceFrom),
                        style: context.text.titleLarge!
                            .copyWith(color: fg, fontWeight: FontWeight.w600)
                            .tabular,
                      ),
                      TextSpan(
                        text: ' / person',
                        style: context.text.bodySmall!.copyWith(color: soft),
                      ),
                    ],
                  ),
                  maxLines: 1,
                ),
                // Over the photo, the title block above already says how long.
                if (!floating)
                  Text(
                    '${trip.durationDays} days · ${trip.nights} nights',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelSmall!.copyWith(color: soft),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: Space.sm),
        SunsetButton(
          label: 'Choose dates',
          icon: AppIcons.calendar,
          expand: false,
          height: 54,
          onPressed: () => startBooking(context, trip),
        ),
      ],
    );

    if (floating) {
      return Glass(
        onPhoto: true,
        borderRadius: BorderRadius.circular(Radii.lg),
        padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.md, Space.md),
        child: content,
      );
    }

    final bottom = MediaQuery.paddingOf(context).bottom;
    return Glass(
      borderRadius: BorderRadius.zero,
      tint: c.bg.withValues(alpha: context.isDark ? 0.72 : 0.8),
      padding: EdgeInsets.fromLTRB(context.gutter, Space.sm, context.gutter, Space.sm + bottom),
      child: content,
    );
  }
}
