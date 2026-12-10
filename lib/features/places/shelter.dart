import 'dart:convert';
import 'dart:math';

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
