import 'dart:async';
import 'dart:math';

import 'package:disaster_evacuation_app/core/device.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/sos/sos_message.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

/// An SOS picked up from another phone. Nothing proves who sent it.
class HeardSos {
  const HeardSos(this.message, this.signal, this.heard);
  final SosMessage message;

  /// Signal strength in dBm. Closer to zero is nearer. Only meaningful when it came directly.
  final int signal;
  final DateTime heard;

  String get closeness => message.hops > 0
      ? tr('Passed on by {0} phones', [message.hops])
      : signal > -60
          ? 'Very strong signal'
          : signal > -80
              ? 'Medium signal'
              : 'Weak signal';
}

class SosState {
  const SosState({this.sending, this.listening = false, this.heard = const [], this.problem, this.siren = false, this.torch = false});

  /// The message being sent, or null.
  final SosMessage? sending;
  final bool listening;
  final List<HeardSos> heard;
  final String? problem;
  final bool siren, torch;

  bool get bluetooth => sending != null || listening;

  SosState copyWith({
    SosMessage? sending,
    bool stopSending = false,
    bool? listening,
    List<HeardSos>? heard,
    String? problem,
    bool clearProblem = false,
    bool? siren,
    bool? torch,
  }) =>
      SosState(
        sending: stopSending ? null : sending ?? this.sending,
        listening: listening ?? this.listening,
        heard: heard ?? this.heard,
        problem: problem ?? (clearProblem ? null : this.problem),
        siren: siren ?? this.siren,
        torch: torch ?? this.torch,
      );
}

final sosProvider = NotifierProvider<SosNotifier, SosState>(SosNotifier.new);

/// Sends and receives SOS messages between phones over Bluetooth, with no network at all.
class SosNotifier extends Notifier<SosState> {
  static const _channel = MethodChannel('safeevac/beacon');
  static const _events = EventChannel('safeevac/beacon/events');

  final _sender = Random.secure().nextInt(0xFFFFFFFF);
  StreamSubscription<dynamic>? _stream;
  Timer? _refresh;
  var _number = 0;

  @override
  SosState build() {
    final screen = AppLifecycleListener(onResume: _hearAgain);
    ref.onDispose(() {
      screen.dispose();
      _stream?.cancel();
      _refresh?.cancel();
    });
    return const SosState();
  }

  Future<void> send(SosNeed need, int people) async {
    if (!await _allowed()) return;
    final message = await _message(need, people);
    state = state.copyWith(sending: message, clearProblem: true);
    await _apply();
    // Keep the position and battery level fresh while the SOS is on.
    _refresh?.cancel();
    _refresh = Timer.periodic(const Duration(minutes: 1), (_) async {
      final now = state.sending;
      if (now == null) return;
      state = state.copyWith(sending: await _message(now.need, now.people));
      await _apply();
    });
  }

  Future<void> stopSending() async {
    _refresh?.cancel();
    state = state.copyWith(stopSending: true);
    await _apply();
  }

  Future<void> listen({required bool on}) async {
    if (on && !await _allowed()) return;
    if (on) await Permission.locationWhenInUse.request();
    state = state.copyWith(
      listening: on,
      clearProblem: true,
      problem: on && !await _canHear() ? _deaf : null,
    );
    await _apply();
  }

  static const _deaf =
      'This phone cannot hear others yet. Switch on Location, and allow "Precise" location for SafeEvac.';

  /// Android drops everything heard over Bluetooth, without an error, unless Location is on and precise.
  /// Sending an SOS works either way.
  Future<bool> _canHear() async {
    try {
      if (!await Permission.locationWhenInUse.isGranted) return false;
      return await Geolocator.isLocationServiceEnabled() &&
          await Geolocator.getLocationAccuracy() == LocationAccuracyStatus.precise;
    } on Exception {
      return true; // Unknown, so do not show a warning that may be wrong.
    }
  }

  /// Clears the warning once the user has been to the phone settings and fixed it.
  Future<void> _hearAgain() async {
    if (state.listening && state.problem == _deaf && await _canHear()) state = state.copyWith(clearProblem: true);
  }

  /// Every way of calling for help at once. The siren and torch start first, as they need no permission.
  Future<void> everything(SosNeed need, int people) async {
    await siren(on: true);
    await torch(on: true);
    await send(need, people);
  }

