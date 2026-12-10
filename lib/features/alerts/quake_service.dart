import 'dart:async';
import 'dart:convert';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:http/http.dart' as http;

class Quake {
  const Quake({required this.magnitude, required this.place, required this.time, required this.point});

  final double magnitude;
  final String place;
  final DateTime time;
  final GeoPoint point;
}

/// Earthquakes of the last week within 800 km, from the US Geological Survey.
Future<List<Quake>> fetchQuakes(GeoPoint near, {http.Client? client}) async {
  final url = Uri.https('earthquake.usgs.gov', '/fdsnws/event/1/query', {
    'format': 'geojson',
    'latitude': near.lat.toStringAsFixed(1),
    'longitude': near.lon.toStringAsFixed(1),
    'maxradiuskm': '800',
    'minmagnitude': '3.5',
    'starttime': DateTime.now().toUtc().subtract(const Duration(days: 7)).toIso8601String(),
    'limit': '10',
  });
  final reply = await (client ?? http.Client()).get(url).timeout(const Duration(seconds: 15));
  if (reply.statusCode != 200) throw http.ClientException('Status ${reply.statusCode}');
  final json = jsonDecode(utf8.decode(reply.bodyBytes)) as Map<String, dynamic>;
  return [
    for (final feature in (json['features'] as List).cast<Map<String, dynamic>>())
      if (feature case {
        'properties': {'mag': final num magnitude, 'place': final String place, 'time': final int time},
        'geometry': {'coordinates': [final num lon, final num lat, ...]},
      })
        Quake(
          magnitude: magnitude.toDouble(),
          place: place,
          time: DateTime.fromMillisecondsSinceEpoch(time),
          point: GeoPoint(lat.toDouble(), lon.toDouble()),
        ),
  ];
}
