import 'photo.dart';

List<T> _list<T>(Object? raw, T Function(Map<String, dynamic>) parse) =>
    (raw as List? ?? const []).map((e) => parse(Map<String, dynamic>.from(e as Map))).toList();

List<String> _strings(Object? raw) => (raw as List? ?? const []).map((e) => e as String).toList();

class TripCategory {
  const TripCategory({required this.id, required this.label});

  factory TripCategory.fromJson(Map<String, dynamic> json) =>
      TripCategory(id: json['id'] as String, label: json['label'] as String);

  final String id;
  final String label;

  Map<String, dynamic> toJson() => {'id': id, 'label': label};
}

/// A paid add-on. Global extras apply to every trip; each trip also has one
/// signature extra of its own.
class Extra {
  const Extra({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.icon,
  });

  factory Extra.fromJson(Map<String, dynamic> json) => Extra(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String,
        price: (json['price'] as num).toDouble(),
        icon: json['icon'] as String? ?? 'sparkle',
      );

  final String id;
  final String name;
  final String description;

  /// Per traveller, in USD.
  final double price;
  final String icon;

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'description': description, 'price': price, 'icon': icon};
}

class RoomTier {
  const RoomTier({
    required this.id,
    required this.name,
    required this.description,
    required this.multiplier,
  });

  factory RoomTier.fromJson(Map<String, dynamic> json) => RoomTier(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String,
        multiplier: (json['multiplier'] as num).toDouble(),
      );

  final String id;
  final String name;
  final String description;
  final double multiplier;

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'description': description, 'multiplier': multiplier};
}

class ItineraryChapter {
  const ItineraryChapter({required this.days, required this.title, required this.body});

  factory ItineraryChapter.fromJson(Map<String, dynamic> json) => ItineraryChapter(
        days: json['days'] as String,
        title: json['title'] as String,
        body: json['body'] as String,
      );

  /// e.g. "Days 1–4".
  final String days;
  final String title;
  final String body;

  Map<String, dynamic> toJson() => {'days': days, 'title': title, 'body': body};
}

class Review {
  const Review({
    required this.author,
    required this.from,
    required this.rating,
    required this.date,
    required this.text,
  });

  factory Review.fromJson(Map<String, dynamic> json) => Review(
        author: json['author'] as String,
        from: json['from'] as String,
        rating: (json['rating'] as num).toDouble(),
        date: DateTime.parse(json['date'] as String),
        text: json['text'] as String,
      );

  final String author;
  final String from;
  final double rating;
  final DateTime date;
  final String text;

  Map<String, dynamic> toJson() => {
        'author': author,
        'from': from,
        'rating': rating,
        'date': date.toIso8601String().substring(0, 10),
        'text': text,
      };
}

/// Monthly averages from five years of Open-Meteo archive data.
class Climate {
  const Climate({required this.high, required this.low, required this.rain});

  factory Climate.fromJson(Map<String, dynamic> json) {
    List<double> nums(String key) =>
        (json[key] as List).map((e) => (e as num).toDouble()).toList(growable: false);
    return Climate(high: nums('high'), low: nums('low'), rain: nums('rain'));
  }

  /// Average daily high and low in °C, January first.
  final List<double> high;
  final List<double> low;

  /// Average monthly rainfall in mm.
  final List<double> rain;

  Map<String, dynamic> toJson() => {'high': high, 'low': low, 'rain': rain};
}

class Trip {
  const Trip({
    required this.id,
    required this.title,
    required this.place,
    required this.country,
    required this.countryCode,
    required this.airport,
    required this.region,
    required this.lat,
    required this.lng,
    required this.timezone,
    required this.tagline,
    required this.description,
    required this.categories,
    required this.durationDays,
    required this.priceFrom,
    required this.rating,
    required this.reviewCount,
    required this.pace,
    required this.groupSize,
    required this.featured,
    required this.badge,
    required this.hero,
    required this.gallery,
    required this.highlights,
    required this.itinerary,
    required this.included,
    required this.bestMonths,
    required this.signatureExtra,
    required this.reviews,
    required this.climate,
  });

  factory Trip.fromJson(Map<String, dynamic> json) => Trip(
        id: json['id'] as String,
        title: json['title'] as String,
        place: json['place'] as String,
        country: json['country'] as String,
        countryCode: json['countryCode'] as String,
        airport: json['airport'] as String? ?? '',
        region: json['region'] as String,
        lat: (json['lat'] as num).toDouble(),
        lng: (json['lng'] as num).toDouble(),
        timezone: json['timezone'] as String,
        tagline: json['tagline'] as String,
        description: json['description'] as String,
        categories: _strings(json['categories']),
        durationDays: (json['durationDays'] as num).toInt(),
        priceFrom: (json['priceFrom'] as num).toDouble(),
        rating: (json['rating'] as num).toDouble(),
        reviewCount: (json['reviewCount'] as num).toInt(),
        pace: json['pace'] as String,
        groupSize: (json['groupSize'] as num).toInt(),
        featured: json['featured'] as bool? ?? false,
        badge: json['badge'] as String?,
        hero: PhotoRef.fromJson(Map<String, dynamic>.from(json['hero'] as Map)),
        gallery: _list(json['gallery'], PhotoRef.fromJson),
        highlights: _strings(json['highlights']),
        itinerary: _list(json['itinerary'], ItineraryChapter.fromJson),
        included: _strings(json['included']),
        bestMonths: (json['bestMonths'] as List).map((e) => (e as num).toInt()).toList(),
        signatureExtra: Extra.fromJson(Map<String, dynamic>.from(json['signatureExtra'] as Map)),
        reviews: _list(json['reviews'], Review.fromJson),
        climate: Climate.fromJson(Map<String, dynamic>.from(json['climate'] as Map)),
      );

