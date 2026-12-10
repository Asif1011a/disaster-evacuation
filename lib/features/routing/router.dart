import 'dart:math';
import 'dart:typed_data';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/features/routing/road_graph.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';

/// How long it takes to reach a place by road. [seconds] is null when there is no safe way.
typedef Reach = ({double? seconds, double? metres});

/// Finds routes on the phone, with no internet.
///
/// One search spreads out from the start by travel time until every destination is reached, so
/// comparing twenty shelters costs about the same as finding the way to the furthest one.
class Router {
  Router(this.graph);

  final RoadGraph graph;

  static const _walkSpeed = 1.25; // metres per second, with a bag or a child
  static const _driveSpeed = [19.0, 14.0, 11.0, 9.5, 8.5, 7.0, 5.5, 3.0, 3.5, 3.0]; // by road size, in busy traffic

  List<Reach> reach(GeoPoint start, List<GeoPoint> ends, RouteOptions options) {
    final search = _Search(graph, start, ends, options)..run();
    return [
      for (var i = 0; i < ends.length; i++)
        switch (search.finish(i)) {
          null => (seconds: null, metres: null),
          final path => (seconds: _seconds(path, options.mode), metres: path.metres),
        }
    ];
  }

  RoutePlan? route(GeoPoint start, GeoPoint end, RouteOptions options) {
    final path = (_Search(graph, start, [end], options)..run()).finish(0);
    if (path == null) return null;
    final points = <GeoPoint>[];
    final steps = <RouteStep>[];
    final offsets = <double>[];
    var total = 0.0;
    void add(GeoPoint p) {
      if (points.isNotEmpty) {
        final d = points.last.distanceTo(p);
        if (d < 0.05) return;
        total += d;
      }
      points.add(p);
      offsets.add(total);
    }

    for (var i = 0; i < path.legs.length; i++) {
      final leg = path.legs[i];
      final line = _cut(graph, leg);
      if (i == 0) {
        add(line.first);
        steps.add(RouteStep(turn: Turn.start, road: graph.nameOf(leg.road), at: 0, point: line.first));
      } else {
        final turn = _turn(path.legs[i - 1], leg, points, line);
        if (turn != null) steps.add(RouteStep(turn: turn, road: graph.nameOf(leg.road), at: total, point: line.first));
      }
      line.skip(1).forEach(add);
    }
    if (points.length == 1) add(end);
    steps.add(RouteStep(turn: Turn.arrive, road: '', at: total, point: points.last));
    final first = path.legs.first, last = path.legs.last;
    return RoutePlan(
      points: points,
      metres: total,
      seconds: _seconds(path, options.mode),
      steps: steps,
      mode: options.mode,
      climb: graph.height[last.reversed ? graph.from[last.road] : graph.to[last.road]] -
          graph.height[first.reversed ? graph.to[first.road] : graph.from[first.road]],
    );
  }

  double _seconds(_Path path, TravelMode mode) =>
      path.legs.fold(0, (sum, leg) => sum + (leg.end - leg.start).abs() / speed(graph, leg.road, mode));

  static double speed(RoadGraph graph, int road, TravelMode mode) => mode == TravelMode.walk
      ? (graph.kind[road] == 12 ? 0.6 : _walkSpeed)
      : _driveSpeed[min(graph.kind[road], _driveSpeed.length - 1)];

