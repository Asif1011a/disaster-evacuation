import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:material_ui/material_ui.dart';

/// The order matches KINDS in tool/data/make_places.py.
enum PlaceKind {
  shelter('Shelter', Icons.night_shelter_rounded),
  school('School', Icons.school_rounded),
  college('College', Icons.account_balance_rounded),
  hall('Public hall', Icons.store_mall_directory_rounded),
  hospital('Hospital', Icons.local_hospital_rounded),
  police('Police station', Icons.local_police_rounded),
  fire('Fire station', Icons.fire_truck_rounded),
  open('Open ground', Icons.park_rounded);

  const PlaceKind(this.label, this.icon);
  final String label;
  final IconData icon;
}

class Place {
  const Place({
    required this.kind,
    required this.name,
    required this.point,
    required this.district,
    required this.height,
    required this.seaKm,
    this.tamilName = '',
    this.phone = '',
    this.government = false,
    this.emergencyRoom = false,
  });

  /// One row of assets/data/places.json.gz.
  factory Place.fromRow(List<dynamic> r, List<String> districts) => Place(
    kind: PlaceKind.values[r[0] as int],
    name: r[1] as String,
    tamilName: r[2] as String,
    point: GeoPoint((r[3] as num).toDouble(), (r[4] as num).toDouble()),
    district: districts[r[5] as int],
    height: r[6] as int,
    seaKm: (r[7] as num).toDouble(),
    phone: r[8] as String,
    government: (r[9] as int) & 1 != 0,
    emergencyRoom: (r[9] as int) & 2 != 0,
  );

  final PlaceKind kind;
  final String name;
  final String tamilName;
  final GeoPoint point;
  final String district;

  /// Ground height above the sea, in metres. An estimate.
  final int height;
  final double seaKm;
  final String phone;
  final bool government;
  final bool emergencyRoom;

  String get id => '${kind.index}:${point.lat.toStringAsFixed(5)}:${point.lon.toStringAsFixed(5)}';

  String get title {
    if (Language.current == Language.tamil && tamilName.isNotEmpty) return tamilName;
    return name.isNotEmpty ? name : '${tr(kind.label)} ${tr('(no name on the map)')}';
  }

  /// What we honestly know about this place.
  String get trust => switch (kind) {
    PlaceKind.shelter => 'Marked as a shelter on the map. Check that it is open.',
    PlaceKind.hospital || PlaceKind.police || PlaceKind.fire => 'From the public map. Call first if you can.',
    PlaceKind.open => 'Open ground from the public map.',
    _ => 'Possible shelter, not confirmed open. Call 1077 to check.',
  };
}

class District {
  const District({required this.name, required this.tamilName, required this.box, required this.centre});

  factory District.fromJson(Map<String, dynamic> json) {
    final b = [for (final v in json['box'] as List) (v as num).toDouble()];
    return District(
      name: json['name'] as String,
      tamilName: json['ta'] as String? ?? '',
      box: GeoBox(b[1], b[0], b[3], b[2]),
      centre: GeoPoint.fromJson(json['centre'] as List),
    );
  }

  final String name;
  final String tamilName;
  final GeoBox box;
  final GeoPoint centre;
}
