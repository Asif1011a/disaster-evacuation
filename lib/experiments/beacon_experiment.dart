// Phase 0 experiment: can two phones hear each other over Bluetooth with the screen off?
// Run it with: flutter run -t lib/experiments/beacon_experiment.dart
import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

void main() => runApp(const MaterialApp(home: BeaconExperiment()));

class Heard {
  int total = 0;
  int screenOff = 0;
  int rssi = 0;
  DateTime last = DateTime.now();
}

class BeaconExperiment extends StatefulWidget {
  const BeaconExperiment({super.key});

  @override
  State<BeaconExperiment> createState() => _BeaconExperimentState();
}

class _BeaconExperimentState extends State<BeaconExperiment> {
  static const _control = MethodChannel('safeevac/beacon');
  static const _events = EventChannel('safeevac/beacon/events');

  final _myId = Uint8List.fromList(List.generate(4, (_) => Random.secure().nextInt(256)));
  final _heard = <String, Heard>{};
  StreamSubscription<dynamic>? _subscription;
  String _status = 'Not started';

  String _hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join().toUpperCase();

  @override
  void initState() {
    super.initState();
    _subscription = _events.receiveBroadcastStream().listen(_onEvent);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _onEvent(dynamic event) {
    final e = event as Map;
    setState(() {
      if (e['type'] == 'status') {
        final code = e['code'];
        _status = code == null ? '${e['status']}' : '${e['status']} (code $code)';
        return;
      }
      final phone = _heard.putIfAbsent(_hex(e['payload'] as Uint8List), Heard.new);
      phone.total++;
      if (e['screenOn'] == false) phone.screenOff++;
      phone.rssi = e['rssi'] as int;
      phone.last = DateTime.fromMillisecondsSinceEpoch(e['time'] as int);
    });
  }

  Future<void> _start() async {
    final answers = await [
      Permission.bluetoothScan,
      Permission.bluetoothAdvertise,
      Permission.locationWhenInUse,
      Permission.notification,
    ].request();
    final refused = answers.entries
        .where((a) => a.key != Permission.notification && !a.value.isGranted)
        .map((a) => '${a.key}')
        .toList();
    if (refused.isNotEmpty) {
      setState(() => _status = 'Permission refused: ${refused.join(', ')}');
      return;
    }
    try {
      await _control.invokeMethod<void>('start', _myId);
    } on PlatformException catch (e) {
      setState(() => _status = 'Could not start: ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bluetooth experiment')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('This phone: ${_hex(_myId)}', style: Theme.of(context).textTheme.titleLarge),
          Text('Status: $_status'),
          const SizedBox(height: 12),
          FilledButton(onPressed: _start, child: const Text('START')),
          OutlinedButton(
            onPressed: () => _control.invokeMethod<void>('stop'),
            child: const Text('STOP'),
          ),
          const SizedBox(height: 12),
          if (_heard.isEmpty) const Text('No other phone heard yet'),
          for (final MapEntry(key: id, value: phone) in _heard.entries)
            Card(
              child: ListTile(
                title: Text('Heard $id'),
                subtitle: Text(
                  'Messages: ${phone.total}\n'
                  'With this screen off: ${phone.screenOff}\n'
                  'Signal: ${phone.rssi} dBm, last at ${TimeOfDay.fromDateTime(phone.last).format(context)}',
                ),
                trailing: Icon(
                  phone.screenOff > 0 ? Icons.check_circle : Icons.hourglass_empty,
                  color: phone.screenOff > 0 ? Colors.green : Colors.grey,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
