/// The signed-in traveller. Guests get a local id and can upgrade later.
class AppUser {
  const AppUser({
    required this.uid,
    required this.name,
    this.email,
    this.isGuest = false,
    this.provider = 'guest',
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        uid: json['uid'] as String,
        name: json['name'] as String? ?? 'Traveller',
        email: json['email'] as String?,
        isGuest: json['isGuest'] as bool? ?? false,
        provider: json['provider'] as String? ?? 'guest',
      );

  final String uid;
  final String name;
  final String? email;
  final bool isGuest;

  /// password, google.com, apple.com, guest or demo.
  final String provider;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first).toUpperCase();
  }

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'name': name,
        'email': email,
        'isGuest': isGuest,
        'provider': provider,
      };
}

extension on String {
  Iterable<String> get characters => runes.map(String.fromCharCode);
}

enum AppThemeMode { system, dark, light }

/// Currencies the app can show prices in. Prices are stored in USD; these
/// are indicative rates, labelled as such in the UI.
enum Currency {
  usd('USD', r'$', 1),
  eur('EUR', '€', 0.92),
  gbp('GBP', '£', 0.79),
  ngn('NGN', '₦', 1550),
  jpy('JPY', '¥', 152),
  cad('CAD', r'CA$', 1.37),
  aud('AUD', r'A$', 1.52);

  const Currency(this.code, this.symbol, this.perUsd);

  final String code;
  final String symbol;
  final double perUsd;
}

class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.dark,
    this.currency = Currency.usd,
    this.metric = true,
    this.notifications = true,
    this.reduceMotion = false,
    this.onboarded = false,
  });

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        themeMode: AppThemeMode.values.asNameMap()[json['themeMode']] ?? AppThemeMode.dark,
        currency: Currency.values.asNameMap()[json['currency']] ?? Currency.usd,
        metric: json['metric'] as bool? ?? true,
        notifications: json['notifications'] as bool? ?? true,
        reduceMotion: json['reduceMotion'] as bool? ?? false,
        onboarded: json['onboarded'] as bool? ?? false,
      );

  final AppThemeMode themeMode;
  final Currency currency;

  /// °C and km when true, °F and miles when false.
  final bool metric;
  final bool notifications;

  /// Forces reduced motion on top of the system setting.
  final bool reduceMotion;
  final bool onboarded;

  AppSettings copyWith({
    AppThemeMode? themeMode,
    Currency? currency,
    bool? metric,
    bool? notifications,
    bool? reduceMotion,
    bool? onboarded,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        currency: currency ?? this.currency,
        metric: metric ?? this.metric,
        notifications: notifications ?? this.notifications,
        reduceMotion: reduceMotion ?? this.reduceMotion,
        onboarded: onboarded ?? this.onboarded,
      );

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.name,
        'currency': currency.name,
        'metric': metric,
        'notifications': notifications,
        'reduceMotion': reduceMotion,
        'onboarded': onboarded,
      };
}
