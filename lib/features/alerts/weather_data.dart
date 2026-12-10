class WeatherData {
  final double temperature;
  final String description;
  final double windSpeed;
  final int humidity;

  WeatherData({
    required this.temperature,
    required this.description,
    required this.windSpeed,
    required this.humidity,
  });

  factory WeatherData.fromJson(Map<String, dynamic> json) {
    return WeatherData(
      temperature: (json['main']['temp'] - 273.15).toDouble(),
      description: json['weather'][0]['description'],
      windSpeed: json['wind']['speed'].toDouble(),
      humidity: json['main']['humidity'],
    );
  }
}
