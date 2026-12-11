import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/icons.dart';
import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/platform/adaptive.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/pressable.dart';
import '../../../data/models/booking.dart';
import '../../../data/models/trip.dart';
import '../booking_draft.dart';

/// A step's heading and a line of help under it.
class StepIntro extends StatelessWidget {
  const StepIntro({super.key, required this.title, this.body});

  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(title, style: context.text.headlineLarge)),
          if (body != null) ...[
            const SizedBox(height: 6),
            Text(body!, style: context.text.bodyMedium!.copyWith(color: context.colors.textMid)),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 2: travellers and rooms
// ---------------------------------------------------------------------------

class TravellersStep extends ConsumerWidget {
  const TravellersStep({
    super.key,
    required this.trip,
    required this.catalog,
    required this.draft,
    required this.onChanged,
    required this.padding,
  });

  final Trip trip;
  final Catalog catalog;
  final BookingDraft draft;
  final ValueChanged<BookingDraft> onChanged;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyProvider);
    final base = trip.priceFrom;
    return ListView(
      padding: padding,
      physics: adaptivePhysics(context),
      children: [
        const StepIntro(
          title: 'Who’s coming?',
          body: 'Children aged 2 to 12 travel at 60% of the adult price.',
        ),
        _Counter(
          label: 'Adults',
          caption: 'Ages 13 and over',
          value: draft.adults,
          min: 1,
          max: BookingDraft.maxAdults,
          onChanged: (v) => onChanged(draft.copyWith(adults: v)),
        ),
        Divider(height: Space.xl, color: context.scheme.outlineVariant),
        _Counter(
          label: 'Children',
          caption: 'Ages 2 to 12',
          value: draft.children,
          min: 0,
          max: BookingDraft.maxChildren,
          onChanged: (v) => onChanged(draft.copyWith(children: v)),
        ),
        const SizedBox(height: Space.xxxl),
        const StepIntro(title: 'Where you’ll sleep', body: 'Same trip, same guides. Only the rooms change.'),
        for (final tier in catalog.roomTiers) ...[
          _ChoiceCard(
            selected: draft.tierId == tier.id,
            onTap: () => onChanged(draft.copyWith(tierId: tier.id)),
            semanticLabel: '${tier.name} rooms. ${tier.description}',
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tier.name, style: context.text.headlineSmall),
                      const SizedBox(height: 4),
                      Text(
                        tier.description,
                        style: context.text.bodyMedium!.copyWith(color: context.colors.textMid),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Space.md),
                Text(
                  tier.multiplier == 1 ? 'Included' : '+${money(base * (tier.multiplier - 1))} pp',
                  style: context.text.labelLarge!.copyWith(color: context.colors.accent),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.sm),
        ],
      ],
    );
  }
}

/// A label with − and + buttons. Exposed to screen readers as an
/// adjustable value, so it can be changed with a swipe up or down.
class _Counter extends StatelessWidget {
  const _Counter({
    required this.label,
    required this.caption,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final String caption;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  void _set(BuildContext context, int next) {
    if (next < min || next > max) return;
    Haptics.selection(context);
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: '$label, $caption',
      value: '$value',
      increasedValue: value < max ? '${value + 1}' : null,
      decreasedValue: value > min ? '${value - 1}' : null,
      onIncrease: value < max ? () => _set(context, value + 1) : null,
      onDecrease: value > min ? () => _set(context, value - 1) : null,
      child: ExcludeSemantics(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.text.titleMedium),
                  const SizedBox(height: 2),
                  Text(caption, style: context.text.bodySmall!.copyWith(color: c.textMid)),
                ],
              ),
            ),
            _RoundButton(icon: AppIcons.minus, onTap: value > min ? () => _set(context, value - 1) : null),
            SizedBox(
              width: 48,
              child: AnimatedSwitcher(
                duration: Motion.of(context).quick,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.7, end: 1).animate(animation),
                    child: child,
                  ),
                ),
                child: Text(
                  '$value',
                  key: ValueKey(value),
                  textAlign: TextAlign.center,
                  style: context.text.headlineMedium,
                ),
              ),
            ),
            _RoundButton(icon: AppIcons.plus, onTap: value < max ? () => _set(context, value + 1) : null),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onTap != null;
    return Pressable(
      onTap: onTap,
      haptic: false,
      borderRadius: BorderRadius.circular(Radii.pill),
      pressedScale: 0.9,
      child: AnimatedOpacity(
        opacity: enabled ? 1 : 0.32,
        duration: Motion.of(context).quick,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: enabled ? c.textMid : context.scheme.outlineVariant),
          ),
          child: Icon(icon, size: 18, color: c.textHigh),
        ),
      ),
    );
  }
}

