/// go_router configuration: a StatefulShellRoute with the five menus
/// (홈 · 테마 · 코스 만들기 · 내 여행 · 커뮤니티) and a plain shell for
/// /account, /data and /rules (no menu highlighted). Every screen is an entry
/// slot (`lib/features/<x>/entry.dart`). See lib/app/locations.dart for the
/// paths and the web addresses they answer to.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_providers.dart';
import '../features/account/entry.dart';
import '../features/bike/entry.dart';
import '../features/community/entry.dart';
import '../features/course/entry.dart';
import '../features/data/entry.dart';
import '../features/food/entry.dart';
import '../features/hike/entry.dart';
import '../features/home/entry.dart';
import '../features/rules/entry.dart';
import '../features/theme/entry.dart';
import '../features/trips/entry.dart';
import 'locations.dart';
import 'menus.dart';
import 'shell.dart';
import 'shell_state.dart';

/// Where the router starts on native (a universal link from main()); the
/// web build starts at the browser address, unless
/// [overridePlatformStartProvider] says otherwise.
final initialLocationProvider = Provider<String>((ref) => AppPaths.home);

/// The web build starts at [initialLocationProvider] instead of the browser
/// address — set by main() for the one kind of address the router cannot
/// start from (lib/app/locations.dart webStart).
final overridePlatformStartProvider = Provider<bool>((ref) => false);

final routerProvider = Provider<GoRouter>((ref) {
  final router = buildRouter(
    ref.read(initialLocationProvider),
    overridePlatformDefault: ref.read(overridePlatformStartProvider),
  );
  ref.onDispose(router.dispose);
  return router;
});

Page<void> _page(GoRouterState s, Widget child, {LocalKey? key}) =>
    NoTransitionPage<void>(key: key ?? s.pageKey, child: child);

/// Watches one ShellState value for a route's widget.
Widget _shell<T>(
  T Function(ShellState s) pick,
  Widget Function(T value) build,
) => Consumer(
  builder: (context, ref, _) =>
      build(ref.watch(shellStateProvider.select(pick))),
);

/// [overridePlatformDefault]: start at [initialLocation] even when the
/// platform names another start address (the browser's, on the web build);
/// see [overridePlatformStartProvider].
GoRouter buildRouter(
  String initialLocation, {
  bool overridePlatformDefault = false,
}) => GoRouter(
  initialLocation: initialLocation,
  overridePlatformDefaultLocation: overridePlatformDefault,
  // Web addresses (/?theme, /?community=<id>, /?rules=eco …) and unknown
  // paths map to app paths; app paths pass through.
  redirect: (context, state) => webLocation(state.uri),
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) =>
          AppShell(location: state.uri, child: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppPaths.home,
              pageBuilder: (c, s) => _page(
                s,
                _shell(
                  (s) => s.homeTick,
                  (tick) => HomeEntry(key: ValueKey(tick)),
                ),
              ),
              routes: [
                GoRoute(
                  path: 'info/:kind',
                  redirect: (c, s) =>
                      TravelInfoKind.tryParse(s.pathParameters['kind']) == null
                      ? AppPaths.home
                      : null,
                  pageBuilder: (c, s) => _page(
                    s,
                    TravelInfoEntry(
                      kind: TravelInfoKind.tryParse(s.pathParameters['kind'])!,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppPaths.theme,
              pageBuilder: (c, s) => _page(
                s,
                _shell(
                  (st) => st.themeCreateRequest,
                  (req) => ThemeEntry(
                    openQuiz: s.uri.queryParameters['quiz'] == '1',
                    createRequest: req,
                  ),
                ),
              ),
              routes: [
                GoRoute(
                  path: 'hike/:tab',
                  redirect: (c, s) =>
                      HikeTab.tryParse(s.pathParameters['tab']) == null
                      ? AppPaths.hike(HikeTab.plan)
                      : null,
                  // One page for every tab: the hub keeps its state.
                  pageBuilder: (c, s) => _page(
                    s,
                    key: const ValueKey('hike'),
                    _shell(
                      (st) => st.planKey,
                      (planKey) => HikeHubEntry(
                        tab: HikeTab.tryParse(s.pathParameters['tab'])!,
                        planKey: planKey,
                      ),
                    ),
                  ),
                ),
                GoRoute(
                  path: 'food',
                  pageBuilder: (c, s) {
                    final back = BackTarget.parse(
                      s.uri.queryParameters['from'],
                    );
                    return _page(
                      s,
                      BackToTarget(
                        target: back,
                        child: FoodEntry(back: back),
                      ),
                    );
                  },
                ),
                GoRoute(
                  path: 'bike',
                  pageBuilder: (c, s) {
                    final back = BackTarget.parse(
                      s.uri.queryParameters['from'],
                    );
                    return _page(
                      s,
                      BackToTarget(
                        target: back,
                        child: BikeEntry(back: back),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppPaths.course,
              pageBuilder: (c, s) => _page(
                s,
                CourseEntry(
                  request: CourseRequest.fromQuery(s.uri.queryParameters),
                ),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppPaths.saved,
              pageBuilder: (c, s) => _page(
                s,
                _shell(
                  (st) => (st.savedKey, st.savedVisit),
                  (k) => TripsEntry(reloadKey: k.$1, visitKey: k.$2),
                ),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppPaths.community,
              pageBuilder: (c, s) => _page(s, const CommunityEntry()),
              routes: [
                GoRoute(
                  path: ':postId',
                  pageBuilder: (c, s) => _page(
                    s,
                    CommunityEntry(postId: s.pathParameters['postId']),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
    ShellRoute(
      builder: (context, state, child) =>
          AppShell(location: state.uri, child: child),
      routes: [
        GoRoute(
          path: AppPaths.account,
          pageBuilder: (c, s) => _page(
            s,
            Consumer(
              builder: (context, ref, _) => AccountEntry(
                returnTo: ref.read(accountReturnProvider).read(),
              ),
            ),
          ),
        ),
        GoRoute(
          path: AppPaths.data,
          pageBuilder: (c, s) => _page(s, const DataEntry()),
        ),
        GoRoute(
          path: AppPaths.rules,
          pageBuilder: (c, s) => _page(
            s,
            RulesEntry(
              query: RulesQuery.fromQuery(
                s.uri.queryParameters,
                anchor: s.uri.fragment,
              ),
            ),
          ),
        ),
      ],
    ),
  ],
);
