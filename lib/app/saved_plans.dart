/// The app's one [SavedPlansStore]: the course builder saves into it and
/// 내 여행 · the account page · the community composer list it.
library;

import 'package:flutter_riverpod/legacy.dart';

import '../auth/auth_providers.dart';
import '../data/providers.dart';
import '../stores/legacy_trips.dart';
import '../stores/saved_plans_store.dart';
import 'saved_products.dart';

export '../stores/saved_plans_store.dart';

final savedPlansProvider = ChangeNotifierProvider<SavedPlansStore>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return SavedPlansStore(
    ref.watch(apiClientProvider),
    ref.read(authControllerProvider),
    prefs: prefs,
    hubPlaces: ref.read(hubPlacesStoreProvider),
    draft: ref.read(courseDraftProvider),
    // The pre-port app's device 등반 일정 (oreum.flutter.saved.v1).
    legacyItems: LegacyTripList(prefs),
    onProductsImported: () {
      try {
        ref.read(savedProductsProvider).reload();
      } catch (_) {}
    },
  );
});
