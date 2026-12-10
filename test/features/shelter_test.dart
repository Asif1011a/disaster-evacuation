import 'package:disaster_evacuation_app/features/places/shelter.dart';
import 'package:flutter_test/flutter_test.dart';

Shelter _shelter({double lat = 10.6593, double lon = 76.9990}) => Shelter(
      id: 't1',
      name: 'Test School',
      nameTranslations: const {'en': 'Test School', 'ta': 'சோதனைப் பள்ளி'},
      latitude: lat,
      longitude: lon,
      capacity: 500,
      currentOccupancy: 120,
      facilities: const ['Water', 'Food'],
      contact: '1077',
    );

void main() {
  group('distanceFrom', () {
    test('is zero at the shelter itself', () {
      expect(_shelter().distanceFrom(10.6593, 76.9990), closeTo(0, 0.001));
    });

    test('one degree of latitude is about 111 km', () {
      expect(_shelter(lat: 11).distanceFrom(10, 76.9990), closeTo(111.2, 0.5));
    });

    test('is the same in both directions', () {
      final there = _shelter(lat: 13.08, lon: 80.27).distanceFrom(11.01, 76.95);
      final back = _shelter(lat: 11.01, lon: 76.95).distanceFrom(13.08, 80.27);
      expect(there, closeTo(back, 0.001));
    });
  });

  test('survives being saved and loaded, including Tamil text', () {
    final loaded = Shelter.fromMap(_shelter().toMap());
    expect(loaded.name, 'Test School');
    expect(loaded.nameTranslations['ta'], 'சோதனைப் பள்ளி');
    expect(loaded.facilities, ['Water', 'Food']);
    expect(loaded.isActive, isTrue);
  });
}
