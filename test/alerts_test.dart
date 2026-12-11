import 'dart:convert';
import 'dart:io';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/store.dart';
import 'package:disaster_evacuation_app/features/alerts/alert.dart';
import 'package:disaster_evacuation_app/features/alerts/background_check.dart';
import 'package:disaster_evacuation_app/features/alerts/sachet_service.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _chennai = GeoPoint(13.05, 80.25), _madurai = GeoPoint(9.92, 78.12);

/// A time the way SACHET writes it.
String _ist(DateTime t) {
  final i = t.toUtc().add(const Duration(hours: 5, minutes: 30));
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  String two(int n) => '$n'.padLeft(2, '0');
  return '${days[i.weekday - 1]} ${months[i.month - 1]} ${two(i.day)} '
      '${two(i.hour)}:${two(i.minute)}:${two(i.second)} IST ${i.year}';
}

/// One entry of the SACHET list, with the fields the real one has.
Map<String, dynamic> _entry(String id, {String colour = 'orange', Duration left = const Duration(hours: 3)}) => {
  'identifier': id,
  'disaster_type': 'Very Heavy Rain',
  'severity_color': colour,
  'area_description': 'Chennai',
  'warning_message': 'Heavy rain is likely.',
  'alert_source': 'IMD Chennai',
  'effective_start_time': _ist(DateTime.now().subtract(const Duration(hours: 1))),
  'effective_end_time': _ist(DateTime.now().add(left)),
  'centroid': '80.25,13.05',
  'area_covered': '400',
};

String _area(GeoPoint c) {
  final ring = [(-.1, -.1), (-.1, .1), (.1, .1), (.1, -.1), (-.1, -.1)];
  return '<alert><cap:polygon>${ring.map((d) => '${c.lat + d.$1},${c.lon + d.$2}').join(' ')}</cap:polygon></alert>';
}

void main() {
  late Directory folder;
  late Store store;
  setUp(() {
    folder = Directory.systemTemp.createTempSync('safeevac');
    store = Store(folder);
  });
  tearDown(() => folder.deleteSync(recursive: true));

  SachetService service(Object? list, {int status = 200, GeoPoint area = _chennai}) => SachetService(
    store,
    MockClient(
      (request) async => request.url.path.endsWith('FetchAllAlertDetails')
          ? http.Response(jsonEncode(list), status)
          : http.Response(_area(area), status),
    ),
  );

  test('reads Indian time correctly', () {
    expect(parseSachetTime('Thu Dec 10 17:55:00 IST 2026')!.toUtc(), DateTime.utc(2026, 12, 10, 12, 25));
    expect(parseSachetTime('Tue Jan 5 02:00:00 IST 2027')!.toUtc(), DateTime.utc(2027, 1, 4, 20, 30));
    expect(parseSachetTime('2026-12-10'), isNull);
  });

  test('shows a warning only to people inside its area', () async {
    final s = await service([_entry('a')]).refresh([_chennai]);
    expect(s.failed, isFalse);
    expect(s.at(_chennai, DateTime.now()).single.level, AlertLevel.orange);
    expect(s.at(_chennai, DateTime.now()).single.hazard, Hazard.flood);
    expect(s.at(_madurai, DateTime.now()), isEmpty);
  });

  test('drops warnings that have ended, including while the app is open', () async {
    final s = await service([_entry('old', left: const Duration(minutes: -5)), _entry('now')]).refresh([_chennai]);
    expect(s.alerts.map((a) => a.id), ['now']);
    expect(s.at(_chennai, DateTime.now().add(const Duration(hours: 4))), isEmpty);
  });

  test('a cancelled warning goes away at the next check', () async {
    await service([_entry('a')]).refresh([_chennai]);
    expect((await service(<Object>[]).refresh([_chennai])).alerts, isEmpty);
  });

  test('puts the most serious warning first', () async {
    final s = await service([_entry('y', colour: 'yellow'), _entry('r', colour: 'red'), _entry('o')])
        .refresh([_chennai]);
    expect(s.at(_chennai, DateTime.now()).map((a) => a.level), [AlertLevel.red, AlertLevel.orange, AlertLevel.yellow]);
  });

  test('a failed check keeps the saved warnings and says it failed', () async {
    await service([_entry('a')]).refresh([_chennai]);
    final s = await service(null, status: 500).refresh([_chennai]);
    expect(s.failed, isTrue);
    expect(s.checked, isNotNull);
    expect(s.at(_chennai, DateTime.now()).single.id, 'a');
  });

  test('a warning it cannot read counts as a failed check, never as "no warnings"', () async {
    for (final broken in [
      [_entry('a')..remove('effective_end_time')],
      ['text'],
      {'message': 'changed'},
    ]) {
      final s = await service(broken).refresh([_chennai]);
      expect(s.failed, isTrue);
      expect(s.checked, isNull);
    }
  });

  group('background check', () {
    Future<void> at(GeoPoint p) => store.write('location', {'point': p.toJson()});

    test('tells about each warning once', () async {
      await at(_chennai);
      final first = await newWarnings(store, service([_entry('a')]));
      expect(first.single.$1.id, 'a');
      expect(first.single.$2, isNull);
      expect(await newWarnings(store, service([_entry('a')])), isEmpty);
      expect((await newWarnings(store, service([_entry('a'), _entry('b')]))).single.$1.id, 'b');
    });

    test('tells about a saved place when the phone is somewhere else', () async {
      await at(_madurai);
      await store.write('settings', {
        'saved': [
          {'kind': 'home', 'name': 'Home', 'point': _chennai.toJson()},
        ],
      });
      final found = await newWarnings(store, service([_entry('a')]));
      expect(found.single.$2, 'Home');
    });

    test('stays quiet when the area is elsewhere, the check fails or no place is known', () async {
      expect(await newWarnings(store, service([_entry('a')])), isEmpty);
      await at(_madurai);
      expect(await newWarnings(store, service([_entry('a')])), isEmpty);
      expect(await newWarnings(store, service(null, status: 503)), isEmpty);
    });
  });
}
