import 'package:disaster_evacuation_app/app/app_state.dart';
import 'package:disaster_evacuation_app/core/location/location_service.dart';
import 'package:disaster_evacuation_app/core/network/network_service.dart';
import 'package:disaster_evacuation_app/features/home/home_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

Widget _home(AppState state) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: state),
        ChangeNotifierProvider(create: (_) => LocationService()),
        ChangeNotifierProvider(create: (_) => NetworkService()),
      ],
      child: MaterialApp(home: HomeScreen()),
    );

void main() {
  final spoken = <String>[];

  setUp(() {
    spoken.clear();
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (call) async {
      if (call.method == 'speak') spoken.add('${call.arguments}');
      return 1;
    });
  });

  // The home screen animates forever, so these tests use pump, not pumpAndSettle.
  testWidgets('home shows every disaster type', (tester) async {
    await tester.pumpWidget(_home(AppState()));
    await tester.pump();

    expect(find.text('SafeEvac'), findsOneWidget);
    for (final type in ['Flood', 'Fire', 'Earthquake', 'Cyclone']) {
      expect(find.text(type, skipOffstage: false), findsOneWidget);
    }
  });

  testWidgets('choosing a disaster selects it and says it aloud', (tester) async {
    final state = AppState();
    await tester.pumpWidget(_home(state));
    await tester.ensureVisible(find.text('Flood'));
    await tester.pump();
    await tester.tap(find.text('Flood'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(state.selectedDisaster, 'Flood');
    expect(spoken.single, contains('Flood emergency selected'));
  });

  testWidgets('the emergency button lists the emergency contacts', (tester) async {
    await tester.pumpWidget(_home(AppState()));
    await tester.tap(find.text('EMERGENCY CALL'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Police'), findsOneWidget);
    expect(find.text('Ambulance'), findsOneWidget);
  });
}
