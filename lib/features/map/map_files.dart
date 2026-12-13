import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Paths of the offline map files on this phone, by name.
typedef MapFiles = Map<String, String>;

/// The map engine can only read maps from normal files, so they are copied out of the app once.
final mapFilesProvider = FutureProvider<MapFiles>((ref) async {
  const names = ['state', 'chennai', 'coimbatore'];
  final folder = await Directory(
    p.join((await getApplicationSupportDirectory()).path, 'maps'),
  ).create(recursive: true);
  final files = <String, String>{};
  for (final name in names) {
    final file = File(p.join(folder.path, '$name-$_version.pmtiles'));
    if (!await file.exists()) {
      final data = await rootBundle.load('assets/maps/$name.pmtiles');
      // Written under another name first, so a half-copied map is never used.
      final temporary = File('${file.path}.tmp');
      await temporary.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
      await temporary.rename(file.path);
      rootBundle.evict('assets/maps/$name.pmtiles');
    }
    files[name] = file.path;
  }
  await for (final old in folder.list()) {
    if (!files.containsValue(old.path)) await old.delete();
  }
  return files;
});

/// Change this whenever the files in assets/maps change.
const _version = '20261209';
