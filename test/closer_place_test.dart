import 'dart:io';

import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/store.dart';
import 'package:disaster_evacuation_app/core/voice.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_state.dart';
import 'package:disaster_evacuation_app/features/alerts/sachet_service.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/journey/evac_plan.dart';
import 'package:disaster_evacuation_app/features/journey/journey.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/places/place_rules.dart';
import 'package:disaster_evacuation_app/features/places/places_data.dart';
import 'package:disaster_evacuation_app/features/practice/practice.dart';
import 'package:disaster_evacuation_app/features/routing/road_engine.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// What happens on the way when the road to the chosen place is blocked. Uses the real places and roads.

const _coimbatore = GeoPoint(11.0168, 76.9558);

class _NoAlerts extends AlertsNotifier {
  @override
  Future<AlertsSnapshot> build() async => AlertsSnapshot(alerts: const [], checked: DateTime.now());
}

/// Keeps the words instead of saying them.
class _Words implements Voice {
  final said = <String>[];
  @override
  Future<void> say(String text, {bool english = false}) async => said.add(text);
  @override
  Future<void> stop() async {}
}

Option _hall(String name, double minutes) => Option(
  place: Place(
    kind: PlaceKind.hall,
    name: name,
    point: _coimbatore.move(minutes * 75, name.length * 40),
    district: 'Coimbatore',
    height: 400,
    seaKm: 150,
  ),
  metres: minutes * 75,
  seconds: minutes * 60,
  byRoad: true,
);

