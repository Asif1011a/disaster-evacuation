import 'package:disaster_evacuation_app/core/words.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Reads directions aloud. Speech problems never stop the app from guiding on screen.
class Voice {
  final _tts = FlutterTts();
  String? _language;

  /// [english] is for text that only exists in English.
  Future<void> say(String text, {bool english = false}) async {
    final language = english ? Language.english.voice : Language.current.voice;
    try {
      if (_language != language) {
        await _tts.setLanguage(language);
        await _tts.setSpeechRate(0.5);
        await _tts.setVolume(1);
        _language = language;
      }
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {
      _language = null;
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
