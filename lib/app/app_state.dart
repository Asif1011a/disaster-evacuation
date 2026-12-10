import 'package:disaster_evacuation_app/core/database/app_database.dart';
import 'package:disaster_evacuation_app/features/alerts/weather_data.dart';
import 'package:disaster_evacuation_app/features/places/shelter.dart';
import 'package:material_ui/material_ui.dart';

class AppState extends ChangeNotifier {
  String? _selectedDisaster;
  List<Shelter> _shelters = [];
  WeatherData? _weather;

  String? get selectedDisaster => _selectedDisaster;
  List<Shelter> get shelters => _shelters;
  WeatherData? get weather => _weather;

  void setDisaster(String type) {
    _selectedDisaster = type;
    notifyListeners();
  }

  Future<void> loadShelters() async {
    _shelters = await AppDatabase.instance.getAllShelters();
    notifyListeners();
  }

  void setWeather(WeatherData? weather) {
    _weather = weather;
    notifyListeners();
  }
}
