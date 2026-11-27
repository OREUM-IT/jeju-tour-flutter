/// The pre-port screens (lib/features/planner.dart, builder.dart, saved.dart,
/// challenge.dart, routes.dart, weather.dart) need the old [OreumApi] client
/// and the device [TripStore]. The entry stubs reach them through these
/// providers until each work package replaces its screen.
///
/// Read-only for work packages. Remove a provider only when no feature uses
/// it any more.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/prefs.dart';
import '../core/store.dart';

/// The old API client (base https://www.oreumit.com/api/, same-origin /api
/// on web — see ApiConfig).
final legacyApiProvider = Provider<OreumApi>((ref) => OreumApi());

/// 내 일정 · 챌린지 기록 on this device (old Flutter keys).
final tripStoreProvider = Provider<TripStore>((ref) {
  final store = TripStore(ref.watch(sharedPreferencesProvider));
  ref.onDispose(store.dispose);
  return store;
});