/// A selectable card with an accent border and a check when chosen.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.selected,
    required this.onTap,
    required this.child,
    required this.semanticLabel,
    this.featured = false,
    this.multiple = false,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final String semanticLabel;

  /// Drawn with the sunset gradient border (signature extras).
  final bool featured;

  /// Checkbox semantics (extras) rather than radio semantics (room tiers).
  final bool multiple;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final duration = Motion.of(context).medium;
    final radius = BorderRadius.circular(Radii.md);

    final card = AnimatedContainer(
      duration: duration,
      curve: Ease.emphasized,
      padding: const EdgeInsets.all(Space.lg),
      decoration: BoxDecoration(
        // Opaque, so a featured card's gradient border doesn't show through.
        color: selected ? Color.alphaBlend(c.accent.withValues(alpha: 0.08), c.surface1) : c.surface1,
        borderRadius: radius,
        border: featured
            ? null
            : Border.all(
                color: selected ? c.accent : context.scheme.outlineVariant,
                width: selected ? 1.6 : 1,
              ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: child),
          const SizedBox(width: Space.md),
          _Check(selected: selected, round: !multiple),
        ],
      ),
    );

    return Semantics(
      label: semanticLabel,
      checked: multiple ? selected : null,
      selected: multiple ? null : selected,
      inMutuallyExclusiveGroup: multiple ? null : true,
      button: true,
      excludeSemantics: true,
      child: Pressable(
        onTap: () {
          Haptics.selection(context);
          onTap();
        },
        haptic: false,
        borderRadius: radius,
        pressedScale: 0.985,
        child: featured
            ? DecoratedBox(
                decoration: BoxDecoration(gradient: c.sunset, borderRadius: radius),
                child: Padding(padding: EdgeInsets.all(selected ? 1.8 : 1), child: card),
              )
            : card,
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({required this.selected, required this.round});

  final bool selected;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = round ? BoxShape.circle : BoxShape.rectangle;
    return AnimatedContainer(
      duration: Motion.of(context).medium,
      curve: Ease.softBack,
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: round ? null : BorderRadius.circular(8),
        gradient: selected ? c.sunset : null,
        border: selected ? null : Border.all(color: c.textLow, width: 1.4),
      ),
      child: AnimatedScale(
        scale: selected ? 1 : 0,
        duration: Motion.of(context).medium,
        curve: Ease.softBack,
        child: const Icon(AppIcons.check, size: 15, color: Color(0xFF1A1210)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 3: extras
// ---------------------------------------------------------------------------

class ExtrasStep extends ConsumerWidget {
  const ExtrasStep({
    super.key,
    required this.trip,
    required this.catalog,
    required this.draft,
    required this.onChanged,
    required this.padding,
  });

  final Trip trip;
  final Catalog catalog;
  final BookingDraft draft;
  final ValueChanged<BookingDraft> onChanged;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyProvider);
    final c = context.colors;
    final extras = BookingDraft.extrasFor(trip, catalog);

    void toggle(Extra extra) {
      final ids = {...draft.extraIds};
      if (!ids.remove(extra.id)) ids.add(extra.id);
      onChanged(draft.copyWith(extraIds: ids));
    }

    return ListView(
      padding: padding,
      physics: adaptivePhysics(context),
      children: [
        const StepIntro(title: 'Make it yours', body: 'All optional, priced per traveller.'),
        for (final (i, extra) in extras.indexed) ...[
          if (i == 1) ...[
            const SizedBox(height: Space.lg),
            Eyebrow('For any trip', color: c.textMid),
            const SizedBox(height: Space.sm),
          ],
          _ChoiceCard(
            featured: i == 0,
            multiple: true,
            selected: draft.extraIds.contains(extra.id),
            onTap: () => toggle(extra),
            semanticLabel: '${extra.name}, ${money(extra.price)} per traveller. ${extra.description}',
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: c.surface3, shape: BoxShape.circle),
                  child: Icon(AppIcons.extra(extra.icon), color: c.accent, size: 22),
                ),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (i == 0) ...[const Eyebrow('Only on this trip'), const SizedBox(height: 4)],
                      Text(extra.name, style: context.text.titleMedium),
                      const SizedBox(height: 4),
                      Text(extra.description, style: context.text.bodySmall!.copyWith(color: c.textMid)),
                      const SizedBox(height: Space.xs),
                      Text(
                        '+${money(extra.price)} per traveller',
                        style: context.text.labelLarge!.copyWith(color: c.textHigh),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.sm),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Step 4: review
// ---------------------------------------------------------------------------

class ReviewStep extends ConsumerStatefulWidget {
  const ReviewStep({
    super.key,
    required this.trip,
    required this.catalog,
    required this.draft,
    required this.onChanged,
    required this.onEdit,
    required this.padding,
  });

  final Trip trip;
  final Catalog catalog;
  final BookingDraft draft;
  final ValueChanged<BookingDraft> onChanged;

  /// Jumps back to a step (0 dates, 1 travellers, 2 extras).
  final ValueChanged<int> onEdit;
  final EdgeInsets padding;

  @override
  ConsumerState<ReviewStep> createState() => _ReviewStepState();
}

class _ReviewStepState extends ConsumerState<ReviewStep> {
  late final _name = TextEditingController(text: widget.draft.leadName);
  late final _email = TextEditingController(text: widget.draft.email);

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final trip = widget.trip;
    final catalog = widget.catalog;
    final c = context.colors;
    final extras = [
      for (final e in BookingDraft.extrasFor(trip, catalog))
        if (draft.extraIds.contains(e.id)) e.name,
    ];
    final travellers = [
      plural(draft.adults, 'adult'),
      if (draft.children > 0) plural(draft.children, 'child', 'children'),
    ].join(', ');

    return ListView(
      padding: widget.padding,
      physics: adaptivePhysics(context),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        const StepIntro(title: 'Check it over', body: 'Nothing’s booked until you hold the button.'),
        _SummaryRow(
          icon: AppIcons.calendar,
          label: 'Dates',
          value: draft.start == null ? 'Not picked yet' : Dates.range(draft.start!, draft.endFor(trip)!),
          onEdit: () => widget.onEdit(0),
        ),
        _SummaryRow(
          icon: AppIcons.users,
          label: 'Travellers',
          value: travellers,
          onEdit: () => widget.onEdit(1),
        ),
        _SummaryRow(
          icon: AppIcons.bed,
          label: 'Rooms',
          value: catalog.roomTier(draft.tierId).name,
          onEdit: () => widget.onEdit(1),
        ),
        _SummaryRow(
          icon: AppIcons.sparkleFill,
          label: 'Extras',
          value: extras.isEmpty ? 'None' : extras.join(', '),
          onEdit: () => widget.onEdit(2),
        ),
        const SizedBox(height: Space.xl),
        Text('Price', style: context.text.titleLarge),
        const SizedBox(height: Space.sm),
        PriceBreakdown(quote: draft.quote(trip, catalog)),
        const SizedBox(height: Space.xxl),
        Text('Lead traveller', style: context.text.titleLarge),
        const SizedBox(height: Space.sm),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.name],
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Full name, as on your passport'),
          onChanged: (v) => widget.onChanged(widget.draft.copyWith(leadName: v)),
        ),
        const SizedBox(height: Space.sm),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'Email for your confirmation'),
          onChanged: (v) => widget.onChanged(widget.draft.copyWith(email: v)),
        ),
        const SizedBox(height: Space.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(AppIcons.info, size: 16, color: c.textMid),
            const SizedBox(width: Space.xs),
            Expanded(
              child: Text(
                'Elsewhere is a demo: no payment is taken and no one is charged. '
                'Bookings can be cancelled from your trip pass.',
                style: context.text.bodySmall!.copyWith(color: c.textMid),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.icon, required this.label, required this.value, required this.onEdit});

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.scheme.outlineVariant, width: 0.8)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: c.textMid),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: context.text.labelMedium!.copyWith(color: c.textMid)),
                const SizedBox(height: 2),
                Text(value, style: context.text.titleSmall),
              ],
            ),
          ),
          TextButton(
            onPressed: onEdit,
            child: Text('Edit', semanticsLabel: 'Edit $label'),
          ),
        ],
      ),
    );
  }
}

