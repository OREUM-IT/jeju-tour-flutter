/// Cross-feature navigation (App.tsx go · goMenu · goHome · openPlaces ·
/// openCourse · loadCourse · applyCustomTheme · openFood · openBike ·
/// goCertify · loadSaved · openTravelInfo · openAccount · signedIn).
///
/// Features never import each other's screens; they call these:
///
/// ```dart
/// final intents = ref.read(appIntentsProvider);
/// intents.openPlaces(cat: CourseCat.sea);
/// intents.loadCourse(ids);
/// intents.openPlaceSheet(context, place.id);
/// ```
///
/// Add a method here (and to [ShellIntents]) for a new cross-feature hop.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/account_return.dart';
import '../auth/auth_providers.dart';
import '../data/providers.dart';
import '../features/place/entry.dart' as place_entry;
import '../models/course_draft.dart';
import '../models/course_place.dart';
import '../models/plan.dart';
import '../stores/reload_request.dart';
import 'locations.dart';
import 'menus.dart';
import 'router.dart';
import 'saved_products.dart';
import 'shell_state.dart';

/// Stage ids of the 0 to 1947 챌린지 (challenge/peaks.ts PEAKS).
const stageIds = ['zero', 'p600', 'p1100', 'p1700', 'p1947'];

abstract class AppIntents {
  /// App.tsx go(v) — any view; hike tabs open inside 테마 › 한라산.
  void go(AppView view);

  /// Header / bottom-nav tap: 코스 만들기 opens the 일정 편집 tab; 홈 while
  /// on 홈 remounts it.
  void goMenu(AppView view);

  /// Logo / 홈: home, remounted (homeTick).
  void goHome();

  /// 한라산 (last tab when [tab] is null).
  void goHike([HikeTab? tab]);

  /// OpenPlaces(cat | 'all', badge) — the course builder's 지도 tab on that
  /// category / label ([listBadge] for 'pop' · 'marked').
  void openPlaces({
    CourseCat? cat,
    bool allCats = false,
    CourseBadge? badge,
    ListBadge? listBadge,
  });

  /// The course builder on [tab] (map preset [cat]/[badge]/[listBadge]).
  void openCourse(
    CourseTab tab, {
    CourseCat? cat,
    bool allCats = false,
    CourseBadge? badge,
    ListBadge? listBadge,
  });

  /// 추천 코스 · 설문 결과를 담기 — union into the draft, then 담은 장소.
  void loadCourse(List<String> ids, [CourseDraft Function(CourseDraft)? patch]);

  /// 나만의 테마 적용 — restores its Hub places first.
  Future<void> applyCustomTheme({
    required String name,
    required List<String> placeIds,
    List<CoursePlace> places = const [],
  });

  /// 맛집 기행 / 제주환상자전거길; ‹ returns to [from].
  void openFood(BackTarget from);
  void openBike(BackTarget from);

  /// 0 to 1947 챌린지 with a prefill (stamped with the request time).
  void goCertify([CertPrefill prefill = const CertPrefill()]);

  /// 저장한 등반 일정 다시 불러오기 → 등반 플래너.
  void loadSaved(PlanRequestEcho request, int nights);

  /// 홈 여행정보 (날씨 · 환율 · 면세점 · 시티투어).
  void openTravelInfo(TravelInfoKind kind);
  void closeTravelInfo();

  /// 로그인 / 내 계정; [target] is where to return after signing in.
  void openAccount([AccountReturn? target]);

  /// ThemePage onCreateRequestHandled (App.tsx setThemeCreateRequest(0)) —
  /// the 테마 만들기 request after signing in was consumed.
  void themeCreateHandled();

  /// ThemePage changeQuiz(false) — drops `quiz` from the 테마 address
  /// without a new history entry (history.replaceState).
  void clearQuiz(BuildContext context);

  /// AccountPage onSignedIn — consumes the account return.
  void signedIn();

