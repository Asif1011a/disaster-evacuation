import 'package:disaster_evacuation_app/core/tamil.dart';

enum Language {
  english('English', 'en-IN', {}),
  tamil('தமிழ்', 'ta-IN', tamilWords);

  const Language(this.label, this.voice, this.words);
  final String label;

  /// The voice used for spoken directions.
  final String voice;
  final Map<String, String> words;

  /// The language on screen now. The app sets it and then draws every screen again.
  static Language current = english;
}

/// Turns English text into the chosen language. Text without a translation stays in English.
/// {0}, {1} and so on are filled in from [values].
String tr(String english, [List<Object> values = const []]) {
  var text = Language.current.words[english] ?? english;
  for (final (i, value) in values.indexed) {
    text = text.replaceAll('{$i}', '$value');
  }
  return text;
}
