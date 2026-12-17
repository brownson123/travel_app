/// What the traveller asked the planner for.
class PlanRequest {
  const PlanRequest({
    required this.prompt,
    this.month,
    this.days,
    this.budget,
    this.travellers = 2,
    this.interests = const [],
  });

  factory PlanRequest.fromJson(Map<String, dynamic> json) => PlanRequest(
    prompt: json['prompt'] as String? ?? '',
    month: (json['month'] as num?)?.toInt(),
    days: (json['days'] as num?)?.toInt(),
    budget: (json['budget'] as num?)?.toDouble(),
    travellers: (json['travellers'] as num?)?.toInt() ?? 2,
    interests: (json['interests'] as List? ?? const []).cast<String>(),
  );

  final String prompt;

  /// 1–12, or null for "any time".
  final int? month;
  final int? days;

  /// Per person, USD.
  final double? budget;
  final int travellers;

  /// Category ids, e.g. beaches, food.
  final List<String> interests;

  Map<String, dynamic> toJson() => {
    'prompt': prompt,
    'month': month,
    'days': days,
    'budget': budget,
    'travellers': travellers,
    'interests': interests,
  };
}

class PlanPick {
  const PlanPick({required this.tripId, required this.why, required this.match});

  factory PlanPick.fromJson(Map<String, dynamic> json) => PlanPick(
    tripId: json['tripId'] as String,
    why: json['why'] as String,
    match: (json['match'] as num).toInt().clamp(0, 100),
  );

  final String tripId;
  final String why;

  /// 0–100: how well the trip fits the request.
  final int match;

  Map<String, dynamic> toJson() => {'tripId': tripId, 'why': why, 'match': match};
}

/// One stop in the day-by-day sketch. Most cover a single day; the offline
/// planner follows the trip's own chapters, so its stops can span several.
class PlanDay {
  const PlanDay({required this.day, this.endDay, required this.title, required this.detail});

  factory PlanDay.fromJson(Map<String, dynamic> json) => PlanDay(
    day: (json['day'] as num).toInt(),
    endDay: (json['endDay'] as num?)?.toInt(),
    title: json['title'] as String,
    detail: json['detail'] as String,
  );

  final int day;

  /// Last day of a stop that spans several, otherwise null.
  final int? endDay;
  final String title;
  final String detail;

  /// "Day 5" or "Days 1–4".
  String get label => endDay != null && endDay! > day ? 'Days $day–$endDay' : 'Day $day';

  Map<String, dynamic> toJson() => {'day': day, 'endDay': ?endDay, 'title': title, 'detail': detail};
}

/// The planner's answer: a short pitch, the best-matching trips and a
/// day-by-day sketch of the top pick.
class TripPlan {
  const TripPlan({
    required this.id,
    required this.createdAt,
    required this.request,
    required this.headline,
    required this.summary,
    required this.picks,
    required this.days,
    required this.tips,
    required this.source,
  });

  factory TripPlan.fromJson(Map<String, dynamic> json) => TripPlan(
    id: json['id'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    request: PlanRequest.fromJson(Map<String, dynamic>.from(json['request'] as Map)),
    headline: json['headline'] as String,
    summary: json['summary'] as String,
    picks: (json['picks'] as List)
        .map((e) => PlanPick.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    days: (json['days'] as List).map((e) => PlanDay.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
    tips: (json['tips'] as List? ?? const []).cast<String>(),
    source: json['source'] as String? ?? 'offline',
  );

  final String id;
  final DateTime createdAt;
  final PlanRequest request;
  final String headline;
  final String summary;
  final List<PlanPick> picks;
  final List<PlanDay> days;
  final List<String> tips;

  /// "claude" when written by the model, "offline" for the built-in planner.
  final String source;

  bool get byClaude => source == 'claude';

  Map<String, dynamic> toJson() => {
    'id': id,
    'createdAt': createdAt.toIso8601String(),
    'request': request.toJson(),
    'headline': headline,
    'summary': summary,
    'picks': picks.map((p) => p.toJson()).toList(),
    'days': days.map((d) => d.toJson()).toList(),
    'tips': tips,
    'source': source,
  };
}
