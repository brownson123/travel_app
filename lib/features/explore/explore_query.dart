import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/trip.dart';
import '../../data/providers.dart';

enum ExploreSort {
  recommended('Recommended'),
  priceLow('Price: low to high'),
  priceHigh('Price: high to low'),
  rating('Top rated'),
  shortest('Shortest first'),
  longest('Longest first');

  const ExploreSort(this.label);

  final String label;
}

/// Trip length buckets, friendlier than a slider for 4–14 days.
enum TripLength {
  short('Up to 6 days', 0, 6),
  week('7–9 days', 7, 9),
  long('10+ days', 10, 99);

  const TripLength(this.label, this.min, this.max);

  final String label;
  final int min;
  final int max;

  bool contains(int days) => days >= min && days <= max;
}

/// Everything the Explore tab is filtering by. Immutable; edited through
/// [ExploreController].
class ExploreQuery {
  const ExploreQuery({
    this.text = '',
    this.category,
    this.regions = const {},
    this.maxPrice,
    this.lengths = const {},
    this.month,
    this.paces = const {},
    this.sort = ExploreSort.recommended,
  });

  final String text;
  final String? category;
  final Set<String> regions;

  /// Per person, in USD. Null means no limit.
  final double? maxPrice;
  final Set<TripLength> lengths;

  /// Only trips at their best in this month (1–12).
  final int? month;
  final Set<String> paces;
  final ExploreSort sort;

  /// Filters set in the sheet (not search, category or sort), for the badge.
  int get filterCount =>
      regions.length + (maxPrice != null ? 1 : 0) + lengths.length + (month != null ? 1 : 0) + paces.length;

  bool get isDefault => text.isEmpty && category == null && filterCount == 0;

  ExploreQuery copyWith({
    String? text,
    String? Function()? category,
    Set<String>? regions,
    double? Function()? maxPrice,
    Set<TripLength>? lengths,
    int? Function()? month,
    Set<String>? paces,
    ExploreSort? sort,
  }) => ExploreQuery(
    text: text ?? this.text,
    category: category != null ? category() : this.category,
    regions: regions ?? this.regions,
    maxPrice: maxPrice != null ? maxPrice() : this.maxPrice,
    lengths: lengths ?? this.lengths,
    month: month != null ? month() : this.month,
    paces: paces ?? this.paces,
    sort: sort ?? this.sort,
  );

  /// The same query with the sheet's filters cleared (search, category and
  /// sort stay).
  ExploreQuery withoutFilters() => ExploreQuery(text: text, category: category, sort: sort);

  bool matches(Trip trip) {
    if (category != null && !trip.categories.contains(category)) return false;
    if (regions.isNotEmpty && !regions.contains(trip.region)) return false;
    if (maxPrice != null && trip.priceFrom > maxPrice!) return false;
    if (lengths.isNotEmpty && !lengths.any((l) => l.contains(trip.durationDays))) return false;
    if (month != null && !trip.bestMonths.contains(month)) return false;
    if (paces.isNotEmpty && !paces.contains(trip.pace)) return false;
    final words = text.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final haystack = trip.searchText;
    return words.every(haystack.contains);
  }

  List<Trip> apply(List<Trip> trips) {
    final results = trips.where(matches).toList();
    double popularity(Trip t) => t.rating * math.log(t.reviewCount + 1) + (t.featured ? 2 : 0);
    int Function(Trip, Trip) order = switch (sort) {
      ExploreSort.recommended => (a, b) => popularity(b).compareTo(popularity(a)),
      ExploreSort.priceLow => (a, b) => a.priceFrom.compareTo(b.priceFrom),
      ExploreSort.priceHigh => (a, b) => b.priceFrom.compareTo(a.priceFrom),
      ExploreSort.rating =>
        (a, b) =>
            b.rating != a.rating ? b.rating.compareTo(a.rating) : b.reviewCount.compareTo(a.reviewCount),
      ExploreSort.shortest => (a, b) => a.durationDays.compareTo(b.durationDays),
      ExploreSort.longest => (a, b) => b.durationDays.compareTo(a.durationDays),
    };
    return results..sort(order);
  }
}

class ExploreController extends Notifier<ExploreQuery> {
  @override
  ExploreQuery build() => const ExploreQuery();

  void setText(String text) => state = state.copyWith(text: text);

  void setCategory(String? id) => state = state.copyWith(category: () => id);

  void replace(ExploreQuery query) => state = query;

  void clearFilters() => state = state.withoutFilters();

  void reset() => state = const ExploreQuery();
}

final exploreQueryProvider = NotifierProvider<ExploreController, ExploreQuery>(ExploreController.new);

final exploreResultsProvider = Provider<List<Trip>>((ref) {
  final trips = ref.watch(catalogProvider).trips;
  return ref.watch(exploreQueryProvider).apply(trips);
});
