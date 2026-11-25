import '../core/api/api_client.dart';
import '../core/cache/memo_store.dart';
import '../models/meta.dart';

/// GET /api/config — social-login switches (naverLogin, lineLogin,
/// lineProviders). Loaded once per session; the browser Google Maps key in it
/// is never used by the app.
class ConfigRepository {
  ConfigRepository(ApiClient api)
    : store = MemoStore<AppConfig>(
        () async => AppConfig.fromJson(await api.get('/config')),
        ttl: MemoStore.forever,
      );

  final MemoStore<AppConfig> store;

  /// Null when the server cannot be reached (callers treat it as "unknown").
  Future<AppConfig?> getOrNull() async {
    try {
      return await store.get();
    } catch (_) {
      return null;
    }
  }
}
