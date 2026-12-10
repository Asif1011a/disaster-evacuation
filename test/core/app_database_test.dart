import 'dart:io';

import 'package:disaster_evacuation_app/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory folder;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    folder = await Directory.systemTemp.createTemp('safeevac_test');
    await databaseFactory.setDatabasesPath(folder.path);
  });

  tearDownAll(() async {
    await (await AppDatabase.instance.database).close();
    await folder.delete(recursive: true);
  });

  test('a new database starts with the sample shelters', () async {
    final shelters = await AppDatabase.instance.getAllShelters();

    expect(shelters, hasLength(10));
    expect(shelters.map((s) => s.id).toSet(), hasLength(10));
    for (final s in shelters) {
      expect(s.latitude, inInclusiveRange(8, 37), reason: s.name);
      expect(s.longitude, inInclusiveRange(68, 98), reason: s.name);
    }
  });
}
