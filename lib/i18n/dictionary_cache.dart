import 'dictionary_cache_stub.dart'
    if (dart.library.io) 'dictionary_cache_io.dart'
    as impl;

/// A dictionary file kept from a background refresh.
class CachedDictionary {
  const CachedDictionary(this.body, this.etag);
  final String body;
  final String? etag;
}

/// Disk copy of refreshed dictionaries (native: application-support/i18n;
/// web: none — the browser's HTTP cache revalidates /assets/i18n itself).
abstract class DictionaryCache {
  Future<CachedDictionary?> read(String file);
  Future<void> write(String file, String body, String? etag);

  /// The platform cache.
  factory DictionaryCache.platform() = impl.PlatformDictionaryCache;

  /// No persistence (tests, web).
  factory DictionaryCache.memory() = MemoryDictionaryCache;
}

class MemoryDictionaryCache implements DictionaryCache {
  final files = <String, CachedDictionary>{};
  @override
  Future<CachedDictionary?> read(String file) async => files[file];
  @override
  Future<void> write(String file, String body, String? etag) async =>
      files[file] = CachedDictionary(body, etag);
}
