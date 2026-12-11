import 'dart:async';
import 'dart:math';

import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/features/alerts/alert.dart';
import 'package:disaster_evacuation_app/features/alerts/quake_service.dart';
import 'package:disaster_evacuation_app/features/alerts/sachet_service.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/practice/practice.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:disaster_evacuation_app/features/weather/weather_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final alertsProvider = AsyncNotifierProvider<AlertsNotifier, AlertsSnapshot>(AlertsNotifier.new);

class AlertsNotifier extends AsyncNotifier<AlertsSnapshot> {
  Timer? _timer, _retry;

  /// How long to wait after a failed check. It doubles each time, so a long outage does not drain the battery.
  var _wait = _firstWait;
  static const _firstWait = Duration(seconds: 15);

  @override
  Future<AlertsSnapshot> build() async {
    _timer = Timer.periodic(const Duration(minutes: 10), (_) => refresh());
    ref.onDispose(() {
      _timer?.cancel();
      _retry?.cancel();
    });
    // A new district may be covered by a warning whose area has not been downloaded yet.
    ref.listen(locationProvider.select((l) => l.district), (_, _) => refresh());
    ref.listen(settingsProvider.select((s) => s.saved), (_, _) => refresh());
    unawaited(Future.microtask(refresh));
    return ref.read(sachetProvider).saved();
  }

  var _busy = false;

  Future<void> refresh() async {
    if (_busy) return;
    _busy = true;
    try {
      final next = await ref.read(sachetProvider).refresh([
        ?ref.read(locationProvider).point,
        for (final p in ref.read(settingsProvider).saved) p.point,
      ]);
      if (!ref.mounted) return;
      state = AsyncData(next);
      _retry?.cancel();
      if (next.failed) {
        _retry = Timer(_wait, refresh);
        if (_wait < const Duration(minutes: 4)) _wait *= 2;
      } else {
        _wait = _firstWait;
      }
    } finally {
      _busy = false;
    }
  }
}

/// Warnings that cover the user's position, most serious first. Includes the practice one.
final alertsHereProvider = Provider<List<Alert>>((ref) {
  final practice = ref.watch(practiceProvider);
  final point = ref.watch(locationProvider.select((l) => l.point));
  final snapshot = ref.watch(alertsProvider).value;
  return [?practice?.alert, if (point != null && snapshot != null) ...snapshot.at(point, DateTime.now())];
});

/// Warnings that cover another place, such as home or school.
final alertsAtProvider = Provider.family<List<Alert>, GeoPoint>(
  (ref, point) => ref.watch(alertsProvider).value?.at(point, DateTime.now()) ?? const [],
);

/// Official areas small enough to walk around. Most warnings cover whole districts, and those are only
/// shown as advice, because there is no way to route around them.
final officialDangerProvider = Provider<List<DangerSpot>>(
  (ref) => [
    for (final a in ref.watch(alertsProvider).value?.active(DateTime.now()) ?? const <Alert>[])
      if (a.centre != null && a.areaKm2 > 0 && a.areaKm2 < 12)
        DangerSpot(
          id: a.id,
          centre: a.centre!,
          radius: sqrt(a.areaKm2 / pi) * 1200,
          label: 'Official: ${a.type}',
          added: a.starts,
        ),
  ],
);

final weatherProvider = FutureProvider<Weather?>((ref) async {
  // Again in each new district, but not on every step.
  ref.watch(locationProvider.select((l) => (l.district, l.point == null)));
  final here = ref.read(locationProvider).point;
  if (here == null) return null;
  final weather = await ref.read(weatherServiceProvider).refresh(here);
  if (!ref.mounted) return weather;
  // A saved forecast means there was no internet, so try again soon.
  final fresh = weather != null && DateTime.now().difference(weather.checked).inMinutes < 2;
  final again = Timer(fresh ? const Duration(hours: 1) : const Duration(seconds: 45), ref.invalidateSelf);
  ref.onDispose(again.cancel);
  return weather;
});

final quakesProvider = FutureProvider<List<Quake>>((ref) async {
  ref.watch(locationProvider.select((l) => l.district));
  final here = ref.read(locationProvider).point;
  return here == null ? const [] : fetchQuakes(here);
});
