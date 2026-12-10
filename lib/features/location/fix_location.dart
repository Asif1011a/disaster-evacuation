import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

/// Asks for location in whatever way is needed: the permission question, or the right settings page.
Future<void> fixLocation(BuildContext context, WidgetRef ref) async {
  final problem = ref.read(locationProvider).problem;
  if (problem == LocationProblem.off) await Geolocator.openLocationSettings();
  if (problem == LocationProblem.blocked) await Geolocator.openAppSettings();
  await ref.read(locationProvider.notifier).locate(ask: true);
}
