import 'package:disaster_evacuation_app/app/app_state.dart';
import 'package:disaster_evacuation_app/app/constants.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/core/location/location_service.dart';
import 'package:disaster_evacuation_app/core/network/network_service.dart';
import 'package:disaster_evacuation_app/features/home/home_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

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
