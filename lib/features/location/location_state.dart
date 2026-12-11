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
  noFix('Could not get a GPS position yet');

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
  final bool searching;
  final LocationProblem? problem;

  /// Good enough to navigate with.
  bool get exact => point != null && !chosen;

  Whereabouts copyWith({bool? searching, LocationProblem? problem, String? district, bool clearProblem = false}) =>
      Whereabouts(
        point: point,
        accuracy: accuracy,
        heading: heading,
        time: time,
        district: district ?? this.district,
        chosen: chosen,
        searching: searching ?? this.searching,
        problem: clearProblem ? null : problem ?? this.problem,
      );
}

final locationProvider = NotifierProvider<LocationNotifier, Whereabouts>(LocationNotifier.new);

class LocationNotifier extends Notifier<Whereabouts> {
  StreamSubscription<Position>? _stream;

  @override
  Whereabouts build() {
    ref.onDispose(() => _stream?.cancel());
    return ref.read(storeProvider).peek('location', (json) {
          return Whereabouts(
            point: GeoPoint.fromJson(json['point'] as List),
            accuracy: (json['accuracy'] as num).toDouble(),
            time: DateTime.parse(json['time'] as String),
            district: json['district'] as String?,
            chosen: json['chosen'] as bool,
          );
        }) ??
        const Whereabouts();
  }

  /// Finds the phone. Only shows Android's permission question when [ask] is true.
  Future<void> locate({bool ask = false}) async {
    if (state.searching) return;
    state = state.copyWith(searching: true, clearProblem: true);
    LocationProblem? problem;
    try {
      problem = await _check(ask: ask);
      if (problem == null) {
        final quick = await Geolocator.getLastKnownPosition();
        if (quick != null && DateTime.now().difference(quick.timestamp).inMinutes < 10) await _use(quick);
        await _use(await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(timeLimit: Duration(seconds: 15)),
        ));
      }
    } on TimeoutException {
      problem = state.exact ? null : LocationProblem.noFix;
    } on Exception {
      problem = LocationProblem.noFix;
    }
    state = state.copyWith(searching: false, problem: problem, clearProblem: problem == null);
    if (problem == null && _stream == null) _listen(LocationAccuracy.high, 15);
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
      locationSettings: LocationSettings(accuracy: accuracy, distanceFilter: metres),
    ).listen(_use, onError: (_) => pause());
  }

  void chooseDistrict(District district) {
    pause();
    _set(Whereabouts(point: district.centre, time: DateTime.now(), district: district.name, chosen: true));
  }

  Future<void> _use(Position p) async {
    final point = GeoPoint(p.latitude, p.longitude);
    final moved = state.point == null || state.chosen || state.point!.distanceTo(point) > 1000;
    _set(Whereabouts(
      point: point,
      accuracy: p.accuracy,
      heading: p.speed > 0.7 ? p.heading : null,
      time: p.timestamp,
      district: moved ? null : state.district,
      searching: state.searching,
    ));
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
    unawaited(ref.read(storeProvider).write('location', {
      'point': next.point!.toJson(),
      'accuracy': next.accuracy,
      'time': (next.time ?? DateTime.now()).toIso8601String(),
      'district': next.district,
      'chosen': next.chosen,
    }));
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
