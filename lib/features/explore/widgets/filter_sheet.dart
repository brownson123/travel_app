import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/theme.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/typography.dart';
import '../../../core/platform/adaptive.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../data/providers.dart';
import '../explore_query.dart';

const _budgetMin = 1500.0;
const _budgetMax = 4500.0;
const _budgetStep = 250.0;
const _paces = ['Easy', 'Moderate', 'Challenging'];

/// Opens the filters and applies them when the user taps "Show N trips".
Future<void> showFilterSheet(BuildContext context) {
  Haptics.tap(context);
  return showAppSheet<void>(
    context,
    tall: true,
    builder: (context, controller) => _FilterSheet(controller: controller),
  );
}

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet({required this.controller});

  final ScrollController? controller;

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late ExploreQuery _draft = ref.read(exploreQueryProvider);

  void _edit(ExploreQuery next) {
    Haptics.selection(context);
    setState(() => _draft = next);
  }

  Set<T> _toggle<T>(Set<T> set, T value) => set.contains(value) ? ({...set}..remove(value)) : {...set, value};

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final money = ref.watch(moneyProvider);
    final count = _draft.apply(catalog.trips).length;
    final c = context.colors;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final budget = _draft.maxPrice ?? _budgetMax;

    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: widget.controller,
            padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.lg, Space.xl),
            children: [
              Row(
                children: [
                  Expanded(child: Text('Filters', style: context.text.headlineMedium)),
                  TextButton(
                    onPressed: _draft.filterCount == 0 && _draft.sort == ExploreSort.recommended
                        ? null
                        : () => _edit(_draft.withoutFilters().copyWith(sort: ExploreSort.recommended)),
                    child: const Text('Clear all'),
                  ),
                ],
              ),
              _Group(
                title: 'Sort by',
                child: _Chips(
                  children: [
                    for (final sort in ExploreSort.values)
                      PillButton(
                        label: sort.label,
                        selected: _draft.sort == sort,
                        onPressed: () => _edit(_draft.copyWith(sort: sort)),
                      ),
                  ],
                ),
              ),
              _Group(
                title: 'At its best in',
                child: _Chips(
                  children: [
                    for (var m = 1; m <= 12; m++)
                      PillButton(
                        label: Dates.monthShort(m),
                        selected: _draft.month == m,
                        onPressed: () => _edit(_draft.copyWith(month: () => _draft.month == m ? null : m)),
                      ),
                  ],
                ),
              ),
              _Group(
                title: 'Region',
                child: _Chips(
                  children: [
                    for (final region in catalog.regions)
                      PillButton(
                        label: region,
                        selected: _draft.regions.contains(region),
                        onPressed: () => _edit(_draft.copyWith(regions: _toggle(_draft.regions, region))),
                      ),
                  ],
                ),
              ),
              _Group(
                title: 'Trip length',
                child: _Chips(
                  children: [
                    for (final length in TripLength.values)
                      PillButton(
                        label: length.label,
                        selected: _draft.lengths.contains(length),
                        onPressed: () => _edit(_draft.copyWith(lengths: _toggle(_draft.lengths, length))),
                      ),
                  ],
                ),
              ),
              _Group(
                title: 'Pace',
                child: _Chips(
                  children: [
                    for (final pace in _paces)
                      PillButton(
                        label: pace,
                        selected: _draft.paces.contains(pace),
                        onPressed: () => _edit(_draft.copyWith(paces: _toggle(_draft.paces, pace))),
                      ),
                  ],
                ),
              ),
              _Group(
                title: 'Budget per person',
                trailing: Text(
                  budget >= _budgetMax ? 'Any budget' : 'Up to ${money(budget)}',
                  style: context.text.titleSmall!.copyWith(color: c.accent).tabular,
                ),
                child: Slider(
                  value: budget,
                  min: _budgetMin,
                  max: _budgetMax,
                  divisions: ((_budgetMax - _budgetMin) / _budgetStep).round(),
                  semanticFormatterCallback: (v) => v >= _budgetMax ? 'Any budget' : 'Up to ${money(v)}',
                  onChanged: (v) => _edit(_draft.copyWith(maxPrice: () => v >= _budgetMax ? null : v)),
                ),
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.scheme.outlineVariant)),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(Space.lg, Space.sm, Space.lg, Space.sm + bottom),
            child: SunsetButton(
              label: count == 0 ? 'No trips match' : 'Show ${plural(count, 'trip')}',
              onPressed: count == 0
                  ? null
                  : () {
                      ref.read(exploreQueryProvider.notifier).replace(_draft);
                      Navigator.of(context).pop();
                    },
            ),
          ),
        ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: Space.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(header: true, child: Text(title, style: context.text.titleMedium)),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: Space.sm),
          child,
        ],
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(spacing: Space.xs, runSpacing: Space.xs, children: children);
}
