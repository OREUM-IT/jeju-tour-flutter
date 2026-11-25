/// App-wide singletons (Riverpod). Work packages read these instead of
/// constructing their own clients/stores.
///
/// ```dart
/// final places = ref.watch(placesRepositoryProvider);   // repository
/// final draft = ref.watch(courseDraftProvider).draft;   // rebuilds on change
/// ```
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../core/api/api_client.dart';
import '../core/kst.dart';
import '../core/prefs.dart';
import '../stores/bookmarks_store.dart';
import '../stores/course_draft_store.dart';
import '../stores/hub_places_store.dart';
import '../stores/questionnaire_session.dart';
import 'config_repository.dart';
import 'crowd_repository.dart';
import 'exchange_rates_repository.dart';
import 'hub_catalogue_repository.dart';
import 'kma_client.dart';
import 'meta_repository.dart';
import 'places_repository.dart';
import 'static_json_repository.dart';
import 'weather_repository.dart';

export '../core/prefs.dart' show sharedPreferencesProvider;

/// The shared API client. F5 sets `bearer` once Supabase is ready.
final apiClientProvider = Provider<ApiClient>((ref) {
  final api = ApiClient();
  ref.onDispose(api.close);
  return api;
});

final placesRepositoryProvider = Provider<PlacesRepository>(
  (ref) => PlacesRepository(ref.watch(apiClientProvider)),
);

final weatherRepositoryProvider = Provider<WeatherRepository>(
  (ref) => WeatherRepository(ref.watch(apiClientProvider)),
);

final metaRepositoryProvider = Provider<MetaRepository>(
  (ref) => MetaRepository(ref.watch(apiClientProvider)),
);

final configRepositoryProvider = Provider<ConfigRepository>(
  (ref) => ConfigRepository(ref.watch(apiClientProvider)),
);

final kmaClientProvider = Provider<KmaClient>(
  (ref) => KmaClient(ref.watch(apiClientProvider)),
);

final crowdRepositoryProvider = ChangeNotifierProvider<CrowdRepository>(
  (ref) => CrowdRepository(ref.watch(apiClientProvider)),
);

final exchangeRatesRepositoryProvider =
    ChangeNotifierProvider<ExchangeRatesRepository>(
      (ref) => ExchangeRatesRepository(
        ref.watch(apiClientProvider),
        ref.watch(sharedPreferencesProvider),
      ),
    );

final hubCatalogueRepositoryProvider =
    ChangeNotifierProvider<HubCatalogueRepository>(
      (ref) => HubCatalogueRepository(ref.watch(apiClientProvider)),
    );

final staticJsonRepositoryProvider = Provider<StaticJsonRepository>(
  (ref) => StaticJsonRepository(),
);

/// Imported Hub places (prefs 'oreum-hub-places-v1').
final hubPlacesStoreProvider = ChangeNotifierProvider<HubPlacesStore>(
  (ref) => HubPlacesStore(ref.watch(sharedPreferencesProvider)),
);

/// 담은 코스 (prefs 'oreum-course-draft').
final courseDraftProvider = ChangeNotifierProvider<CourseDraftStore>(
  (ref) => CourseDraftStore(
    ref.watch(sharedPreferencesProvider),
    hubPlaces: ref.read(hubPlacesStoreProvider),
  ),
);

/// 관심 장소 (prefs 'oreum-course-marks').
final bookmarksProvider = ChangeNotifierProvider<BookmarksStore>(
  (ref) => BookmarksStore(ref.watch(sharedPreferencesProvider)),
);

/// In-memory questionnaire answers for this run.
final questionnaireSessionProvider =
    ChangeNotifierProvider<QuestionnaireSessionHolder>(
      (ref) => QuestionnaireSessionHolder(),
    );

/// Jeju clock (30 s ticker + resume re-read).
final kstClockProvider = ChangeNotifierProvider<KstClock>((ref) => KstClock());
