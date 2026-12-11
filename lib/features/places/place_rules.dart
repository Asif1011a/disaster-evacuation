import 'dart:math';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';

/// What we know about the person's surroundings when choosing where to send them.
class Situation {
  const Situation({
    required this.here,
    required this.hazard,
    this.height,
    this.danger = const [],
    this.windFrom,
    this.closed = const {},
  });

  final GeoPoint here;
  final Hazard hazard;

  /// Ground height here in metres, when known.
  final double? height;
  final List<DangerSpot> danger;

  /// The direction the wind blows from, in degrees, when known.
  final double? windFrom;

  /// Places the person has marked as closed or unsafe.
  final Set<String> closed;
}

/// Hospitals that cannot treat a general emergency, judged by their names.
final _specialist = RegExp(
  r'\b(eye|dental|dentist|teeth|ayur\w*|siddha|homoe?o\w*|unani|naturopathy|yoga|skin|hair|cosmetic|fertility|ivf|'
  r'scans?|diagnostics?|labs?|laser|physio\w*|veterinary|animal|pets?|rehab\w*|de-?addiction|psychiatr\w*|leprosy|'
  r'nethralaya|netralaya|acupuncture|ent)\b',
  caseSensitive: false,
);

/// Decides whether a place makes sense for a disaster. Returns false for places that could be deadly,
/// such as a beachside hall in a cyclone.
bool isSuitable(Place place, Situation s) {
  if (!s.hazard.places.contains(place.kind) || s.closed.contains(place.id)) return false;
  if (place.kind == PlaceKind.hospital && _specialist.hasMatch(place.name)) return false;
  if (s.danger.any((d) => d.centre.distanceTo(place.point) <= d.radius + 100)) return false;
  switch (s.hazard) {
    case Hazard.flood:
      if (place.seaKm < 1 && place.height < 6) return false;
      return s.height == null || place.height >= s.height! - 2;
    case Hazard.cyclone:
      return place.seaKm >= 5 || (place.seaKm >= 2 && place.height >= 8);
    case Hazard.tsunami:
      return place.seaKm >= 3 || place.height >= 30;
    case Hazard.gasLeak:
      if (s.windFrom == null) return true;
      final downwind = (s.windFrom! + 180) % 360;
      return turnBetween(downwind, s.here.bearingTo(place.point)).abs() > 50;
    case Hazard.earthquake || Hazard.fire || Hazard.landslide || Hazard.medical:
      return true;
  }
}

/// The places worth checking by road: suitable and close, with the most useful kinds first.
List<Place> shortlist(Iterable<Place> places, Situation s, {int count = 24, double within = 30000}) {
  final near = <(double, Place)>[];
  for (final p in places) {
    // A quick test first: there are thousands of places.
    if ((p.point.lat - s.here.lat).abs() > within / 110000) continue;
    final d = s.here.distanceTo(p.point);
    if (d <= within && isSuitable(p, s)) near.add((d * _preference(p, s), p));
  }
  near.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, p) in near.take(count)) p];
}

/// Below 1 makes a place count as closer than it is, above 1 as further away.
double _preference(Place p, Situation s) {
  var f = 1.0;
  if (p.kind == PlaceKind.shelter) f *= 0.5;
  // Districts usually open government schools as relief camps.
  if (p.government && p.kind != PlaceKind.hospital) f *= 0.75;
  if (p.kind == PlaceKind.hospital && s.hazard != Hazard.medical) f *= 2; // Leave beds for the injured.
  if (p.emergencyRoom && s.hazard == Hazard.medical) f *= 0.7;
  if (p.name.isEmpty) f *= 1.3;
  if (s.hazard == Hazard.flood && s.height != null) f *= 1 - min(max(p.height - s.height!, 0), 10) * 0.02;
  return f;
}

/// A suitable place with the journey to it.
class Option {
  const Option({required this.place, required this.metres, required this.seconds, required this.byRoad});

  final Place place;
  final double metres;
  final double seconds;

  /// False when there are no offline roads here, so this is only a straight-line estimate.
  final bool byRoad;
}

/// Orders the options by travel time, adjusted for how useful each place is.
List<Option> rank(List<Option> options, Situation s) => [...options]
  ..sort((a, b) => (a.seconds * _preference(a.place, s)).compareTo(b.seconds * _preference(b.place, s)));

/// Short facts that explain why a place was chosen.
List<String> reasons(Place p, Situation s) => [
  if (p.kind == PlaceKind.shelter) 'Marked as a shelter',
  if (p.government && p.kind != PlaceKind.hospital) 'Government building',
  if (p.emergencyRoom) 'Has an emergency room',
  if (s.hazard == Hazard.flood && s.height != null && p.height - s.height! >= 3)
    tr('About {0} m higher than you', [(p.height - s.height!).round()]),
  if ((s.hazard == Hazard.cyclone || s.hazard == Hazard.tsunami) && p.seaKm < 60)
    tr('{0} km from the sea', [p.seaKm.round()]),
  if (s.hazard == Hazard.tsunami && p.height >= 30) tr('{0} m above the sea', [p.height]),
  if (s.hazard == Hazard.gasLeak && s.windFrom != null) 'Not downwind of you',
];
