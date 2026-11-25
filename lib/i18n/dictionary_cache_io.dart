import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'dictionary_cache.dart';

/// Native: `<application support>/i18n/<file>` plus `<file>.etag`.
class PlatformDictionaryCache implements DictionaryCache {
  Future<Directory>? _dir;

  Future<Directory> _folder() => _dir ??= () async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}${Platform.pathSeparator}i18n');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }();

  File _file(Directory d, String name) =>
      File('${d.path}${Platform.pathSeparator}$name');

  @override
  Future<CachedDictionary?> read(String file) async {
    try {
      final d = await _folder();
      final body = _file(d, file);
      if (!await body.exists()) return null;
      final tag = _file(d, '$file.etag');
      return CachedDictionary(
        await body.readAsString(),
        await tag.exists() ? (await tag.readAsString()).trim() : null,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String file, String body, String? etag) async {
    try {
      final d = await _folder();
      // Write to a temp file first so a crash never leaves half a dictionary.
      final tmp = _file(d, '$file.tmp');
      await tmp.writeAsString(body, flush: true);
      await tmp.rename(_file(d, file).path);
      final tag = _file(d, '$file.etag');
      if (etag == null || etag.isEmpty) {
        if (await tag.exists()) await tag.delete();
      } else {
        await tag.writeAsString(etag, flush: true);
      }
    } catch (_) {
      // Keep using the bundled copy.
    }
  }
}
