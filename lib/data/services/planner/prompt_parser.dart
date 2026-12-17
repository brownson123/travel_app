import '../../models/trip.dart';
import '../../models/user.dart';

/// What could be read out of a free-text request such as "two weeks of food
/// and beaches in March, under £3k for the two of us".
class ParsedPrompt {
  const ParsedPrompt({
    this.month,
    this.days,
    this.budget,
    this.travellers,
    this.interests = const {},
    this.places = const {},
    this.warm = false,
    this.cool = false,
  });

  final int? month;
  final int? days;

  /// Per person, USD.
  final double? budget;
  final int? travellers;
  final Set<String> interests;

  /// Ids of trips whose place, country or region was named.
  final Set<String> places;

  /// Asked for heat ("somewhere warm") or for cold ("snowy").
  final bool warm;
  final bool cool;

  bool get isEmpty =>
      month == null &&
      days == null &&
      budget == null &&
      travellers == null &&
      interests.isEmpty &&
      places.isEmpty &&
      !warm &&
      !cool;
}

/// Reads dates, lengths, budgets, company and interests out of a sentence.
/// Deliberately forgiving: anything it can't place is simply left out.
class PromptParser {
  PromptParser(this.catalog) : _placeIndex = _buildPlaceIndex(catalog);

  final Catalog catalog;
  final Map<String, Set<String>> _placeIndex;

