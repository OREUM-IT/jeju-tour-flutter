/// The app's one [SavedPlansStore] and the pre-port device list it can
/// import from.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../auth/auth_providers.dart';
import '../core/store.dart';
import '../data/providers.dart';
import '../models/json.dart';
import '../stores/saved_plans_store.dart';
import 'saved_products.dart';

export '../stores/saved_plans_store.dart';

/// 내 일정 · 챌린지 기록 kept on this device by the pre-port app
/// (`oreum.flutter.saved.v1`); read only by the one-time import.
final tripStoreProvider = Provider<TripStore>((ref) {
  final store = TripStore(ref.watch(sharedPreferencesProvider));
  ref.onDispose(store.dispose);
  return store;
});

class TripStoreLegacyItems implements LegacyTripItems {
  TripStoreLegacyItems(this.store);
  final TripStore store;

  @override
  List<({String id, String title, JsonMap plan})> plans() => [
    for (final i in store.items)
      if (i.kind == 'plan' && i.data.isNotEmpty)
        (id: i.id, title: i.title, plan: Map<String, dynamic>.from(i.data)),
  ];

  @override
  Future<void> remove(String id) => store.remove(id);
}

final savedPlansProvider = ChangeNotifierProvider<SavedPlansStore>((ref) {
  final trips = ref.read(tripStoreProvider);
  return SavedPlansStore(
    ref.watch(apiClientProvider),
    ref.read(authControllerProvider),
    prefs: ref.watch(sharedPreferencesProvider),
    hubPlaces: ref.read(hubPlacesStoreProvider),
    draft: ref.read(courseDraftProvider),
    legacyItems: TripStoreLegacyItems(trips),
    onProductsImported: () {
      try {
        ref.read(savedProductsProvider).reload();
      } catch (_) {}
    },
  );
});
