import 'dart:convert';
import 'dart:io';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/places/place_rules.dart';
import 'package:disaster_evacuation_app/features/places/search_screen.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:flutter_test/flutter_test.dart';

const _here = GeoPoint(13.05, 80.25);

Place _place({
  PlaceKind kind = PlaceKind.school,
  String name = 'Test School',
  double metres = 500,
  double bearing = 270,
  int height = 10,
  double seaKm = 8,
  bool government = false,
  bool emergencyRoom = false,
}) => Place(
  kind: kind,
  name: name,
  point: _here.move(metres, bearing),
  district: 'Chennai',
  height: height,
  seaKm: seaKm,
  government: government,
  emergencyRoom: emergencyRoom,
);

Situation _in(
  Hazard hazard, {
  double? height,
  double? windFrom,
  List<DangerSpot> danger = const [],
  Set<String> closed = const {},
}) => Situation(here: _here, hazard: hazard, height: height, windFrom: windFrom, danger: danger, closed: closed);

void main() {
  test('never sends anyone to the beach in a cyclone or tsunami', () {
    final beach = _place(seaKm: 0.4, height: 4);
    expect(isSuitable(beach, _in(Hazard.cyclone)), isFalse);
    expect(isSuitable(beach, _in(Hazard.tsunami)), isFalse);
    expect(isSuitable(beach, _in(Hazard.flood)), isFalse);
    expect(isSuitable(_place(), _in(Hazard.cyclone)), isTrue);
    expect(isSuitable(_place(), _in(Hazard.tsunami)), isTrue);
  });

  test('never sends anyone downhill in a flood', () {
    expect(isSuitable(_place(height: 5), _in(Hazard.flood, height: 12)), isFalse);
    expect(isSuitable(_place(height: 14), _in(Hazard.flood, height: 12)), isTrue);
  });

  test('never sends anyone downwind of a gas leak', () {
    // Wind from the west carries the gas east.
    expect(isSuitable(_place(bearing: 90), _in(Hazard.gasLeak, windFrom: 270)), isFalse);
    expect(isSuitable(_place(bearing: 0), _in(Hazard.gasLeak, windFrom: 270)), isTrue);
  });

  test('leaves out places in a danger area or marked as closed', () {
    final p = _place();
    final spot = DangerSpot(id: 'd', centre: p.point, radius: 50, label: 'Flood', added: DateTime(2026));
    expect(isSuitable(p, _in(Hazard.fire, danger: [spot])), isFalse);
    expect(isSuitable(p, _in(Hazard.fire, closed: {p.id})), isFalse);
    expect(isSuitable(p, _in(Hazard.fire)), isTrue);
  });

  test('leaves out clinics that cannot treat an emergency', () {
    for (final name in ['Sri Eye Hospital', 'City Dental Care', 'Homoeo Clinic', 'ABC Laser Centre']) {
      expect(
        isSuitable(_place(kind: PlaceKind.hospital, name: name), _in(Hazard.medical)),
        isFalse,
        reason: name,
      );
    }
    for (final name in ['Government General Hospital', 'Apollo Hospital', 'Parent Care Hospital']) {
      expect(
        isSuitable(_place(kind: PlaceKind.hospital, name: name), _in(Hazard.medical)),
        isTrue,
        reason: name,
      );
    }
  });

  test('ranks by travel time and usefulness together', () {
    Option option(Place p, double minutes) =>
        Option(place: p, metres: minutes * 70, seconds: minutes * 60, byRoad: true);
    final plain = option(_place(), 10), shelter = option(_place(kind: PlaceKind.shelter), 15);
    final far = option(_place(kind: PlaceKind.shelter), 40);
    expect(rank([far, plain, shelter], _in(Hazard.cyclone)), [shelter, plain, far]);
  });

  group('the real list of places', () {
    late List<Place> places;
    setUpAll(() {
      final json = jsonDecode(utf8.decode(gzip.decode(File('assets/data/places.json.gz').readAsBytesSync()))) as Map;
      final districts = [for (final d in json['districts'] as List) d is Map ? d['name'] as String : d as String];
      places = [for (final r in json['places'] as List) Place.fromRow(r as List, districts)];
    });

    test('has no beach places for a cyclone anywhere near Marina Beach', () {
      const marina = GeoPoint(13.0500, 80.2824);
      final found = shortlist(places, const Situation(here: marina, hazard: Hazard.cyclone));
      expect(found, isNotEmpty);
      expect(found.every((p) => p.seaKm >= 2), isTrue);
    });

    test('can be searched by name, kind and district', () {
      final found = searchPlaces(places, 'police mylapore', here: _here);
      expect(found, isNotEmpty);
      expect(found.first.kind, PlaceKind.police);
      expect(
        searchPlaces(places, 'hospital madurai').every((p) => p.kind == PlaceKind.hospital || p.name.isNotEmpty),
        isTrue,
      );
      expect(searchPlaces(places, 'zzzzqq'), isEmpty);
      final near = searchPlaces(places, 'school', here: _here);
      for (var i = 1; i < near.length; i++) {
        expect(_here.distanceTo(near[i].point), greaterThanOrEqualTo(_here.distanceTo(near[i - 1].point)));
      }
    });
  });
}
