import 'package:disaster_evacuation_app/core/tamil.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:disaster_evacuation_app/features/hazards/hazard.dart';
import 'package:disaster_evacuation_app/features/places/place.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => Language.current = Language.english);

  test('every Tamil text has the same blanks as the English one', () {
    Set<String> blanks(String s) => {for (final m in RegExp(r'\{\d\}').allMatches(s)) m[0]!};
    tamilWords.forEach((english, tamil) {
      expect(blanks(tamil), blanks(english), reason: english);
      expect(tamil.trim(), isNotEmpty, reason: english);
    });
  });

  test('advice for every danger and the name of every kind of place are in Tamil', () {
    for (final h in Hazard.values) {
      for (final text in [h.label, h.first, h.stay]) {
        expect(tamilWords, contains(text));
      }
    }
    for (final k in PlaceKind.values) {
      expect(tamilWords, contains(k.label));
    }
  });

  test('text without a translation stays in English', () {
    Language.current = Language.tamil;
    expect(tr('Not in the list {0}', [5]), 'Not in the list 5');
    expect(tr('{0} min', [12]), '12 நிமிடம்');
  });
}
