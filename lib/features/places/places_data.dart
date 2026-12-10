import 'dart:convert';
import 'dart:io';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Every useful place in Tamil Nadu and Puducherry. Ships inside the app, so it always works offline.
class PlacesData {
  const PlacesData(this.districts, this.places);

  factory PlacesData.parse(Uint8List zipped) {
    final json = jsonDecode(utf8.decode(gzip.decode(zipped))) as Map<String, dynamic>;
    final districts = [for (final d in json['districts'] as List) District.fromJson(d as Map<String, dynamic>)];
    final names = [for (final d in districts) d.name];
    return PlacesData(districts, [for (final r in json['places'] as List) Place.fromRow(r as List, names)]);
  }

  static Future<PlacesData> load() async {
    final data = await rootBundle.load('assets/data/places.json.gz');
    return compute(PlacesData.parse, data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
  }

  final List<District> districts;
  final List<Place> places;

  District district(String name) => districts.firstWhere((d) => d.name == name);

  /// The district a point is in, judged by the nearest known place. Null outside Tamil Nadu.
  String? districtAt(GeoPoint p) {
    Place? best;
    var closest = 15000.0;
    for (final place in places) {
      if ((place.point.lat - p.lat).abs() > closest / 110000) continue;
      final d = place.point.distanceTo(p);
      if (d < closest) {
        closest = d;
        best = place;
      }
    }
    return best?.district;
  }

  /// Ground height estimated from the closest places, or null when none are near.
  double? heightAt(GeoPoint p) {
    var sum = 0.0, weights = 0.0;
    for (final place in places) {
      if ((place.point.lat - p.lat).abs() > 0.01) continue;
      final d = place.point.distanceTo(p);
      if (d > 1000) continue;
      final w = 1 / (d + 50);
      sum += place.height * w;
      weights += w;
    }
    return weights == 0 ? null : sum / weights;
  }
}
