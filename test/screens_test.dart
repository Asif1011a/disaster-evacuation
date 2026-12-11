import 'dart:async';
import 'dart:io';

import 'package:disaster_evacuation_app/app/app.dart';
import 'package:disaster_evacuation_app/app/navigation.dart';
import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/app/theme.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/store.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/alerts/alert.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_screen.dart';
import 'package:disaster_evacuation_app/features/alerts/alerts_state.dart';
import 'package:disaster_evacuation_app/features/alerts/sachet_service.dart';
import 'package:disaster_evacuation_app/features/guides/guides_data.dart';
import 'package:disaster_evacuation_app/features/guides/guides_screen.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/home/welcome_screen.dart';
import 'package:disaster_evacuation_app/features/home/home_answer.dart';
import 'package:disaster_evacuation_app/features/journey/evac_plan.dart';
import 'package:disaster_evacuation_app/features/journey/journey.dart';
import 'package:disaster_evacuation_app/features/journey/journey_panels.dart';
import 'package:disaster_evacuation_app/features/map/map_files.dart';
import 'package:disaster_evacuation_app/features/me/me_screen.dart';
import 'package:disaster_evacuation_app/features/me/medical_id.dart';
import 'package:disaster_evacuation_app/features/places/nearest_help.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/places/place_rules.dart';
import 'package:disaster_evacuation_app/features/places/places_data.dart';
import 'package:disaster_evacuation_app/features/places/search_screen.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:disaster_evacuation_app/features/routing/route_progress.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:disaster_evacuation_app/features/sos/sos_screen.dart';
import 'package:disaster_evacuation_app/features/weather/weather_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Opens every screen on a small phone with large text, in both languages and in dark mode. A text or button
// that does not fit counts as a failure.

const _here = GeoPoint(13.05, 80.25);

final _hospital = Place(
  kind: PlaceKind.hospital,
  name: 'Government Multi Super Speciality Hospital, Omandurar Estate',
  point: _here.move(900, 40),
  district: 'Chennai',
  height: 8,
  seaKm: 1.4,
);

final _closer = Option(
  place: Place(
    kind: PlaceKind.school,
    name: 'Corporation Girls Higher Secondary School, Dr. Radhakrishnan Salai',
    point: _here.move(400, 200),
    district: 'Chennai',
    height: 9,
    seaKm: 1.6,
  ),
  metres: 440,
  seconds: 360,
  byRoad: true,
);

final _alert = Alert(
  id: 'a',
  type: 'Very Heavy Rain',
  level: AlertLevel.red,
  area: 'Chennai, Tiruvallur, Kanchipuram, Chengalpattu and Viluppuram districts',
  message: 'Very heavy rain is very likely at isolated places.',
  source: 'IMD Chennai',
  starts: DateTime.now().subtract(const Duration(hours: 1)),
  ends: DateTime.now().add(const Duration(hours: 5)),
  centre: _here,
  areaKm2: 900,
  shape: [
    GeoShape([for (var b = 0; b < 360; b += 45) _here.move(20000, b.toDouble())]),
  ],
);

Weather _weather() {
  final now = DateTime.now();
  return Weather(
    checked: now,
    temperature: 34,
    feels: 43,
    code: 95,
    windSpeed: 20,
    windFrom: 90,
    hours: [for (var h = 0; h < 48; h++) (time: now.add(Duration(hours: h)), rain: 9, gust: 72)],
    days: [
      for (var d = 0; d < 7; d++)
        (date: now.add(Duration(days: d)), code: 95, high: 36, low: 27, feels: 44, rain: 120, gust: 80),
    ],
    airQuality: 180,
    waves: 3.4,
  );
}

class _Alerts extends AlertsNotifier {
  @override
  Future<AlertsSnapshot> build() async => AlertsSnapshot(alerts: [_alert], checked: DateTime.now());
  @override
  Future<void> refresh() async {}
}

