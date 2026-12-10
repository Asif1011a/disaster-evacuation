import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:disaster_evacuation_app/app/constants.dart';
import 'package:disaster_evacuation_app/features/alerts/weather_data.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

class NetworkService extends ChangeNotifier {
  bool _isOnline = true;

  bool get isOnline => _isOnline;

  NetworkService() {
    _checkConnectivity();
  }

  Future<void> _checkConnectivity() async {
    try {
      final result = await Connectivity().checkConnectivity();
      _isOnline = !result.contains(ConnectivityResult.none);
      notifyListeners();
    } catch (e) {
      _isOnline = false;
      notifyListeners();
    }
  }

  Future<WeatherData?> getWeather(double lat, double lon) async {
    if (!_isOnline) return null;

    try {
      final url = '${AppConstants.weatherApiUrl}?lat=$lat&lon=$lon&appid=${AppConstants.weatherApiKey}';
      final response = await http.get(Uri.parse(url)).timeout(Duration(seconds: 5));
      
      if (response.statusCode == 200) {
        return WeatherData.fromJson(jsonDecode(response.body));
      }
    } catch (e) {
      print('Weather error: $e');
    }
    return null;
  }
}