EvacPlan _plan(List<Option> options, {bool byRoad = true}) => EvacPlan(
  situation: const Situation(here: _coimbatore, hazard: Hazard.cyclone),
  options: options,
  byRoad: byRoad,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final places = PlacesData.parse(File('assets/data/places.json.gz').readAsBytesSync());
  late Directory folder;
  late _Words voice;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('safeevac');
    voice = _Words();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('flutter.baseflow.com/geolocator_updates_android'),
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('flutter.baseflow.com/geolocator_updates'),
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
  });
  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    folder.deleteSync(recursive: true);
  });

  /// A phone in Coimbatore, with a cyclone drill on.
  Future<ProviderContainer> phone() async {
    final app = ProviderContainer(
      overrides: [
        storeProvider.overrideWithValue(Store(folder)),
        placesProvider.overrideWith((ref) => places),
        alertsProvider.overrideWith(_NoAlerts.new),
        weatherProvider.overrideWith((ref) => null),
        voiceProvider.overrideWithValue(voice),
        roadsProvider.overrideWith((ref) {
          final engine = RoadEngine((name) async {
            final file = File('assets/roads/$name.roads');
            return file.existsSync() ? file.readAsBytesSync() : null;
          });
          ref.onDispose(engine.dispose);
          return engine;
        }),
      ],
    );
    addTearDown(app.dispose);
    await app.read(locationProvider.notifier).take(_coimbatore, accuracy: 5, time: DateTime.now());
    app.read(practiceProvider.notifier).start(_coimbatore, Hazard.cyclone);
    app.listen(journeyProvider, (_, _) {});
    return app;
  }

  Future<List<Option>> safePlaces(ProviderContainer app) async {
    final plan = app.listen(evacPlanProvider((hazard: Hazard.cyclone, mode: TravelMode.walk)).future, (_, _) {});
    final options = (await plan.read())!.options;
    plan.close();
    return options;
  }

  /// Waits until the new route has been found and compared, which ends with the directions being said.
  Future<Journey> settled(ProviderContainer app) async {
    final before = voice.said.length;
    for (var i = 0; i < 400; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
      if (voice.said.skip(before).any((s) => s.contains('to go') || s.contains('no safe way'))) break;
    }
    final journey = app.read(journeyProvider);
    return journey!;
  }

  /// What the Road blocked button does: marks the road 60 m further on.
  void blockRoad(ProviderContainer app) {
    var left = 60.0;
    final points = app.read(journeyProvider)!.plan!.points;
    for (var i = 1; i < points.length; i++) {
      final step = points[i - 1].distanceTo(points[i]);
      if (left <= step) {
        final spot = points[i - 1].move(left, points[i - 1].bearingTo(points[i]));
        return app.read(practiceProvider.notifier).addDanger(spot, 35, 'Road blocked');
      }
      left -= step;
    }
  }

  group('a place is worth changing to', () {
    final near = _hall('Near', 6), far = _hall('Far away', 30);

    test('when it saves a lot of time', () {
      expect(closerPlace(_plan([near, far]), far.place, 30 * 60), near);
    });

    test('but not for a few minutes, or when it is the same place', () {
      expect(closerPlace(_plan([near]), far.place, 8 * 60), isNull);
      expect(closerPlace(_plan([_hall('Near', 25)]), far.place, 30 * 60), isNull);
      expect(closerPlace(_plan([far, near]), far.place, 30 * 60), isNull);
    });

    test('whenever the first place cannot be reached', () {
      expect(closerPlace(_plan([far]), near.place, null), far);
      expect(closerPlace(_plan(const []), near.place, null), isNull);
    });

    test('but never from a straight-line guess', () {
      expect(closerPlace(_plan([near], byRoad: false), far.place, 30 * 60), isNull);
    });
  });

  test('offers a closer safe place when a blocked road makes the way much longer', () async {
    final app = await phone(), best = (await safePlaces(app)).first;
    await app.read(journeyProvider.notifier).start(best.place, hazard: Hazard.cyclone);
    expect(app.read(journeyProvider)!.closer, isNull);

    blockRoad(app);
    final journey = await settled(app);
    expect(journey.place.id, best.place.id, reason: 'the app must not change the place by itself');
    expect(journey.plan!.seconds, greaterThan(best.seconds * 2));
    expect(journey.closer, isNotNull);
    expect(journey.closer!.place.id, isNot(best.place.id));
    expect(journey.closer!.seconds, lessThan(journey.plan!.seconds / 2));
    expect(voice.said.last, contains(journey.closer!.place.title));
  });

  test('leads to the closer place when the user asks for it', () async {
    final app = await phone(), best = (await safePlaces(app)).first;
    await app.read(journeyProvider.notifier).start(best.place, hazard: Hazard.cyclone);
    blockRoad(app);
    final closer = (await settled(app)).closer!;

    await app.read(journeyProvider.notifier).goCloser();
    final journey = app.read(journeyProvider)!;
    expect(journey.place.id, closer.place.id);
    expect(journey.status, JourneyStatus.going);
    expect(journey.hazard, Hazard.cyclone);
    expect(journey.closer, isNull);
    expect(journey.plan!.seconds, closeTo(closer.seconds, 60));
  });

  test('stays with the chosen place when the user wants to keep going', () async {
    final app = await phone(), best = (await safePlaces(app)).first;
    await app.read(journeyProvider.notifier).start(best.place, hazard: Hazard.cyclone);
    blockRoad(app);
    final offered = await settled(app);
    expect(offered.closer, isNotNull);

    app.read(journeyProvider.notifier).keepGoing();
    final journey = app.read(journeyProvider)!;
    expect(journey.closer, isNull);
    expect(journey.place.id, best.place.id);
    expect(journey.plan, offered.plan);
  });

  test('offers nothing while the chosen place is still the quickest', () async {
    final app = await phone(), best = (await safePlaces(app)).first;
    await app.read(journeyProvider.notifier).start(best.place, hazard: Hazard.cyclone);
    final before = app.read(journeyProvider)!.plan!.seconds;
    app.read(practiceProvider.notifier).addDanger(_coimbatore.move(2500, 180), 35, 'Far away');
    final journey = await settled(app);
    expect(journey.plan!.seconds, closeTo(before, 1));
    expect(journey.closer, isNull);
  });

  test('offers another place when no safe way is left', () async {
    final app = await phone(), best = (await safePlaces(app)).first;
    await app.read(journeyProvider.notifier).start(best.place, hazard: Hazard.cyclone);
    app.read(practiceProvider.notifier).addDanger(best.place.point, 120, 'Fallen tree');
    final journey = await settled(app);
    expect(journey.status, JourneyStatus.noSafeWay);
    expect(journey.closer, isNotNull);
    expect(journey.closer!.place.id, isNot(best.place.id));
  });

  test('never questions a way that is not about a danger, such as the way home', () async {
    final app = await phone(), best = (await safePlaces(app)).first;
    await app.read(journeyProvider.notifier).start(best.place);
    blockRoad(app);
    expect((await settled(app)).closer, isNull);
  });
}