  /// The turn to announce between two roads, or null when there is nothing to say.
  Turn? _turn(_Leg before, _Leg after, List<GeoPoint> done, List<GeoPoint> next) {
    if (done.length < 2 || next.length < 2) return null;
    final node = after.reversed ? graph.to[after.road] : graph.from[after.road];
    final choices = graph.firstOut[node + 1] - graph.firstOut[node];
    // Look about 12 m back and ahead, so a small kink at the junction does not look like a turn.
    final angle = turnBetween(
      _lookBack(done).bearingTo(next.first),
      next.first.bearingTo(_lookAhead(next)),
    );
    final size = angle.abs();
    final sameRoad = graph.sameName(before.road, after.road) && graph.nameOf(after.road).isNotEmpty;
    if (size > 165) return Turn.uTurn;
    if (choices <= 2 && size < 60) return null;
    if (size < 25) return sameRoad || graph.nameOf(after.road).isEmpty ? null : Turn.straight;
    if (sameRoad && size < 40) return null;
    final left = angle < 0;
    if (size < 50) return left ? Turn.slightLeft : Turn.slightRight;
    if (size < 125) return left ? Turn.left : Turn.right;
    return left ? Turn.sharpLeft : Turn.sharpRight;
  }

  static GeoPoint _lookBack(List<GeoPoint> line) {
    for (var i = line.length - 2; i > 0; i--) {
      if (line[i].distanceTo(line.last) > 12) return line[i];
    }
    return line.first;
  }

  static GeoPoint _lookAhead(List<GeoPoint> line) =>
      line.firstWhere((p) => p.distanceTo(line.first) > 12, orElse: () => line.last);
}

/// The points of one leg, trimmed when the route starts or ends partway along the road.
List<GeoPoint> _cut(RoadGraph graph, _Leg leg) {
  final shape = graph.shape(leg.road);
  final low = min(leg.start, leg.end), high = max(leg.start, leg.end);
  final result = <GeoPoint>[];
  var at = 0.0;
  GeoPoint between(GeoPoint a, GeoPoint b, double t) => GeoPoint(a.lat + (b.lat - a.lat) * t, a.lon + (b.lon - a.lon) * t);
  final real = [for (var i = 1; i < shape.length; i++) shape[i - 1].distanceTo(shape[i])];
  final length = real.fold(0.0, (a, b) => a + b);
  final scale = graph.metres[leg.road] == 0 ? 1.0 : length / graph.metres[leg.road];
  final from = low * scale, to = high * scale;
  for (var i = 0; i < real.length; i++) {
    final end = at + real[i];
    if (end >= from && at <= to && real[i] > 0) {
      if (result.isEmpty) result.add(between(shape[i], shape[i + 1], ((from - at) / real[i]).clamp(0, 1)));
      result.add(between(shape[i], shape[i + 1], ((to - at) / real[i]).clamp(0, 1)));
    }
    at = end;
  }
  if (result.isEmpty) result.add(shape.first);
  return leg.start <= leg.end ? result : result.reversed.toList();
}

/// Part of one road, from [start] to [end] metres along it. Backwards when start is larger.
class _Leg {
  const _Leg(this.road, this.start, this.end, {required this.reversed});
  final int road;
  final double start, end;
  final bool reversed;
}

class _Path {
  _Path(this.legs);
  final List<_Leg> legs;
  double get metres => legs.fold(0, (sum, l) => sum + (l.end - l.start).abs());
}

class _Search {
  _Search(this.g, GeoPoint start, List<GeoPoint> ends, this.options)
      : cost = Float64List(g.nodeCount)..fillRange(0, g.nodeCount, double.infinity),
        came = Int32List(g.nodeCount)..fillRange(0, g.nodeCount, -1),
        _seeded = Uint8List(g.nodeCount),
        _factor = Float32List(g.roadCount)..fillRange(0, g.roadCount, -1) {
    // Someone already inside a danger spot must be allowed out of it.
    _strict = [for (final s in options.avoid) if (s.centre.distanceTo(start) > s.radius) s];
    _escape = [for (final s in options.avoid) if (s.centre.distanceTo(start) <= s.radius) s];
    _start = g.snap(start, _flag);
    _ends = [for (final e in ends) g.snap(e, _flag, within: 800)];
    if (_start case final s?) {
      final a = g.height[g.from[s.road]], b = g.height[g.to[s.road]];
      _startHeight = a + (b - a) * (g.metres[s.road] == 0 ? 0 : s.metresFromStart / g.metres[s.road]);
    }
  }

