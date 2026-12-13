import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:material_ui/material_ui.dart';

/// What is happening. Each one changes the first advice, the places offered and the route.
enum Hazard {
  flood(
    'Flood',
    Icons.flood_rounded,
    first: 'Go to higher ground now. Never walk or drive through moving water.',
    stay: 'If water is already around the building, do not go out. Move to the highest floor or roof and call 112.',
    places: [PlaceKind.shelter, PlaceKind.school, PlaceKind.college, PlaceKind.hall, PlaceKind.hospital],
  ),
  cyclone(
    'Cyclone',
    Icons.cyclone_rounded,
    first: 'Leave the coast and weak houses early, before the wind gets strong.',
    stay:
        'If strong wind has started, stay inside a solid building, away from windows. A sudden calm may be the '
        'middle of the storm, and the wind can return.',
    places: [PlaceKind.shelter, PlaceKind.college, PlaceKind.school, PlaceKind.hall],
  ),
  earthquake(
    'Earthquake',
    Icons.vibration_rounded,
    first: 'While it is shaking: drop, take cover under strong furniture, and hold on. Do not run out.',
    stay:
        'When the shaking stops, walk to open ground away from buildings, walls and electric wires. '
        'Expect aftershocks.',
    places: [PlaceKind.open],
  ),
  fire(
    'Fire',
    Icons.local_fire_department_rounded,
    first: 'Get out now, stay low under smoke, and do not use the lift. Then call 101 or 112.',
    stay: 'If you cannot get out, close the door, block the gaps with wet cloth, and signal from a window.',
    places: [PlaceKind.open, PlaceKind.hall, PlaceKind.school, PlaceKind.college, PlaceKind.hospital],
  ),
  tsunami(
    'Tsunami',
    Icons.tsunami_rounded,
    first: 'Move inland and uphill at once, on foot if roads are jammed. Do not wait to see the wave.',
    stay:
        'If you cannot get away in time, go to an upper floor of a strong concrete building. '
        'Later waves can be bigger.',
    places: [PlaceKind.shelter, PlaceKind.college, PlaceKind.school, PlaceKind.hall, PlaceKind.open],
  ),
  landslide(
    'Landslide',
    Icons.landslide_rounded,
    first: 'Move sideways out of the path of the slide, away from slopes, streams and valleys.',
    stay: 'If you cannot escape, curl up tightly and protect your head. Stay away afterwards, as more may fall.',
    places: [PlaceKind.shelter, PlaceKind.school, PlaceKind.college, PlaceKind.hall, PlaceKind.hospital],
  ),
  gasLeak(
    'Gas leak',
    Icons.air_rounded,
    first: 'Move across or against the wind, away from the smell or cloud. Cover your nose and mouth with wet cloth.',
    stay: 'If you cannot leave, go indoors, shut doors and windows, and switch off fans and AC first. No flames.',
    places: [PlaceKind.hospital, PlaceKind.college, PlaceKind.school, PlaceKind.hall, PlaceKind.open],
  ),
  medical(
    'Medical help',
    Icons.medical_services_rounded,
    first: 'Call 108 for an ambulance. Ask them which hospital to go to.',
    stay: 'If moving the person could hurt them more, keep them still and warm, and wait for the ambulance.',
    places: [PlaceKind.hospital],
  );

  const Hazard(this.label, this.icon, {required this.first, required this.stay, required this.places});

  final String label;
  final IconData icon;

  /// The first thing to do.
  final String first;

  /// What to do when leaving is not safe.
  final String stay;

  final List<PlaceKind> places;

  /// The hazard behind an official warning, from the words the authorities use.
  static Hazard? fromAlert(String type) {
    final t = type.toLowerCase();
    bool has(List<String> words) => words.any(t.contains);
    if (has(['tsunami'])) return tsunami;
    if (has(['cyclon', 'gale', 'squall', 'storm surge'])) return cyclone;
    if (has(['landslide', 'mud'])) return landslide;
    if (has(['flood', 'rain', 'inundation', 'cloud burst', 'reservoir', 'high wave', 'swell'])) return flood;
    if (has(['earthquake'])) return earthquake;
    if (has(['fire'])) return fire;
    if (has(['chemical', 'gas leak', 'industrial'])) return gasLeak;
    return null;
  }
}
