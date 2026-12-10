import 'package:material_ui/material_ui.dart';

class AppConstants {
  static const String appName = 'SafeEvac';
  static const String weatherApiKey = 'YOUR_API_KEY_HERE';
  static const String weatherApiUrl = 'https://api.openweathermap.org/data/2.5/weather';
  
  static const List<Map<String, dynamic>> disasterTypes = [
    {'name': 'Flood', 'icon': '🌊', 'color': Colors.blue},
    {'name': 'Fire', 'icon': '🔥', 'color': Colors.orange},
    {'name': 'Earthquake', 'icon': '🌍', 'color': Colors.brown},
    {'name': 'Cyclone', 'icon': '🌪️', 'color': Colors.grey},
  ];
}
