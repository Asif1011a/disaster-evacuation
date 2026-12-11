import 'dart:io';
import 'dart:typed_data';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/places/place_rules.dart';
import 'package:disaster_evacuation_app/features/places/places_data.dart';
import 'package:disaster_evacuation_app/features/routing/road_engine.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:disaster_evacuation_app/features/routing/router.dart';
import 'package:flutter_test/flutter_test.dart';

/// These use the real files that ship with the app.
Uint8List? _square(String name) {
  final file = File('assets/roads/$name.roads');
  return file.existsSync() ? file.readAsBytesSync() : null;
}

void main() {
  final data = PlacesData.parse(File('assets/data/places.json.gz').readAsBytesSync());

  test('every district has places and loadable roads', () {
    expect(data.districts, hasLength(40));
    for (final d in data.districts) {
      expect(data.places.where((p) => p.district == d.name), isNotEmpty, reason: d.name);
      expect(squaresAround(d.centre).map(_square).nonNulls, isNotEmpty, reason: d.name);
    }
  });

  test('the sea is at sea level and the hills are not', () {
    expect(data.heightAt(const GeoPoint(13.0500, 80.2800)), lessThan(15)); // Marina, Chennai
    expect(data.heightAt(const GeoPoint(11.4102, 76.6950)), greaterThan(2000)); // Ooty
  });

  for (final (name, here) in const [
    ('Chennai', GeoPoint(13.0475, 80.2624)),
    ('Coimbatore', GeoPoint(11.0168, 76.9558)),
    ('Madurai', GeoPoint(9.9252, 78.1198)),
    ('Nagapattinam', GeoPoint(10.7660, 79.8430)),
    ('a village near Sivaganga', GeoPoint(9.8433, 78.4809)),
  ]) {
    test('finds reachable places in a flood from $name', () {
      final clock = Stopwatch()..start();
      final graph = openSquares(squaresAround(here).map(_square).nonNulls.toList());
      final loaded = clock.elapsedMilliseconds;
      final situation = Situation(here: here, hazard: Hazard.flood, height: data.heightAt(here));
      final places = shortlist(data.places, situation);
      expect(places, isNotEmpty);
      final router = Router(graph), options = const RouteOptions(flood: true);
      clock.reset();
      final reach = router.reach(here, [for (final p in places) p.point], options);
      final searched = clock.elapsedMilliseconds;
      final options_ = [
        for (final (i, r) in reach.indexed)
          if (r.seconds != null) Option(place: places[i], metres: r.metres!, seconds: r.seconds!, byRoad: true),
      ];
      expect(options_.length, greaterThan(places.length ~/ 2));
      final best = rank(options_, situation).first;
      clock.reset();
      final plan = router.route(here, best.place.point, options)!;
      // ignore: avoid_print
      print(
        '$name: ${graph.roadCount} roads, load $loaded ms, ${places.length} places $searched ms, '
        'route ${clock.elapsedMilliseconds} ms -> ${best.place.title} (${best.place.kind.label}), '
        '${distanceText(plan.metres)}, ${durationText(plan.seconds)}, ${plan.steps.length} steps',
      );
      for (final s in plan.steps) {
        // ignore: avoid_print
        print('    ${distanceText(s.at)}: ${s.instruction}');
      }
      expect(plan.metres, closeTo(best.metres, 30));
      expect(plan.metres, greaterThanOrEqualTo(plan.points.first.distanceTo(plan.points.last) * 0.98));
    });
  }

  test('routes cross from one road square to the next', () {
    // 80.0 E is the edge between two squares, just west of Chennai.
    const west = GeoPoint(12.9700, 79.9700), east = GeoPoint(12.9700, 80.0500);
    final router = Router(openSquares(squaresAround(west).map(_square).nonNulls.toList()));
    final plan = router.route(west, east, const RouteOptions(mode: TravelMode.drive))!;
    expect(plan.metres, inInclusiveRange(8000, 20000));
  });
}
