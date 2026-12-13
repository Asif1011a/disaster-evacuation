import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_state.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/places/place_rules.dart';
import 'package:disaster_evacuation_app/features/places/places_data.dart';
import 'package:disaster_evacuation_app/features/places/reports.dart';
import 'package:disaster_evacuation_app/features/routing/road_engine.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where to go, best choice first.
class EvacPlan {
  const EvacPlan({required this.situation, required this.options, required this.byRoad});

  final Situation situation;
  final List<Option> options;

  /// False when there are no offline roads here, so times are straight-line guesses.
  final bool byRoad;
}

/// The best safe place when it is worth changing to on the way, or null when it is better to carry on.
/// [seconds] is the time left to [going], or null when no safe way there is left.
Option? closerPlace(EvacPlan plan, Place going, double? seconds) {
  final best = plan.options.firstOrNull;
  if (best == null || !plan.byRoad || best.place.id == going.id) return null;
  // Changing your mind on the way costs time too, so a small saving is not worth it.
  final worthIt = seconds == null || (seconds - best.seconds >= 300 && best.seconds < seconds * 2 / 3);
  return worthIt ? best : null;
}

typedef PlanRequest = ({Hazard hazard, TravelMode mode});

final evacPlanProvider = FutureProvider.autoDispose.family<EvacPlan?, PlanRequest>((ref, request) async {
  ref.watch(roughPointProvider);
  final here = ref.read(locationProvider).point;
  if (here == null) return null;
  final danger = ref.watch(dangerProvider), reports = ref.watch(placeReportsProvider);
  final places = await ref.watch(placesProvider.future);
  return findSafePlaces(
    places: places,
    roads: ref.read(roadsProvider),
    here: here,
    request: request,
    danger: danger,
    closed: {for (final MapEntry(:key, :value) in reports.entries) if (!value.open) key},
    windFrom: ref.read(weatherProvider).value?.windFrom,
  );
});

Future<EvacPlan> findSafePlaces({
  required PlacesData places,
  required RoadEngine roads,
  required GeoPoint here,
  required PlanRequest request,
  List<DangerSpot> danger = const [],
  Set<String> closed = const {},
  double? windFrom,
}) async {
  final situation = Situation(
    here: here,
    hazard: request.hazard,
    height: places.heightAt(here),
    danger: danger,
    windFrom: windFrom,
    closed: closed,
  );
  final near = shortlist(places.places, situation, within: 22000);
  final options = RouteOptions(mode: request.mode, flood: request.hazard == Hazard.flood, avoid: danger);
  final reach = near.isEmpty ? null : await roads.reach(here, [for (final p in near) p.point], options);
  if (reach == null) {
    // No roads here. Show the nearest places as the crow flies, plus a third for bends in the road.
    final pace = request.mode == TravelMode.walk ? 1.25 : 8.0;
    final far = near.isNotEmpty ? near : shortlist(places.places, situation, within: 150000);
    return EvacPlan(
      situation: situation,
      byRoad: false,
      options: rank([
        for (final p in far)
          if (here.distanceTo(p.point) * 1.33 case final metres)
            Option(place: p, metres: metres, seconds: metres / pace, byRoad: false),
      ], situation),
    );
  }
  return EvacPlan(
    situation: situation,
    byRoad: true,
    options: rank([
      for (final (i, r) in reach.indexed)
        if (r.seconds != null && r.metres != null)
          Option(place: near[i], metres: r.metres!, seconds: r.seconds!, byRoad: true),
    ], situation),
  );
}
