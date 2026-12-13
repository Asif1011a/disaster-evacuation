import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/routing/route_models.dart';
import 'package:disaster_evacuation_app/features/routing/route_progress.dart';
import 'package:flutter_test/flutter_test.dart';

/// 500 m north, then 300 m east.
const _start = GeoPoint(11, 77);
final _corner = _start.move(500, 0), _end = _corner.move(300, 90);

RoutePlan _plan() => RoutePlan(
  points: [_start, _corner, _end],
  metres: 800,
  seconds: 600,
  mode: TravelMode.walk,
  climb: 0,
  steps: [
    RouteStep(turn: Turn.start, road: 'Gandhi Road', at: 0, point: _start),
    RouteStep(turn: Turn.right, road: 'Temple Street', at: 500, point: _corner),
    RouteStep(turn: Turn.arrive, road: '', at: 800, point: _end),
  ],
);

void main() {
  tearDown(() => Language.current = Language.english);

  test('counts down to the next turn and the end', () {
    final p = RouteFollower(_plan()).update(_start.move(200, 0));
    expect(p.next.turn, Turn.right);
    expect(p.toNext, closeTo(300, 3));
    expect(p.metresLeft, closeTo(600, 3));
    expect(p.secondsLeft, closeTo(450, 3));
  });

  test('says each turn ahead of time and again when it is close, and never twice', () {
    final follower = RouteFollower(_plan());
    final said = <String>[];
    for (var m = 0.0; m <= 500; m += 10) {
      if (follower.speech(follower.update(_start.move(m, 0))) case final words?) said.add(words);
    }
    for (var m = 10.0; m <= 290; m += 10) {
      if (follower.speech(follower.update(_corner.move(m, 90))) case final words?) said.add(words);
    }
    expect(said, [
      'In 500 metres, turn right onto Temple Street',
      'Turn right onto Temple Street',
      'Your safe place is 120 metres ahead',
    ]);
  });

  test('ignores one bad GPS reading, but notices when someone really leaves the route', () {
    final follower = RouteFollower(_plan())..update(_start.move(100, 0));
    final away = _start.move(150, 0).move(120, 90);
    follower.update(away);
    expect(follower.lost, isFalse);
    follower.update(_start.move(160, 0));
    for (var i = 0; i < 3; i++) {
      follower.update(away);
    }
    expect(follower.lost, isTrue);
  });

  test('speaks Tamil when it is chosen', () {
    Language.current = Language.tamil;
    final follower = RouteFollower(_plan());
    final words = follower.speech(follower.update(_start))!;
    expect(words, contains('மீட்டர்'));
    expect(words, contains('Temple Street'));
    expect(words, isNot(contains('{')));
  });
}
