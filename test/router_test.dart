import 'dart:convert';
import 'dart:typed_data';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/features/routing/road_graph.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:disaster_evacuation_app/features/routing/router.dart';
import 'package:flutter_test/flutter_test.dart';

typedef Road = ({int from, int to, String name, int flags});

const _open = RoadGraph.foot | RoadGraph.car;

/// Builds a road file the same way tool/data/make_roads.py does.
Uint8List roadFile(List<GeoPoint> nodes, List<Road> roads, {List<int>? heights}) {
  final out = BytesBuilder();
  void align() => out.add(Uint8List(-out.length & 3));
  void ints(Iterable<int> v) => out.add(Int32List.fromList(v.toList()).buffer.asUint8List());
  final text = BytesBuilder()..addByte(0);
  final where = <String, int>{'': 0};
  for (final r in roads) {
    if (where.containsKey(r.name)) continue;
    where[r.name] = text.length;
    final raw = utf8.encode(r.name);
    text
      ..addByte(raw.length)
      ..add(raw);
  }
  while (text.length % 4 != 0) {
    text.addByte(0);
  }
  out.add(latin1.encode('SER2'));
  ints([nodes.length, roads.length, 0, text.length]);
  ints(nodes.map((n) => (n.lat * 1e6).round()));
  ints(nodes.map((n) => (n.lon * 1e6).round()));
  out.add(Int16List.fromList(heights ?? List.filled(nodes.length, 10)).buffer.asUint8List());
  align();
  ints(roads.map((r) => r.from));
  ints(roads.map((r) => r.to));
  out.add(Float32List.fromList([for (final r in roads) nodes[r.from].distanceTo(nodes[r.to])]).buffer.asUint8List());
  ints(roads.map((r) => where[r.name]!));
  ints(List.filled(roads.length + 1, 0));
  out.add(Uint8List.fromList(List.filled(roads.length, 6)));
  align();
  out.add(Uint8List.fromList([for (final r in roads) r.flags]));
  align();
  out.add(text.toBytes());
  return out.toBytes();
}

/// A 5 x 5 street grid, 100 m apart. Junction (row, column) is number row * 5 + column.
const _base = GeoPoint(11, 77);
final _nodes = [
  for (var r = 0; r < 5; r++)
    for (var c = 0; c < 5; c++) _base.move(r * 100.0, 0).move(c * 100.0, 90),
];

List<Road> _streets({Map<(int, int), int> flags = const {}}) => [
  for (var r = 0; r < 5; r++)
    for (var c = 0; c < 5; c++) ...[
      if (c < 4)
        (from: r * 5 + c, to: r * 5 + c + 1, name: 'East Street $r', flags: flags[(r * 5 + c, r * 5 + c + 1)] ?? _open),
      if (r < 4)
        (
          from: r * 5 + c,
          to: r * 5 + c + 5,
          name: 'North Street $c',
          flags: flags[(r * 5 + c, r * 5 + c + 5)] ?? _open,
        ),
    ],
];

Router _router({Map<(int, int), int> flags = const {}, List<int>? heights}) =>
    Router(RoadGraph.parse(roadFile(_nodes, _streets(flags: flags), heights: heights)));

DangerSpot _danger(GeoPoint centre, double radius) =>
    DangerSpot(id: 'd', centre: centre, radius: radius, label: 'Flood', added: DateTime(2026));

double _closest(RoutePlan plan, GeoPoint p) {
  var best = double.infinity;
  for (var i = 1; i < plan.points.length; i++) {
    final a = plan.points[i - 1], b = plan.points[i];
    for (var t = 0.0; t <= 1; t += 0.05) {
      final d = GeoPoint(a.lat + (b.lat - a.lat) * t, a.lon + (b.lon - a.lon) * t).distanceTo(p);
      if (d < best) best = d;
    }
  }
  return best;
}

