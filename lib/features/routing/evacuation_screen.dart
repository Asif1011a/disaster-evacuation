import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/core/database/app_database.dart';
import 'package:disaster_evacuation_app/core/voice/voice_service.dart';
import 'package:disaster_evacuation_app/features/map/map_view_screen.dart';
import 'package:disaster_evacuation_app/features/places/shelter.dart';
import 'package:disaster_evacuation_app/features/sos/bluetooth_alert_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';

class EvacuationScreen extends StatefulWidget {
  final Position currentPosition;
  final String disasterType;

  const EvacuationScreen({super.key, required this.currentPosition, required this.disasterType});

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
              if (_voiceActive) {
                _speak();
              } else {
                _voiceService.stop();
              }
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
        color: color.withValues(alpha: 0.1),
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
