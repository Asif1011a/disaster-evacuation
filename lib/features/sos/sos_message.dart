import 'dart:math';
import 'dart:typed_data';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:material_ui/material_ui.dart';

enum SosNeed {
  rescue('Trapped', Icons.emergency_rounded),
  medical('Injured or ill', Icons.medical_services_rounded),
  supplies('Water or food', Icons.water_drop_rounded),
  safe('I am safe', Icons.check_circle_rounded);

  const SosNeed(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// The SOS that phones pass to each other. It must fit in one Bluetooth advert, so it is packed into 17
/// bytes: sender 4, number 1, hops 1, need 1, people 1, battery 1, latitude 3, longitude 3, time 2.
///
/// BeaconService.kt reads the first six bytes to pass messages on, so keep the two in step.
class SosMessage {
  const SosMessage({
    required this.sender,
    required this.number,
    required this.need,
    required this.people,
    required this.battery,
    required this.point,
    required this.sent,
    this.hops = 0,
  });

  /// Returns null for anything that is not a valid message.
  static SosMessage? decode(Uint8List bytes, {DateTime? now}) {
    if (bytes.length != size) return null;
    final data = ByteData.sublistView(bytes);
    int three(int at) => data.getUint16(at) << 8 | data.getUint8(at + 2);
    final need = data.getUint8(6);
    if (need >= SosNeed.values.length || data.getUint8(5) > maxHops) return null;
    final lat = three(9), lon = three(12), battery = data.getUint8(8);
    return SosMessage(
      sender: data.getUint32(0),
      number: data.getUint8(4),
      hops: data.getUint8(5),
      need: SosNeed.values[need],
      people: max(1, data.getUint8(7)),
      battery: battery > 100 ? null : battery,
      point: lat == _none ? null : GeoPoint(lat / _none * 180 - 90, lon / _none * 360 - 180),
      sent: _time(data.getUint16(15), now ?? DateTime.now()),
    );
  }

  static const size = 17;
  static const maxHops = 3;
  static const _none = 0xFFFFFF;

  /// A random number for this phone. It does not identify the person.
  final int sender;

  /// Goes up each time the sender changes the message.
  final int number;

  /// How many phones have passed it on.
  final int hops;
  final SosNeed need;
  final int people;
  final int? battery;
  final GeoPoint? point;
  final DateTime sent;

  Uint8List encode() {
    final data = ByteData(size);
    void three(int at, int value) {
      data.setUint16(at, value >> 8);
      data.setUint8(at + 2, value & 0xFF);
    }

    data
      ..setUint32(0, sender)
      ..setUint8(4, number & 0xFF)
      ..setUint8(5, hops)
      ..setUint8(6, need.index)
      ..setUint8(7, people.clamp(1, 255))
      ..setUint8(8, battery ?? 255)
      ..setUint16(15, sent.millisecondsSinceEpoch ~/ 60000 & 0xFFFF);
    final p = point;
    // One below the maximum, which is kept to mean "no position".
    three(9, p == null ? _none : ((p.lat + 90) / 180 * _none).round().clamp(0, _none - 1));
    three(12, p == null ? _none : ((p.lon + 180) / 360 * _none).round().clamp(0, _none - 1));
    return data.buffer.asUint8List();
  }

  /// Only the last 45 days fit in two bytes of minutes, so pick the closest match to now.
  static DateTime _time(int minutes, DateTime now) {
    final today = now.millisecondsSinceEpoch ~/ 60000;
    var gap = (today - minutes) % 65536;
    if (gap > 65536 - 60) gap -= 65536; // The other phone's clock is a little ahead.
    return DateTime.fromMillisecondsSinceEpoch((today - gap) * 60000);
  }
}
