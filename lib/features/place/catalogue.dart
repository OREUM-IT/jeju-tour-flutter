/// The merged place catalogue shared by the 지도 tab and the place sheet
/// (CoursePage.tsx places · usePlaces.ts): base places + located imported
/// Hub places + the five Hub catalogues + places located this session,
/// translated for foreign screens (name → t(name), original kept in nameKo).
/// Plus the actions every entry point uses so a Hub place is stored in
/// 'oreum-hub-places-v1' BEFORE its id enters the draft or the marks.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../core/cache/memo_store.dart';
import '../../core/kst.dart';
import '../../data/hub_catalogue_repository.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/course_place.dart';
import '../../models/weather.dart';
import '../../stores/catalogue_merge.dart';
import '../../stores/course_draft_store.dart';
import '../../stores/hub_places_store.dart';
import '../../ui/toast.dart';

/// GET /api/course/places as a listenable (10 min TTL in the repository).
final placesStoreProvider = ChangeNotifierProvider<MemoStore<CoursePlaces>>(
  (ref) => ref.watch(placesRepositoryProvider).store,
);

/// GET /api/weather as a listenable.
final weatherStoreProvider = ChangeNotifierProvider<MemoStore<WeatherData>>(
  (ref) => ref.watch(weatherRepositoryProvider).store,
);

/// The merged catalogue.
@immutable
class PlaceCatalogue {
  const PlaceCatalogue({
    required this.places,
    required this.byId,
    required this.loading,
    required this.error,
    this.drama,
  });
  static const empty = PlaceCatalogue(
    places: [],
    byId: {},
    loading: true,
    error: null,
  );

  final List<CoursePlace> places;
  final Map<String, CoursePlace> byId;

  /// Base places not loaded yet.
  final bool loading;
  final Object? error;

  /// DramaTheme (label/title/body/works) of /api/course/places.
  final Map<String, dynamic>? drama;
  bool get ready => places.isNotEmpty || (!loading && error == null);
}

/// CoursePage places mapping for a foreign screen.
CoursePlace localizePlace(CoursePlace p, Translate t) {
  final hub = p.id.startsWith('hub-');
  final kind = p.kind == null ? null : t(p.kind!);
  return CoursePlace(
    id: p.id,
    name: hub ? p.name : t(p.name),
    lat: p.lat,
    lon: p.lon,
    cat: p.cat,
    kind: kind,
    zone: p.zone,
    stay: p.stay,
    hours: p.hours,
    open: p.open,
    close: p.close,
    indoor: p.indoor,
    nature: p.nature,
    pop: p.pop,
    popRank: p.popRank,
    phone: p.phone,
    web: p.web,
    kid: p.kid,
    nid: p.nid,
    badges: p.badges,
    auto: p.auto,
    km: p.km,
    level: p.level,
    info: hub || p.info == null ? p.info : t(p.info!),
    bf: p.bf,
    drama: p.drama,
    nameKo: p.name,
    hub: p.hub,
    coordinateSource: p.coordinateSource,
  );
}

class _MergeMemo {
  Object? base, catalogues, resolved, imported;
  List<CoursePlace>? merged;
}

final _memo = _MergeMemo();

/// Merge (memoised on the identity of its inputs).
List<CoursePlace> mergedPlaces(
  List<CoursePlace> base,
  Map<String, int> byCat,
  HubCatalogueState hub,
  List<CoursePlace> imported,
) {
  if (identical(_memo.base, base) &&
      identical(_memo.catalogues, hub.catalogues) &&
      identical(_memo.resolved, hub.resolved) &&
      identical(_memo.imported, imported) &&
      _memo.merged != null) {
    return _memo.merged!;
  }
  final withImported = withImportedPlaces(base, byCat, imported).places;
  final merged = mergeCourseCatalogue(withImported, [
    for (final c in hub.catalogues.values) ...c.places,
    ...hub.resolved.values,
  ]);
  _memo
    ..base = base
    ..catalogues = hub.catalogues
    ..resolved = hub.resolved
    ..imported = imported
    ..merged = merged;
  return merged;
}

final placeCatalogueProvider = Provider<PlaceCatalogue>((ref) {
  final store = ref.watch(placesStoreProvider);
  final hub = ref.watch(hubCatalogueRepositoryProvider).value;
  final imported = ref.watch(hubPlacesStoreProvider).value;
  final t = ref.watch(translatorProvider);
  final s = store.value;
  final data = s.data;
  if (data == null) {
    return PlaceCatalogue(
      places: const [],
      byId: const {},
      loading: s.error == null,
      error: s.error,
    );
  }
  final raw = mergedPlaces(data.places, data.byCat, hub, imported);
  final places = t.locale == AppLocale.ko
      ? raw
      : [for (final p in raw) localizePlace(p, t.call)];
  return PlaceCatalogue(
    places: places,
    byId: {for (final p in places) p.id: p},
    loading: false,
    error: s.error,
    drama: data.drama,
  );
});

