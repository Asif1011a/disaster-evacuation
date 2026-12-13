import 'dart:async';

import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/core/device.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/voice.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/journey/evac_plan.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:disaster_evacuation_app/features/places/place_rules.dart';
import 'package:disaster_evacuation_app/features/places/reports.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:disaster_evacuation_app/features/routing/route_progress.dart';
import 'package:disaster_evacuation_app/features/settings/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum JourneyStatus {
  /// Working out a route.
  finding,
  going,

  /// There are roads here, but every way crosses a danger area.
  noSafeWay,

  /// There are no offline roads here, so only the direction can be shown.
  directionOnly,
  arrived,
}

class Journey {
  const Journey({
    required this.place,
    required this.hazard,
    required this.mode,
    required this.status,
    this.plan,
    this.progress,
    this.rerouted = false,
    this.closer,
  });

  final Place place;
  final Hazard? hazard;
  final TravelMode mode;
  final JourneyStatus status;
  final RoutePlan? plan;
  final Progress? progress;

  /// True after the route was changed on the way.
  final bool rerouted;

  /// A safe place that is now much quicker to reach than [place], because the way there got longer.
  final Option? closer;

  Journey copyWith({TravelMode? mode, JourneyStatus? status, Progress? progress, Option? Function()? closer}) =>
      Journey(
    place: place,
    hazard: hazard,
    mode: mode ?? this.mode,
    status: status ?? this.status,
    plan: plan,
    progress: progress ?? this.progress,
    rerouted: rerouted,
    closer: closer == null ? this.closer : closer(),
  );
}

final voiceProvider = Provider((ref) => Voice());
final journeyProvider = NotifierProvider<JourneyNotifier, Journey?>(JourneyNotifier.new);

/// Guides the user to one place: finds the route, follows the GPS, speaks, and finds a new way when they
/// leave the route or a danger area appears on it.
class JourneyNotifier extends Notifier<Journey?> {
  RouteFollower? _follower;
  var _request = 0;
  DateTime _lastRoute = DateTime(2000);

  @override
  Journey? build() {
    ref.listen(locationProvider, (_, next) => _moved(next));
    ref.listen(dangerProvider, (before, next) {
      if (state != null && state!.status != JourneyStatus.arrived && before?.length != next.length) {
        unawaited(_find(announce: 'Finding a way around the danger', compare: true));
      }
    });
    return null;
  }

  Future<void> start(Place place, {Hazard? hazard, TravelMode mode = TravelMode.walk}) async {
    state = Journey(place: place, hazard: hazard, mode: mode, status: JourneyStatus.finding);
    ref.read(locationProvider.notifier).follow();
    unawaited(Device.keepScreenOn(on: true));
    await _find();
  }

  Future<void> setMode(TravelMode mode) async {
    if (state == null) return;
    state = state!.copyWith(mode: mode, status: JourneyStatus.finding);
    await _find();
  }

  /// Changes to the closer place that was offered.
  Future<void> goCloser() async {
    if (state case Journey(:final closer?, :final hazard, :final mode)) {
      await start(closer.place, hazard: hazard, mode: mode);
    }
  }

  /// Turns the offer down.
  void keepGoing() => state = state?.copyWith(closer: () => null);

  void stop() {
    _request++;
    _follower = null;
    state = null;
    ref.read(locationProvider.notifier).stopFollowing();
    unawaited(Device.keepScreenOn(on: false));
    unawaited(ref.read(voiceProvider).stop());
  }

  void repeat() {
    final p = state?.progress;
    if (p == null) return;
    _say(tr('In {0}, {1}', [distanceText(p.toNext), p.next.instruction]), force: true);
  }

  /// Finds the way. With [compare], it also checks whether another safe place is now much closer.
  Future<void> _find({String? announce, bool compare = false}) async {
    final journey = state, here = ref.read(locationProvider).point;
    if (journey == null || here == null) return;
    final request = ++_request;
    _lastRoute = DateTime.now();
    if (announce != null) _say(tr(announce));
    final roads = ref.read(roadsProvider);
    final options = RouteOptions(
      mode: journey.mode,
      flood: journey.hazard == Hazard.flood,
      avoid: ref.read(dangerProvider),
    );
    final plan = await roads.route(here, journey.place.point, options);
    final covered = plan != null || await roads.covers(here);
    if (request != _request || state == null) return;
    _follower = plan == null ? null : RouteFollower(plan);
    state = Journey(
      place: journey.place,
      hazard: journey.hazard,
      mode: journey.mode,
      status: plan != null
          ? JourneyStatus.going
          : covered
          ? JourneyStatus.noSafeWay
          : JourneyStatus.directionOnly,
      plan: plan,
      progress: _follower?.update(here),
      rerouted: plan != null && journey.plan != null,
    );
    if (!covered) return;
    Option? closer;
    if (journey.hazard case final hazard? when compare || plan == null || journey.closer != null) {
      closer = await _closer(journey.place, (hazard: hazard, mode: journey.mode), plan?.seconds);
      if (request != _request || state == null || state!.status == JourneyStatus.arrived) return;
      state = state!.copyWith(closer: () => closer);
    }
    _say(
      [
        plan == null
            ? tr('There is no safe way to this place. Choose another one.')
            : tr('{0} to go, about {1}. {2}.', [
                distanceText(plan.metres),
                durationText(plan.seconds),
                plan.steps.first.instruction,
              ]),
        if (closer != null) tr('{0} is closer now, about {1}.', [closer.place.title, durationText(closer.seconds)]),
      ].join(' '),
    );
  }

  Future<Option?> _closer(Place going, PlanRequest request, double? seconds) async {
    final places = ref.listen(evacPlanProvider(request).future, (_, _) {});
    try {
      final plan = await places.read();
      return plan == null ? null : closerPlace(plan, going, seconds);
    } finally {
      places.close();
    }
  }

  void _moved(Whereabouts w) {
    final journey = state, here = w.point;
    if (journey == null || here == null || journey.status == JourneyStatus.arrived) return;
    final straight = here.distanceTo(journey.place.point);
    final follower = _follower;
    if (journey.status == JourneyStatus.directionOnly) {
      if (straight < 40) _arrive();
      return;
    }
    if (follower == null) return;
    final progress = follower.update(here, accuracy: w.accuracy);
    if (progress.metresLeft < RouteFollower.arriveWithin && progress.offRoute < 60 || straight < 20) {
      state = journey.copyWith(progress: progress);
      _arrive();
      return;
    }
    state = journey.copyWith(progress: progress);
    if (follower.lost && DateTime.now().difference(_lastRoute).inSeconds > 8) {
      unawaited(_find(announce: 'Finding a new way'));
      return;
    }
    final words = follower.speech(progress);
    if (words != null) _say(words);
  }

  void _arrive() {
    state = state!.copyWith(status: JourneyStatus.arrived);
    ref.read(locationProvider.notifier).stopFollowing();
    unawaited(Device.keepScreenOn(on: false));
    _say(tr('You have arrived at {0}. Tell your family you are safe.', [state!.place.title]));
  }

  void _say(String text, {bool force = false}) {
    if (force || ref.read(settingsProvider).voice) unawaited(ref.read(voiceProvider).say(text));
  }
}
