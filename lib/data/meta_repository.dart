import '../core/api/api_client.dart';
import '../core/cache/memo_store.dart';
import '../models/meta.dart';

/// GET /api/meta — loaded lazily on first use and shared for the session
/// (a failed load can be retried with `get(force: true)`).
class MetaRepository {
  MetaRepository(ApiClient api)
    : store = MemoStore<Meta>(
        () async => Meta.fromJson(await api.get('/meta')),
        ttl: MemoStore.forever,
      );

  final MemoStore<Meta> store;

  Future<Meta> get({bool force = false}) => store.get(force: force);
}
