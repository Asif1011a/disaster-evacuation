import 'dart:async';

import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

enum LocationProblem {
  off('Location is switched off on this phone'),
  denied('SafeEvac is not allowed to use your location'),
  blocked('Location is blocked for SafeEvac in phone settings'),
  noFix('Could not get a GPS position yet'),
  rough('Your phone is only guessing where you are');

  const LocationProblem(this.text);
  final String text;
}

class Whereabouts {
  const Whereabouts({
    this.point,
    this.accuracy = 0,
    this.heading,
    this.time,
    this.district,
    this.chosen = false,
    this.live = false,
    this.searching = false,
    this.problem,
  });

  final GeoPoint? point;

  /// How far off the position may be, in metres.
  final double accuracy;

  /// Direction of travel in degrees, when moving.
  final double? heading;
  final DateTime? time;
  final String? district;

  /// True when the person picked a district because there was no GPS. The point is then only its middle.
  final bool chosen;

  /// False when the point is only where the phone was last time, so the user may be somewhere else now.
  final bool live;
  final bool searching;
  final LocationProblem? problem;

  /// Good enough to navigate with.
  bool get exact => point != null && !chosen;

  /// An old position that has not been confirmed yet.
  bool get old => exact && !live && !searching;

  Whereabouts copyWith({
    bool? live,
    bool? searching,
    LocationProblem? problem,
    String? district,
    bool clearProblem = false,
  }) => Whereabouts(
    point: point,
    accuracy: accuracy,
    heading: heading,
    time: time,
    district: district ?? this.district,
    chosen: chosen,
    live: live ?? this.live,
    searching: searching ?? this.searching,
    problem: clearProblem ? null : problem ?? this.problem,
  );
}

final locationProvider = NotifierProvider<LocationNotifier, Whereabouts>(LocationNotifier.new);

class LocationNotifier extends Notifier<Whereabouts> {
  StreamSubscription<Position>? _stream;

  /// Indoors, Android may guess from the internet connection and be a whole city away. A position that could
  /// be wrong by more metres than this is never used for warnings, places, routes or SOS.
  static const mostWrong = 1000.0;

  static const _freshFor = Duration(minutes: 10);

  /// With Wi-Fi off, Google's location service can show a pop-up on every request. After one refusal or no
  /// answer, the phone's own location service is used until the app restarts, because that one never asks.
  var _plain = false;

  LocationSettings _settings({LocationAccuracy accuracy = LocationAccuracy.best, int metres = 0, int? seconds}) =>
      AndroidSettings(
        accuracy: accuracy,
        distanceFilter: metres,
        forceLocationManager: _plain,
        timeLimit: seconds == null ? null : Duration(seconds: seconds),
      );

  Future<Position> _now() async {
    if (!_plain) {
      try {
        return await Geolocator.getCurrentPosition(locationSettings: _settings(seconds: 15));
      } on Exception {
        _plain = true;
      }
    }
    return Geolocator.getCurrentPosition(locationSettings: _settings(seconds: 12));
  }

  @override
  Whereabouts build() {
    ref.onDispose(() => _stream?.cancel());
    return ref.read(storeProvider).peek('location', (json) {
          final accuracy = (json['accuracy'] as num).toDouble(), time = DateTime.parse(json['time'] as String);
          if (accuracy > mostWrong) return const Whereabouts();
          return Whereabouts(
            point: GeoPoint.fromJson(json['point'] as List),
            accuracy: accuracy,
            time: time,
            district: json['district'] as String?,
            chosen: json['chosen'] as bool,
            live: DateTime.now().difference(time) < _freshFor,
          );
        }) ??
        const Whereabouts();
  }