/// The quote line by line, then taxes and the total.
class PriceBreakdown extends ConsumerWidget {
  const PriceBreakdown({super.key, required this.quote, this.dense = false});

  final Quote quote;
  final bool dense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyProvider);
    final c = context.colors;
    final gap = dense ? Space.xs : Space.sm;

    Widget line(String label, double amount, {String? detail}) => Padding(
      padding: EdgeInsets.symmetric(vertical: gap / 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: context.text.bodyMedium),
                if (detail != null) Text(detail, style: context.text.bodySmall!.copyWith(color: c.textMid)),
              ],
            ),
          ),
          const SizedBox(width: Space.md),
          Text(money(amount), style: context.text.bodyMedium!.copyWith(fontFeatures: _tabular)),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(Space.lg),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: context.scheme.outlineVariant, width: 0.8),
      ),
      child: Column(
        children: [
          for (final l in quote.lines) line(l.label, l.amount, detail: l.detail),
          line('Taxes and fees', quote.taxes),
          Divider(height: Space.xl, color: context.scheme.outlineVariant),
          Row(
            children: [
              Expanded(child: Text('Total', style: context.text.titleMedium)),
              Text(money(quote.total), style: context.text.headlineMedium!.copyWith(fontFeatures: _tabular)),
            ],
          ),
        ],
      ),
    );
  }

  static const _tabular = [FontFeature.tabularFigures()];
}

/// A money amount that counts to its new value instead of jumping.
class AnimatedPrice extends ConsumerWidget {
  const AnimatedPrice(this.amount, {super.key, this.style});

  final double amount;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyProvider);
    return Semantics(
      label: money(amount),
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: amount),
        duration: Motion.of(context).cinematic,
        curve: Ease.emphasized,
        builder: (context, value, _) => Text(
          money(value),
          style: (style ?? context.text.headlineMedium)!.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
