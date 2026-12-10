import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/features/alerts/alert.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A pretend disaster around the user, for drills and demonstrations. It is never saved, never sent
/// anywhere, and every screen says PRACTICE while it is on.
class Practice {
  const Practice({required this.hazard, required this.alert, required this.danger});

  factory Practice.around(GeoPoint here, Hazard hazard, DateTime now) {
    final ring = [for (var b = 0; b < 360; b += 15) here.move(6000, b.toDouble())];
    return Practice(
      hazard: hazard,
      alert: Alert(
        id: 'practice',
        type: 'PRACTICE: ${hazard.label}',
        level: AlertLevel.red,
        area: 'A pretend area around you',
        message: 'This is only a drill. No real ${hazard.label.toLowerCase()} has been reported. '
            'Use it to learn the way to a safe place.',
        source: 'SafeEvac practice mode',
        starts: now,
        ends: now.add(const Duration(hours: 2)),
        centre: here,
        areaKm2: 113,
        shape: [GeoShape(ring)],
      ),
      danger: [
        for (final (i, (metres, bearing, radius)) in const [(450.0, 70.0, 180.0), (700.0, 200.0, 220.0), (900.0, 320.0, 250.0)].indexed)
          DangerSpot(
            id: 'practice$i',
            centre: here.move(metres, bearing),
            radius: radius,
            label: 'Practice ${hazard.label.toLowerCase()} area',
            added: now,
          ),
      ],
    );
  }

  final Hazard hazard;
  final Alert alert;
  final List<DangerSpot> danger;
}

final practiceProvider = NotifierProvider<PracticeNotifier, Practice?>(PracticeNotifier.new);

class PracticeNotifier extends Notifier<Practice?> {
  @override
  Practice? build() => null;

  void start(GeoPoint here, Hazard hazard) => state = Practice.around(here, hazard, DateTime.now());
  void addDanger(GeoPoint centre, double radius, String label) {
    final now = DateTime.now(), practice = state;
    if (practice == null) return;
    state = Practice(hazard: practice.hazard, alert: practice.alert, danger: [
      ...practice.danger,
      DangerSpot(id: 'practice${now.microsecondsSinceEpoch}', centre: centre, radius: radius, label: label, added: now),
    ]);
  }

  void stop() => state = null;
}
