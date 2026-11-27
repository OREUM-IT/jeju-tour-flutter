/// Feature-local singletons for 규제 확인.
library;

import 'package:flutter_riverpod/legacy.dart';

import '../../../data/providers.dart';
import '../engine/overtourism.dart';

/// One overtourism fetch per app session, shared by the map and the panel.
final overtourismStoreProvider = ChangeNotifierProvider<OvertourismStore>(
  (ref) => OvertourismStore(ref.watch(apiClientProvider)),
);
