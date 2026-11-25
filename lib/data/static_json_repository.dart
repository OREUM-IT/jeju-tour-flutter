import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:http/http.dart' as http;

import '../core/api/api_config.dart';
import '../core/cache/memo_store.dart';

/// Static JSON files the web serves from `/assets/data/` (e.g.
/// airline-data.json, ~200 KB), read once per session and shared
/// (usePlaces.ts useStaticJson). The bundled copy in assets/data/ is used
/// first; when it is missing the site copy is downloaded.
class StaticJsonRepository {
  StaticJsonRepository({
    AssetBundle? bundle,
    http.Client? client,
    Uri? siteOrigin,
  }) : _bundle = bundle ?? rootBundle,
       _client = client ?? http.Client(),
       _origin = siteOrigin ?? ApiConfig.siteOrigin();

  static const airlineData = 'airline-data.json';

  final AssetBundle _bundle;
  final http.Client _client;
  final Uri _origin;
  final _stores = <String, MemoStore<Object?>>{};

  /// MemoStore for one file name (for listening widgets).
  MemoStore<Object?> store(String name) => _stores.putIfAbsent(
    name,
    () => MemoStore<Object?>(() => _load(name), ttl: MemoStore.forever),
  );

  Future<Object?> read(String name) => store(name).get();

  Future<Object?> _load(String name) async {
    String? text;
    try {
      text = await _bundle.loadString('assets/data/$name', cache: false);
    } catch (_) {
      text = null;
    }
    if (text == null) {
      final res = await _client.get(_origin.resolve('/assets/data/$name'));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw StateError('HTTP ${res.statusCode}');
      }
      text = utf8.decode(res.bodyBytes);
    }
    return compute(jsonDecode, text);
  }
}
