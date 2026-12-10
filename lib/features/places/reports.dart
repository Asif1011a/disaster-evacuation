import 'dart:async';

import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_state.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/practice/practice.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Danger the user has marked on this phone. Old reports are dropped, because floods and fires move.
final reportedDangerProvider = NotifierProvider<ReportedDanger, List<DangerSpot>>(ReportedDanger.new);

class ReportedDanger extends Notifier<List<DangerSpot>> {
  static const keepFor = Duration(hours: 48);

  @override
  List<DangerSpot> build() {
    final saved = ref.read(storeProvider).peek(
            'danger', (json) => [for (final d in json as List) DangerSpot.fromJson(d as Map<String, dynamic>)]) ??
        const [];
    final oldest = DateTime.now().subtract(keepFor);
    return [for (final d in saved) if (d.added.isAfter(oldest)) d];
  }

  void add(GeoPoint centre, double radius, String label) {
    final now = DateTime.now();
    _save([...state, DangerSpot(id: 'd${now.microsecondsSinceEpoch}', centre: centre, radius: radius, label: label, added: now)]);
  }

  void remove(String id) => _save([for (final d in state) if (d.id != id) d]);

  void _save(List<DangerSpot> next) {
    state = next;
    unawaited(ref.read(storeProvider).write('danger', [for (final d in next) d.toJson()]));
  }
}

/// Everything routes must stay out of right now.
final dangerProvider = Provider<List<DangerSpot>>((ref) => [
      ...ref.watch(reportedDangerProvider),
      ...ref.watch(officialDangerProvider),
      ...?ref.watch(practiceProvider)?.danger,
    ]);

/// Marks a danger area. During a drill it belongs to the drill and disappears with it.
void markDanger(WidgetRef ref, GeoPoint centre, double radius, String label) =>
    ref.read(practiceProvider) == null
        ? ref.read(reportedDangerProvider.notifier).add(centre, radius, label)
        : ref.read(practiceProvider.notifier).addDanger(centre, radius, label);

typedef PlaceReport = ({bool open, DateTime time});

/// Places the user has checked and marked as open or closed.
final placeReportsProvider = NotifierProvider<PlaceReports, Map<String, PlaceReport>>(PlaceReports.new);

class PlaceReports extends Notifier<Map<String, PlaceReport>> {
  @override
  Map<String, PlaceReport> build() {
    final saved = ref.read(storeProvider).peek('reports', (json) => {
              for (final MapEntry(:key, :value) in (json as Map<String, dynamic>).entries)
                key: (open: value[0] as bool, time: DateTime.parse(value[1] as String)),
            }) ??
        const <String, PlaceReport>{};
    final oldest = DateTime.now().subtract(const Duration(hours: 24));
    return {for (final MapEntry(:key, :value) in saved.entries) if (value.time.isAfter(oldest)) key: value};
  }

  void set(Place place, {required bool? open}) {
    state = {
      for (final MapEntry(:key, :value) in state.entries) if (key != place.id) key: value,
      if (open != null) place.id: (open: open, time: DateTime.now()),
    };
    unawaited(ref.read(storeProvider).write('reports', {
      for (final MapEntry(:key, :value) in state.entries) key: [value.open, value.time.toIso8601String()],
    }));
  }
}