  final RoadGraph g;
  final RouteOptions options;
  final Float64List cost;

  /// The directed road used to reach each junction.
  final Int32List came;

  /// 1 for junctions reached straight from the starting point.
  final Uint8List _seeded;
  final Float32List _factor;
  late final List<DangerSpot> _strict, _escape;
  late final Snap? _start;
  late final List<Snap?> _ends;
  double _startHeight = 0;

  bool get _walking => options.mode == TravelMode.walk;
  int get _flag => _walking ? RoadGraph.foot : RoadGraph.car;

  bool _allowed(int road, {required bool reversed}) =>
      g.flags[road] & _flag != 0 && (_walking || !reversed || g.flags[road] & RoadGraph.oneWay == 0);

  /// Extra cost for one road, or infinity when it must not be used.
  double _penalty(int road) {
    final known = _factor[road];
    if (known >= 0) return known;
    var f = 1.0;
    for (final s in _strict) {
      if (_touches(road, s)) return _factor[road] = double.infinity;
    }
    for (final s in _escape) {
      if (_touches(road, s)) f *= 4;
    }
    if (options.flood) {
      if (g.flags[road] & (RoadGraph.tunnel | RoadGraph.ford) != 0) return _factor[road] = double.infinity;
      if (g.flags[road] & RoadGraph.bridge != 0) f *= 1.5;
      final drop = _startHeight - min(g.height[g.from[road]], g.height[g.to[road]]);
      if (drop > 2) f *= 1 + min((drop - 2) / 4, 2);
    }
    // On foot, big roads without footpaths are a last choice.
    if (_walking && g.kind[road] <= 1) f *= 1.4;
    return _factor[road] = f;
  }

  bool _touches(int road, DangerSpot spot) {
    final a = g.node(g.from[road]);
    if (a.distanceTo(spot.centre) > spot.radius + g.metres[road] * 1.05 + 5) return false;
    return _distanceToLine(spot.centre, g.shape(road)) <= spot.radius;
  }

  void run() {
    final s = _start;
    if (s == null) return;
    final heap = _Heap();
    void offer(int node, double value, int via, {bool seed = false}) {
      if (value < cost[node]) {
        cost[node] = value;
        came[node] = via;
        _seeded[node] = seed ? 1 : 0;
        heap.add(value, node);
      }
    }

    for (final reversed in [false, true]) {
      if (!_allowed(s.road, reversed: reversed)) continue;
      final leg = _Leg(s.road, s.metresFromStart, reversed ? 0 : g.metres[s.road], reversed: reversed);
      offer(reversed ? g.from[s.road] : g.to[s.road], _legCost(leg), s.road << 1 | (reversed ? 1 : 0), seed: true);
    }

    final waiting = <int>{
      for (final e in _ends)
        if (e != null) ...[g.from[e.road], g.to[e.road]]
    };
    final done = Uint8List(g.nodeCount);
    while (!heap.isEmpty && waiting.isNotEmpty) {
      final node = heap.take();
      if (done[node] == 1) continue;
      done[node] = 1;
      waiting.remove(node);
      for (var i = g.firstOut[node]; i < g.firstOut[node + 1]; i++) {
        final road = g.out[i] >> 1, reversed = g.out[i] & 1 == 1;
        final next = reversed ? g.from[road] : g.to[road];
        if (done[next] == 1 || !_allowed(road, reversed: reversed)) continue;
        final f = _penalty(road);
        if (f == double.infinity) continue;
        offer(next, cost[node] + g.metres[road] * f / Router.speed(g, road, options.mode), g.out[i]);
      }
    }
  }

