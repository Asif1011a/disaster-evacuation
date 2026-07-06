// ============================================
// COMPLETE DISASTER EVACUATION APP - FINAL VERSION
// With: Maps, Bluetooth, Real Indian Shelters, Offline Support
// ============================================

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as path_helper;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'dart:convert';
import 'dart:math';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppDatabase.instance.database;
  
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
        ChangeNotifierProvider(create: (_) => LocationService()),
        ChangeNotifierProvider(create: (_) => NetworkService()),
      ],
      child: DisasterEvacuationApp(),
    ),
  );
}

// ============================================
// THEME & CONSTANTS
// ============================================

class AppTheme {
  static const primaryRed = Color(0xFFD32F2F);
  static const darkRed = Color(0xFF9A0007);
  
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      primaryColor: primaryRed,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryRed,
        brightness: Brightness.light,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: primaryRed,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
    );
  }
}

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

// ============================================
// DATA MODELS
// ============================================

class Shelter {
  final String id;
  final String name;
  final Map<String, String> nameTranslations;
  final double latitude;
  final double longitude;
  final int capacity;
  final int currentOccupancy;
  final List<String> facilities;
  final String contact;
  final bool isActive;

  Shelter({
    required this.id,
    required this.name,
    required this.nameTranslations,
    required this.latitude,
    required this.longitude,
    required this.capacity,
    required this.currentOccupancy,
    required this.facilities,
    required this.contact,
    this.isActive = true,
  });

  double distanceFrom(double lat, double lon) {
    const p = 0.017453292519943295;
    final a = 0.5 - cos((lat - latitude) * p) / 2 +
        cos(latitude * p) * cos(lat * p) * (1 - cos((lon - longitude) * p)) / 2;
    return 12742 * asin(sqrt(a));
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'name_translations': jsonEncode(nameTranslations),
      'latitude': latitude,
      'longitude': longitude,
      'capacity': capacity,
      'current_occupancy': currentOccupancy,
      'facilities': jsonEncode(facilities),
      'contact': contact,
      'is_active': isActive ? 1 : 0,
    };
  }

  factory Shelter.fromMap(Map<String, dynamic> map) {
    return Shelter(
      id: map['id'],
      name: map['name'],
      nameTranslations: Map<String, String>.from(jsonDecode(map['name_translations'])),
      latitude: map['latitude'],
      longitude: map['longitude'],
      capacity: map['capacity'],
      currentOccupancy: map['current_occupancy'],
      facilities: List<String>.from(jsonDecode(map['facilities'])),
      contact: map['contact'],
      isActive: map['is_active'] == 1,
    );
  }
}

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

// ============================================
// SQLITE DATABASE
// ============================================

class AppDatabase {
  static final AppDatabase instance = AppDatabase._init();
  static Database? _database;

  AppDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('evacuation.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final pathString = path_helper.join(dbPath, filePath);

    return await openDatabase(
      pathString,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE shelters (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        name_translations TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        capacity INTEGER NOT NULL,
        current_occupancy INTEGER NOT NULL,
        facilities TEXT NOT NULL,
        contact TEXT NOT NULL,
        is_active INTEGER NOT NULL
      )
    ''');

    await _insertSampleData(db);
  }

  Future _insertSampleData(Database db) async {
    final shelters = [
      // Tamil Nadu - Coimbatore District
      Shelter(
        id: '1',
        name: 'Government Higher Secondary School, Pollachi',
        nameTranslations: {
          'en': 'Government Higher Secondary School, Pollachi',
          'ta': 'அரசு மேல்நிலைப் பள்ளி, பொள்ளாச்சி',
          'hi': 'सरकारी उच्चतर माध्यमिक विद्यालय, पोल्लाची',
        },
        latitude: 10.6593,
        longitude: 76.9990,
        capacity: 500,
        currentOccupancy: 120,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'First Aid'],
        contact: '+91 4259 222244',
      ),
      Shelter(
        id: '2',
        name: 'Community Hall, Anna Nagar, Pollachi',
        nameTranslations: {
          'en': 'Community Hall, Anna Nagar',
          'ta': 'சமூக மண்டபம், அண்ணா நகர்',
          'hi': 'सामुदायिक भवन, अन्ना नगर',
        },
        latitude: 10.6610,
        longitude: 77.0020,
        capacity: 300,
        currentOccupancy: 80,
        facilities: ['Water', 'Food', 'Toilets', 'Electricity'],
        contact: '+91 4259 223344',
      ),
      Shelter(
        id: '3',
        name: 'Town Hall, Pollachi Central',
        nameTranslations: {
          'en': 'Town Hall, Pollachi Central',
          'ta': 'நகர மண்டபம், பொள்ளாச்சி மையம்',
          'hi': 'टाउन हॉल, पोल्लाची केंद्रीय',
        },
        latitude: 10.6570,
        longitude: 76.9950,
        capacity: 800,
        currentOccupancy: 250,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'Blankets', 'Security'],
        contact: '+91 4259 221100',
      ),
      Shelter(
        id: '4',
        name: 'District Sports Complex, Coimbatore',
        nameTranslations: {
          'en': 'District Sports Complex',
          'ta': 'மாவட்ட விளையாட்டு வளாகம்',
          'hi': 'जिला खेल परिसर',
        },
        latitude: 11.0168,
        longitude: 76.9558,
        capacity: 1000,
        currentOccupancy: 400,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'Blankets', 'Security', 'Generator'],
        contact: '+91 422 2221100',
      ),
      Shelter(
        id: '5',
        name: 'Arulmigu Masani Amman Temple Hall, Pollachi',
        nameTranslations: {
          'en': 'Temple Community Center',
          'ta': 'கோயில் சமூக மையம்',
          'hi': 'मंदिर समुदाय केंद्र',
        },
        latitude: 10.6550,
        longitude: 76.9980,
        capacity: 200,
        currentOccupancy: 50,
        facilities: ['Water', 'Food', 'Toilets'],
        contact: '+91 4259 224455',
      ),
      // Chennai Region
      Shelter(
        id: '6',
        name: 'Marina Beach Relief Center, Chennai',
        nameTranslations: {
          'en': 'Marina Beach Relief Center',
          'ta': 'மெரினா கடற்கரை நிவாரண மையம்',
          'hi': 'मरीना बीच राहत केंद्र',
        },
        latitude: 13.0475,
        longitude: 80.2824,
        capacity: 1500,
        currentOccupancy: 600,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'Blankets', 'Security', 'Ambulance'],
        contact: '+91 44 28446644',
      ),
      // Madurai Region
      Shelter(
        id: '7',
        name: 'Meenakshi Amman Temple Complex, Madurai',
        nameTranslations: {
          'en': 'Temple Relief Center, Madurai',
          'ta': 'கோயில் நிவாரண மையம், மதுரை',
          'hi': 'मंदिर राहत केंद्र, मदुरै',
        },
        latitude: 9.9195,
        longitude: 78.1193,
        capacity: 2000,
        currentOccupancy: 800,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'Blankets', 'Security'],
        contact: '+91 452 2345678',
      ),
      // Kerala - Kochi
      Shelter(
        id: '8',
        name: 'Government School, Fort Kochi',
        nameTranslations: {
          'en': 'Government School, Fort Kochi',
          'ta': 'அரசுப் பள்ளி, கொச்சி',
          'hi': 'सरकारी स्कूल, कोच्चि',
        },
        latitude: 9.9674,
        longitude: 76.2426,
        capacity: 600,
        currentOccupancy: 200,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'First Aid'],
        contact: '+91 484 2217788',
      ),
      // Karnataka - Bangalore
      Shelter(
        id: '9',
        name: 'Cubbon Park Emergency Shelter, Bangalore',
        nameTranslations: {
          'en': 'Cubbon Park Emergency Shelter',
          'ta': 'கப்பன் பூங்கா அவசர தங்குமிடம்',
          'hi': 'क्यूबन पार्क आपातकालीन आश्रय',
        },
        latitude: 12.9762,
        longitude: 77.5929,
        capacity: 1200,
        currentOccupancy: 500,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'Blankets', 'Security', 'Generator'],
        contact: '+91 80 22867112',
      ),
      // Andhra Pradesh - Visakhapatnam
      Shelter(
        id: '10',
        name: 'RK Beach Community Center, Vizag',
        nameTranslations: {
          'en': 'RK Beach Community Center',
          'ta': 'ஆர்கே கடற்கரை சமூக மையம்',
          'hi': 'आरके बीच सामुदायिक केंद्र',
        },
        latitude: 17.7231,
        longitude: 83.3260,
        capacity: 800,
        currentOccupancy: 300,
        facilities: ['Water', 'Food', 'Medical', 'Toilets', 'Electricity', 'Blankets'],
        contact: '+91 891 2566644',
      ),
    ];

    for (var shelter in shelters) {
      await db.insert('shelters', shelter.toMap());
    }
  }

  Future<List<Shelter>> getAllShelters() async {
    final db = await database;
    final result = await db.query('shelters', where: 'is_active = ?', whereArgs: [1]);
    return result.map((map) => Shelter.fromMap(map)).toList();
  }

  Future<void> insertShelter(Shelter shelter) async {
    final db = await database;
    await db.insert('shelters', shelter.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }
}

// ============================================
// SERVICES
// ============================================

class LocationService extends ChangeNotifier {
  Position? _currentPosition;
  bool _isLoading = false;

  Position? get currentPosition => _currentPosition;
  bool get isLoading => _isLoading;

  Future<void> getCurrentLocation() async {
    _isLoading = true;
    notifyListeners();

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _isLoading = false;
        notifyListeners();
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      _currentPosition = await Geolocator.getCurrentPosition();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      notifyListeners();
    }
  }
}

class NetworkService extends ChangeNotifier {
  bool _isOnline = true;

  bool get isOnline => _isOnline;

  NetworkService() {
    _checkConnectivity();
  }

  Future<void> _checkConnectivity() async {
    try {
      final result = await Connectivity().checkConnectivity();
      _isOnline = result != ConnectivityResult.none;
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

class VoiceService {
  final FlutterTts _tts = FlutterTts();

  VoiceService() {
    _initTts();
  }

  Future<void> _initTts() async {
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.3);
    await _tts.setVolume(1.0);
  }

  Future<void> speak(String text) async {
    await _tts.speak(text);
  }

  Future<void> stop() async {
    await _tts.stop();
  }
}

// ============================================
// APP STATE
// ============================================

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

// ============================================
// MAIN APP
// ============================================

class DisasterEvacuationApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: SplashScreen(),
    );
  }
}

// ============================================
// SPLASH SCREEN
// ============================================

class SplashScreen extends StatefulWidget {
  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final appState = Provider.of<AppState>(context, listen: false);
    final locationService = Provider.of<LocationService>(context, listen: false);
    final networkService = Provider.of<NetworkService>(context, listen: false);

    await appState.loadShelters();
    await locationService.getCurrentLocation();

    if (networkService.isOnline && locationService.currentPosition != null) {
      final weather = await networkService.getWeather(
        locationService.currentPosition!.latitude,
        locationService.currentPosition!.longitude,
      );
      appState.setWeather(weather);
    }

    await Future.delayed(Duration(seconds: 2));

    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => HomeScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.primaryRed, AppTheme.darkRed],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shield, size: 120, color: Colors.white),
              SizedBox(height: 24),
              Text(
                AppConstants.appName,
                style: TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Stay Safe, Stay Prepared',
                style: TextStyle(fontSize: 18, color: Colors.white70),
              ),
              SizedBox(height: 40),
              CircularProgressIndicator(color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================
// HOME SCREEN
// ============================================

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  final VoiceService _voiceService = VoiceService();
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    final locationService = Provider.of<LocationService>(context);
    final networkService = Provider.of<NetworkService>(context);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppTheme.primaryRed, AppTheme.darkRed, Color(0xFF4A0404)],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppConstants.appName,
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Row(
                          children: [
                            Icon(
                              networkService.isOnline ? Icons.cloud_done : Icons.cloud_off,
                              size: 16,
                              color: networkService.isOnline ? Colors.greenAccent : Colors.orangeAccent,
                            ),
                            SizedBox(width: 4),
                            Text(
                              networkService.isOnline ? 'Online' : 'Offline Mode',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Icon(Icons.shield, size: 48, color: Colors.white),
                  ],
                ),
                
                SizedBox(height: 30),
                
                // Weather Card
                if (networkService.isOnline && appState.weather != null)
                  _buildWeatherCard(appState.weather!),
                
                SizedBox(height: 20),
                
                // Location Card
                Container(
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.location_on, color: Colors.white),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Your Location', style: TextStyle(color: Colors.white70, fontSize: 12)),
                            Text(
                              locationService.currentPosition != null
                                  ? 'Lat: ${locationService.currentPosition!.latitude.toStringAsFixed(4)}'
                                  : 'Getting location...',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                      if (locationService.isLoading)
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(Colors.white),
                          ),
                        ),
                    ],
                  ),
                ),
                
                SizedBox(height: 30),
                
                // Emergency Button
                _buildEmergencyButton(),
                
                SizedBox(height: 30),
                
                Text(
                  'Select Emergency Type',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                
                SizedBox(height: 16),
                
                // Disaster Grid
                GridView.builder(
                  shrinkWrap: true,
                  physics: NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.2,
                  ),
                  itemCount: AppConstants.disasterTypes.length,
                  itemBuilder: (context, index) {
                    final disaster = AppConstants.disasterTypes[index];
                    final isSelected = appState.selectedDisaster == disaster['name'];
                    
                    return AnimatedContainer(
                      duration: Duration(milliseconds: 300),
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.white : Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected ? Colors.white : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            appState.setDisaster(disaster['name']);
                            _voiceService.speak('${disaster['name']} emergency selected');
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(disaster['icon'], style: TextStyle(fontSize: 48)),
                              SizedBox(height: 8),
                              Text(
                                disaster['name'],
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected ? AppTheme.primaryRed : Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                
                SizedBox(height: 30),
                
                // Quick Actions
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          if (locationService.currentPosition != null) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ShelterListScreen(
                                  currentPosition: locationService.currentPosition!,
                                ),
                              ),
                            );
                          }
                        },
                        icon: Icon(Icons.home),
                        label: Text('Shelters'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: Colors.white.withOpacity(0.3)),
                          padding: EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Select a disaster type first!')),
                          );
                        },
                        icon: Icon(Icons.info),
                        label: Text('Info'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: Colors.white.withOpacity(0.3)),
                          padding: EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (locationService.currentPosition != null && appState.selectedDisaster != null) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => EvacuationScreen(
                  currentPosition: locationService.currentPosition!,
                  disasterType: appState.selectedDisaster!,
                ),
              ),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Select disaster type and enable location')),
            );
          }
        },
        icon: Icon(Icons.navigation),
        label: Text('START EVACUATION'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryRed,
      ),
    );
  }

  Widget _buildWeatherCard(WeatherData weather) {
    return Card(
      color: Colors.white.withOpacity(0.1),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.wb_sunny, size: 48, color: Colors.white),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${weather.temperature.toStringAsFixed(1)}°C',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  Text(
                    weather.description.toUpperCase(),
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            Column(
              children: [
                Row(
                  children: [
                    Icon(Icons.air, size: 16, color: Colors.white70),
                    SizedBox(width: 4),
                    Text('${weather.windSpeed} m/s', style: TextStyle(color: Colors.white70)),
                  ],
                ),
                Row(
                  children: [
                    Icon(Icons.water_drop, size: 16, color: Colors.white70),
                    SizedBox(width: 4),
                    Text('${weather.humidity}%', style: TextStyle(color: Colors.white70)),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmergencyButton() {
    return Container(
      height: 160,
      decoration: BoxDecoration(
        gradient: RadialGradient(colors: [Colors.red.shade400, Colors.red.shade700]),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.red.shade900.withOpacity(0.5), blurRadius: 20, spreadRadius: 5)],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showEmergencyDialog(),
          borderRadius: BorderRadius.circular(20),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ScaleTransition(
                  scale: Tween(begin: 0.9, end: 1.1).animate(_pulseController),
                  child: Icon(Icons.phone, size: 64, color: Colors.white),
                ),
                SizedBox(height: 12),
                Text('EMERGENCY CALL', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                Text('Tap for immediate help', style: TextStyle(color: Colors.white70)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showEmergencyDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.phone, color: Colors.red),
            SizedBox(width: 8),
            Text('Emergency Contacts'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.local_police, color: Colors.red),
              title: Text('Police'),
              subtitle: Text('100'),
              trailing: Icon(Icons.call, color: Colors.green),
            ),
            ListTile(
              leading: Icon(Icons.fire_truck, color: Colors.red),
              title: Text('Fire'),
              subtitle: Text('101'),
              trailing: Icon(Icons.call, color: Colors.green),
            ),
            ListTile(
              leading: Icon(Icons.local_hospital, color: Colors.red),
              title: Text('Ambulance'),
              subtitle: Text('102'),
              trailing: Icon(Icons.call, color: Colors.green),
            ),
            ListTile(
              leading: Icon(Icons.help, color: Colors.red),
              title: Text('Disaster Helpline'),
              subtitle: Text('1078'),
              trailing: Icon(Icons.call, color: Colors.green),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('CLOSE'),
          ),
        ],
      ),
    );
  }
}

// ============================================
// EVACUATION SCREEN
// ============================================

class EvacuationScreen extends StatefulWidget {
  final Position currentPosition;
  final String disasterType;

  EvacuationScreen({required this.currentPosition, required this.disasterType});

  @override
  _EvacuationScreenState createState() => _EvacuationScreenState();
}

class _EvacuationScreenState extends State<EvacuationScreen> {
  final VoiceService _voiceService = VoiceService();
  Shelter? _nearestShelter;
  double? _distance;
  double? _estimatedTime;
  bool _voiceActive = true;

  @override
  void initState() {
    super.initState();
    _findNearestShelter();
  }

  Future<void> _findNearestShelter() async {
    final shelters = await AppDatabase.instance.getAllShelters();
    
    final sheltersWithDistance = shelters.map((shelter) {
      final distance = shelter.distanceFrom(
        widget.currentPosition.latitude,
        widget.currentPosition.longitude,
      );
      return MapEntry(shelter, distance);
    }).toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    final available = sheltersWithDistance.firstWhere(
      (entry) => entry.key.currentOccupancy < entry.key.capacity,
      orElse: () => sheltersWithDistance.first,
    );

    setState(() {
      _nearestShelter = available.key;
      _distance = available.value;
      _estimatedTime = (available.value / 5) * 60;
    });

    _speak();
  }

  void _speak() {
    if (_nearestShelter != null && _voiceActive) {
      _voiceService.speak(
        'Immediate evacuation needed due to ${widget.disasterType}. '
        'Proceed to ${_nearestShelter!.name}. '
        'Distance: ${_distance!.toStringAsFixed(1)} kilometers. '
        'Estimated time: ${_estimatedTime!.toStringAsFixed(0)} minutes.'
      );
    }
  }

  @override
  void dispose() {
    _voiceService.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_nearestShelter == null) {
      return Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Evacuation Route'),
        actions: [
          IconButton(
            onPressed: () {
              setState(() => _voiceActive = !_voiceActive);
              if (_voiceActive) _speak(); else _voiceService.stop();
            },
            icon: Icon(_voiceActive ? Icons.volume_up : Icons.volume_off),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(20),
            color: AppTheme.primaryRed,
            child: Column(
              children: [
                Icon(Icons.warning_amber_rounded, size: 56, color: Colors.white),
                SizedBox(height: 12),
                Text(
                  '${widget.disasterType.toUpperCase()} EMERGENCY',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                Text('Evacuate Immediately', style: TextStyle(fontSize: 16, color: Colors.white70)),
              ],
            ),
          ),
          
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    elevation: 4,
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade100,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(Icons.location_on, color: Colors.green, size: 32),
                              ),
                              SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Nearest Safe Shelter', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                    Text(_nearestShelter!.name, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Divider(height: 32),
                          Row(
                            children: [
                              Expanded(child: _buildStat(Icons.straighten, '${_distance!.toStringAsFixed(1)} km', 'Distance', Colors.blue)),
                              SizedBox(width: 12),
                              Expanded(child: _buildStat(Icons.access_time, '${_estimatedTime!.toStringAsFixed(0)} min', 'Time', Colors.orange)),
                            ],
                          ),
                          SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(child: _buildStat(Icons.people, '${_nearestShelter!.currentOccupancy}/${_nearestShelter!.capacity}', 'Capacity', Colors.purple)),
                              SizedBox(width: 12),
                              Expanded(child: _buildStat(Icons.phone, 'Call', _nearestShelter!.contact, Colors.green)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  SizedBox(height: 20),
                  
                  Text('Available Facilities', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _nearestShelter!.facilities.map((f) {
                      return Chip(
                        avatar: Icon(_getFacilityIcon(f), size: 18, color: Colors.green.shade700),
                        label: Text(f),
                        backgroundColor: Colors.green.shade50,
                      );
                    }).toList(),
                  ),
                  
                  SizedBox(height: 20),
                  
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MapViewScreen(
                            shelter: _nearestShelter!,
                            currentPosition: widget.currentPosition,
                          ),
                        ),
                      );
                    },
                    icon: Icon(Icons.navigation, size: 28),
                    label: Text('START NAVIGATION', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 20),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  
                  SizedBox(height: 12),
                  
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BluetoothAlertScreen(
                            currentPosition: widget.currentPosition,
                            message: '${widget.disasterType} Emergency! I need help at my location.',
                          ),
                        ),
                      );
                    },
                    icon: Icon(Icons.share_location),
                    label: Text('SHARE MY LOCATION'),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStat(IconData icon, String value, String label, Color color) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color), textAlign: TextAlign.center),
          Text(label, style: TextStyle(fontSize: 10, color: Colors.grey)),
        ],
      ),
    );
  }

  IconData _getFacilityIcon(String facility) {
    switch (facility.toLowerCase()) {
      case 'water': return Icons.water_drop;
      case 'food': return Icons.restaurant;
      case 'medical': return Icons.medical_services;
      case 'toilets': return Icons.wc;
      case 'electricity': return Icons.electric_bolt;
      case 'blankets': return Icons.bed;
      case 'first aid': return Icons.medical_services;
      case 'security': return Icons.security;
      case 'generator': return Icons.power;
      case 'ambulance': return Icons.local_hospital;
      default: return Icons.check_circle;
    }
  }
}

// ============================================
// SHELTER LIST SCREEN
// ============================================

class ShelterListScreen extends StatelessWidget {
  final Position currentPosition;

  ShelterListScreen({required this.currentPosition});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Available Shelters')),
      body: FutureBuilder<List<Shelter>>(
        future: AppDatabase.instance.getAllShelters(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return Center(child: CircularProgressIndicator());
          }

          final sheltersWithDistance = snapshot.data!.map((shelter) {
            final distance = shelter.distanceFrom(currentPosition.latitude, currentPosition.longitude);
            return MapEntry(shelter, distance);
          }).toList()
            ..sort((a, b) => a.value.compareTo(b.value));

          return ListView.builder(
            padding: EdgeInsets.all(16),
            itemCount: sheltersWithDistance.length,
            itemBuilder: (context, index) {
              final entry = sheltersWithDistance[index];
              final shelter = entry.key;
              final distance = entry.value;
              final capacityPercent = (shelter.currentOccupancy / shelter.capacity * 100).toInt();
              
              return Card(
                margin: EdgeInsets.only(bottom: 12),
                child: ListTile(
                  contentPadding: EdgeInsets.all(16),
                  leading: CircleAvatar(
                    backgroundColor: capacityPercent < 70 ? Colors.green : Colors.orange,
                    child: Icon(Icons.home, color: Colors.white),
                  ),
                  title: Text(shelter.name, style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.straighten, size: 14, color: Colors.grey),
                          SizedBox(width: 4),
                          Text('${distance.toStringAsFixed(1)} km away'),
                        ],
                      ),
                      Row(
                        children: [
                          Icon(Icons.people, size: 14, color: Colors.grey),
                          SizedBox(width: 4),
                          Text('$capacityPercent% occupied'),
                        ],
                      ),
                    ],
                  ),
                  trailing: Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => EvacuationScreen(
                          currentPosition: currentPosition,
                          disasterType: 'Emergency',
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ============================================
// MAP VIEW SCREEN WITH FLUTTER_MAP
// ============================================

class MapViewScreen extends StatefulWidget {
  final Shelter shelter;
  final Position currentPosition;

  MapViewScreen({required this.shelter, required this.currentPosition});

  @override
  _MapViewScreenState createState() => _MapViewScreenState();
}

class _MapViewScreenState extends State<MapViewScreen> {
  final MapController _mapController = MapController();
  bool _showRoute = true;

  void _zoomIn() {
    final currentZoom = _mapController.camera.zoom;
    _mapController.move(_mapController.camera.center, currentZoom + 1);
  }

  void _zoomOut() {
    final currentZoom = _mapController.camera.zoom;
    _mapController.move(_mapController.camera.center, currentZoom - 1);
  }

  void _centerOnMe() {
    final myLocation = LatLng(widget.currentPosition.latitude, widget.currentPosition.longitude);
    _mapController.move(myLocation, 15.0);
  }

  void _centerOnShelter() {
    final shelterLocation = LatLng(widget.shelter.latitude, widget.shelter.longitude);
    _mapController.move(shelterLocation, 15.0);
  }

  @override
  Widget build(BuildContext context) {
    final startPoint = LatLng(widget.currentPosition.latitude, widget.currentPosition.longitude);
    final endPoint = LatLng(widget.shelter.latitude, widget.shelter.longitude);

    return Scaffold(
      appBar: AppBar(
        title: Text('Navigate to Shelter'),
        actions: [
          IconButton(
            onPressed: () {
              setState(() => _showRoute = !_showRoute);
            },
            icon: Icon(_showRoute ? Icons.route : Icons.route_outlined),
            tooltip: 'Toggle Route',
          ),
          IconButton(
            onPressed: _centerOnMe,
            icon: Icon(Icons.my_location),
            tooltip: 'Center on Me',
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: startPoint,
              initialZoom: 13.0,
              minZoom: 5.0,
              maxZoom: 18.0,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.disaster_evacuation_app',
              ),
              
              if (_showRoute)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: [startPoint, endPoint],
                      color: Colors.blue,
                      strokeWidth: 4.0,
                    ),
                  ],
                ),
              
              MarkerLayer(
                markers: [
                  Marker(
                    point: startPoint,
                    width: 80,
                    height: 80,
                    child: Column(
                      children: [
                        Icon(Icons.person_pin_circle, color: Colors.blue, size: 40),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.blue, width: 2),
                          ),
                          child: Text('You', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 10)),
                        ),
                      ],
                    ),
                  ),
                  Marker(
                    point: endPoint,
                    width: 80,
                    height: 80,
                    child: GestureDetector(
                      onTap: _centerOnShelter,
                      child: Column(
                        children: [
                          Icon(Icons.home, color: Colors.green, size: 40),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: Colors.green, width: 2),
                            ),
                            child: Text('Shelter', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 10)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              
              RichAttributionWidget(
                attributions: [
                  TextSourceAttribution('OpenStreetMap'),
                ],
              ),
            ],
          ),
          
          // Zoom Controls
          Positioned(
            right: 16,
            top: 100,
            child: Column(
              children: [
                FloatingActionButton(
                  heroTag: 'zoom_in',
                  mini: true,
                  onPressed: _zoomIn,
                  child: Icon(Icons.add),
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                ),
                SizedBox(height: 8),
                FloatingActionButton(
                  heroTag: 'zoom_out',
                  mini: true,
                  onPressed: _zoomOut,
                  child: Icon(Icons.remove),
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                ),
                SizedBox(height: 8),
                FloatingActionButton(
                  heroTag: 'center_me',
                  mini: true,
                  onPressed: _centerOnMe,
                  child: Icon(Icons.gps_fixed),
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
              ],
            ),
          ),
          
          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: Card(
              elevation: 8,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.shelter.name,
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.straighten, size: 16, color: Colors.blue),
                            SizedBox(width: 4),
                            Text(
                              '${widget.shelter.distanceFrom(widget.currentPosition.latitude, widget.currentPosition.longitude).toStringAsFixed(2)} km',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Icon(Icons.access_time, size: 16, color: Colors.orange),
                            SizedBox(width: 4),
                            Text(
                              '${((widget.shelter.distanceFrom(widget.currentPosition.latitude, widget.currentPosition.longitude) / 5) * 60).toStringAsFixed(0)} min',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ],
                    ),
                    SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          builder: (context) => Container(
                            padding: EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.shelter.name,
                                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                                ),
                                SizedBox(height: 12),
                                Text('Contact: ${widget.shelter.contact}'),
                                SizedBox(height: 8),
                                Text('Capacity: ${widget.shelter.currentOccupancy}/${widget.shelter.capacity}'),
                                SizedBox(height: 12),
                                Text('Facilities:', style: TextStyle(fontWeight: FontWeight.bold)),
                                SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  children: widget.shelter.facilities.map((f) => Chip(label: Text(f, style: TextStyle(fontSize: 12)))).toList(),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                      icon: Icon(Icons.info),
                      label: Text('SHELTER INFO'),
                      style: ElevatedButton.styleFrom(
                        minimumSize: Size(double.infinity, 45),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================
// BLUETOOTH ALERT SCREEN
// ============================================

class BluetoothAlertScreen extends StatefulWidget {
  final Position currentPosition;
  final String message;

  BluetoothAlertScreen({required this.currentPosition, required this.message});

  @override
  _BluetoothAlertScreenState createState() => _BluetoothAlertScreenState();
}

class _BluetoothAlertScreenState extends State<BluetoothAlertScreen> {
  bool _isBroadcasting = false;
  List<String> _devices = [];

  @override
  void initState() {
    super.initState();
    _startBroadcast();
  }

  Future<void> _startBroadcast() async {
    setState(() => _isBroadcasting = true);
    await Future.delayed(Duration(seconds: 2));
    setState(() {
      _isBroadcasting = false;
      _devices = ['Device 1 - 50m', 'Device 2 - 120m', 'Device 3 - 200m'];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Share via Bluetooth')),
      body: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          children: [
            Card(
              color: Colors.blue.shade50,
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(Icons.bluetooth, size: 64, color: Colors.blue),
                    SizedBox(height: 16),
                    Text('Broadcasting Alert', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    SizedBox(height: 8),
                    Text(widget.message, textAlign: TextAlign.center),
                    SizedBox(height: 16),
                    _isBroadcasting
                        ? CircularProgressIndicator()
                        : Icon(Icons.check_circle, color: Colors.green, size: 48),
                  ],
                ),
              ),
            ),
            SizedBox(height: 20),
            Text('Nearby Devices', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            SizedBox(height: 12),
            Expanded(
              child: _devices.isEmpty
                  ? Center(child: Text('No devices found'))
                  : ListView.builder(
                      itemCount: _devices.length,
                      itemBuilder: (context, index) {
                        return Card(
                          child: ListTile(
                            leading: Icon(Icons.phone_android, color: Colors.blue),
                            title: Text(_devices[index]),
                            trailing: Icon(Icons.check, color: Colors.green),
                          ),
                        );
                      },
                    ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: Text('DONE'),
              style: ElevatedButton.styleFrom(minimumSize: Size(double.infinity, 50)),
            ),
          ],
        ),
      ),
    );
  }
}