/// usePlaces.ts restorePlace — Google-geocoded Hub places are stored without
/// coordinates; re-resolve them once per id per session.
final _restoring = <String>{};
void restorePendingHubPlaces(WidgetRef ref) {
  final store = ref.read(hubPlacesStoreProvider);
  final repo = ref.read(hubCatalogueRepositoryProvider);
  for (final p in store.value) {
    if (p.located || !_restoring.add(p.id)) continue;
    unawaited(
      repo
          .restorePlace(p.id)
          .then((place) => store.retain(place.copyWith(id: p.id)))
          .catchError((Object _) {}),
    );
  }
}

/// Starts the loads the course builder starts (places, weather, catalogues)
/// — after the current frame, since the stores notify their listeners.
void loadCatalogues(WidgetRef ref, {bool hub = true}) {
  final places = ref.read(placesRepositoryProvider);
  final weather = ref.read(weatherRepositoryProvider);
  final catalogues = ref.read(hubCatalogueRepositoryProvider);
  Future<void>(() {
    places.load();
    weather.load();
    if (hub) unawaited(catalogues.load());
    restorePendingHubPlaces(ref);
  });
}

/// CoursePage retain — a Hub place (hub-*) is saved under its Korean name
/// before its id goes anywhere else. Throws StateError(Korean message) when
/// the place cannot be stored.
Future<void> retainIfHub(WidgetRef ref, CoursePlace p) async {
  if (!p.id.startsWith('hub-')) return;
  await ref
      .read(hubPlacesStoreProvider)
      .retain(p.copyWith(name: p.nameKo ?? p.name));
}

String _errText(Translate t, Object e, String fallback) {
  if (e is StateError) return t(e.message);
  final s = '$e';
  return s.isEmpty ? t(fallback) : t(s);
}

/// The course / bookmark actions behind every 담기 · 관심 button.
class PlaceActions {
  PlaceActions(this.ref);
  final WidgetRef ref;

  CourseDraftStore get _draft => ref.read(courseDraftProvider);

  bool inCourse(String id) => _draft.has(id);

  /// safeStore.add — retain, then add; a failure shows the reason and does
  /// not add the id. Returns whether the id was added.
  Future<bool> add(BuildContext context, CoursePlace p) async {
    final t = context.translator;
    try {
      await retainIfHub(ref, p);
    } catch (e) {
      if (context.mounted) {
        OreumToast.show(context, _errText(t.call, e, '장소를 담지 못했습니다.'));
      }
      return false;
    }
    _draft.add(p.id);
    return true;
  }

  /// CourseMapTab toggle — 코스에 담았어요 / 코스에서 뺐어요.
  Future<void> toggle(
    BuildContext context,
    CoursePlace p, {
    bool stayWording = false,
  }) async {
    final t = context.translator;
    if (_draft.has(p.id)) {
      _draft.remove(p.id);
      if (context.mounted) {
        OreumToast.show(
          context,
          stayWording && p.cat == CourseCat.stay
              ? t('숙소 지정을 해제했어요: {name}', {'name': p.name})
              : t('코스에서 뺐어요: {name}', {'name': p.name}),
        );
      }
      return;
    }
    if (!await add(context, p)) return;
    if (context.mounted) {
      OreumToast.show(
        context,
        stayWording && p.cat == CourseCat.stay
            ? t('숙소로 지정했어요: {name}', {'name': p.name})
            : t('코스에 담았어요: {name}', {'name': p.name}),
      );
    }
  }

  /// safeMark — a Hub place is retained before it is bookmarked.
  Future<void> toggleMark(BuildContext context, CoursePlace p) async {
    final marks = ref.read(bookmarksProvider);
    if (!marks.has(p.id)) {
      try {
        await retainIfHub(ref, p);
      } catch (e) {
        if (context.mounted) {
          OreumToast.show(
            context,
            _errText(context.translator.call, e, '장소를 저장하지 못했습니다.'),
          );
        }
        return;
      }
    }
    marks.toggle(p.id);
  }
}

/// schedule.ts tripDates (MAX_DAYS 14) — the draft's dates from its start
/// (or [today]).
List<String> tripDatesOf(CourseDraft d, String today) {
  final start = d.startDate ?? today;
  final end = d.endDate;
  var n = 0;
  if (end != null) {
    final days = Kst.daysBetween(start, end);
    n = days < 0 ? 0 : (days > 13 ? 13 : days);
  }
  return [for (var i = 0; i <= n; i++) Kst.addDays(start, i)];
}

/// HubCatalogueRepository messages are Korean keys.
const locateFallback = HubCatalogueRepository.locateFailed;
const storageFullMessage = HubPlacesStore.storageFull;
