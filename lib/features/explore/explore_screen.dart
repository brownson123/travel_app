import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/design/icons.dart';
import '../../core/design/motion.dart';
import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/platform/adaptive.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/measure_size.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/trip.dart';
import '../../data/providers.dart';
import '../trip/widgets/trip_card.dart';
import 'explore_query.dart';
import 'widgets/explore_map.dart';
import 'widgets/filter_sheet.dart';

/// Every trip, searchable and filterable, as a grid or on a map. Phones and
/// small tablets switch between the two; large tablets and open foldables
/// show both side by side.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key, this.initialCategory, this.focusSearch = false});

  /// Pre-selects a category (Discover's category chips link here).
  final String? initialCategory;

  /// Opens with the keyboard up (Discover's search pill links here).
  final bool focusSearch;

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  late final _search = TextEditingController(text: ref.read(exploreQueryProvider).text);
  final _searchFocus = FocusNode();
  bool _showMap = false;
  bool _mapMounted = false;
  double _headerHeight = 220;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyRouteArgs());
  }

  @override
  void didUpdateWidget(ExploreScreen old) {
    super.didUpdateWidget(old);
    if (old.initialCategory != widget.initialCategory || old.focusSearch != widget.focusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _applyRouteArgs());
    }
  }

  /// Applies `?category=` and `?search=1`, then drops them from the
  /// location, so following the same link again applies them again.
  void _applyRouteArgs() {
    if (!mounted) return;
    final category = widget.initialCategory;
    if (category == null && !widget.focusSearch) return;
    // Unknown ids (an old link, a typo) are ignored rather than showing nothing.
    final known = ref.read(catalogProvider).categories.any((c) => c.id == category);
    if (category != null && known) {
      ref.read(exploreQueryProvider.notifier).setCategory(category);
      if (_showMap) setState(() => _showMap = false);
    }
    if (widget.focusSearch) _searchFocus.requestFocus();
    GoRouter.of(context).go('/explore');
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _toggleView() {
    Haptics.tap(context);
    _searchFocus.unfocus();
    setState(() {
      _showMap = !_showMap;
      _mapMounted = true;
    });
  }

  void _resetAll() {
    _search.clear();
    ref.read(exploreQueryProvider.notifier).reset();
  }

  void _measured(Size size) {
    if ((size.height - _headerHeight).abs() > 0.5) setState(() => _headerHeight = size.height);
  }

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(exploreResultsProvider);
    final header = MeasureSize(
      onChange: _measured,
      child: _Header(search: _search, focus: _searchFocus),
    );
    final padding = MediaQuery.paddingOf(context);

    if (context.windowClass.isAtLeastExpanded) {
      final width = MediaQuery.sizeOf(context).width;
      return Scaffold(
        body: Row(
          children: [
            SizedBox(
              width: (width * 0.46).clamp(400.0, 620.0),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _Results(
                      trips: results,
                      topPadding: _headerHeight,
                      bottomPadding: padding.bottom + Space.xxl,
                      columns: 2,
                      onReset: _resetAll,
                    ),
                  ),
                  Positioned(top: 0, left: 0, right: 0, child: header),
                ],
              ),
            ),
            Expanded(
              child: ClipRect(
                child: ExploreMap(
                  trips: results,
                  carousel: false,
                  topInset: padding.top,
                  bottomInset: padding.bottom,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final keyboardUp = MediaQuery.viewInsetsOf(context).bottom > 0;
    final cardHeight = ExploreMap.cardHeightOf(context);
    final toggleBottom = _showMap && results.isNotEmpty
        ? padding.bottom + Space.sm + cardHeight + Space.md
        : padding.bottom + Space.md;

    return PopScope(
      // Back from the map returns to the list before it leaves the tab.
      canPop: !_showMap,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _showMap) _toggleView();
      },
      child: Scaffold(
        body: Stack(
          children: [
            if (_mapMounted)
              Positioned.fill(
                child: _Layer(
                  visible: _showMap,
                  child: ExploreMap(
                    trips: results,
                    topInset: _headerHeight,
                    bottomInset: padding.bottom + Space.sm,
                  ),
                ),
              ),
            Positioned.fill(
              child: _Layer(
                visible: !_showMap,
                child: _Results(
                  trips: results,
                  topPadding: _headerHeight,
                  bottomPadding: padding.bottom + 96,
                  columns: context.windowClass.isCompact ? 2 : 3,
                  onReset: _resetAll,
                ),
              ),
            ),
            Positioned(top: 0, left: 0, right: 0, child: header),
            AnimatedPositioned(
              duration: Motion.of(context).slow,
              curve: Ease.emphasized,
              left: 0,
              right: 0,
              bottom: toggleBottom,
              child: IgnorePointer(
                ignoring: keyboardUp,
                child: AnimatedOpacity(
                  opacity: keyboardUp ? 0 : 1,
                  duration: Motion.of(context).quick,
                  child: Center(
                    child: _ViewToggle(showMap: _showMap, onPressed: _toggleView),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fades a layer in and out, and keeps it from taking taps (or running
/// animations) while hidden.
class _Layer extends StatelessWidget {
  const _Layer({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: Motion.of(context).medium,
        curve: Ease.emphasized,
        child: TickerMode(enabled: visible, child: child),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.search, required this.focus});

  final TextEditingController search;
  final FocusNode focus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    final query = ref.watch(exploreQueryProvider);
    final controller = ref.read(exploreQueryProvider.notifier);
    final c = context.colors;
    final gutter = context.gutter;
    final countries = {for (final t in catalog.trips) t.country}.length;

    return Glass(
      borderRadius: BorderRadius.zero,
      tint: c.bg.withValues(alpha: context.isDark ? 0.78 : 0.84),
      child: Padding(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + Space.sm, bottom: Space.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Semantics(header: true, child: Text('Explore', style: context.text.displaySmall)),
                  ),
                  Text(
                    '${plural(catalog.trips.length, 'trip')} · ${plural(countries, 'country', 'countries')}',
                    style: context.text.labelMedium!.copyWith(color: c.textMid),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.sm),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: _SearchField(controller: search, focus: focus, onChanged: controller.setText),
            ),
            const SizedBox(height: Space.sm),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: gutter),
                children: [
                  PillButton(
                    label: query.filterCount == 0 ? 'Filters' : 'Filters · ${query.filterCount}',
                    icon: AppIcons.filter,
                    selected: query.filterCount > 0,
                    onPressed: () => showFilterSheet(context),
                  ),
                  const _ChipDivider(),
                  PillButton(
                    label: 'All',
                    selected: query.category == null,
                    onPressed: () {
                      Haptics.selection(context);
                      controller.setCategory(null);
                    },
                  ),
                  for (final category in catalog.categories) ...[
                    const SizedBox(width: Space.xs),
                    PillButton(
                      label: category.label,
                      icon: AppIcons.category(category.id),
                      selected: query.category == category.id,
                      onPressed: () {
                        Haptics.selection(context);
                        controller.setCategory(query.category == category.id ? null : category.id);
                      },
                    ),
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

class _ChipDivider extends StatelessWidget {
  const _ChipDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 10),
      child: SizedBox(width: 1, child: ColoredBox(color: context.scheme.outlineVariant)),
    );
  }
}

class _SearchField extends StatefulWidget {
  const _SearchField({required this.controller, required this.focus, required this.onChanged});

  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onChanged;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pill = BorderRadius.circular(Radii.pill);
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
      borderRadius: pill,
      borderSide: BorderSide(color: color, width: width),
    );

    return TextField(
      controller: widget.controller,
      focusNode: widget.focus,
      onChanged: widget.onChanged,
      onTapOutside: (_) => widget.focus.unfocus(),
      textInputAction: TextInputAction.search,
      autocorrect: false,
      style: context.text.bodyLarge,
      decoration: InputDecoration(
        hintText: 'Places, countries, moods…',
        prefixIcon: Icon(AppIcons.search, color: c.textMid, size: 20),
        suffixIcon: widget.controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: Icon(AppIcons.close, color: c.textMid, size: 18),
                onPressed: () {
                  widget.controller.clear();
                  widget.onChanged('');
                },
              ),
        filled: true,
        fillColor: c.surface2,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: 15),
        border: border(context.scheme.outlineVariant),
        enabledBorder: border(context.scheme.outlineVariant),
        focusedBorder: border(c.accent, 1.4),
      ),
    );
  }
}

class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.showMap, required this.onPressed});

  final bool showMap;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = showMap ? 'List' : 'Map';
    return Pressable(
      onTap: onPressed,
      haptic: false,
      borderRadius: BorderRadius.circular(Radii.pill),
      semanticLabel: showMap ? 'Show results as a list' : 'Show results on a map',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        decoration: BoxDecoration(
          color: c.textHigh,
          borderRadius: BorderRadius.circular(Radii.pill),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.32),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: AnimatedSwitcher(
          duration: Motion.of(context).quick,
          child: Row(
            key: ValueKey(label),
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(showMap ? AppIcons.list : AppIcons.explore, size: 18, color: c.bg),
              const SizedBox(width: 8),
              Text(label, style: context.text.labelLarge!.copyWith(color: c.bg, fontSize: 15)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({
    required this.trips,
    required this.topPadding,
    required this.bottomPadding,
    required this.columns,
    required this.onReset,
  });

  final List<Trip> trips;
  final double topPadding;
  final double bottomPadding;
  final int columns;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(exploreQueryProvider);
    final gutter = context.gutter;
    final c = context.colors;

    if (trips.isEmpty) {
      final catalog = ref.watch(catalogProvider);
      return ListView(
        padding: EdgeInsets.fromLTRB(gutter, topPadding + Space.lg, gutter, bottomPadding),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: EmptyState(
                photo:
                    catalog.scenes['empty_search'] ??
                    catalog.scenes['empty_saved'] ??
                    catalog.trips.first.hero,
                icon: AppIcons.search,
                title: 'Nowhere, yet',
                message: query.text.trim().isEmpty
                    ? 'No trip fits all of those filters. Loosen one and try again.'
                    : 'No trip mentions “${query.text.trim()}”. Try a place, a country or a mood.',
                actionLabel: 'Clear search and filters',
                onAction: onReset,
              ),
            ),
          ),
        ],
      );
    }

    final compactCards = context.windowClass.isCompact;
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, topPadding + Space.md, gutter - 4, Space.xs),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(plural(trips.length, 'trip'), style: context.text.titleMedium),
                  ),
                ),
                Pressable(
                  onTap: () => showFilterSheet(context),
                  borderRadius: BorderRadius.circular(Radii.sm),
                  semanticLabel: 'Sorted by ${query.sort.label}. Change the sort order.',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(query.sort.label, style: context.text.labelLarge!.copyWith(color: c.textMid)),
                        const SizedBox(width: 4),
                        Icon(AppIcons.caretDown, size: 14, color: c.textMid),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, Space.xs, gutter, bottomPadding),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: Space.sm,
              crossAxisSpacing: Space.sm,
              childAspectRatio: compactCards ? 0.64 : 0.72,
            ),
            itemCount: trips.length,
            itemBuilder: (context, i) => TripCard(
              // Keyed by trip, so cards keep their state as the order changes.
              key: ValueKey(trips[i].id),
              trip: trips[i],
              heroScope: 'explore',
              style: compactCards ? TripCardStyle.compact : TripCardStyle.portrait,
            ).entrance(context, index: i % 6),
          ),
        ),
      ],
    );
  }
}
