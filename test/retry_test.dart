import 'dart:io';

import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/core/store.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_state.dart';
import 'package:disaster_evacuation_app/features/alerts/sachet_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fails until the internet is back, and counts how often it was asked.
class _Sachet extends Fake implements SachetService {
  var online = false;
  var asked = 0;

  @override
  Future<AlertsSnapshot> saved() async => const AlertsSnapshot(alerts: [], checked: null);

  @override
  Future<AlertsSnapshot> refresh(Object near) async {
    asked++;
    return AlertsSnapshot(alerts: const [], checked: online ? DateTime.now() : null, failed: !online);
  }
}

void main() {
  testWidgets('warnings are checked again soon after a failure, then less and less often', (tester) async {
    final folder = Directory.systemTemp.createTempSync('safeevac'), sachet = _Sachet();
    addTearDown(() => folder.deleteSync(recursive: true));
    final app = ProviderContainer(
      overrides: [storeProvider.overrideWithValue(Store(folder)), sachetProvider.overrideWithValue(sachet)],
    );
    app.listen(alertsProvider, (_, _) {});
    await tester.pump(const Duration(seconds: 1));
    expect(sachet.asked, 1);
    expect(app.read(alertsProvider).value?.checked, isNull);

    await tester.pump(const Duration(seconds: 15));
    expect(sachet.asked, 2);
    await tester.pump(const Duration(seconds: 15));
    expect(sachet.asked, 2);

    sachet.online = true;
    await tester.pump(const Duration(seconds: 16));
    expect(sachet.asked, 3);
    expect(app.read(alertsProvider).value?.checked, isNotNull);

    // Nothing more until the normal check every ten minutes.
    await tester.pump(const Duration(minutes: 5));
    expect(sachet.asked, 3);
    app.dispose();
  });
}
