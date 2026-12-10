import 'package:disaster_evacuation_app/app/app_state.dart';
import 'package:disaster_evacuation_app/app/constants.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/core/location/location_service.dart';
import 'package:disaster_evacuation_app/core/network/network_service.dart';
import 'package:disaster_evacuation_app/core/voice/voice_service.dart';
import 'package:disaster_evacuation_app/features/alerts/weather_data.dart';
import 'package:disaster_evacuation_app/features/places/shelter_list_screen.dart';
import 'package:disaster_evacuation_app/features/routing/evacuation_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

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
                    color: Colors.white.withValues(alpha: 0.1),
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
                        color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.1),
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
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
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
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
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
      color: Colors.white.withValues(alpha: 0.1),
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
        boxShadow: [BoxShadow(color: Colors.red.shade900.withValues(alpha: 0.5), blurRadius: 20, spreadRadius: 5)],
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
