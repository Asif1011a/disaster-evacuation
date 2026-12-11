import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';

enum TravelMode {
  walk('Walk'),
  drive('Drive');

  const TravelMode(this.label);
  final String label;
}

/// A spot routes must stay out of: a reported flood, fire, blocked road and so on.
class DangerSpot {
  const DangerSpot({required this.id, required this.centre, required this.radius, required this.label, required this.added});

  factory DangerSpot.fromJson(Map<String, dynamic> json) => DangerSpot(
        id: json['id'] as String,
        centre: GeoPoint.fromJson(json['centre'] as List),
        radius: (json['radius'] as num).toDouble(),
        label: json['label'] as String,
        added: DateTime.parse(json['added'] as String),
      );

  final String id;
  final GeoPoint centre;
  final double radius;
  final String label;
  final DateTime added;

  Map<String, dynamic> toJson() => {
        'id': id,
        'centre': centre.toJson(),
        'radius': radius,
        'label': label,
        'added': added.toIso8601String(),
      };
}

class RouteOptions {
  const RouteOptions({this.mode = TravelMode.walk, this.flood = false, this.avoid = const []});

  final TravelMode mode;

  /// Never use subways, tunnels or fords, and prefer not to go downhill or over bridges.
  final bool flood;
  final List<DangerSpot> avoid;
}

enum Turn { start, straight, slightLeft, left, sharpLeft, slightRight, right, sharpRight, uTurn, arrive }

class RouteStep {
  const RouteStep({required this.turn, required this.road, required this.at, required this.point});

  final Turn turn;

  /// The road to take after the turn. Empty when the map has no name for it.
  final String road;

  /// How far along the route this turn is, in metres.
  final double at;
  final GeoPoint point;

  String get instruction {
    final words = switch (turn) {
      Turn.start => road.isEmpty ? 'Start walking along the road' : 'Go along {0}',
      Turn.straight => road.isEmpty ? 'Keep going straight' : 'Continue onto {0}',
      Turn.slightLeft => 'Keep left',
      Turn.left => 'Turn left',
      Turn.sharpLeft => 'Turn sharp left',
      Turn.slightRight => 'Keep right',
      Turn.right => 'Turn right',
      Turn.sharpRight => 'Turn sharp right',
      Turn.uTurn => 'Turn around when it is safe',
      Turn.arrive => 'You have arrived',
    };
    final turning = turn.index >= Turn.slightLeft.index && turn.index <= Turn.sharpRight.index;
    return tr(turning && road.isNotEmpty ? '$words onto {0}' : words, [road]);
  }
}

class RoutePlan {
  const RoutePlan({
    required this.points,
    required this.metres,
    required this.seconds,
    required this.steps,
    required this.mode,
    required this.climb,
  });

  final List<GeoPoint> points;
  final double metres;
  final double seconds;
  final List<RouteStep> steps;
  final TravelMode mode;

  /// Height of the end compared with the start, in metres.
  final int climb;
}
