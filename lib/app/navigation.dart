import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/journey/evac_plan.dart';
import 'package:disaster_evacuation_app/features/journey/journey.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/places/place_rules.dart';
import 'package:disaster_evacuation_app/features/places/reports.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The five main screens, in the order of the bottom bar.
enum AppTab { map, alerts, sos, learn, me }

final tabProvider = NotifierProvider<TabNotifier, AppTab>(TabNotifier.new);

class TabNotifier extends Notifier<AppTab> {
  @override
  AppTab build() => AppTab.map;
  void open(AppTab tab) {
    if (tab == AppTab.map && state == tab) ref.read(mapAgainProvider.notifier).tap();
    state = tab;
  }
}

/// Goes up each time Map is tapped while it is already open, to go back to the start of that screen.
final mapAgainProvider = NotifierProvider<MapAgain, int>(MapAgain.new);

class MapAgain extends Notifier<int> {
  @override
  int build() => 0;
  void tap() => state++;
}

/// The disaster someone is choosing a safe place for, and the place picked so far.
class Choice {
  const Choice(this.hazard, {this.mode = TravelMode.walk, this.placeId});
  final Hazard hazard;
  final TravelMode mode;

  /// Null means the best place.
  final String? placeId;
}

final choiceProvider = NotifierProvider<ChoiceNotifier, Choice?>(ChoiceNotifier.new);

class ChoiceNotifier extends Notifier<Choice?> {
  @override
  Choice? build() => null;
  void start(Hazard hazard) => state = Choice(hazard, mode: state?.mode ?? TravelMode.walk);
  void setMode(TravelMode mode) => state = Choice(state!.hazard, mode: mode, placeId: state!.placeId);
  void pick(Place place) => state = Choice(state!.hazard, mode: state!.mode, placeId: place.id);
  void close() => state = null;
}

/// The safe places for the current choice.
final choicePlanProvider = Provider.autoDispose<AsyncValue<EvacPlan?>>((ref) {
  final choice = ref.watch(choiceProvider);
  // Nothing to choose during a journey.
  if (choice == null || ref.watch(journeyProvider.select((j) => j != null))) return const AsyncData(null);
  return ref.watch(evacPlanProvider((hazard: choice.hazard, mode: choice.mode)));
});

final pickedProvider = Provider.autoDispose<Option?>((ref) {
  final id = ref.watch(choiceProvider.select((c) => c?.placeId));
  final options = ref.watch(choicePlanProvider).value?.options ?? const [];
  return options.where((o) => o.place.id == id).firstOrNull ?? options.firstOrNull;
});

/// The way to the picked place, for drawing on the map before setting off.
final previewProvider = FutureProvider.autoDispose<RoutePlan?>((ref) async {
  final choice = ref.watch(choiceProvider), option = ref.watch(pickedProvider);
  final danger = ref.watch(dangerProvider), here = ref.read(locationProvider).point;
  if (choice == null || option == null || here == null || !option.byRoad) return null;
  return ref
      .read(roadsProvider)
      .route(
        here,
        option.place.point,
        RouteOptions(mode: choice.mode, flood: choice.hazard == Hazard.flood, avoid: danger),
      );
});

/// Back to the map, whatever is open on top of it.
void showMap(BuildContext context, WidgetRef ref) {
  if (ref.read(tabProvider) != AppTab.map) ref.read(tabProvider.notifier).open(AppTab.map);
  Navigator.of(context).popUntil((route) => route.isFirst);
}

/// Shows the best places for a disaster on the map.
void showSafePlaces(BuildContext context, WidgetRef ref, Hazard hazard) {
  ref.read(journeyProvider.notifier).stop();
  ref.read(choiceProvider.notifier).start(hazard);
  showMap(context, ref);
}

/// Starts live directions on the map.
void startJourney(
  BuildContext context,
  WidgetRef ref,
  Place place, {
  Hazard? hazard,
  TravelMode mode = TravelMode.walk,
}) {
  ref.read(journeyProvider.notifier).start(place, hazard: hazard, mode: mode);
  showMap(context, ref);
}
