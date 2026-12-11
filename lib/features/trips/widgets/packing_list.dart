import 'package:material_ui/material_ui.dart';

import '../../../core/design/icons.dart';
import '../../../core/design/motion.dart';
import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/platform/adaptive.dart';
import '../../../data/models/booking.dart';
import '../../../data/models/trip.dart';

/// Things to pack, chosen from the trip's categories and the weather in the
/// month it starts.
List<String> suggestedPacking(Trip trip, DateTime start) {
  final tags = trip.categories.toSet();
  final month = start.month - 1;
  final high = trip.climate.high[month];
  final low = trip.climate.low[month];
  final rain = trip.climate.rain[month];
  final items = <String>[
    'Passport',
    'Travel adapter',
    'Phone charger',
    'Any medication',
    if (tags.contains('beaches')) ...['Swimwear', 'Reef-safe sunscreen'],
    if (high >= 25) 'Light, breathable clothes',
    if (high >= 22 || tags.contains('beaches')) 'Sunglasses',
    if (low <= 6) 'A warm coat',
    if (tags.contains('winter')) ...['Thermal layers', 'Gloves and a hat'],
    if (tags.contains('adventure') || tags.contains('mountains')) ...['Broken-in walking boots', 'Day pack'],
    if (rain >= 90) 'Rain jacket',
    if (tags.contains('wildlife')) ...['Binoculars', 'Neutral-coloured clothes'],
    if (tags.contains('cities') || tags.contains('nightlife')) 'Something smart for dinner',
    if (tags.contains('food')) 'Room in your bag for snacks',
    'Comfortable shoes',
  ];
  return items.toSet().toList();
}

/// The checklist for a booking: suggestions first, then anything added.
Map<String, bool> packingFor(Booking booking, Trip trip) {
  final suggested = suggestedPacking(trip, booking.start);
  return {
    for (final item in suggested) item: booking.packing[item] ?? false,
    for (final entry in booking.packing.entries)
      if (!suggested.contains(entry.key)) entry.key: entry.value,
  };
}

class PackingList extends StatefulWidget {
  const PackingList({super.key, required this.items, required this.suggested, required this.onChanged});

  final Map<String, bool> items;

  /// Suggested items can be ticked but not removed.
  final Set<String> suggested;
  final ValueChanged<Map<String, bool>> onChanged;

  @override
  State<PackingList> createState() => _PackingListState();
}

class _PackingListState extends State<PackingList> {
  final _add = TextEditingController();
  final _addFocus = FocusNode();

  @override
  void dispose() {
    _add.dispose();
    _addFocus.dispose();
    super.dispose();
  }

  void _toggle(String item) {
    Haptics.selection(context);
    widget.onChanged({...widget.items, item: !(widget.items[item] ?? false)});
  }

  void _remove(String item) {
    Haptics.tap(context);
    widget.onChanged({...widget.items}..remove(item));
  }

  void _submit(String value) {
    final item = value.trim();
    if (item.isEmpty) return;
    _add.clear();
    if (!widget.items.containsKey(item)) widget.onChanged({...widget.items, item: false});
    _addFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final packed = widget.items.values.where((v) => v).length;
    final total = widget.items.length;
    final progress = total == 0 ? 0.0 : packed / total;
    final duration = Motion.of(context).slow;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Semantics(header: true, child: Text('Packing list', style: context.text.headlineMedium)),
            ),
            Text(
              packed == total && total > 0 ? 'All packed' : '$packed of $total packed',
              style: context.text.labelLarge!.copyWith(color: packed == total ? c.lagoon : c.textMid),
            ),
          ],
        ),
        const SizedBox(height: Space.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 6,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: c.surface3),
                AnimatedFractionallySizedBox(
                  duration: duration,
                  curve: Ease.emphasized,
                  alignment: Alignment.centerLeft,
                  widthFactor: progress,
                  child: DecoratedBox(decoration: BoxDecoration(gradient: c.sunset)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.sm),
        for (final MapEntry(key: item, value: done) in widget.items.entries)
          _Item(
            key: ValueKey(item),
            label: item,
            done: done,
            onTap: () => _toggle(item),
            onRemove: widget.suggested.contains(item) ? null : () => _remove(item),
          ),
        const SizedBox(height: Space.xs),
        TextField(
          controller: _add,
          focusNode: _addFocus,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: _submit,
          decoration: InputDecoration(
            hintText: 'Add something',
            prefixIcon: Icon(AppIcons.plus, size: 18, color: c.textMid),
          ),
        ),
      ],
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({super.key, required this.label, required this.done, required this.onTap, this.onRemove});

  final String label;
  final bool done;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final duration = Motion.of(context).medium;
    return Semantics(
      checked: done,
      label: label,
      onTap: onTap,
      excludeSemantics: onRemove == null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              AnimatedContainer(
                duration: duration,
                curve: Ease.softBack,
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(7),
                  gradient: done ? c.sunset : null,
                  border: done ? null : Border.all(color: c.textLow, width: 1.4),
                ),
                child: AnimatedScale(
                  scale: done ? 1 : 0,
                  duration: duration,
                  curve: Ease.softBack,
                  child: const Icon(AppIcons.check, size: 14, color: Color(0xFF1A1210)),
                ),
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: AnimatedDefaultTextStyle(
                  duration: duration,
                  style: context.text.bodyLarge!.copyWith(
                    color: done ? c.textLow : c.textHigh,
                    decoration: done ? TextDecoration.lineThrough : TextDecoration.none,
                    decorationColor: c.textLow,
                  ),
                  child: Text(label),
                ),
              ),
              if (onRemove != null)
                IconButton(
                  tooltip: 'Remove $label',
                  visualDensity: VisualDensity.compact,
                  onPressed: onRemove,
                  icon: Icon(AppIcons.close, size: 16, color: c.textMid),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
