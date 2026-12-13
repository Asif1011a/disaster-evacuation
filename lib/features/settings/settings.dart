import 'dart:async';

import 'package:disaster_evacuation_app/app/services.dart';
import 'package:disaster_evacuation_app/core/geo.dart';
import 'package:disaster_evacuation_app/core/words.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class Contact {
  const Contact(this.name, this.phone);
  final String name, phone;
}

/// What a rescuer or doctor needs to know. Kept only on this phone.
enum MedicalField {
  blood('Blood group', Icons.bloodtype_rounded, 'O+'),
  age('Age', Icons.cake_rounded, '34'),
  allergies('Allergies', Icons.coronavirus_rounded, 'Penicillin, peanuts'),
  conditions('Health conditions', Icons.monitor_heart_rounded, 'Diabetes, asthma'),
  medicines('Medicines taken', Icons.medication_rounded, 'Insulin, twice a day'),
  notes('Other notes', Icons.notes_rounded, 'Uses a hearing aid');

  const MedicalField(this.label, this.icon, this.example);
  final String label, example;
  final IconData icon;
}

enum SavedKind {
  home('Home', Icons.home_rounded),
  work('Work', Icons.work_rounded),
  school('School', Icons.school_rounded),
  family('Family', Icons.favorite_rounded),
  other('Other', Icons.star_rounded);

  const SavedKind(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// A place the user cares about. Official warnings are checked for it too.
class SavedPlace {
  const SavedPlace({required this.kind, required this.name, required this.point});

  factory SavedPlace.fromJson(Map<String, dynamic> json) => SavedPlace(
    kind: SavedKind.values.byName(json['kind'] as String),
    name: json['name'] as String,
    point: GeoPoint.fromJson(json['point'] as List),
  );

  final SavedKind kind;
  final String name;
  final GeoPoint point;

  Map<String, dynamic> toJson() => {'kind': kind.name, 'name': name, 'point': point.toJson()};
}

class AppSettings {
  const AppSettings({
    this.welcomed = false,
    this.voice = true,
    this.notify = false,
    this.name = '',
    this.contacts = const [],
    this.packed = const {},
    this.medical = const {},
    this.saved = const [],
    this.language = Language.english,
  });

  factory AppSettings.fromJson(dynamic json) => AppSettings(
    welcomed: json['welcomed'] as bool,
    voice: json['voice'] as bool,
    notify: json['notify'] as bool,
    name: json['name'] as String,
    contacts: [for (final c in json['contacts'] as List) Contact(c[0] as String, c[1] as String)],
    packed: {for (final item in json['packed'] as List) item as String},
    medical: {
      for (final MapEntry(:key, :value) in (json['medical'] as Map? ?? const {}).entries)
        MedicalField.values.byName('$key'): '$value',
    },
    saved: [for (final p in json['saved'] as List? ?? const []) SavedPlace.fromJson(p as Map<String, dynamic>)],
    language: Language.values.asNameMap()[json['language']] ?? Language.english,
  );

  final bool welcomed;

  /// Spoken directions.
  final bool voice;

  /// Background checks for official warnings.
  final bool notify;
  final String name;
  final List<Contact> contacts;

  /// Emergency kit items already packed.
  final Set<String> packed;
  final Map<MedicalField, String> medical;
  final List<SavedPlace> saved;
  final Language language;

  List<String> get phones => [for (final c in contacts) c.phone];

  AppSettings copyWith({
    bool? welcomed,
    bool? voice,
    bool? notify,
    String? name,
    List<Contact>? contacts,
    Set<String>? packed,
    Map<MedicalField, String>? medical,
    List<SavedPlace>? saved,
    Language? language,
  }) => AppSettings(
    welcomed: welcomed ?? this.welcomed,
    voice: voice ?? this.voice,
    notify: notify ?? this.notify,
    name: name ?? this.name,
    contacts: contacts ?? this.contacts,
    packed: packed ?? this.packed,
    medical: medical ?? this.medical,
    saved: saved ?? this.saved,
    language: language ?? this.language,
  );

  Map<String, dynamic> toJson() => {
    'welcomed': welcomed,
    'voice': voice,
    'notify': notify,
    'name': name,
    'contacts': [
      for (final c in contacts) [c.name, c.phone],
    ],
    'packed': packed.toList(),
    'medical': {for (final MapEntry(:key, :value) in medical.entries) key.name: value},
    'saved': [for (final p in saved) p.toJson()],
    'language': language.name,
  };
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(storeProvider).peek('settings', AppSettings.fromJson) ?? const AppSettings();

  void change(AppSettings Function(AppSettings s) edit) {
    state = edit(state);
    unawaited(ref.read(storeProvider).write('settings', state.toJson()));
  }
}
