import 'dart:math';

import 'package:disaster_evacuation_app/core/words.dart';

/// A place on the ground, in degrees.
class GeoPoint {
  const GeoPoint(this.lat, this.lon);

  factory GeoPoint.fromJson(List<dynamic> json) =>
      GeoPoint((json[0] as num).toDouble(), (json[1] as num).toDouble());

  final double lat;
  final double lon;

  List<double> toJson() => [lat, lon];

  /// Distance in metres.
  double distanceTo(GeoPoint other) {
    const earth = 6371000.0;
    final dLat = _rad(other.lat - lat), dLon = _rad(other.lon - lon);
    final a = pow(sin(dLat / 2), 2) + cos(_rad(lat)) * cos(_rad(other.lat)) * pow(sin(dLon / 2), 2);
    return earth * 2 * asin(min(1, sqrt(a)));
  }

  /// Compass direction in degrees: 0 is north, 90 is east.
  double bearingTo(GeoPoint other) {
    final dLon = _rad(other.lon - lon);
    final y = sin(dLon) * cos(_rad(other.lat));
    final x = cos(_rad(lat)) * sin(_rad(other.lat)) - sin(_rad(lat)) * cos(_rad(other.lat)) * cos(dLon);
    return (atan2(y, x) * 180 / pi + 360) % 360;
  }

  /// The point [metres] away in the direction [bearing].
  GeoPoint move(double metres, double bearing) {
    final d = metres / 6371000, b = _rad(bearing), la = _rad(lat), lo = _rad(lon);
    final la2 = asin(sin(la) * cos(d) + cos(la) * sin(d) * cos(b));
    final lo2 = lo + atan2(sin(b) * sin(d) * cos(la), cos(d) - sin(la) * sin(la2));
    return GeoPoint(la2 * 180 / pi, lo2 * 180 / pi);
  }

  static double _rad(double degrees) => degrees * pi / 180;

  @override
  bool operator ==(Object other) => other is GeoPoint && other.lat == lat && other.lon == lon;

  @override
  int get hashCode => Object.hash(lat, lon);

  @override
  String toString() => '${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}';
}

/// The smallest turn between two compass directions: -180 (left) to 180 (right).
double turnBetween(double from, double to) => (to - from + 540) % 360 - 180;

String compassWord(double bearing) =>
    const ['north', 'north-east', 'east', 'south-east', 'south', 'south-west', 'west', 'north-west'][
        ((bearing % 360) / 45).round() % 8];

class GeoBox {
  const GeoBox(this.south, this.west, this.north, this.east);

  factory GeoBox.around(Iterable<GeoPoint> points) {
    var s = 90.0, w = 180.0, n = -90.0, e = -180.0;
    for (final p in points) {
      s = min(s, p.lat);
      n = max(n, p.lat);
      w = min(w, p.lon);
      e = max(e, p.lon);
    }
    return GeoBox(s, w, n, e);
  }

  final double south, west, north, east;

  bool contains(GeoPoint p) => p.lat >= south && p.lat <= north && p.lon >= west && p.lon <= east;

  GeoPoint get centre => GeoPoint((south + north) / 2, (west + east) / 2);
}

/// A closed shape, such as the area covered by an official warning.
class GeoShape {
  GeoShape(this.ring) : box = GeoBox.around(ring);

  final List<GeoPoint> ring;
  final GeoBox box;

  bool contains(GeoPoint p) {
    if (ring.length < 3 || !box.contains(p)) return false;
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final a = ring[i], b = ring[j];
      if ((a.lat > p.lat) != (b.lat > p.lat) &&
          p.lon < (b.lon - a.lon) * (p.lat - a.lat) / (b.lat - a.lat) + a.lon) {
        inside = !inside;
      }
    }
    return inside;
  }
}

String distanceText(double metres) {
  if (metres < 1000) return tr('{0} m', [max(10, (metres / 10).round() * 10)]);
  final km = metres / 1000;
  return tr('{0} km', [km.toStringAsFixed(km < 10 ? 1 : 0)]);
}

String durationText(double seconds) {
  final minutes = max(1, (seconds / 60).round());
  if (minutes < 60) return tr('{0} min', [minutes]);
  final rest = minutes % 60;
  return rest == 0 ? tr('{0} h', [minutes ~/ 60]) : tr('{0} h {1} min', [minutes ~/ 60, rest]);
}

/// "just now", "12 min ago", "3 h ago", "2 days ago".
String agoText(DateTime time, [DateTime? now]) {
  final gap = (now ?? DateTime.now()).difference(time);
  if (gap.inMinutes < 1) return tr('just now');
  if (gap.inMinutes < 60) return tr('{0} min ago', [gap.inMinutes]);
  if (gap.inHours < 48) return tr('{0} h ago', [gap.inHours]);
  return tr('{0} days ago', [gap.inDays]);
}
