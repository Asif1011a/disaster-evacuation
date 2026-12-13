import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';

/// The colour the authorities gave a warning.
enum AlertLevel {
  yellow('Be aware'),
  orange('Be prepared'),
  red('Take action');

  const AlertLevel(this.label);
  final String label;

  static AlertLevel fromColour(String colour) => switch (colour.toLowerCase()) {
    'red' => red,
    'orange' => orange,
    _ => yellow,
  };
}

/// An official warning from SACHET, the national alert system run by NDMA.
class Alert {
  const Alert({
    required this.id,
    required this.type,
    required this.level,
    required this.area,
    required this.message,
    required this.source,
    required this.starts,
    required this.ends,
    required this.centre,
    required this.areaKm2,
    this.shape,
  });

  /// One entry of the SACHET list. Returns null when a needed field is missing or unreadable.
  static Alert? fromSachet(Map<String, dynamic> json) {
    final starts = parseSachetTime('${json['effective_start_time']}');
    final ends = parseSachetTime('${json['effective_end_time']}');
    if (json['identifier'] == null || starts == null || ends == null) return null;
    final centre = '${json['centroid']}'.split(',').map(double.tryParse).toList();
    return Alert(
      id: '${json['identifier']}',
      type: '${json['disaster_type'] ?? 'Warning'}',
      level: AlertLevel.fromColour('${json['severity_color']}'),
      // Lists often come without a space after each comma, and then cannot wrap.
      area: '${json['area_description'] ?? ''}'.replaceAll(RegExp(r',(?=\S)'), ', '),
      message: '${json['warning_message'] ?? ''}',
      source: '${json['alert_source'] ?? 'NDMA'}',
      starts: starts,
      ends: ends,
      centre: switch (centre) {
        [final double lon, final double lat] => GeoPoint(lat, lon),
        _ => null,
      },
      areaKm2: double.tryParse('${json['area_covered']}') ?? 0,
    );
  }

  factory Alert.fromJson(Map<String, dynamic> json) => Alert(
    id: json['id'] as String,
    type: json['type'] as String,
    level: AlertLevel.values.byName(json['level'] as String),
    area: json['area'] as String,
    message: json['message'] as String,
    source: json['source'] as String,
    starts: DateTime.parse(json['starts'] as String),
    ends: DateTime.parse(json['ends'] as String),
    centre: json['centre'] == null ? null : GeoPoint.fromJson(json['centre'] as List),
    areaKm2: (json['areaKm2'] as num).toDouble(),
    shape: json['shape'] == null
        ? null
        : [
            for (final ring in json['shape'] as List)
              GeoShape([for (final p in ring as List) GeoPoint.fromJson(p as List)]),
          ],
  );

  final String id, type, area, message, source;
  final AlertLevel level;
  final DateTime starts, ends;
  final GeoPoint? centre;
  final double areaKm2;

  /// The exact area, when it has been downloaded.
  final List<GeoShape>? shape;

  Hazard? get hazard => Hazard.fromAlert(type);

  bool isActive(DateTime now) => ends.isAfter(now);

  Alert withShape(List<GeoShape> shape) => Alert(
    id: id,
    type: type,
    level: level,
    area: area,
    message: message,
    source: source,
    starts: starts,
    ends: ends,
    centre: centre,
    areaKm2: areaKm2,
    shape: shape,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'level': level.name,
    'area': area,
    'message': message,
    'source': source,
    'starts': starts.toIso8601String(),
    'ends': ends.toIso8601String(),
    'centre': centre?.toJson(),
    'areaKm2': areaKm2,
    'shape': shape?.map((s) => [for (final p in s.ring) p.toJson()]).toList(),
  };
}

/// Reads times such as "Thu Dec 10 17:55:00 IST 2026". India is always 5 h 30 min ahead of UTC.
DateTime? parseSachetTime(String text) {
  final m = RegExp(r'^\w{3} (\w{3}) +(\d{1,2}) (\d{2}):(\d{2}):(\d{2}) IST (\d{4})$').firstMatch(text.trim());
  if (m == null) return null;
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final month = months.indexOf(m[1]!) + 1;
  if (month == 0) return null;
  final [day, hour, minute, second, year] = [for (var i = 2; i <= 6; i++) int.parse(m[i]!)];
  return DateTime.utc(
    year,
    month,
    day,
    hour,
    minute,
    second,
  ).subtract(const Duration(hours: 5, minutes: 30)).toLocal();
}

/// Reads the shapes in a SACHET area file: "lat,lon lat,lon ..." inside polygon tags.
List<GeoShape> parseSachetShapes(String xml) => [
  for (final m in RegExp(r'<(?:cap:)?polygon>([^<]*)</').allMatches(xml))
    if (_ring(m[1]!) case final ring when ring.length >= 3) GeoShape(ring),
];

List<GeoPoint> _ring(String text) => [
  for (final pair in text.trim().split(RegExp(r'\s+')))
    if (pair.split(',').map(double.tryParse).toList() case [final double lat, final double lon]) GeoPoint(lat, lon),
];
