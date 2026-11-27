/// ENTRY SLOT — WP9 (내 여행 · SavedReview). Owned by WP9: replace this file
/// only.
///
/// Fixed signature (the router builds it; keep it):
///
/// ```dart
/// const TripsEntry({Key? key, required int reloadKey});
///     // '/saved'. [reloadKey] (ShellState.savedKey) changes on every 내 여행
///     // visit — the web remounts SavedPage with key `${userId}-${savedKey}`.
///     // Signed out, the web shows the account screen inline
///     // (AccountEntry(returnTo: AccountReturn.saved)). The saved 등반 일정
///     // list is `ref.watch(savedProductsProvider)`; reload it after changes
///     // with AppIntents.savedChanged(). 다시 불러오기 = AppIntents.loadSaved,
///     // 인증 = goCertify, 코스 = openCourse.
/// ```
///
/// STUB: hosts the pre-port 내 일정 (lib/features/saved.dart, device
/// storage), signed in or not, so nothing saved before the port is lost.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/legacy.dart';
import '../saved.dart';

class TripsEntry extends ConsumerWidget {
  const TripsEntry({super.key, required this.reloadKey});
  final int reloadKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      SavedPage(key: ValueKey(reloadKey), store: ref.watch(tripStoreProvider));
}
