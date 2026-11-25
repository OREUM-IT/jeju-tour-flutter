import 'dictionary_cache.dart';

/// Web: nothing on disk (the browser's HTTP cache handles revalidation).
class PlatformDictionaryCache implements DictionaryCache {
  @override
  Future<CachedDictionary?> read(String file) async => null;
  @override
  Future<void> write(String file, String body, String? etag) async {}
}
