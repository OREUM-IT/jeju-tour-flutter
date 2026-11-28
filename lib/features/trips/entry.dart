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
/// The pre-port device list (lib/features/saved.dart, TripStore
/// 'oreum.flutter.saved.v1') is no longer shown: its 등반 일정 are offered
/// for import into the member's account on the 코스 빌더 플랜 section.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/account_return.dart';
import '../../auth/auth_providers.dart';
import '../account/entry.dart';
import 'saved_page.dart';

class TripsEntry extends ConsumerWidget {
  const TripsEntry({super.key, required this.reloadKey});
  final int reloadKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider).state;
    final user = auth.userId;
    if (user == null) {
      // App.tsx: the signed-out 'saved' view shows the course-save banner
      // when the pending return is course-save (savingCourse), never the
      // theme one.
      final stored = ref.read(accountReturnProvider).read();
      return AccountEntry(
        returnTo: stored == AccountReturn.courseSave
            ? AccountReturn.courseSave
            : AccountReturn.saved,
      );
    }
    return SavedPage(key: ValueKey('$user-$reloadKey'));
  }
}