  /// The cost of part of a road. A danger spot further along the same road does not rule it out.
  double _legCost(_Leg leg) {
    var f = _penalty(leg.road);
    if (f == double.infinity) {
      if (options.flood && g.flags[leg.road] & (RoadGraph.tunnel | RoadGraph.ford) != 0) return f;
      final line = _cut(g, leg);
      if (_strict.any((s) => _distanceToLine(s.centre, line) <= s.radius)) return f;
      f = 1;
    }
    return (leg.end - leg.start).abs() * f / Router.speed(g, leg.road, options.mode);
  }

  _Path? finish(int index) {
    final s = _start, e = _ends[index];
    if (s == null || e == null) return null;
    var best = double.infinity;
    _Path? path;
    void consider(double value, List<_Leg> Function() legs) {
      if (value < best) {
        best = value;
        path = _Path(legs());
      }
    }

    if (e.road == s.road) {
      final backwards = e.metresFromStart < s.metresFromStart;
      final leg = _Leg(s.road, s.metresFromStart, e.metresFromStart, reversed: backwards);
      if (_allowed(e.road, reversed: backwards)) consider(_legCost(leg), () => [leg]);
    }
    for (final reversed in [false, true]) {
      if (!_allowed(e.road, reversed: reversed)) continue;
      final node = reversed ? g.to[e.road] : g.from[e.road];
      if (cost[node].isInfinite) continue;
      final last = _Leg(e.road, reversed ? g.metres[e.road] : 0, e.metresFromStart, reversed: reversed);
      consider(cost[node] + _legCost(last), () => [..._trace(node, s), last]);
    }
    return path;
  }

  List<_Leg> _trace(int node, Snap s) {
    final legs = <_Leg>[];
    while (true) {
      final road = came[node] >> 1, reversed = came[node] & 1 == 1;
      final previous = reversed ? g.to[road] : g.from[road];
      final end = reversed ? 0.0 : g.metres[road].toDouble();
      if (_seeded[node] == 1) {
        legs.add(_Leg(road, s.metresFromStart, end, reversed: reversed));
        return legs.reversed.toList();
      }
      legs.add(_Leg(road, reversed ? g.metres[road] : 0, end, reversed: reversed));
      node = previous;
    }
  }
}

/// Distance in metres from [p] to the nearest part of [line].
double _distanceToLine(GeoPoint p, List<GeoPoint> line) {
  const k = 111194.93;
  final shrink = cos(p.lat * pi / 180);
  var best = double.infinity;
  for (var i = 1; i < line.length; i++) {
    final ay = (line[i - 1].lat - p.lat) * k, ax = (line[i - 1].lon - p.lon) * k * shrink;
    final dy = (line[i].lat - p.lat) * k - ay, dx = (line[i].lon - p.lon) * k * shrink - ax;
    final l = dy * dy + dx * dx;
    final t = l == 0 ? 0.0 : ((-ay * dy - ax * dx) / l).clamp(0.0, 1.0);
    final y = ay + dy * t, x = ax + dx * t;
    best = min(best, sqrt(y * y + x * x));
  }
  return best;
}

class _Heap {
  final _keys = <double>[];
  final _values = <int>[];

  bool get isEmpty => _keys.isEmpty;

  void add(double key, int value) {
    _keys.add(key);
    _values.add(value);
    var i = _keys.length - 1;
    while (i > 0) {
      final parent = (i - 1) >> 1;
      if (_keys[parent] <= key) break;
      _keys[i] = _keys[parent];
      _values[i] = _values[parent];
      i = parent;
    }
    _keys[i] = key;
    _values[i] = value;
  }

  int take() {
    final result = _values.first;
    final key = _keys.removeLast(), value = _values.removeLast();
    final size = _keys.length;
    if (size > 0) {
      var i = 0;
      while (true) {
        var child = 2 * i + 1;
        if (child >= size) break;
        if (child + 1 < size && _keys[child + 1] < _keys[child]) child++;
        if (_keys[child] >= key) break;
        _keys[i] = _keys[child];
        _values[i] = _values[child];
        i = child;
      }
      _keys[i] = key;
      _values[i] = value;
    }
    return result;
  }
}
