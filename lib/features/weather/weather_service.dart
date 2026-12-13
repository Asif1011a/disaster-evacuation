import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/store.dart';
import 'package:http/http.dart' as http;

typedef Hour = ({DateTime time, double rain, double gust});
typedef Day = ({DateTime date, int code, double high, double low, double feels, double rain, double gust});

/// The weather now and for the next 7 days, from Open-Meteo. A forecast, not a warning.
class Weather {
  const Weather({
    required this.checked,
    required this.temperature,
    required this.feels,
    required this.code,
    required this.windSpeed,
    required this.windFrom,
    required this.hours,
    required this.days,
    this.airQuality,
    this.waves,
  });

  /// [air] and [sea] are extra, because they cover fewer places.
  factory Weather.fromJson(Map<String, dynamic> json, DateTime checked, {Object? air, Object? sea}) {
    final now = json['current'] as Map<String, dynamic>;
    List<double> list(String group, String name) => [
      for (final v in (json[group] as Map)[name] as List) (v as num?)?.toDouble() ?? 0,
    ];
    DateTime time(double seconds) => DateTime.fromMillisecondsSinceEpoch(seconds.toInt() * 1000);
    final hourTimes = list('hourly', 'time');
    final rain = list('hourly', 'precipitation'), gusts = list('hourly', 'wind_gusts_10m');
    final dayTimes = list('daily', 'time');
    final codes = list('daily', 'weather_code'), dayRain = list('daily', 'precipitation_sum');
    final highs = list('daily', 'temperature_2m_max'), lows = list('daily', 'temperature_2m_min');
    final feels = list('daily', 'apparent_temperature_max'), dayGusts = list('daily', 'wind_gusts_10m_max');
    return Weather(
      checked: checked,
      temperature: (now['temperature_2m'] as num).toDouble(),
      feels: (now['apparent_temperature'] as num).toDouble(),
      code: (now['weather_code'] as num).toInt(),
      windSpeed: (now['wind_speed_10m'] as num).toDouble(),
      windFrom: (now['wind_direction_10m'] as num).toDouble(),
      hours: [for (var i = 0; i < hourTimes.length; i++) (time: time(hourTimes[i]), rain: rain[i], gust: gusts[i])],
      days: [
        for (var i = 0; i < dayTimes.length; i++)
          (
            date: time(dayTimes[i]),
            code: codes[i].toInt(),
            high: highs[i],
            low: lows[i],
            feels: feels[i],
            rain: dayRain[i],
            gust: dayGusts[i],
          ),
      ],
      airQuality: switch (air) {
        {'current': {'us_aqi': final num value}} => value.round(),
        _ => null,
      },
      waves: switch (sea) {
        {'daily': {'wave_height_max': [final num value, ...]}} => value.toDouble(),
        _ => null,
      },
    );
  }

  final DateTime checked;

  /// Celsius, and what it feels like with the humidity.
  final double temperature, feels;

  /// The World Meteorological Organization's number for the sky.
  final int code;

  /// Kilometres per hour, and the direction the wind comes from in degrees.
  final double windSpeed, windFrom;
  final List<Hour> hours;
  final List<Day> days;

  /// US air quality index, where 0 to 50 is good.
  final int? airQuality;

  /// Today's highest sea waves in metres, when there is sea nearby.
  final double? waves;

  List<Hour> next24(DateTime now) =>
      hours.where((h) => h.time.isAfter(now.subtract(const Duration(hours: 1)))).take(24).toList();

  double rain24(DateTime now) => next24(now).fold(0, (sum, h) => sum + h.rain);
  double gust24(DateTime now) => next24(now).fold(0, (top, h) => max(top, h.gust));

  /// Words for a day's rain, using the India Meteorological Department's limits in millimetres.
  static String rainWord(double mm) => switch (mm) {
    < 2.5 => 'Little or no rain',
    < 15.6 => 'Light rain',
    < 64.5 => 'Moderate rain',
    < 115.6 => 'Heavy rain',
    < 204.5 => 'Very heavy rain',
    _ => 'Extremely heavy rain',
  };
}

class WeatherService {
  WeatherService(this._store, [http.Client? client]) : _client = client ?? http.Client();

  final Store _store;
  final http.Client _client;

  Future<Weather?> saved() async {
    final json = await _store.read('weather');
    if (json is! Map) return null;
    try {
      return Weather.fromJson(
        json['data'] as Map<String, dynamic>,
        DateTime.parse(json['checked'] as String),
        air: json['air'],
        sea: json['sea'],
      );
    } catch (_) {
      return null; // Saved by an older version of the app.
    }
  }

  /// Returns the saved forecast when a new one cannot be downloaded.
  Future<Weather?> refresh(GeoPoint p) async {
    // Two decimals is about 1 km: enough for weather, without giving away an exact position.
    final place = {'latitude': p.lat.toStringAsFixed(2), 'longitude': p.lon.toStringAsFixed(2)};
    const times = {'timezone': 'auto', 'timeformat': 'unixtime'};
    Future<Map<String, dynamic>> get(String host, String path, Map<String, String> query) async {
      final reply = await _client.get(Uri.https(host, path, {...place, ...query})).timeout(const Duration(seconds: 15));
      if (reply.statusCode != 200) throw http.ClientException('Status ${reply.statusCode}');
      return jsonDecode(reply.body) as Map<String, dynamic>;
    }

    Future<Map<String, dynamic>?> extra(String host, String path, Map<String, String> query) async {
      try {
        return await get(host, path, query);
      } on Exception {
        return null;
      }
    }

    try {
      final (main, air, sea) = await (
        get('api.open-meteo.com', '/v1/forecast', {
          'current': 'temperature_2m,apparent_temperature,weather_code,wind_speed_10m,wind_direction_10m',
          'hourly': 'precipitation,wind_gusts_10m',
          'daily':
              'weather_code,temperature_2m_max,temperature_2m_min,apparent_temperature_max,precipitation_sum,wind_gusts_10m_max',
          'forecast_days': '7',
          ...times,
        }),
        extra('air-quality-api.open-meteo.com', '/v1/air-quality', {'current': 'us_aqi'}),
        extra('marine-api.open-meteo.com', '/v1/marine', {'daily': 'wave_height_max', 'forecast_days': '1', ...times}),
      ).wait;
      final now = DateTime.now();
      final weather = Weather.fromJson(main, now, air: air, sea: sea);
      await _store.write('weather', {'checked': now.toIso8601String(), 'data': main, 'air': air, 'sea': sea});
      return weather;
    } catch (_) {
      return saved();
    }
  }
}

/// The newest rain radar picture from RainViewer, as a map tile address. Null when there is none.
Future<String?> latestRadar([http.Client? client]) async {
  try {
    final reply = await (client ?? http.Client())
        .get(Uri.parse('https://api.rainviewer.com/public/weather-maps.json'))
        .timeout(const Duration(seconds: 15));
    if (jsonDecode(reply.body) case {
      'host': final String host,
      'radar': {'past': [..., {'path': final String path}]},
    }) {
      return '$host$path/256/{z}/{x}/{y}/2/1_1.png';
    }
  } on Exception {
    // No internet, or the service changed.
  }
  return null;
}
