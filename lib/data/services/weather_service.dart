import 'dart:convert';

import 'package:http/http.dart' as http;

/// WMO weather code, simplified into the handful of states the UI draws.
enum Sky {
  clear('Clear'),
  partly('Partly cloudy'),
  cloudy('Cloudy'),
  fog('Fog'),
  drizzle('Drizzle'),
  rain('Rain'),
  snow('Snow'),
  storm('Thunderstorms');

  const Sky(this.label);
  final String label;

  static Sky fromCode(int code) => switch (code) {
        0 || 1 => clear,
        2 => partly,
        3 => cloudy,
        45 || 48 => fog,
        51 || 53 || 55 || 56 || 57 => drizzle,
        61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => rain,
        71 || 73 || 75 || 77 || 85 || 86 => snow,
        95 || 96 || 99 => storm,
        _ => cloudy,
      };
}

class WeatherNow {
  const WeatherNow({
    required this.temperature,
    required this.feelsLike,
    required this.sky,
    required this.isDay,
    required this.windKmh,
    required this.humidity,
    required this.localTime,
  });

  final double temperature;
  final double feelsLike;
  final Sky sky;
  final bool isDay;
  final double windKmh;
  final int humidity;

  /// Wall-clock time at the destination when the forecast was made.
  final DateTime localTime;
}

class WeatherDay {
  const WeatherDay({
    required this.date,
    required this.sky,
    required this.high,
    required this.low,
    required this.rainChance,
  });

  final DateTime date;
  final Sky sky;
  final double high;
  final double low;
  final int rainChance;
}

class Forecast {
  const Forecast({required this.now, required this.days, required this.utcOffset});

  final WeatherNow now;
  final List<WeatherDay> days;

  /// Destination offset from UTC, used for the live local clock.
  final Duration utcOffset;
}

/// Live weather from Open-Meteo (free, no API key).
class WeatherService {
  WeatherService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<Forecast> forecast(double lat, double lng) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': lat.toStringAsFixed(4),
      'longitude': lng.toStringAsFixed(4),
      'current': 'temperature_2m,apparent_temperature,weather_code,is_day,'
          'wind_speed_10m,relative_humidity_2m',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min,'
          'precipitation_probability_max',
      'timezone': 'auto',
      'forecast_days': '7',
    });
    final response = await _client.get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw WeatherException('Open-Meteo returned ${response.statusCode}');
    }
    return parse(jsonDecode(response.body) as Map<String, dynamic>);
  }

  static Forecast parse(Map<String, dynamic> json) {
    final current = json['current'] as Map<String, dynamic>;
    final daily = json['daily'] as Map<String, dynamic>;
    List<T> col<T>(String key) => (daily[key] as List).cast<T>();
    final times = col<String>('time');
    final codes = col<num>('weather_code');
    final highs = col<num>('temperature_2m_max');
    final lows = col<num>('temperature_2m_min');
    final rain = (daily['precipitation_probability_max'] as List).map((e) => (e as num?) ?? 0).toList();

    return Forecast(
      utcOffset: Duration(seconds: (json['utc_offset_seconds'] as num?)?.toInt() ?? 0),
      now: WeatherNow(
        temperature: (current['temperature_2m'] as num).toDouble(),
        feelsLike: (current['apparent_temperature'] as num).toDouble(),
        sky: Sky.fromCode((current['weather_code'] as num).toInt()),
        isDay: (current['is_day'] as num? ?? 1) == 1,
        windKmh: (current['wind_speed_10m'] as num? ?? 0).toDouble(),
        humidity: (current['relative_humidity_2m'] as num? ?? 0).toInt(),
        localTime: DateTime.parse(current['time'] as String),
      ),
      days: [
        for (var i = 0; i < times.length; i++)
          WeatherDay(
            date: DateTime.parse(times[i]),
            sky: Sky.fromCode(codes[i].toInt()),
            high: highs[i].toDouble(),
            low: lows[i].toDouble(),
            rainChance: rain[i].toInt(),
          ),
      ],
    );
  }
}

class WeatherException implements Exception {
  WeatherException(this.message);
  final String message;

  @override
  String toString() => message;
}
