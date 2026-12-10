import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/places/place_rules.dart';
import 'package:disaster_evacuation_app/features/places/reports.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _kinds = [PlaceKind.hospital, PlaceKind.police, PlaceKind.fire];

/// The closest hospital, police station and fire station by road.
final nearestHelpProvider = FutureProvider<List<Option>>((ref) async {
  ref.watch(locationProvider.select((l) => (l.district, l.chosen)));
  final danger = ref.watch(dangerProvider);
  final here = ref.read(locationProvider).point;
  if (here == null) return const [];
  final data = await ref.watch(placesProvider.future);
  final near = <Place>[
    ...shortlist(data.places, Situation(here: here, hazard: Hazard.medical), count: 4),
    for (final kind in _kinds.skip(1))
      ...([
        for (final p in data.places)
          if (p.kind == kind && p.point.distanceTo(here) < 40000) p,
      ]..sort((a, b) => a.point.distanceTo(here).compareTo(b.point.distanceTo(here)))).take(3),
  ];
  final reach = await ref.read(roadsProvider).reach(here, [for (final p in near) p.point], RouteOptions(avoid: danger));
  final options = [
    for (final (i, p) in near.indexed)
      if (reach?[i].seconds case final seconds?)
        Option(place: p, metres: reach![i].metres!, seconds: seconds, byRoad: true)
      else
        Option(
          place: p,
          metres: here.distanceTo(p.point) * 1.33,
          seconds: here.distanceTo(p.point) * 1.33 / 1.25,
          byRoad: false,
        ),
  ];
  return [
    for (final kind in _kinds)
      ?([
        for (final o in options)
          if (o.place.kind == kind) o,
      ]..sort((a, b) => a.seconds.compareTo(b.seconds))).firstOrNull,
  ];
});