void main() {
  test('finds the shortest way and its length', () {
    final plan = _router().route(_nodes[0], _nodes[4], const RouteOptions())!;
    expect(plan.metres, closeTo(400, 2));
    expect(plan.seconds, closeTo(320, 5));
    expect(plan.points.first.distanceTo(_nodes[0]), lessThan(1));
    expect(plan.points.last.distanceTo(_nodes[4]), lessThan(1));
  });

  test('starts and ends partway along a road', () {
    final plan = _router().route(_nodes[0].move(30, 90), _nodes[1].move(60, 90), const RouteOptions())!;
    expect(plan.metres, closeTo(130, 2));
    final sameRoad = _router().route(_nodes[0].move(70, 90), _nodes[0].move(20, 90), const RouteOptions())!;
    expect(sameRoad.metres, closeTo(50, 2));
    expect(sameRoad.points.first.distanceTo(_nodes[0].move(70, 90)), lessThan(1));
  });

  test('gives turn instructions with road names', () {
    final plan = _router(flags: {for (var i = 0; i < 4; i++) (i, i + 1): 0})
        .route(_nodes[0], _nodes[9], const RouteOptions())!;
    expect(plan.steps.map((s) => s.turn), [Turn.start, Turn.right, Turn.arrive]);
    expect(plan.steps[1].instruction, 'Turn right onto East Street 1');
    expect(plan.steps[1].at, closeTo(100, 2));
  });

  test('never enters a danger spot when there is another way', () {
    final centre = _nodes[2];
    final plan = _router().route(_nodes[0], _nodes[4], RouteOptions(avoid: [_danger(centre, 60)]))!;
    expect(plan.metres, closeTo(600, 5));
    expect(_closest(plan, centre), greaterThan(60));
  });

  test('says there is no safe way instead of crossing the danger', () {
    final plan = _router().route(_nodes[0], _nodes[12], RouteOptions(avoid: [_danger(_nodes[12], 30)]));
    expect(plan, isNull);
    final ring = [
      for (final i in [7, 11, 13, 17]) _danger(_nodes[i], 40),
    ];
    expect(_router().route(_nodes[0], _nodes[12], RouteOptions(avoid: ring)), isNull);
  });

  test('lets someone out who is already inside the danger', () {
    final plan = _router().route(_nodes[0], _nodes[24], RouteOptions(avoid: [_danger(_nodes[0], 150)]));
    expect(plan, isNotNull);
  });

  test('a danger further along the same road does not block the start', () {
    final long = RoadGraph.parse(
      roadFile(
        [_base, _base.move(2000, 90), _base.move(500, 0)],
        const [(from: 0, to: 1, name: 'Long Road', flags: _open), (from: 0, to: 2, name: 'Hill Road', flags: _open)],
      ),
    );
    final plan = Router(long)
        .route(_base.move(100, 90), _base.move(400, 0), RouteOptions(avoid: [_danger(_base.move(1800, 90), 100)]));
    expect(plan!.metres, closeTo(500, 5));
  });

  group('in a flood', () {
    const flood = RouteOptions(flood: true);

    test('stays out of subways and fords', () {
      for (final flag in [RoadGraph.tunnel, RoadGraph.ford]) {
        final router = _router(flags: {(1, 2): _open | flag});
        expect(router.route(_nodes[0], _nodes[4], const RouteOptions())!.metres, closeTo(400, 2));
        expect(router.route(_nodes[0], _nodes[4], flood)!.metres, closeTo(600, 5));
      }
    });

    test('prefers higher ground to a low shortcut', () {
      final heights = List.filled(25, 20)..setRange(1, 4, [5, 5, 5]);
      final plan = _router(heights: heights).route(_nodes[0], _nodes[4], flood)!;
      expect(_closest(plan, _nodes[2]), greaterThan(50));
    });
  });

  test('cars obey one-way roads and people on foot do not have to', () {
    final router = _router(flags: {for (var i = 0; i < 4; i++) (i, i + 1): _open | RoadGraph.oneWay});
    expect(router.route(_nodes[4], _nodes[0], const RouteOptions())!.metres, closeTo(400, 2));
    expect(router.route(_nodes[4], _nodes[0], const RouteOptions(mode: TravelMode.drive))!.metres, closeTo(600, 5));
  });

  test('one search gives the same times as separate routes', () {
    final router = _router(), ends = [_nodes[4], _nodes[24], _nodes[7]];
    final reach = router.reach(_nodes[0], ends, const RouteOptions());
    for (var i = 0; i < ends.length; i++) {
      final plan = router.route(_nodes[0], ends[i], const RouteOptions())!;
      expect(reach[i].metres, closeTo(plan.metres, 2));
      expect(reach[i].seconds, closeTo(plan.seconds, 2));
    }
  });

  test('a place far from any road cannot be reached', () {
    expect(_router().route(_nodes[0], _base.move(9000, 180), const RouteOptions()), isNull);
  });
}
