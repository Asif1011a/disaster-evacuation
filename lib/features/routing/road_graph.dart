import 'dart:collection';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:disaster_evacuation_app/core/geo.dart';

/// Where a point meets the nearest usable road.
class Snap {
  const Snap(this.road, this.metresFromStart, this.point, this.distance);

  final int road;
  final double metresFromStart;
  final GeoPoint point;

  /// How far the original point is from the road, in metres.
  final double distance;
}

/// The offline road network for one area. The file is made by tool/data/make_roads.py.
class RoadGraph {
  RoadGraph._(this.nodeCount, this.roadCount, this.lat, this.lon, this.height, this.from, this.to, this.metres,
      this._name, this._firstShape, this.kind, this.flags, this._shapeLat, this._shapeLon, this._text) {
    firstOut = Uint32List(nodeCount + 1);
    for (var r = 0; r < roadCount; r++) {
      firstOut[from[r] + 1]++;
      firstOut[to[r] + 1]++;
    }
    for (var i = 0; i < nodeCount; i++) {
      firstOut[i + 1] += firstOut[i];
    }
    final next = Uint32List.fromList(firstOut);
    out = Uint32List(roadCount * 2);
    for (var r = 0; r < roadCount; r++) {
      out[next[from[r]]++] = r << 1;
      out[next[to[r]]++] = r << 1 | 1;
    }
  }

  factory RoadGraph.parse(Uint8List bytes) {
    // Typed views need a buffer that starts on a 4-byte boundary.
    final data = bytes.offsetInBytes % 4 == 0 ? bytes : Uint8List.fromList(bytes);
    final buffer = data.buffer;
    var at = data.offsetInBytes;
    if (latin1.decode(data.sublist(0, 4)) != 'SER2') throw const FormatException('Not a road file');
    final header = Uint32List.view(buffer, at + 4, 4);
    final nodes = header[0], roads = header[1], points = header[2], text = header[3];
    at += 20;
    int take(int size) {
      final start = at;
      at += (size + 3) & ~3;
      return start;
    }

    return RoadGraph._(
      nodes,
      roads,
      Int32List.view(buffer, take(nodes * 4), nodes),
      Int32List.view(buffer, take(nodes * 4), nodes),
      Int16List.view(buffer, take(nodes * 2), nodes),
      Uint32List.view(buffer, take(roads * 4), roads),
      Uint32List.view(buffer, take(roads * 4), roads),
      Float32List.view(buffer, take(roads * 4), roads),
      Uint32List.view(buffer, take(roads * 4), roads),
      Uint32List.view(buffer, take(roads * 4 + 4), roads + 1),
      Uint8List.view(buffer, take(roads), roads),
      Uint8List.view(buffer, take(roads), roads),
      Int32List.view(buffer, take(points * 4), points),
      Int32List.view(buffer, take(points * 4), points),
      Uint8List.view(buffer, take(text), text),
    );
  }

  /// Joins neighbouring squares of the state into one network. A junction on an edge is stored in both
  /// squares at exactly the same position, which is how the two are matched.
  factory RoadGraph.join(List<RoadGraph> parts) {
    if (parts.length == 1) return parts.single;
    int sum(int Function(RoadGraph g) size) => parts.fold(0, (total, g) => total + size(g));
    final roads = sum((g) => g.roadCount), points = sum((g) => g._shapeLat.length);
    final allNodes = sum((g) => g.nodeCount);
    final lat = Int32List(allNodes), lon = Int32List(allNodes), height = Int16List(allNodes);
    final from = Uint32List(roads), to = Uint32List(roads), metres = Float32List(roads);
    final name = Uint32List(roads), firstShape = Uint32List(roads + 1);
    final kind = Uint8List(roads), flags = Uint8List(roads);
    final shapeLat = Int32List(points), shapeLon = Int32List(points);
    final text = Uint8List(sum((g) => g._text.length));
    final known = HashMap<int, int>();
    var nodes = 0, road = 0, point = 0, letter = 0;
    for (final g in parts) {
      final number = Uint32List(g.nodeCount);
      for (var i = 0; i < g.nodeCount; i++) {
        number[i] = known.putIfAbsent(g.lat[i] * 1000000000 + g.lon[i], () {
          lat[nodes] = g.lat[i];
          lon[nodes] = g.lon[i];
          height[nodes] = g.height[i];
          return nodes++;
        });
      }
      for (var r = 0; r < g.roadCount; r++) {
        from[road + r] = number[g.from[r]];
        to[road + r] = number[g.to[r]];
        name[road + r] = g._name[r] == 0 ? 0 : g._name[r] + letter;
        firstShape[road + r] = g._firstShape[r] + point;
      }
      metres.setAll(road, g.metres);
      kind.setAll(road, g.kind);
      flags.setAll(road, g.flags);
      shapeLat.setAll(point, g._shapeLat);
      shapeLon.setAll(point, g._shapeLon);
      text.setAll(letter, g._text);
      road += g.roadCount;
      point += g._shapeLat.length;
      letter += g._text.length;
    }
    firstShape[roads] = points;
    return RoadGraph._(nodes, roads, Int32List.sublistView(lat, 0, nodes), Int32List.sublistView(lon, 0, nodes),
        Int16List.sublistView(height, 0, nodes), from, to, metres, name, firstShape, kind, flags, shapeLat, shapeLon, text);
  }

