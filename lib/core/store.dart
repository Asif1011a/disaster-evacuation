import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Keeps small JSON documents on the phone, so the app still has its last data with no internet.
class Store {
  Store(this.folder);

  final Directory folder;

  static Future<Store> open() async =>
      Store(await Directory(p.join((await getApplicationSupportDirectory()).path, 'store')).create(recursive: true));

  final _opened = <String, dynamic>{};

  /// Reads documents ahead of time, so [peek] can return them at once while the app starts.
  Future<void> warm(List<String> names) async {
    for (final name in names) {
      _opened[name] = await read(name);
    }
  }

  /// A document read by [warm], turned into an object. Returns null if it is missing or no longer readable.
  T? peek<T>(String name, T Function(dynamic json) decode) {
    final json = _opened[name];
    if (json == null) return null;
    try {
      return decode(json);
    } catch (_) {
      return null;
    }
  }

  File _file(String name) => File(p.join(folder.path, '$name.json'));

  /// Returns null when nothing was saved, or when the file is damaged.
  Future<dynamic> read(String name) async {
    try {
      return jsonDecode(await _file(name).readAsString());
    } on IOException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Writes to a temporary file first, so a crash or dead battery cannot leave half a file behind.
  Future<void> write(String name, Object? value) async {
    final temporary = File('${_file(name).path}.tmp');
    await temporary.writeAsString(jsonEncode(value), flush: true);
    await temporary.rename(_file(name).path);
  }
}
