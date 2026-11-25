import '../core/api/api_client.dart';
import '../core/cache/memo_store.dart';
import '../models/course_place.dart';

/// GET /api/course/places — ~950 course places, shared by home, theme and the
/// course builder (usePlaces.ts placesStore, 10 min TTL). Merge the traveller's
/// imported Hub places with `withImportedPlaces` (stores/catalogue_merge.dart).
class PlacesRepository {
  PlacesRepository(ApiClient api, {DateTime Function()? clock})
    : store = MemoStore<CoursePlaces>(
        () async => CoursePlaces.fromJson(
          await api.get('/course/places', parseInBackground: true),
        ),
        ttl: ttl,
        clock: clock,
      );

  static const ttl = Duration(minutes: 10);
  final MemoStore<CoursePlaces> store;

  Future<CoursePlaces> get({bool force = false}) => store.get(force: force);
  void load({bool force = false}) => store.load(force: force);
}
