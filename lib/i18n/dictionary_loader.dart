import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../core/api/api_config.dart';
import 'app_only_strings.dart';
import 'dictionary_cache.dart';
import 'locales.dart';

/// Flat `{koreanKey: translation}` map.
typedef Dict = Map<String, String>;

/// Loads the web dictionaries (client/i18n/index.tsx fetchDict).
///
/// - A snapshot of all 22 files is bundled in `assets/i18n/` (11 screen
///   dictionaries + 11 `places.*` dictionaries; zh-TW and places.zh-TW /
///   places.yue are the web's OpenCC-built files). The Spanish and Vietnamese
///   dictionaries are partial on purpose (1,312 screen strings, 28 places):
///   a key they lack is looked up in the machine-translation cache and then
///   in English by [I18n.tr], as on the web.
/// - The first load of each file uses the disk copy of an earlier refresh, or
///   else the bundled snapshot. If neither exists it downloads the file.
/// - Each file is then refreshed once per session in the background from
///   `<site>/assets/i18n/<file>` with `If-None-Match` (the server sends
///   `max-age=0, must-revalidate`). A changed file is cached to disk and
///   reported through [onRefresh].
/// - Screen strings win over place strings: `{...places, ...ui}`; the few
///   app-only keys ([appOnlyStrings]) sit underneath both.
class DictionaryLoader {
  DictionaryLoader({
    AssetBundle? bundle,
    http.Client? client,
    DictionaryCache? cache,
    Uri? siteOrigin,
    this.refresh = true,
    this.timeout = const Duration(seconds: 20),
  }) : _bundle = bundle ?? rootBundle,
       _client = client ?? http.Client(),
       _cache = cache ?? DictionaryCache.platform(),
       _site = siteOrigin ?? ApiConfig.siteOrigin();

  static const assetDir = 'assets/i18n';

  final AssetBundle _bundle;
  final http.Client _client;
  final DictionaryCache _cache;
  final Uri _site;

  /// Background refresh from the site (off in tests).
  final bool refresh;
  final Duration timeout;

  final _etags = <String, String?>{};
  final _files = <String, Dict>{};
  final _refreshed = <String>{};

  /// Screen dictionary file name ('en.json', 'zh-TW.json' …).
  static String uiFile(AppLocale l) => '${l.code}.json';

  /// Place dictionary file name ('places.en.json' …).
  static String placesFile(AppLocale l) => 'places.${l.code}.json';

  Uri fileUri(String file) => _site.resolve('/assets/i18n/$file');

  /// The merged dictionary for [l]. Throws when the screen dictionary is
  /// unavailable; a missing places file is ignored (the web does the same).
  Future<Dict> load(
    AppLocale l, {
    void Function(Dict merged)? onRefresh,
  }) async {
    assert(l.hasDictionary, 'Korean has no dictionary');
    final ui = uiFile(l), places = placesFile(l);
    final results = await Future.wait([
      _file(ui),
      _file(places).then<Dict?>((d) => d, onError: (_) => null),
    ]);
    final merged = _merge(l, results[1], results[0]!);
    if (refresh) {
      for (final f in [ui, places]) {
        if (!_refreshed.add(f)) continue;
        unawaited(
          _refresh(f).then((changed) {
            if (!changed || onRefresh == null) return;
            final u = _files[ui];
            if (u != null) onRefresh(_merge(l, _files[places], u));
          }),
        );
      }
    }
    return merged;
  }

  static Dict _merge(AppLocale l, Dict? places, Dict ui) => {
    ...?appOnlyStrings[l.code],
    ...?places,
    ...ui,
  };

  Future<Dict> _file(String file) async {
    final have = _files[file];
    if (have != null) return have;
    final cached = await _cache.read(file);
    if (cached != null) {
      final d = await _decode(cached.body);
      if (d != null) {
        _etags[file] = cached.etag;
        return _files[file] = d;
      }
    }
    String? bundled;
    try {
      bundled = await _bundle.loadString('$assetDir/$file', cache: false);
    } catch (_) {
      bundled = null;
    }
    if (bundled != null) {
      final d = await _decode(bundled);
      if (d != null) return _files[file] = d;
    }
    // Not bundled (a dictionary added on the web after this build).
    final res = await _client.get(fileUri(file)).timeout(timeout);
    if (res.statusCode != 200) throw StateError('HTTP ${res.statusCode}');
    final body = utf8.decode(res.bodyBytes, allowMalformed: true);
    final d = await _decode(body);
    if (d == null) throw const FormatException('dictionary is not a JSON map');
    _etags[file] = res.headers['etag'];
    unawaited(_cache.write(file, body, res.headers['etag']));
    _refreshed.add(file);
    return _files[file] = d;
  }

  /// True when the server had a newer copy.
  Future<bool> _refresh(String file) async {
    try {
      final etag = _etags[file];
      final res = await _client
          .get(
            fileUri(file),
            headers: {
              'Accept': 'application/json',
              if (etag != null && etag.isNotEmpty) 'If-None-Match': etag,
            },
          )
          .timeout(timeout);
      if (res.statusCode != 200) return false;
      final body = utf8.decode(res.bodyBytes, allowMalformed: true);
      final d = await _decode(body);
      if (d == null || d.isEmpty) return false;
      final tag = res.headers['etag'];
      _etags[file] = tag;
      await _cache.write(file, body, tag);
      if (mapEquals(_files[file], d)) return false;
      _files[file] = d;
      return true;
    } catch (_) {
      return false; // keep the copy we have
    }
  }

  static Future<Dict?> _decode(String body) => body.length > 64 * 1024
      ? compute(parseDictionary, body)
      : Future.value(parseDictionary(body));

  void close() => _client.close();
}

/// Parses a dictionary file, keeping only string values. Null when the body is
/// not a JSON object. Top-level for [compute].
Dict? parseDictionary(String body) {
  try {
    final j = jsonDecode(body);
    if (j is! Map) return null;
    return {
      for (final e in j.entries)
        if (e.key is String && e.value is String)
          e.key as String: e.value as String,
    };
  } catch (_) {
    return null;
  }
}
