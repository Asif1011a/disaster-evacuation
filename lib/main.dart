import 'package:disaster_evacuation_app/app/app.dart';
import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/core/store.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await Store.open();
  await store.warm(['settings', 'location', 'danger', 'reports']);
  runApp(
    ProviderScope(
      overrides: [storeProvider.overrideWithValue(store)],
      // The app shows its own message and a "Try again" button instead of retrying silently.
      retry: (_, _) => null,
      child: const SafeEvacApp(),
    ),
  );
}