  final String id;

  /// Editorial name, e.g. "Neon & Lanterns".
  final String title;

  /// Where it goes, e.g. "Tokyo & Kyoto".
  final String place;
  final String country;
  final String countryCode;

  /// IATA code of the airport the trip starts from, shown on the trip pass.
  final String airport;
  final String region;
  final double lat;
  final double lng;
  final String timezone;
  final String tagline;
  final String description;
  final List<String> categories;
  final int durationDays;

  /// Per adult, Classic rooms, in USD.
  final double priceFrom;
  final double rating;
  final int reviewCount;
  final String pace;
  final int groupSize;
  final bool featured;
  final String? badge;
  final PhotoRef hero;
  final List<PhotoRef> gallery;
  final List<String> highlights;
  final List<ItineraryChapter> itinerary;
  final List<String> included;

  /// Months (1–12) with the best weather and fewest crowds.
  final List<int> bestMonths;
  final Extra signatureExtra;
  final List<Review> reviews;
  final Climate climate;

  int get nights => durationDays - 1;

  /// Hero first, then the gallery, without duplicates.
  List<PhotoRef> get allPhotos => [hero, ...gallery.where((p) => p != hero)];

  /// Lower-case text used by search.
  String get searchText =>
      '$title $place $country $region $tagline ${categories.join(' ')} ${highlights.join(' ')}'
          .toLowerCase();

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'place': place,
        'country': country,
        'countryCode': countryCode,
        'airport': airport,
        'region': region,
        'lat': lat,
        'lng': lng,
        'timezone': timezone,
        'tagline': tagline,
        'description': description,
        'categories': categories,
        'durationDays': durationDays,
        'priceFrom': priceFrom,
        'rating': rating,
        'reviewCount': reviewCount,
        'pace': pace,
        'groupSize': groupSize,
        'featured': featured,
        'badge': badge,
        'hero': hero.toJson(),
        'gallery': gallery.map((p) => p.toJson()).toList(),
        'highlights': highlights,
        'itinerary': itinerary.map((c) => c.toJson()).toList(),
        'included': included,
        'bestMonths': bestMonths,
        'signatureExtra': signatureExtra.toJson(),
        'reviews': reviews.map((r) => r.toJson()).toList(),
        'climate': climate.toJson(),
      };

  @override
  bool operator ==(Object other) => other is Trip && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class TripCollection {
  const TripCollection({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.cover,
    required this.tripIds,
  });

  factory TripCollection.fromJson(Map<String, dynamic> json) => TripCollection(
        id: json['id'] as String,
        title: json['title'] as String,
        subtitle: json['subtitle'] as String,
        cover: PhotoRef.fromJson(Map<String, dynamic>.from(json['cover'] as Map)),
        tripIds: _strings(json['tripIds']),
      );

  final String id;
  final String title;
  final String subtitle;
  final PhotoRef cover;
  final List<String> tripIds;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'cover': cover.toJson(),
        'tripIds': tripIds,
      };
}

/// Everything the app sells, loaded once at start-up.
class Catalog {
  Catalog({
    required this.categories,
    required this.roomTiers,
    required this.globalExtras,
    required this.trips,
    required this.collections,
    required this.scenes,
  }) : _byId = {for (final t in trips) t.id: t};

  factory Catalog.fromJson(Map<String, dynamic> json) => Catalog(
        categories: _list(json['categories'], TripCategory.fromJson),
        roomTiers: _list(json['roomTiers'], RoomTier.fromJson),
        globalExtras: _list(json['globalExtras'], Extra.fromJson),
        trips: _list(json['trips'], Trip.fromJson),
        collections: _list(json['collections'], TripCollection.fromJson),
        scenes: {
          for (final e in Map<String, dynamic>.from(json['scenes'] as Map).entries)
            e.key: PhotoRef.fromJson(Map<String, dynamic>.from(e.value as Map)),
        },
      );

  final List<TripCategory> categories;
  final List<RoomTier> roomTiers;
  final List<Extra> globalExtras;
  final List<Trip> trips;
  final List<TripCollection> collections;

  /// Photos for screens that aren't about one trip (onboarding, empty states…).
  final Map<String, PhotoRef> scenes;

  final Map<String, Trip> _byId;

  Trip? trip(String id) => _byId[id];

  List<Trip> get featured => trips.where((t) => t.featured).toList();

  List<Trip> tripsIn(TripCollection collection) =>
      collection.tripIds.map(trip).whereType<Trip>().toList();

  TripCollection? collection(String id) {
    for (final c in collections) {
      if (c.id == id) return c;
    }
    return null;
  }

  String categoryLabel(String id) =>
      categories.firstWhere((c) => c.id == id, orElse: () => TripCategory(id: id, label: id)).label;

  RoomTier roomTier(String id) =>
      roomTiers.firstWhere((t) => t.id == id, orElse: () => roomTiers.first);

  List<String> get regions => {for (final t in trips) t.region}.toList()..sort();

  Map<String, dynamic> toJson() => {
        'categories': categories.map((c) => c.toJson()).toList(),
        'roomTiers': roomTiers.map((t) => t.toJson()).toList(),
        'globalExtras': globalExtras.map((e) => e.toJson()).toList(),
        'trips': trips.map((t) => t.toJson()).toList(),
        'collections': collections.map((c) => c.toJson()).toList(),
        'scenes': scenes.map((k, v) => MapEntry(k, v.toJson())),
      };
}