  Future<void> stopAll() async {
    await siren(on: false);
    await torch(on: false);
    await stopSending();
  }

  Future<void> siren({required bool on}) async => state = state.copyWith(siren: await Device.siren(on: on));

  Future<void> torch({required bool on}) async {
    final lit = await Device.torch(on: on);
    state = state.copyWith(torch: lit, problem: on && !lit ? 'This phone has no camera light to flash.' : null);
  }

  Future<SosMessage> _message(SosNeed need, int people) async {
    final battery = await Device.battery(), where = ref.read(locationProvider);
    return SosMessage(
      sender: _sender,
      number: ++_number,
      need: need,
      people: people,
      battery: battery,
      point: where.exact ? where.point : null,
      sent: DateTime.now(),
    );
  }

  Future<bool> _allowed() async {
    // Android 12 and later ask for "nearby devices". Older versions only need location.
    final answers = await [Permission.bluetoothScan, Permission.bluetoothAdvertise].request();
    if (answers.values.any((a) => !a.isGranted)) {
      state = state.copyWith(problem: 'Allow "Nearby devices" for SafeEvac in phone settings to use Bluetooth SOS.');
      return false;
    }
    await Permission.notification.request();
    _stream ??= _events.receiveBroadcastStream().listen(_event, onError: (_) {});
    return true;
  }

  Future<void> _apply() async {
    try {
      if (!state.bluetooth) {
        await _channel.invokeMethod<void>('stop');
      } else {
        await _channel.invokeMethod<void>('start', state.sending?.encode());
      }
    } on PlatformException {
      _failed('Bluetooth SOS could not start.');
    } on MissingPluginException {
      _failed('Bluetooth SOS only works on Android phones.');
    }
  }

  void _failed(String problem) => state = state.copyWith(stopSending: true, listening: false, problem: problem);

  void _event(dynamic event) {
    if (event is! Map) return;
    if (event['type'] == 'heard') {
      final message = SosMessage.decode(event['payload'] as Uint8List);
      if (message == null || message.sender == _sender) return;
      final heard = HeardSos(message, event['rssi'] as int, DateTime.now());
      final before = state.heard.where((h) => h.message.sender == message.sender).firstOrNull;
      // The same message can arrive by two paths. Prefer the direct one, whose signal strength is real.
      if (before != null &&
          before.message.number == message.number &&
          before.message.hops < message.hops &&
          DateTime.now().difference(before.heard).inSeconds < 30) {
        return;
      }
      state = state.copyWith(
        heard: [heard, ...state.heard.where((h) => h.message.sender != message.sender)],
        clearProblem: state.problem == _deaf,
      );
      return;
    }
    switch (event['status']) {
      case 'bluetooth_off':
        _failed('Bluetooth is off. Switch it on and try again.');
      case 'cannot_send':
        state = state.copyWith(problem: 'This phone can listen but cannot send over Bluetooth. Use the siren and torch.');
      case 'send_failed':
        state = state.copyWith(problem: 'Sending failed. Switch Bluetooth off and on, then try again.');
      case 'listen_failed' || 'cannot_listen':
        state = state.copyWith(problem: 'This phone could not listen for others. Switch Bluetooth off and on.');
      case 'service_refused':
        _failed('Android did not let Bluetooth SOS run. Open SafeEvac and try again.');
    }
  }
}

/// A text message with the user's position, for their own SMS app.
String helpText(String name, SosNeed need, Whereabouts where) {
  final what = tr(switch (need) {
    SosNeed.safe => 'I am safe.',
    SosNeed.rescue => 'I need rescue.',
    SosNeed.medical => 'I need medical help.',
    SosNeed.supplies => 'I need water or food.',
  });
  final point = where.exact ? where.point : null;
  return [
    if (name.isNotEmpty) tr('{0} here.', [name]),
    what,
    if (point != null)
      '${tr('My location:')} https://maps.google.com/?q=${point.lat.toStringAsFixed(5)},${point.lon.toStringAsFixed(5)} '
          '(${_age(where.time)})'
    else if (where.district case final district?)
      tr('I am in {0}.', [tr(district)]),
  ].join(' ');
}

String _age(DateTime? time) => time == null ? tr('last known') : agoText(time);
