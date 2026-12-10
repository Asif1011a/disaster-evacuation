import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/store.dart';
import 'package:disaster_evacuation_app/features/alerts/alert.dart';
import 'package:http/http.dart' as http;

class AlertsSnapshot {
  const AlertsSnapshot({required this.alerts, required this.checked, this.failed = false});

  final List<Alert> alerts;

  /// When the list was last downloaded. Null when it never was.
  final DateTime? checked;

  /// True when the latest try failed and these are saved warnings.
  final bool failed;

  List<Alert> active(DateTime now) => [
    for (final a in alerts)
      if (a.isActive(now)) a,
  ];

  /// Warnings whose official area includes [p], most serious first.
  List<Alert> at(GeoPoint p, DateTime now) =>
      active(now).where((a) => a.shape?.any((s) => s.contains(p)) ?? false).toList()
        ..sort((a, b) => b.level.index.compareTo(a.level.index));
}

/// Downloads official warnings from SACHET. The address has no public documentation, so anything
/// unexpected counts as a failed check and the saved warnings stay in place.
class SachetService {
  SachetService(this._store, [http.Client? client]) : _client = client ?? http.Client();

  final Store _store;
  final http.Client _client;

  static const _base = 'https://sachet.ndma.gov.in/cap_public_website';

  Future<AlertsSnapshot> saved() async {
    final json = await _store.read('alerts');
    if (json is! Map) return const AlertsSnapshot(alerts: [], checked: null);
    return AlertsSnapshot(
      alerts: [for (final a in json['alerts'] as List) Alert.fromJson(a as Map<String, dynamic>)],
      checked: DateTime.parse(json['checked'] as String),
    );
  }

  /// Downloads the list, and the exact areas of warnings that may cover one of the [near] points.
  Future<AlertsSnapshot> refresh(Iterable<GeoPoint> near) async {
    final before = await saved();
    try {
      final list = jsonDecode(await _get('FetchAllAlertDetails'));
      if (list is! List) throw const FormatException('Expected a list of warnings');
      final read = [for (final entry in list) entry is Map<String, dynamic> ? Alert.fromSachet(entry) : null];
      // Warnings that cannot be read must never look like "no warnings".
      if (read.contains(null)) throw const FormatException('A warning could not be read');

      final known = {for (final a in before.alerts) a.id: a.shape};
      final now = DateTime.now();
      final alerts = <Alert>[];
      for (final alert in read.nonNulls.where((a) => a.isActive(now))) {
        final shape = known[alert.id] ?? (near.any((p) => mayCover(alert, p)) ? await _shape(alert.id) : null);
        alerts.add(shape == null ? alert : alert.withShape(shape));
      }
      await _store.write('alerts', {
        'checked': now.toIso8601String(),
        'alerts': [for (final a in alerts) a.toJson()],
      });
      return AlertsSnapshot(alerts: alerts, checked: now);
    } on Exception {
      return AlertsSnapshot(alerts: before.alerts, checked: before.checked, failed: true);
    }
  }

  /// Warnings can be long, thin shapes, so this is generous: it only decides which areas to download.
  static bool mayCover(Alert alert, GeoPoint p) {
    final centre = alert.centre;
    if (centre == null) return true;
    return centre.distanceTo(p) < sqrt(max(alert.areaKm2, 1) / pi) * 4000 + 100000;
  }

  Future<List<GeoShape>> _shape(String id) async {
    final shapes = parseSachetShapes(await _get('FetchPolygonXMLFile?identifier=$id'));
    if (shapes.isEmpty) throw const FormatException('A warning has no area');
    return shapes;
  }

  Future<String> _get(String path) async {
    final reply = await _client.get(Uri.parse('$_base/$path')).timeout(const Duration(seconds: 20));
    if (reply.statusCode != 200) throw http.ClientException('Status ${reply.statusCode}');
    return utf8.decode(reply.bodyBytes);
  }
}
