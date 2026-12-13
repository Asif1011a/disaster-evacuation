import 'dart:typed_data';

import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/location/location_state.dart';
import 'package:disaster_evacuation_app/features/sos/sos_message.dart';
import 'package:disaster_evacuation_app/features/sos/sos_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => Language.current = Language.english);

  SosMessage message({GeoPoint? point = const GeoPoint(13.0475, 80.2624), int? battery = 42, DateTime? sent}) =>
      SosMessage(
        sender: 0xDEADBEEF,
        number: 7,
        need: SosNeed.medical,
        people: 4,
        battery: battery,
        point: point,
        sent: sent ?? DateTime.now(),
      );

  test('an SOS survives the trip between two phones', () {
    final bytes = message().encode();
    expect(bytes.length, SosMessage.size);
    final got = SosMessage.decode(bytes)!;
    expect(
      (got.sender, got.number, got.need, got.people, got.battery, got.hops),
      (0xDEADBEEF, 7, SosNeed.medical, 4, 42, 0),
    );
    expect(got.point!.distanceTo(const GeoPoint(13.0475, 80.2624)), lessThan(3));
    expect(DateTime.now().difference(got.sent).inMinutes, lessThan(2));
  });

  test('says nothing about position or battery when they are unknown', () {
    final got = SosMessage.decode(message(point: null, battery: null).encode())!;
    expect(got.point, isNull);
    expect(got.battery, isNull);
  });

  test('keeps the right time when the minute counter starts again, and when the clocks differ', () {
    final now = DateTime.now();
    final old = SosMessage.decode(message(sent: now.subtract(const Duration(days: 3))).encode(), now: now)!;
    expect(now.difference(old.sent).inHours, closeTo(72, 1));
    final ahead = SosMessage.decode(message(sent: now.add(const Duration(minutes: 5))).encode(), now: now)!;
    expect(ahead.sent.difference(now).inMinutes, closeTo(5, 1));
  });

  test('ignores damaged or unknown messages', () {
    expect(SosMessage.decode(Uint8List(5)), isNull);
    expect(SosMessage.decode(message().encode()..[6] = 99), isNull);
    expect(SosMessage.decode(message().encode()..[5] = 9), isNull);
  });

  group('text to family', () {
    final now = DateTime.now();

    test('has the need and a map link', () {
      final text = helpText('Asha', SosNeed.rescue, Whereabouts(point: const GeoPoint(13.0475, 80.2624), time: now));
      expect(text, startsWith('Asha here. I need rescue.'));
      expect(text, contains('https://maps.google.com/?q=13.04750,80.26240'));
    });

    test('never gives the middle of a district as a position', () {
      final where = Whereabouts(point: const GeoPoint(13.1, 80.2), district: 'Chennai', chosen: true, time: now);
      final text = helpText('', SosNeed.safe, where);
      expect(text, 'I am safe. I am in Chennai.');
    });

    test('works in Tamil', () {
      Language.current = Language.tamil;
      final text = helpText('ஆஷா', SosNeed.safe, const Whereabouts(district: 'Chennai', chosen: true));
      expect(text, 'ஆஷா பேசுகிறேன். நான் நலமாக உள்ளேன். நான் சென்னை மாவட்டத்தில் உள்ளேன்.');
    });
  });
}
