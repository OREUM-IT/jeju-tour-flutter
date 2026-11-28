/// usePlaces() for WP1 screens — GET /api/course/places (10 min memo) merged
/// with the traveller's imported Hub places.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/cache/memo_store.dart';
import '../../data/providers.dart';
import '../../models/course_place.dart';
import '../../stores/catalogue_merge.dart';

/// The usePlaces result.
class PlacesView {
  const PlacesView({
    this.data,
    this.places = const [],
    this.byCat = const {},
    this.loading = false,
    this.error,
  });
  final CoursePlaces? data;
  final List<CoursePlace> places;
  final Map<String, int> byCat;
  final bool loading;

  /// Korean i18n key of the failure.
  final String? error;

  int? get count => data == null ? null : places.length;

  Map<String, CoursePlace> get byId => {for (final p in places) p.id: p};
}

String errorKey(Object? e) =>
    e is ApiException ? e.message : ApiClient.fallbackMessage;

PlacesView placesViewOf(MemoState<CoursePlaces> s, List<CoursePlace> hub) {
  final data = s.data;
  final error = s.error == null ? null : errorKey(s.error);
  if (data == null) {
    return PlacesView(loading: error == null, error: error);
  }
  final merged = withImportedPlaces(data.places, data.byCat, hub);
  return PlacesView(
    data: data,
    places: merged.places,
    byCat: merged.byCat,
    loading: s.loading,
    error: error,
  );
}

/// Rebuilds with the current [PlacesView]; loads the catalogue on mount.
class PlacesBuilder extends ConsumerStatefulWidget {
  const PlacesBuilder({super.key, required this.builder});
  final Widget Function(BuildContext context, PlacesView places) builder;

  @override
  ConsumerState<PlacesBuilder> createState() => _PlacesBuilderState();
}

class _PlacesBuilderState extends ConsumerState<PlacesBuilder> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) ref.read(placesRepositoryProvider).load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(placesRepositoryProvider).store;
    final hub = ref.watch(hubPlacesStoreProvider).value;
    return ValueListenableBuilder<MemoState<CoursePlaces>>(
      valueListenable: store,
      builder: (context, s, _) => widget.builder(context, placesViewOf(s, hub)),
    );
  }
}

/// Reloads the catalogue (다시 시도).
void reloadPlaces(WidgetRef ref) =>
    ref.read(placesRepositoryProvider).load(force: true);
