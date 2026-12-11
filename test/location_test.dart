import 'dart:io';

import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/store.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/places/places_data.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

const _coimbatore = GeoPoint(11.0168, 76.9558), _chennai = GeoPoint(13.0475, 80.2624);

void main() {
  final places = PlacesData.parse(File('assets/data/places.json.gz').readAsBytesSync());
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('safeevac'));
  tearDown(() async {
    // Positions are saved in the background, so let that finish first.
    await Future<void>.delayed(const Duration(milliseconds: 200));
    folder.deleteSync(recursive: true);
  });

  Future<ProviderContainer> open({GeoPoint? saved, double accuracy = 10, Duration age = Duration.zero}) async {
    final store = Store(folder);
    if (saved != null) {
      await store.write('location', {
        'point': saved.toJson(),
        'accuracy': accuracy,
        'time': DateTime.now().subtract(age).toIso8601String(),
        'district': places.districtAt(saved),
        'chosen': false,
      });
    }
    await store.warm(['location']);
    final app = ProviderContainer(
      overrides: [storeProvider.overrideWithValue(store), placesProvider.overrideWith((ref) => places)],
    );
    addTearDown(app.dispose);
    return app;
  }

  test('a guess made from the internet connection is never used as the place', () async {
    final app = await open(), location = app.read(locationProvider.notifier);
    await location.take(_chennai, accuracy: 25000, time: DateTime.now());
    expect(app.read(locationProvider).point, isNull);
    expect(app.read(locationProvider).problem, LocationProblem.rough);

    await location.take(_coimbatore, accuracy: 12, time: DateTime.now());
    final where = app.read(locationProvider);
    expect(where.district, 'Coimbatore');
    expect(where.live, isTrue);
    expect(where.problem, isNull);

    await location.take(_chennai, accuracy: 25000, time: DateTime.now());
    expect(app.read(locationProvider).district, 'Coimbatore');
    expect(app.read(locationProvider).problem, isNull);
  });

  test('a guess never replaces the district the user chose, but a real position does', () async {
    final app = await open(), location = app.read(locationProvider.notifier);
    location.chooseDistrict(places.district('Coimbatore'));
    await location.take(_chennai, accuracy: 25000, time: DateTime.now());
    expect(app.read(locationProvider).district, 'Coimbatore');
    expect(app.read(locationProvider).chosen, isTrue);
    await location.take(_coimbatore, accuracy: 12, time: DateTime.now());
    expect(app.read(locationProvider).chosen, isFalse);
  });

  test('a saved guess from an earlier version is thrown away', () async {
    final app = await open(saved: _chennai, accuracy: 25000);
    expect(app.read(locationProvider).point, isNull);
  });

  test('a position from an earlier visit is marked as old until it is confirmed', () async {
    final app = await open(saved: _chennai, age: const Duration(hours: 5));
    expect(app.read(locationProvider).old, isTrue);
    await app.read(locationProvider.notifier).take(_coimbatore, accuracy: 12, time: DateTime.now());
    expect(app.read(locationProvider).old, isFalse);
    expect(app.read(locationProvider).district, 'Coimbatore');
  });

  test('a position from a moment ago is trusted when the app opens again', () async {
    final app = await open(saved: _coimbatore, age: const Duration(minutes: 2));
    expect(app.read(locationProvider).old, isFalse);
  });

  testWidgets('when the Google pop-up is refused, it never comes back', (tester) async {
    final app = (await tester.runAsync(open))!;
    final asked = <bool>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('flutter.baseflow.com/geolocator'), (call) async {
      switch (call.method) {
        case 'isLocationServiceEnabled':
          return true;
        case 'checkPermission':
          return LocationPermission.whileInUse.index;
        case 'getCurrentPosition':
          final plain = (call.arguments as Map)['forceLocationManager'] as bool;
          asked.add(plain);
          if (!plain) throw PlatformException(code: 'LOCATION_SERVICES_DISABLED');
          return {
            'latitude': _coimbatore.lat,
            'longitude': _coimbatore.lon,
            'timestamp': DateTime.now().millisecondsSinceEpoch.toDouble(),
            'accuracy': 9.0,
            'altitude': 0.0,
            'heading': 0.0,
            'speed': 0.0,
            'speed_accuracy': 0.0,
            'is_mocked': false,
          };
      }
      return null;
    });
    messenger.setMockStreamHandler(
      const EventChannel('flutter.baseflow.com/geolocator_updates_android'),
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
    final location = app.read(locationProvider.notifier);
    await tester.runAsync(location.locate);
    expect(app.read(locationProvider).district, 'Coimbatore');
    await tester.runAsync(location.locate);
    expect(asked, [false, true, true]);
    location.pause();
  });

  test('towns across Coimbatore district are recognised', () {
    for (final (name, point) in const [
      ('Gandhipuram', GeoPoint(11.0183, 76.9725)),
      ('Pollachi', GeoPoint(10.6609, 77.0048)),
      ('Mettupalayam', GeoPoint(11.2990, 76.9350)),
      ('Sulur', GeoPoint(11.0240, 77.1250)),
      ('Peelamedu', GeoPoint(11.0268, 77.0250)),
    ]) {
      expect(places.districtAt(point), 'Coimbatore', reason: name);
    }
  });
}