  static const foot = 1, car = 2, oneWay = 4, tunnel = 8, bridge = 16, ford = 32;

  final int nodeCount, roadCount;
  final Int32List lat, lon;
  final Int16List height;
  final Uint32List from, to;
  final Float32List metres;

  /// Road size, from 0 (motorway) to 12 (steps).
  final Uint8List kind;
  final Uint8List flags;
  final Uint32List _name, _firstShape;
  final Int32List _shapeLat, _shapeLon;
  final Uint8List _text;

  /// Roads leaving each junction: road number times two, plus one when travelled backwards.
  late final Uint32List firstOut, out;

  GeoPoint node(int i) => GeoPoint(lat[i] / 1e6, lon[i] / 1e6);

  String nameOf(int road) {
    final at = _name[road];
    return at == 0 ? '' : utf8.decode(Uint8List.sublistView(_text, at + 1, at + 1 + _text[at]), allowMalformed: true);
  }

  bool sameName(int a, int b) => _name[a] == _name[b] || nameOf(a) == nameOf(b);

  List<GeoPoint> shape(int road, {bool reversed = false}) {
    final points = [
      node(from[road]),
      for (var i = _firstShape[road]; i < _firstShape[road + 1]; i++) GeoPoint(_shapeLat[i] / 1e6, _shapeLon[i] / 1e6),
      node(to[road]),
    ];
    return reversed ? points.reversed.toList() : points;
  }

  /// The nearest point on any road that has the wanted [flag] ([foot] or [car]).
  Snap? snap(GeoPoint p, int flag, {double within = 3000}) {
    const metresPerUnit = 0.111194926;
    final shrink = cos(p.lat * pi / 180);
    final py = p.lat * 1e6, px = p.lon * 1e6;
    var best = within, bestRoad = -1, bestAlong = 0.0, bestY = 0.0, bestX = 0.0;
    for (var r = 0; r < roadCount; r++) {
      if (flags[r] & flag == 0) continue;
      final a = from[r];
      var ay = (lat[a] - py) * metresPerUnit, ax = (lon[a] - px) * metresPerUnit * shrink;
      // The road cannot be closer than this, so skip most of them cheaply.
      if (ay.abs() - metres[r] > best || ax.abs() - metres[r] > best) continue;
      var along = 0.0;
      final last = _firstShape[r + 1];
      for (var i = _firstShape[r]; i <= last; i++) {
        final y = i < last ? _shapeLat[i] : lat[to[r]], x = i < last ? _shapeLon[i] : lon[to[r]];
        final by = (y - py) * metresPerUnit, bx = (x - px) * metresPerUnit * shrink;
        final dy = by - ay, dx = bx - ax, length = sqrt(dy * dy + dx * dx);
        final t = length == 0 ? 0.0 : ((-ay * dy - ax * dx) / (length * length)).clamp(0.0, 1.0);
        final cy = ay + dy * t, cx = ax + dx * t, d = sqrt(cy * cy + cx * cx);
        if (d < best) {
          best = d;
          bestRoad = r;
          bestAlong = along + length * t;
          bestY = cy;
          bestX = cx;
        }
        along += length;
        ay = by;
        ax = bx;
      }
    }
    if (bestRoad < 0) return null;
    final point = GeoPoint((py + bestY / metresPerUnit) / 1e6, (px + bestX / metresPerUnit / shrink) / 1e6);
    return Snap(bestRoad, min(bestAlong, metres[bestRoad]), point, best);
  }
}
