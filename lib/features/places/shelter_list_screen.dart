import 'package:disaster_evacuation_app/core/database/app_database.dart';
import 'package:disaster_evacuation_app/features/places/shelter.dart';
import 'package:disaster_evacuation_app/features/routing/evacuation_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';

class ShelterListScreen extends StatelessWidget {
  final Position currentPosition;

  const ShelterListScreen({super.key, required this.currentPosition});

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
