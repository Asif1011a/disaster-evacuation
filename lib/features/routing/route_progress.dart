import 'dart:math';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';

/// Where someone is on their route.
class Progress {
  const Progress({
    required this.along,
    required this.offRoute,
    required this.metresLeft,
    required this.secondsLeft,
    required this.next,
    required this.toNext,
    required this.then,
    required this.point,
  });

  /// Metres travelled along the route.
  final double along;

  /// Distance from the route line, in metres.
  final double offRoute;
  final double metresLeft, secondsLeft;

  /// The next turn, how far away it is, and the one after it.
  final RouteStep next;
  final double toNext;
  final RouteStep? then;

  /// The nearest point on the route.
  final GeoPoint point;
}

/// Follows someone along a route, decides what to say and notices when they leave it.
class RouteFollower {
  RouteFollower(this.plan) {
    var at = 0.0;
    _offsets = [
      0,
      for (var i = 1; i < plan.points.length; i++) at += plan.points[i - 1].distanceTo(plan.points[i]),
    ];
  }

  final RoutePlan plan;
  late final List<double> _offsets;

  double _along = 0;
  int _misses = 0;
  int _spokenStep = -1;
  bool _spokenNear = false;

  /// True after several readings in a row away from the line, so one bad GPS reading is ignored.
  bool get lost => _misses >= 3;

  static const arriveWithin = 25.0;

  Progress update(GeoPoint here, {double accuracy = 10}) {
    final spot = _closest(here);
    _along = spot.along;
    _misses = spot.distance > 35 + min(accuracy, 40) ? _misses + 1 : 0;
    // The first step only says which road to start on, so the next turn is the first one still ahead.
    var i = plan.steps.indexWhere((s) => s.at > _along + 5);
    if (i < 0) i = plan.steps.length - 1;
    final left = max(0.0, plan.metres - _along);
    return Progress(
      along: _along,
      offRoute: spot.distance,
      metresLeft: left,
      secondsLeft: plan.metres == 0 ? 0 : plan.seconds * left / plan.metres,
      next: plan.steps[i],
      toNext: max(0, plan.steps[i].at - _along),
      then: i + 1 < plan.steps.length ? plan.steps[i + 1] : null,
      point: spot.point,
    );
  }

  /// What to say now, or null. Each turn is announced once ahead of time and once when it is close.
  String? speech(Progress p) {
    final step = plan.steps.indexOf(p.next);
    final far = plan.mode == TravelMode.walk ? 80.0 : 300.0, near = plan.mode == TravelMode.walk ? 20.0 : 60.0;
    if (step != _spokenStep) {
      _spokenStep = step;
      _spokenNear = false;
      if (p.toNext > near) {
        if (p.toNext <= far * 1.5 || step == 1) {
          final distance = _spokenDistance(p.toNext);
          return p.next.turn == Turn.arrive
              ? tr('Your safe place is {0} ahead', [distance])
              : tr('In {0}, {1}', [distance, _lower(p.next.instruction)]);
        }
        _spokenStep = -1; // Too early. Say it when it is closer.
        return null;
      }
    }
    if (!_spokenNear && p.toNext <= near && p.next.turn != Turn.arrive) {
      _spokenNear = true;
      return p.next.instruction;
    }
    return null;
  }

  static String _lower(String s) => s[0].toLowerCase() + s.substring(1);

  static String _spokenDistance(double metres) {
    if (metres >= 950) {
      final km = (metres / 100).round() / 10;
      return tr('{0} kilometres', [km == km.roundToDouble() ? km.round() : km]);
    }
    return tr('{0} metres', [max(10, (metres / 10).round() * 10)]);
  }

  /// The nearest point on the route. Where the route passes close to itself, the part just ahead of the
  /// last position wins.
  ({double along, double distance, GeoPoint point}) _closest(GeoPoint p) {
    const k = 111194.93;
    final shrink = cos(p.lat * pi / 180);
    var best = double.infinity, bestAlong = 0.0, bestDistance = 0.0;
    var bestPoint = plan.points.first;
    for (var i = 1; i < plan.points.length; i++) {
      final a = plan.points[i - 1], b = plan.points[i];
      final ay = (a.lat - p.lat) * k, ax = (a.lon - p.lon) * k * shrink;
      final dy = (b.lat - a.lat) * k, dx = (b.lon - a.lon) * k * shrink;
      final l = dy * dy + dx * dx;
      final t = l == 0 ? 0.0 : ((-ay * dy - ax * dx) / l).clamp(0.0, 1.0);
      final y = ay + dy * t, x = ax + dx * t, d = sqrt(y * y + x * x);
      final along = _offsets[i - 1] + (_offsets[i] - _offsets[i - 1]) * t;
      final gap = along - _along;
      final score = d + (gap < -30 ? min(-gap, 400) * 0.1 : gap > 150 ? min(gap, 600) * 0.05 : 0);
      if (score < best) {
        best = score;
        bestAlong = along;
        bestDistance = d;
        bestPoint = GeoPoint(a.lat + (b.lat - a.lat) * t, a.lon + (b.lon - a.lon) * t);
      }
    }
    return (along: bestAlong, distance: bestDistance, point: bestPoint);
  }
}
