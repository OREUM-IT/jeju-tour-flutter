/// In-memory shell state the web keeps in App.tsx `useState` — remount
/// counters, one-shot hand-offs between features and the start-up overlays.
///
/// Features watch [shellStateProvider] for the values and change them only
/// through AppIntents (lib/app/intents.dart).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../core/kst.dart';
import '../core/prefs.dart';
import '../models/plan.dart';
import 'menus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ShellState extends ChangeNotifier {
  ShellState(this._prefs);

  final SharedPreferences? _prefs;

  /// HomePage `key={homeTick}` — the logo / 홈 tap remounts home.
  int homeTick = 0;

  /// SavedPage key part — every 내 여행 visit reloads it.
  int savedKey = 0;

  /// How often 내 여행 was opened from another view. Unlike [savedKey] it
  /// stays as it is when 내 여행 is pressed while it is already open: the
  /// signed-out account form there is keyed by it (features/trips), so it
  /// starts fresh on every visit and keeps what was typed on a second press
  /// (App.tsx mounts that `<AccountPage>` without a key, for as long as the
  /// view stays 'saved').
  int savedVisit = 0;

  /// How often 한라산 was opened through AppIntents.go — also while it is
  /// already open, and whatever the tab. The hub stays mounted, with its
  /// scroll offsets, while another menu is shown; it watches this and opens
  /// at its top again (App.tsx go: `window.scrollTo(0, 0)`). Never a key:
  /// only the scroll moves.
  int hikeVisit = 0;

  /// HikeHub planKey — loadSaved() remounts the planner with the request.
  int planKey = 0;

  /// ThemePage createRequest (after signing in for 테마 만들기).
  int themeCreateRequest = 0;

  /// The hike tab last shown (the web keeps `hikeTab` across visits).
  HikeTab hikeTab = HikeTab.plan;

  /// goCertify() prefill for the 0 to 1947 챌린지 tab.
  CertPrefill? certPrefill;

  /// The last planner result, for 코스 그리기 「일정 동선 불러오기」.
  Plan? lastPlan;

  /// GET /meta is fetched once hike/data was opened (metaEnabled).
  bool metaEnabled = false;

  bool guideOpen = false;

  void bump(void Function(ShellState s) change) {
    change(this);
    notifyListeners();
  }

  // ── start-up overlays ────────────────────────────────────────────────

  /// IntroSplash — once per process (the web's sessionStorage
  /// 'oreum-intro-seen'); REPLAY shows it again.
  static bool introSeen = false;

  /// The welcome modal was considered for this process already.
  static bool welcomeHandled = false;

  /// Started from a deep link (web query / universal link): no intro and no
  /// welcome modal (App.tsx deepView()).
  static bool deepStart = false;

  bool introOpen = !introSeen && !deepStart;

  void closeIntro() {
    introSeen = true;
    if (!introOpen) return;
    introOpen = false;
    notifyListeners();
  }

  void replayIntro() {
    introOpen = true;
    notifyListeners();
  }

  /// Tests: forget the per-process flags.
  @visibleForTesting
  static void resetForTest({bool deep = false}) {
    introSeen = false;
    welcomeHandled = false;
    deepStart = deep;
  }

  // ── welcome modal ('oreum-welcome-hide-until', KST date) ─────────────

  static const welcomeHideKey = 'oreum-welcome-hide-until';

  bool welcomeHiddenToday([DateTime? now]) {
    try {
      final until = _prefs?.getString(welcomeHideKey) ?? '';
      return until.compareTo(Kst.today(now)) >= 0;
    } catch (_) {
      return false;
    }
  }

  void hideWelcomeToday([DateTime? now]) {
    try {
      _prefs?.setString(welcomeHideKey, Kst.today(now));
    } catch (_) {
      // Storage blocked: it shows again next time.
    }
  }
}

final shellStateProvider = ChangeNotifierProvider<ShellState>(
  (ref) => ShellState(ref.watch(sharedPreferencesProvider)),
);