  /// The place sheet (WP4) over the current screen.
  Future<void> openPlaceSheet(
    BuildContext context,
    String placeId, [
    PlaceSheetContext? ctx,
  ]);

  /// 규제 확인 with deep-link parameters.
  void openRules([RulesQuery query = const RulesQuery()]);

  /// A community post.
  void openPost(String postId);

  /// 설명 (guide slides) and REPLAY (intro).
  void openGuide();
  void replayIntro();

  /// HikeHub onSaved — refresh 내 여행 count/list.
  void savedChanged();

  /// HikeHub onPlanChange — the planner's latest result.
  void setLastPlan(Plan? plan);
}

class ShellIntents implements AppIntents {
  ShellIntents(this._ref);
  final Ref _ref;

  GoRouter get _router => _ref.read(routerProvider);
  ShellState get _shell => _ref.read(shellStateProvider);
  bool get _signedIn => _ref.read(authControllerProvider).state.signedIn;

  int _nonce() => DateTime.now().millisecondsSinceEpoch;

  void _leaving(AppView v) {
    _shell.guideOpen = false;
    if (v != AppView.theme) _shell.themeCreateRequest = 0;
    if (v != AppView.account) {
      _ref
          .read(accountReturnProvider)
          .remember(
            v == AppView.saved && !_signedIn ? AccountReturn.saved : null,
          );
    }
    if (v == AppView.hike || v.isHikeTab || v == AppView.data) {
      _shell.metaEnabled = true;
      _ref.read(metaRepositoryProvider).get().ignore();
    }
  }

  @override
  void go(AppView view, {BackTarget from = BackTarget.home}) {
    _leaving(view);
    final s = _shell;
    if (view.isHikeTab) s.hikeTab = view.hikeTab!;
    // window.scrollTo(0, 0): the hub is kept with its scroll offsets.
    if (view == AppView.hike || view.isHikeTab) s.hikeVisit++;
    if (view == AppView.saved) {
      s.savedKey++;
      // A visit, not a press: read where we are before navigating (App.tsx
      // go — setView('saved') changes nothing when the view is 'saved').
      final leaving = viewOfLocation(
        _router.routerDelegate.currentConfiguration.uri,
      );
      if (leaving != AppView.saved) s.savedVisit++;
    }
    s.bump((_) {});
    if (view == AppView.course) {
      _router.go(
        AppPaths.courseFor(
          CourseRequest(tab: CourseTab.course, nonce: _nonce()),
        ),
      );
      return;
    }
    _router.go(locationOf(view, hikeTab: s.hikeTab, from: from));
  }

  @override
  void goMenu(AppView view) {
    if (view == AppView.home &&
        viewOfLocation(_router.routerDelegate.currentConfiguration.uri) ==
            AppView.home) {
      goHome();
      return;
    }
    go(view);
  }

  @override
  void goHome() {
    _shell.homeTick++;
    go(AppView.home);
  }

  @override
  void goHike([HikeTab? tab]) => go(tab?.view ?? AppView.hike);

  @override
  void openPlaces({
    CourseCat? cat,
    bool allCats = false,
    CourseBadge? badge,
    ListBadge? listBadge,
  }) => openCourse(
    CourseTab.map,
    cat: cat,
    allCats: allCats,
    badge: badge,
    listBadge: listBadge,
  );

  @override
  void openCourse(
    CourseTab tab, {
    CourseCat? cat,
    bool allCats = false,
    CourseBadge? badge,
    ListBadge? listBadge,
  }) {
    _leaving(AppView.course);
    _shell.bump((_) {});
    _router.go(
      AppPaths.courseFor(
        CourseRequest(
          tab: tab,
          cat: cat,
          allCats: allCats,
          badge: badge,
          listBadge: listBadge,
          nonce: _nonce(),
        ),
      ),
    );
  }