  ParsedPrompt parse(String prompt, {required Currency currency, DateTime? now}) {
    final text = ' ${prompt.toLowerCase().replaceAll(RegExp(r"[’']"), "'")} ';
    final today = now ?? DateTime.now();
    final travellers = _travellers(text);
    return ParsedPrompt(
      month: _month(prompt, text, today),
      days: _days(text),
      budget: _budget(text, currency, travellers ?? 2),
      travellers: travellers,
      interests: _interests(text),
      places: _places(text),
      warm: _has(text, const ['warm', 'hot', 'sunny', 'sunshine', 'heat', 'tropical', 'winter sun']),
      cool: _has(text, const ['snow', 'snowy', 'cold', 'cool', 'chilly', 'ski', 'skiing']),
    );
  }

  // Months ------------------------------------------------------------------

  static const _months = [
    'january', 'february', 'march', 'april', 'may', 'june', //
    'july', 'august', 'september', 'october', 'november', 'december',
  ];

  int? _month(String original, String text, DateTime today) {
    for (final (i, name) in _months.indexed) {
      // "may" is also a verb, so only a capitalised May counts.
      if (name == 'may') {
        if (RegExp(r'\bMay\b').hasMatch(original)) return 5;
        continue;
      }
      if (RegExp('\\b$name\\b').hasMatch(text)) return i + 1;
      final short = name.substring(0, 3);
      if (name != 'march' && RegExp('\\b${short}t?\\b').hasMatch(text)) return i + 1;
    }
    if (RegExp(r'\bmar\b').hasMatch(text)) return 3;
    if (_has(text, const ['christmas', 'xmas', 'new year'])) return 12;
    if (_has(text, const ['easter'])) return 4;
    if (_has(text, const ['next month'])) return today.month % 12 + 1;
    if (_has(text, const ['this month'])) return today.month;
    if (_has(text, const ['winter sun', 'winter'])) return 1;
    if (_has(text, const ['spring'])) return 4;
    if (_has(text, const ['summer'])) return 7;
    if (_has(text, const ['autumn', 'fall'])) return 10;
    return null;
  }

  // Length ------------------------------------------------------------------

  static const _numbers = {
    'a': 1, 'an': 1, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, //
    'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11,
    'twelve': 12, 'thirteen': 13, 'fourteen': 14, 'fifteen': 15, 'twenty': 20,
    'couple of': 2, 'few': 3,
  };

  static final _numberPattern = '(\\d+|${_numbers.keys.join('|')})';

  int? _number(String word) => int.tryParse(word) ?? _numbers[word];

  int? _days(String text) {
    if (_has(text, const ['long weekend'])) return 4;
    if (_has(text, const ['fortnight'])) return 14;
    final weeks = RegExp('\\b$_numberPattern\\s+weeks?\\b').firstMatch(text);
    if (weeks != null) return (_number(weeks.group(1)!) ?? 1) * 7;
    final days = RegExp('\\b$_numberPattern\\s+(days?|nights?)\\b').firstMatch(text);
    if (days != null) {
      final n = _number(days.group(1)!);
      if (n != null) return days.group(2)!.startsWith('night') ? n + 1 : n;
    }
    if (_has(text, const ['weekend'])) return 3;
    if (_has(text, const ['a month', 'one month'])) return 21;
    return null;
  }

  // Budget ------------------------------------------------------------------

  static const _symbols = {
    r'$': Currency.usd,
    '€': Currency.eur,
    '£': Currency.gbp,
    '₦': Currency.ngn,
    '¥': Currency.jpy,
  };

  double? _budget(String text, Currency currency, int travellers) {
    final match = RegExp(
      r'([$€£₦¥])?\s?(\d[\d,]*(?:\.\d+)?)\s?(?:(k|grand|thousand|m)\b)?\s?(?:(usd|eur|gbp|ngn|jpy|cad|aud|dollars|euros|pounds|naira|yen)\b)?',
    ).allMatches(text);
    for (final m in match) {
      final symbol = m.group(1);
      final suffix = m.group(3);
      final code = m.group(4);
      // A bare number is a length, a count or a year unless it's marked.
      if (symbol == null && suffix == null && code == null) {
        final n = double.tryParse(m.group(2)!.replaceAll(',', '')) ?? 0;
        if (n < 400 || (n >= 1900 && n <= 2100 && !m.group(2)!.contains(','))) continue;
      }
      var amount = double.tryParse(m.group(2)!.replaceAll(',', ''));
      if (amount == null) continue;
      amount *= switch (suffix) {
        'k' || 'grand' || 'thousand' => 1000,
        'm' => 1000000,
        _ => 1,
      };
      final unit = symbol != null ? _symbols[symbol]! : (_codes[code] ?? currency);
      var usd = amount / unit.perUsd;
      if (_has(text, const ['total', 'all in', 'between us', 'for both', 'for all', 'altogether'])) {
        usd /= travellers;
      }
      return usd;
    }
    if (_has(text, const ['cheap', 'budget', 'affordable', 'on a shoestring'])) return 1800;
    return null;
  }

  static const _codes = {
    'usd': Currency.usd, 'dollars': Currency.usd, 'eur': Currency.eur, 'euros': Currency.eur, //
    'gbp': Currency.gbp, 'pounds': Currency.gbp, 'ngn': Currency.ngn, 'naira': Currency.ngn,
    'jpy': Currency.jpy, 'yen': Currency.jpy, 'cad': Currency.cad, 'aud': Currency.aud,
  };

  // Company -----------------------------------------------------------------

  int? _travellers(String text) {
    final family = RegExp('\\bfamily of $_numberPattern\\b').firstMatch(text);
    if (family != null) return _number(family.group(1)!);
    final group = RegExp(
      '\\b$_numberPattern\\s+(of us|people|friends|adults|travellers|travelers|guests)\\b',
    ).firstMatch(text);
    if (group != null) return _number(group.group(1)!);
    if (_has(text, const ['solo', 'alone', 'by myself', 'just me', 'on my own'])) return 1;
    if (_has(text, const [
      'for two', 'two of us', 'couple', 'my partner', 'my wife', 'my husband', //
      'girlfriend', 'boyfriend', 'honeymoon', 'anniversary', 'fiance', 'fiancée',
    ])) {
      return 2;
    }
    return null;
  }

  // Interests ---------------------------------------------------------------

  // Whole words, so "sea" doesn't fire on "season"; plurals are allowed.
  static const _interestWords = {
    'beaches': [
      'beach', 'sand', 'sandy', 'island', 'sea', 'seaside', 'ocean', 'coast', 'coastal', 'surf', 'surfing', //
      'snorkel', 'snorkelling', 'snorkeling', 'dive', 'diving', 'lagoon', 'swim', 'swimming', 'winter sun',
    ],
    'cities': ['city', 'cities', 'urban', 'skyline', 'shopping', 'metropolis'],
    'culture': [
      'culture',
      'cultural',
      'history',
      'historic',
      'temple',
      'museum',
      'art',
      'architecture',
      'ruins',
      'ancient',
    ],
    'adventure': [
      'adventure', 'adventurous', 'hike', 'hiking', 'trek', 'trekking', 'climb', 'climbing', 'kayak', //
      'kayaking', 'rafting', 'outdoors', 'active', 'thrill',
    ],
    'wildlife': [
      'wildlife',
      'safari',
      'animal',
      'whale',
      'bird',
      'birdwatching',
      'elephant',
      'lion',
      'gorilla',
    ],
    'mountains': ['mountain', 'alps', 'alpine', 'peak', 'volcano', 'glacier', 'fjord'],
    'food': [
      'food', 'foodie', 'eat', 'eating', 'cuisine', 'restaurant', 'wine', 'market', 'cooking', 'culinary', //
      'street food',
    ],
    'romance': ['romance', 'romantic', 'honeymoon', 'anniversary', 'couple', 'proposal', 'propose'],
    'nightlife': [
      'nightlife',
      'party',
      'parties',
      'bar',
      'club',
      'clubbing',
      'cocktail',
      'dancing',
      'late night',
    ],
    'winter': [
      'snow',
      'snowy',
      'ski',
      'skiing',
      'snowboard',
      'snowboarding',
      'northern lights',
      'aurora',
      'ice',
    ],
  };

  Set<String> _interests(String text) => {
    for (final MapEntry(key: id, value: words) in _interestWords.entries)
      if (words.any((w) => RegExp('\\b${RegExp.escape(w)}(?:s|es)?\\b').hasMatch(text))) id,
  };

  // Places ------------------------------------------------------------------

  static Map<String, Set<String>> _buildPlaceIndex(Catalog catalog) {
    final index = <String, Set<String>>{};
    void add(String name, String tripId) {
      final key = name.toLowerCase().trim();
      if (key.length < 3) return;
      index.putIfAbsent(key, () => {}).add(tripId);
    }

    for (final t in catalog.trips) {
      add(t.country, t.id);
      add(t.region, t.id);
      for (final part in t.place.split(RegExp(r'\s*(?:&|,| and )\s*'))) {
        add(part, t.id);
      }
    }
    // Everyday names the catalog spells differently.
    const aliases = {
      'japan': 'tokyo-kyoto', 'italy': 'rome-tuscany', 'tuscany': 'rome-tuscany', 'greece': 'santorini', //
      'portugal': 'lisbon-porto', 'turkey': 'istanbul-cappadocia', 'usa': 'new-york', 'manhattan': 'new-york',
      'canada': 'banff', 'brazil': 'rio', 'south africa': 'cape-town', 'safari': 'kenya', 'everest': 'nepal',
      'machu picchu': 'peru', 'petra': 'egypt-jordan', 'pyramids': 'egypt-jordan', 'france': 'paris',
    };
    for (final MapEntry(:key, :value) in aliases.entries) {
      if (catalog.trip(value) != null) index.putIfAbsent(key, () => {}).add(value);
    }
    return index;
  }

  Set<String> _places(String text) => {
    for (final MapEntry(:key, :value) in _placeIndex.entries)
      if (RegExp('\\b${RegExp.escape(key)}\\b').hasMatch(text)) ...value,
  };

  static bool _has(String text, List<String> phrases) =>
      phrases.any((p) => RegExp('\\b${RegExp.escape(p)}\\b').hasMatch(text));
}