  /// Finds the phone. Only shows Android's permission question when [ask] is true.
  Future<void> locate({bool ask = false}) async {
    if (state.searching) return;
    final last = state.time;
    state = state.copyWith(
      searching: true,
      clearProblem: true,
      live: state.live && last != null && DateTime.now().difference(last) < _freshFor,
    );
    LocationProblem? problem;
    try {
      problem = await _check(ask: ask);
      if (problem == null) {
        final quick = await Geolocator.getLastKnownPosition(forceAndroidLocationManager: _plain);
        if (quick != null && DateTime.now().difference(quick.timestamp) < _freshFor) await _use(quick);
        await _use(await _now());
        if (!state.live) problem = LocationProblem.rough;
      }
    } on TimeoutException {
      problem = state.live ? null : state.problem ?? LocationProblem.noFix;
    } on Exception {
      problem = state.live ? null : LocationProblem.noFix;
    }
    state = state.copyWith(searching: false, problem: problem, clearProblem: problem == null);
    // Keep trying after a guess or no answer, because GPS can need a minute.
    final allowed = problem == null || problem == LocationProblem.rough || problem == LocationProblem.noFix;
    if (allowed && _stream == null) _listen(LocationAccuracy.high, 15);
  }

  Future<LocationProblem?> _check({required bool ask}) async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationProblem.off;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && ask) permission = await Geolocator.requestPermission();
    return switch (permission) {
      LocationPermission.denied => LocationProblem.denied,
      LocationPermission.deniedForever => LocationProblem.blocked,
      _ => null,
    };
  }

  /// Follows every few steps, for live directions.
  void follow() => _listen(LocationAccuracy.bestForNavigation, 3);

  /// Back to the lighter updates used while the app is on screen.
  void stopFollowing() {
    if (_stream != null) _listen(LocationAccuracy.high, 15);
  }

  /// Saves battery while the app is not on screen.
  void pause() {
    _stream?.cancel();
    _stream = null;
  }

  void _listen(LocationAccuracy accuracy, int metres) {
    _stream?.cancel();
    _stream = Geolocator.getPositionStream(
      locationSettings: _settings(accuracy: accuracy, metres: metres),
    ).listen(_use, onError: (_) => pause());
  }

  void chooseDistrict(District district) {
    pause();
    _set(Whereabouts(point: district.centre, time: DateTime.now(), district: district.name, chosen: true));
  }

  Future<void> _use(Position p) => take(
    GeoPoint(p.latitude, p.longitude),
    accuracy: p.accuracy,
    time: p.timestamp,
    heading: p.speed > 0.7 ? p.heading : null,
  );

  /// Takes in a position from the phone, unless it is only a guess.
  Future<void> take(GeoPoint point, {required double accuracy, required DateTime time, double? heading}) async {
    if (accuracy > mostWrong) {
      if (!state.live) state = state.copyWith(problem: LocationProblem.rough);
      return;
    }
    final moved = state.point == null || state.chosen || state.point!.distanceTo(point) > 1000;
    _set(
      Whereabouts(
        point: point,
        accuracy: accuracy,
        heading: heading,
        time: time,
        live: true,
        district: moved ? null : state.district,
        searching: state.searching,
      ),
    );
    if (moved || state.district == null) {
      final district = (await ref.read(placesProvider.future)).districtAt(point);
      if (state.point == point) _set(state.copyWith(district: district));
    }
  }

  DateTime _saved = DateTime(2000);

  void _set(Whereabouts next) {
    state = next;
    // Once every half minute is enough for "where was I last".
    if (next.point == null || (!next.chosen && DateTime.now().difference(_saved).inSeconds < 30)) return;
    _saved = DateTime.now();
    unawaited(
      ref.read(storeProvider).write('location', {
        'point': next.point!.toJson(),
        'accuracy': next.accuracy,
        'time': (next.time ?? DateTime.now()).toIso8601String(),
        'district': next.district,
        'chosen': next.chosen,
      }),
    );
  }
}

/// Where the user is, but only after they have moved 150 m. For lists that take work to make.
final roughPointProvider = NotifierProvider<RoughPoint, GeoPoint?>(RoughPoint.new);

class RoughPoint extends Notifier<GeoPoint?> {
  @override
  GeoPoint? build() {
    ref.listen(locationProvider.select((l) => l.point), (_, next) {
      final last = state;
      if (next == null || last == null || last.distanceTo(next) > 150) state = next;
    });
    return ref.read(locationProvider).point;
  }
}
