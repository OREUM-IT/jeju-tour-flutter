import '../core/api/api_client.dart';
import '../core/cache/memo_store.dart';
import '../models/weather.dart';

/// GET /api/weather — summit + zone daily forecasts (usePlaces.ts weatherStore,
/// 10 min TTL). Incomplete forecast days are dropped on arrival
/// (completeWeather) so every screen shows '예보 없음' instead of crashing.
class WeatherRepository {
  WeatherRepository(ApiClient api, {DateTime Function()? clock})
    : store = MemoStore<WeatherData>(
        () async => WeatherData.fromJson(await api.get('/weather')),
        ttl: ttl,
        clock: clock,
      );

  static const ttl = Duration(minutes: 10);
  final MemoStore<WeatherData> store;

  Future<WeatherData> get({bool force = false}) => store.get(force: force);
  void load({bool force = false}) => store.load(force: force);
}
