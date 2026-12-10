import 'package:disaster_evacuation_app/features/alerts/weather_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads a weather reply and converts kelvin to celsius', () {
    final weather = WeatherData.fromJson({
      'main': {'temp': 300.15, 'humidity': 77},
      'weather': [
        {'description': 'light rain'},
      ],
      'wind': {'speed': 4},
    });

    expect(weather.temperature, closeTo(27, 0.001));
    expect(weather.description, 'light rain');
    expect(weather.windSpeed, 4.0);
    expect(weather.humidity, 77);
  });
}
