/// Feature entry — 내 여행 · SavedReview (built as WP9).
///
/// Fixed signature (the router builds it; keep it):
///
/// ```dart
/// const TripsEntry({Key? key, required int reloadKey, int visitKey = 0});
///     // '/saved'. [reloadKey] (ShellState.savedKey) changes on every 내 여행
///     // press — the web remounts SavedPage with key `${userId}-${savedKey}`.
///     // Signed out, the web shows the account screen inline
///     // (AccountEntry(returnTo: AccountReturn.saved)); [visitKey]
///     // (ShellState.savedVisit) changes only when 내 여행 is opened from
///     // another view and keys that form. The saved 등반 일정
///     // list is `ref.watch(savedProductsProvider)`; reload it after changes
///     // with AppIntents.savedChanged(). 다시 불러오기 = AppIntents.loadSaved,
///     // 인증 = goCertify, 코스 = openCourse.
/// ```
///
/// The pre-port app's device list ('oreum.flutter.saved.v1',
/// lib/stores/legacy_trips.dart) is no longer shown: its 등반 일정 are
/// offered for import into the member's account on the 코스 빌더 플랜
/// section.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/account_return.dart';
import '../../auth/auth_providers.dart';
import '../account/entry.dart';
import 'saved_page.dart';

class TripsEntry extends ConsumerWidget {
  const TripsEntry({super.key, required this.reloadKey, this.visitKey = 0});
  final int reloadKey;
  final int visitKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider).state;
    final user = auth.userId;
    if (user == null) {
      // App.tsx: the signed-out 'saved' view shows the course-save banner
      // when the pending return is course-save (savingCourse), never the
      // theme one.
      final stored = ref.read(accountReturnProvider).read();
      // The web mounts the account screen anew whenever the view changes
      // (App.tsx `view === 'saved' && !auth.session && <AccountPage …/>`):
      // the form of an earlier visit — a ticked consent box, a typed
      // password — is not there when 내 여행 is opened again. This tab stays
      // alive behind the others, so the screen is keyed by the visit — not
      // by [reloadKey], which also changes when 내 여행 is pressed while this
      // form is open: the web keeps the form then (the view does not change).
      return AccountEntry(
        key: ValueKey('account-$visitKey'),
        returnTo: stored == AccountReturn.courseSave
            ? AccountReturn.courseSave
            : AccountReturn.saved,
      );
    }
    return SavedPage(key: ValueKey('$user-$reloadKey'));
  }
}
