import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/features/weather/weather_service.dart';
import 'package:material_ui/material_ui.dart';

enum RiskLevel {
  low('Low', Tone.green),
  medium('Medium', Tone.amber),
  high('High', Tone.red);

  const RiskLevel(this.label, this.tone);
  final String label;
  final Tone tone;
}

/// One thing in today's forecast that could hurt someone, with how serious it looks.
typedef Risk = ({String name, IconData icon, String value, RiskLevel level, String advice});

/// A simple reading of the next 24 hours. This is SafeEvac's own estimate and never replaces an
/// official warning.
List<Risk> risksToday(Weather w, DateTime now) {
  final rain = w.rain24(now), gust = w.gust24(now);
  final heat = w.days.isEmpty ? w.feels : w.days.first.feels;
  RiskLevel level(double value, double medium, double high) =>
      value >= high ? RiskLevel.high : value >= medium ? RiskLevel.medium : RiskLevel.low;
  String advice(RiskLevel l, String low, String medium, String high) =>
      switch (l) { RiskLevel.low => low, RiskLevel.medium => medium, RiskLevel.high => high };
  final rainLevel = level(rain, 15.6, 64.5), windLevel = level(gust, 40, 62), heatLevel = level(heat, 38, 43);
  return [
    (
      name: 'Rain',
      icon: Icons.water_drop_rounded,
      value: '${rain.toStringAsFixed(rain < 10 ? 1 : 0)} mm',
      level: rainLevel,
      advice: advice(
        rainLevel,
        'No heavy rain expected.',
        'Roads may hold water. Avoid subways.',
        'Streets can flood. Know your way to higher ground.',
      ),
    ),
    (
      name: 'Wind',
      icon: Icons.air_rounded,
      value: '${gust.round()} km/h',
      level: windLevel,
      advice: advice(
        windLevel,
        'Gusts are normal.',
        'Tie down loose sheets and pots.',
        'Branches and wires can fall. Stay inside.',
      ),
    ),
    (
      name: 'Heat',
      icon: Icons.thermostat_rounded,
      value: '${heat.round()}°C',
      level: heatLevel,
      advice: advice(
        heatLevel,
        'Comfortable for most people.',
        'Drink water often and rest in the shade.',
        'Dangerous heat. Stay indoors from 11 am to 3 pm.',
      ),
    ),
    if (w.airQuality case final aqi?)
      (
        name: 'Air',
        icon: Icons.blur_on_rounded,
        value: 'AQI $aqi',
        level: level(aqi.toDouble(), 101, 201),
        advice: advice(
          level(aqi.toDouble(), 101, 201),
          'Fine for most people.',
          'Children, older people and asthma patients should go easy outdoors.',
          'Unhealthy for everyone. Wear a mask outside.',
        ),
      ),
    if (w.waves case final waves?)
      (
        name: 'Sea',
        icon: Icons.waves_rounded,
        value: '${waves.toStringAsFixed(1)} m',
        level: level(waves, 2, 3.5),
        advice: advice(
          level(waves, 2, 3.5),
          'Waves are low.',
          'Rough sea. Swimmers should stay out.',
          'Dangerous sea. Keep away from the shore.',
        ),
      ),
  ];
}

RiskLevel overall(List<Risk> risks) =>
    risks.map((r) => r.level).fold(RiskLevel.low, (a, b) => b.index > a.index ? b : a);

/// An icon and words for the sky, from its weather code.
(IconData, String) sky(int code) => switch (code) {
  0 => (Icons.wb_sunny_rounded, 'Clear'),
  1 || 2 => (Icons.wb_cloudy_rounded, 'Partly cloudy'),
  3 => (Icons.cloud_rounded, 'Cloudy'),
  45 || 48 => (Icons.foggy, 'Foggy'),
  >= 51 && <= 57 => (Icons.grain_rounded, 'Drizzle'),
  >= 61 && <= 67 || >= 80 && <= 82 => (Icons.water_drop_rounded, 'Rain'),
  >= 71 && <= 77 || 85 || 86 => (Icons.ac_unit_rounded, 'Snow'),
  >= 95 => (Icons.thunderstorm_rounded, 'Thunderstorm'),
  _ => (Icons.cloud_rounded, 'Cloudy'),
};

Color skyColour(int code) => switch (code) {
  0 || 1 || 2 => const Color(0xFFF5A524),
  >= 95 => const Color(0xFF7C5CDB),
  >= 51 => const Color(0xFF3B82F6),
  _ => const Color(0xFF8291A7),
};