Journey _journey(JourneyStatus status, {Option? closer}) {
  final plan = RoutePlan(
    points: [_here, _here.move(300, 0), _hospital.point],
    metres: 900,
    seconds: 700,
    mode: TravelMode.walk,
    climb: 0,
    steps: [
      const RouteStep(turn: Turn.start, road: '', at: 0, point: _here),
      RouteStep(
        turn: Turn.sharpRight,
        road: 'Dr. Radhakrishnan Salai Service Road',
        at: 100,
        point: _here.move(300, 0),
      ),
      RouteStep(turn: Turn.arrive, road: '', at: 900, point: _hospital.point),
    ],
  );
  return Journey(
    place: _hospital,
    hazard: Hazard.medical,
    mode: TravelMode.walk,
    status: status,
    closer: closer,
    plan: status == JourneyStatus.going ? plan : null,
    progress: status == JourneyStatus.going ? RouteFollower(plan).update(_here) : null,
  );
}

void main() {
  late Directory folder;
  late PlacesData places;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final roboto = FontLoader('Roboto');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      roboto.addFont(File('$fonts/Roboto-$weight.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
    }
    final icons = FontLoader('MaterialIcons')
      ..addFont(File('$fonts/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.sublistView(b)));
    await Future.wait([roboto.load(), icons.load()]);
    places = PlacesData.parse(File('assets/data/places.json.gz').readAsBytesSync());
  });

  setUp(() => folder = Directory.systemTemp.createTempSync('safeevac'));
  tearDown(() {
    Language.current = Language.english;
    folder.deleteSync(recursive: true);
  });

  Future<void> show(
    WidgetTester tester,
    Widget? screen, {
    Language language = Language.english,
    bool dark = false,
    double text = 1,
    Choice? choice,
  }) async {
    tester.view
      ..physicalSize = const Size(360, 740)
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 24, bottom: 16);
    addTearDown(tester.view.reset);
    tester.platformDispatcher
      ..textScaleFactorTestValue = text
      ..platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    Language.current = language;
    // There is no GPS here, so answer as a phone with location switched off.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter.baseflow.com/geolocator'),
      (call) async => call.method == 'isLocationServiceEnabled' ? false : null,
    );
    final store = Store(folder);
    await tester.runAsync(() async {
      await store.write('location', {
        'point': _here.toJson(),
        'accuracy': 8.0,
        'time': DateTime.now().toIso8601String(),
        'district': 'Chennai',
        'chosen': false,
      });
      await store.write(
        'settings',
        AppSettings(
          welcomed: true,
          name: 'Asha',
          language: language,
          contacts: const [Contact('Venkatasubramanian Krishnamurthy', '9000000000')],
          medical: const {MedicalField.blood: 'O+', MedicalField.allergies: 'Penicillin'},
          saved: const [SavedPlace(kind: SavedKind.home, name: 'Home', point: _here)],
        ).toJson(),
      );
      await store.warm(['settings', 'location', 'danger', 'reports']);
    });
    final near = [
      for (final p in shortlist(places.places, const Situation(here: _here, hazard: Hazard.flood)))
        Option(place: p, metres: 900, seconds: 700, byRoad: true),
    ];
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          storeProvider.overrideWithValue(store),
          placesProvider.overrideWith((ref) => places),
          alertsProvider.overrideWith(_Alerts.new),
          weatherProvider.overrideWith((ref) => _weather()),
          quakesProvider.overrideWith((ref) => const []),
          nearestHelpProvider.overrideWith((ref) => near.take(3).toList()),
          evacPlanProvider.overrideWith(
            (ref, request) => EvacPlan(
              situation: Situation(here: _here, hazard: request.hazard),
              options: near,
              byRoad: true,
            ),
          ),
          mapFilesProvider.overrideWith((ref) => Completer<MapFiles>().future),
        ],
        retry: (_, _) => null,
        child: screen == null
            ? const SafeEvacApp()
            : MaterialApp(theme: buildTheme(Brightness.light), darkTheme: buildTheme(Brightness.dark), home: screen),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Scrolls to the bottom, so everything gets laid out.
  Future<void> scroll(WidgetTester tester) async {
    final lists = find.byType(Scrollable);
    if (lists.evaluate().isEmpty) return;
    for (var i = 0; i < 12; i++) {
      await tester.drag(lists.first, const Offset(0, -500), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  final screens = <String, Widget? Function()>{
    'home': () => null,
    'welcome': () => const WelcomeScreen(),
    'alerts': () => const Scaffold(body: AlertsScreen()),
    'one alert': () => AlertScreen(_alert),
    'SOS': () => const Scaffold(body: SosScreen()),
    'learn': () => const Scaffold(body: GuidesScreen()),
    'CPR guide': () => GuideScreen(firstAidGuides.first),
    'me': () => const Scaffold(body: MeScreen()),
    'medical ID': () => const MedicalScreen(),
    'emergency bag': () => const KitScreen(),
    'sources': () => const SourcesScreen(),
    'search': () => const SearchScreen(),
    for (final s in JourneyStatus.values)
      'directions, ${s.name}': () => Scaffold(
        body: Column(children: [DirectionBanner(_journey(s)), const Spacer(), JourneyControls(_journey(s))]),
      ),
    for (final s in [JourneyStatus.going, JourneyStatus.noSafeWay])
      'directions, ${s.name}, with a closer place': () {
        final journey = _journey(s, closer: _closer);
        return Scaffold(body: Column(children: [DirectionBanner(journey), const Spacer(), JourneyControls(journey)]));
      },
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    testWidgets('$name fits on a small phone', (tester) async {
      for (final (language, dark, text) in [
        (Language.english, false, 1.0),
        (Language.english, true, 1.5),
        (Language.tamil, false, 1.0),
      ]) {
        await show(tester, screen(), language: language, dark: dark, text: text);
        await scroll(tester);
        final problem = tester.takeException();
        expect(
          problem,
          isNull,
          reason: '${language.name}, text x$text: ${problem is FlutterError ? problem.toStringDeep() : problem}',
        );
      }
      // Stops timers that the screen started.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('a closer safe place is named, with the time to it and a way to change', (tester) async {
    await show(tester, Scaffold(body: JourneyControls(_journey(JourneyStatus.going))));
    expect(find.text('Go there'), findsNothing);
    await show(tester, Scaffold(body: JourneyControls(_journey(JourneyStatus.going, closer: _closer))));
    expect(find.text('Closer safe place'), findsOneWidget);
    expect(find.text(_closer.place.title), findsOneWidget);
    expect(find.textContaining('6 min'), findsOneWidget);
    expect(find.text('Go there'), findsOneWidget);
    expect(find.text('Keep going'), findsOneWidget);
    expect(find.text('Road blocked'), findsNothing, reason: 'one decision at a time');
    // There is no way left to keep going on.
    await show(tester, Scaffold(body: JourneyControls(_journey(JourneyStatus.noSafeWay, closer: _closer))));
    expect(find.text('Go there'), findsOneWidget);
    expect(find.text('Keep going'), findsNothing);
  });

  testWidgets('the direction text is white on its coloured card', (tester) async {
    await show(tester, Scaffold(body: DirectionBanner(_journey(JourneyStatus.going))));
    final words = find.textContaining('Dr. Radhakrishnan Salai');
    final style = DefaultTextStyle.of(tester.element(words.first)).style.merge(tester.widget<Text>(words.first).style);
    expect(style.color, Colors.white);
  });

  testWidgets('a warning here shows on the home screen and the Alerts tab', (tester) async {
    await show(tester, null);
    expect(find.text('Very Heavy Rain'), findsOneWidget);
    expect(find.textContaining('Take action'), findsOneWidget);
    expect(find.text('No warnings here'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the home screen answers for the danger in the warning, then for the one tapped', (tester) async {
    await show(tester, null);
    expect(find.text('Flood · Nearest safe place'), findsOneWidget);
    expect(find.text('12 min'), findsWidgets);
    expect(find.text('Not confirmed open'), findsOneWidget);
    await tester.ensureVisible(find.text('Cyclone', skipOffstage: false));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Cyclone'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Cyclone · Nearest safe place', skipOffstage: false), findsOneWidget);

    final container = ProviderScope.containerOf(tester.element(find.byType(AnswerCard, skipOffstage: false)));
    await tester.ensureVisible(find.text('Go', skipOffstage: false));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(container.read(choiceProvider)?.hazard, Hazard.cyclone);
    expect(find.textContaining('Leave the coast'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('SOS needs a two second hold, so a tap cannot start it', (tester) async {
    await show(tester, const Scaffold(body: SosScreen()));
    await tester.tap(find.text('SOS').last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Hold for 2 seconds'), findsOneWidget);
    expect(find.text('SOS is on'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
