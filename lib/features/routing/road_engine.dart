import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/features/routing/road_graph.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:disaster_evacuation_app/features/routing/router.dart';

/// Reads one packed road square, or returns null when the app has no roads there.
typedef SquareLoader = Future<Uint8List?> Function(String name);

/// The half-degree squares that cover everything within about 27 km of [p].
List<String> squaresAround(GeoPoint p) {
  const size = 0.5, reach = 0.25;
  int square(double degrees) => (degrees / size).floor();
  return [
    for (var y = square(p.lat - reach); y <= square(p.lat + reach); y++)
      for (var x = square(p.lon - reach); x <= square(p.lon + reach); x++) '${y}_$x',
  ];
}

/// Loads the roads around the user and answers questions about them in a background isolate, so the
/// screen never freezes while a route is being worked out.
class RoadEngine {
  RoadEngine(this._load);

  final SquareLoader _load;

  SendPort? _worker;
  Isolate? _isolate;
  Future<void>? _starting;
  var _squares = const <String>[];
  Future<bool>? _loading;
  var _nextId = 0;
  final _waiting = <int, Completer<Object?>>{};

  /// Travel time to each place. Null entries cannot be reached safely. Returns null when the app
  /// has no roads around [start].
  Future<List<Reach>?> reach(GeoPoint start, List<GeoPoint> ends, RouteOptions options) async =>
      await _prepare(start) ? await _ask(_Reach(start, ends, options)) as List<Reach> : null;

  Future<RoutePlan?> route(GeoPoint start, GeoPoint end, RouteOptions options) async =>
      await _prepare(start) ? await _ask(_Route(start, end, options)) as RoutePlan? : null;

  /// Every road near [centre], for drawing small streets the base map leaves out.
  Future<List<Street>> streets(GeoPoint centre, double radius) async =>
      await _prepare(centre) ? await _ask(_Streets(centre, radius)) as List<Street> : const [];

  Future<bool> covers(GeoPoint p) => _prepare(p);

  void dispose() => _isolate?.kill();

  Future<bool> _prepare(GeoPoint p) {
    final wanted = squaresAround(p);
    if (_loading != null && wanted.join() == _squares.join()) return _loading!;
    _squares = wanted;
    return _loading = _loadSquares(wanted);
  }

  Future<bool> _loadSquares(List<String> names) async {
    final files = (await Future.wait(names.map(_load))).nonNulls.toList();
    if (files.isEmpty) return false;
    await (_starting ??= _start());
    return await _ask(_Load([for (final f in files) TransferableTypedData.fromList([f])])) as bool;
  }

  Future<void> _start() async {
    final inbox = ReceivePort(), ready = Completer<SendPort>();
    inbox.listen((message) {
      switch (message) {
        case final SendPort port:
          ready.complete(port);
        case (final int id, final Object? result, final String? problem):
          final waiting = _waiting.remove(id);
          problem == null ? waiting?.complete(result) : waiting?.completeError(StateError(problem));
      }
    });
    _isolate = await Isolate.spawn(_work, inbox.sendPort, debugName: 'roads');
    _worker = await ready.future;
  }

  Future<Object?> _ask(Object question) {
    final id = _nextId++, answer = _waiting[id] = Completer();
    _worker!.send((id, question));
    return answer.future;
  }
}

/// A road line to draw. [size] is 0 for the biggest roads and 12 for steps.
typedef Street = ({int size, List<GeoPoint> line});

class _Load {
  const _Load(this.files);
  final List<TransferableTypedData> files;
}

class _Reach {
  const _Reach(this.start, this.ends, this.options);
  final GeoPoint start;
  final List<GeoPoint> ends;
  final RouteOptions options;
}

class _Route {
  const _Route(this.start, this.end, this.options);
  final GeoPoint start, end;
  final RouteOptions options;
}

class _Streets {
  const _Streets(this.centre, this.radius);
  final GeoPoint centre;
  final double radius;
}

void _work(SendPort outbox) {
  final inbox = ReceivePort();
  outbox.send(inbox.sendPort);
  RoadGraph? graph;
  inbox.listen((message) {
    final (int id, Object question) = message as (int, Object);
    try {
      final result = switch (question) {
        _Load(:final files) => () {
          graph = null; // Free the old area before opening the new one.
          graph = openSquares([for (final f in files) f.materialize().asUint8List()]);
          return true;
        }(),
        _Reach(:final start, :final ends, :final options) => Router(graph!).reach(start, ends, options),
        _Route(:final start, :final end, :final options) => Router(graph!).route(start, end, options),
        _Streets(:final centre, :final radius) => _near(graph!, centre, radius),
        _ => throw ArgumentError('Unknown question'),
      };
      outbox.send((id, result, null));
    } catch (e) {
      outbox.send((id, null, '$e'));
    }
  });
}

RoadGraph openSquares(List<Uint8List> packed) => RoadGraph.join([
  for (final file in packed) RoadGraph.parse(Uint8List.fromList(gzip.decode(file))),
]);

List<Street> _near(RoadGraph g, GeoPoint centre, double radius) {
  final result = <Street>[];
  final dLat = radius / 111000 * 1e6, dLon = dLat * 1.03;
  final lat = centre.lat * 1e6, lon = centre.lon * 1e6;
  for (var r = 0; r < g.roadCount; r++) {
    final a = g.from[r], b = g.to[r];
    bool near(int n) => (g.lat[n] - lat).abs() < dLat && (g.lon[n] - lon).abs() < dLon;
    if (near(a) || near(b)) result.add((size: g.kind[r], line: g.shape(r)));
  }
  return result;
}
