import 'dart:ui';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/store.dart';
import 'package:disaster_evacuation_app/features/alerts/alert.dart';
import 'package:disaster_evacuation_app/features/alerts/sachet_service.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:workmanager/workmanager.dart';

const _task = 'check-warnings';

/// Switches background checks on or off. Returns false when notifications are not allowed.
Future<bool> setBackgroundChecks({required bool on}) async {
  if (!on) {
    await Workmanager().cancelByUniqueName(_task);
    return true;
  }
  if (!(await Permission.notification.request()).isGranted) return false;
  await Workmanager().initialize(backgroundMain);
  // Android runs this every 15 minutes at best, and less often to save battery.
  await Workmanager().registerPeriodicTask(
    _task,
    _task,
    frequency: const Duration(minutes: 15),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
  );
  return true;
}

/// Android starts this without the app being open.
@pragma('vm:entry-point')
void backgroundMain() {
  Workmanager().executeTask((_, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    final store = await Store.open();
    final fresh = await newWarnings(store, SachetService(store));
    for (final (alert, where) in fresh) {
      await _notify(alert, where);
    }
    return true;
  });
}

/// Warnings the user has not been told about yet, with the saved place each one covers. The place is
/// null when it covers where they were last.
Future<List<(Alert, String?)>> newWarnings(Store store, SachetService service, {DateTime? now}) async {
  final where = await store.read('location'), settings = await store.read('settings');
  final points = <(GeoPoint, String?)>[
    if (where is Map) (GeoPoint.fromJson(where['point'] as List), null),
    if (settings is Map)
      for (final p in settings['saved'] as List? ?? const [])
        if (SavedPlace.fromJson(p as Map<String, dynamic>) case final saved) (saved.point, saved.name),
  ];
  if (points.isEmpty) return const [];
  final snapshot = await service.refresh([for (final (point, _) in points) point]);
  if (snapshot.failed) return const [];
  final here = <String, (Alert, String?)>{};
  for (final (point, name) in points) {
    for (final a in snapshot.at(point, now ?? DateTime.now())) {
      here.putIfAbsent(a.id, () => (a, name));
    }
  }
  final told = {for (final id in (await store.read('told') as List?) ?? const []) '$id'};
  final fresh = [for (final found in here.values) if (!told.contains(found.$1.id)) found];
  // Keep only warnings that are still listed, so the file stays small.
  final listed = {for (final a in snapshot.alerts) a.id};
  await store.write('told', [...told.where(listed.contains), for (final (a, _) in fresh) a.id]);
  return fresh;
}

Future<void> _notify(Alert alert, String? where) async {
  final notifications = FlutterLocalNotificationsPlugin();
  await notifications.initialize(
    settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_warning')),
  );
  await notifications.show(
    id: alert.id.hashCode & 0x7FFFFFFF,
    title: '${alert.level.label}: ${alert.type}${where == null ? '' : ' ($where)'}',
    body: alert.message.isEmpty ? alert.area : alert.message,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        'warnings',
        'Official warnings',
        channelDescription: 'Government warnings for where you are and your saved places',
        importance: alert.level == AlertLevel.yellow ? Importance.defaultImportance : Importance.max,
        priority: alert.level == AlertLevel.yellow ? Priority.defaultPriority : Priority.max,
        styleInformation: BigTextStyleInformation(alert.message.isEmpty ? alert.area : alert.message),
        category: AndroidNotificationCategory.alarm,
      ),
    ),
  );
}
