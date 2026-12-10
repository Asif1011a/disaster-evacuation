import 'package:disaster_evacuation_app/core/store.dart';
import 'package:disaster_evacuation_app/features/alerts/sachet_service.dart';
import 'package:disaster_evacuation_app/features/places/places_data.dart';
import 'package:disaster_evacuation_app/features/routing/road_engine.dart';
import 'package:disaster_evacuation_app/features/weather/weather_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opened in main() before the app starts.
final storeProvider = Provider<Store>((ref) => throw StateError('The store was not opened'));

final placesProvider = FutureProvider<PlacesData>((ref) => PlacesData.load());

final sachetProvider = Provider((ref) => SachetService(ref.watch(storeProvider)));
final weatherServiceProvider = Provider((ref) => WeatherService(ref.watch(storeProvider)));

final roadsProvider = Provider<RoadEngine>((ref) {
  final engine = RoadEngine(_loadSquare);
  ref.onDispose(engine.dispose);
  return engine;
});

Future<Uint8List?> _loadSquare(String name) async {
  try {
    final data = await rootBundle.load('assets/roads/$name.roads');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } on FlutterError {
    return null; // No roads there: the sea, or outside Tamil Nadu.
  }
}