  @override
  void loadCourse(
    List<String> ids, [
    CourseDraft Function(CourseDraft)? patch,
  ]) {
    _ref.read(courseDraftProvider).loadCourse(ids, patch);
    openCourse(CourseTab.basket);
  }

  @override
  Future<void> applyCustomTheme({
    required String name,
    required List<String> placeIds,
    List<CoursePlace> places = const [],
  }) async {
    if (places.isNotEmpty) {
      await _ref.read(hubPlacesStoreProvider).restoreThemePlaces(places);
    }
    _ref.read(courseDraftProvider).applyTheme(placeIds, name);
    openCourse(CourseTab.basket);
  }

  @override
  void openFood(BackTarget from) => go(AppView.food, from: from);

  @override
  void openBike(BackTarget from) => go(AppView.bike, from: from);

  @override
  void goCertify([CertPrefill prefill = const CertPrefill()]) {
    _shell.certPrefill = prefill.stamped(_nonce());
    go(AppView.cert);
  }

  @override
  void loadSaved(PlanRequestEcho request, int nights) {
    ReloadRequest.set(
      ReloadRequest.formFromSaved(
        request,
        nights,
        isStageId: stageIds.contains,
      ),
    );
    _shell.planKey++;
    go(AppView.plan);
  }

  @override
  void openTravelInfo(TravelInfoKind kind) {
    _shell.guideOpen = false;
    _shell.bump((_) {});
    _router.go(AppPaths.info(kind));
  }

  @override
  void closeTravelInfo() => go(AppView.home);

  @override
  void openAccount([AccountReturn? target]) {
    // lib/auth openAccount(target): rememberAccountReturn(target || null) —
    // a call without a target clears a stale return.
    _ref.read(accountReturnProvider).remember(target);
    go(AppView.account);
  }

  @override
  void themeCreateHandled() => _shell.themeCreateRequest = 0;

  @override
  void clearQuiz(BuildContext context) {
    final uri = _router.routerDelegate.currentConfiguration.uri;
    if (uri.path != AppPaths.theme ||
        !uri.queryParameters.containsKey('quiz')) {
      return;
    }
    final rest = {...uri.queryParameters}..remove('quiz');
    final next = Uri(
      path: AppPaths.theme,
      queryParameters: rest.isEmpty ? null : rest,
    ).toString();
    Router.neglect(context, () => _router.go(next));
  }

  @override
  void signedIn() {
    _shell.closeIntro();
    final target = _ref.read(accountReturnProvider).take();
    switch (target) {
      case AccountReturn.courseSave:
        openCourse(CourseTab.itinerary);
      case AccountReturn.saved:
        go(AppView.saved);
      case AccountReturn.themeCreate:
        go(AppView.theme);
        _shell.bump((s) => s.themeCreateRequest++);
      case AccountReturn.ecoStamps:
        _leaving(AppView.rules);
        _router.go(
          AppPaths.rulesFor(const RulesQuery(tab: 'eco', anchor: 'eco-stamps')),
        );
      case null:
        goHome();
    }
  }

  @override
  Future<void> openPlaceSheet(
    BuildContext context,
    String placeId, [
    PlaceSheetContext? ctx,
  ]) => place_entry.openPlaceSheet(context, placeId, ctx);

  @override
  void openRules([RulesQuery query = const RulesQuery()]) {
    _leaving(AppView.rules);
    _shell.bump((_) {});
    _router.go(AppPaths.rulesFor(query));
  }

  @override
  void openPost(String postId) {
    _leaving(AppView.community);
    _router.go(AppPaths.post(postId));
  }

  @override
  void openGuide() => _shell.bump((s) => s.guideOpen = true);

  @override
  void replayIntro() => _shell.replayIntro();

  @override
  void savedChanged() => _ref.read(savedProductsProvider).reload();

  @override
  void setLastPlan(Plan? plan) => _shell.lastPlan = plan;
}

final appIntentsProvider = Provider<AppIntents>(ShellIntents.new);
