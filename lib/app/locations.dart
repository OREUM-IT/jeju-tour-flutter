/// Router locations ↔ the web's addresses.
///
/// The app routes by path (go_router):
///
/// | path | web address |
/// |---|---|
/// | /home | / |
/// | /home/info/:kind | /?info=weather·exchange·duty·tour |
/// | /theme (?quiz=1) | /?theme (&quiz=1) |
/// | /theme/hike/:tab | (in-memory view 'plan'·'cert'·'route'·'weather') |
/// | /theme/food?from=home·theme | (view 'food') |
/// | /theme/bike?from=home·theme | /?bike |
/// | /course?tab=&cat=&badge=&n= | (view 'course') |
/// | /saved | (view 'saved') |
/// | /community, /community/:postId | `/?community`, `/?community=<id>` |
/// | /account | /?account |
/// | /data | (view 'data') |
/// | /rules?tab=&scope=&place=&oreum=&zone=&card=#eco-stamps | `/?rules=<tab>&scope=…` |
///
/// [webLocation] turns any web address (Flutter web start URL, a universal
/// link https://www.oreumit.com/?…, the auth return /?account=1) into the
/// matching path, keeping the web's query keys.
library;

import 'menus.dart';

abstract final class AppPaths {
  static const home = '/home';
  static const theme = '/theme';
  static const course = '/course';
  static const saved = '/saved';
  static const community = '/community';
  static const account = '/account';
  static const data = '/data';
  static const rules = '/rules';

  static String info(TravelInfoKind k) => '/home/info/${k.name}';
  static String hike(HikeTab t) => '/theme/hike/${t.name}';
  static String food(BackTarget from) => '/theme/food?from=${from.name}';
  static String bike(BackTarget from) => '/theme/bike?from=${from.name}';
  static String post(String id) => '/community/${Uri.encodeComponent(id)}';

  static String themeQuiz() => '/theme?quiz=1';

  static String courseFor(CourseRequest r) =>
      Uri(path: course, queryParameters: r.toQuery()).toString();

  static String rulesFor(RulesQuery q) {
    final query = q.toQuery();
    return Uri(
      path: rules,
      queryParameters: query.isEmpty ? null : query,
      fragment: q.anchor,
    ).toString();
  }

  /// The five menu roots, in bottom-nav order (StatefulShellRoute branches).
  static const branches = [home, theme, course, saved, community];

  static const _prefixes = [
    home,
    theme,
    course,
    saved,
    community,
    account,
    data,
    rules,
  ];

  /// Whether [path] is one of the app's own router paths.
  static bool isAppPath(String path) =>
      _prefixes.any((p) => path == p || path.startsWith('$p/'));
}

/// The location for a web view (App.tsx `go(v)`); [hikeTab] is used for
/// 'hike', [from] for food/bike.
String locationOf(
  AppView v, {
  HikeTab hikeTab = HikeTab.plan,
  BackTarget from = BackTarget.home,
}) => switch (v) {
  AppView.home => AppPaths.home,
  AppView.theme => AppPaths.theme,
  AppView.course => AppPaths.course,
  AppView.saved => AppPaths.saved,
  AppView.community => AppPaths.community,
  AppView.hike => AppPaths.hike(hikeTab),
  AppView.plan ||
  AppView.cert ||
  AppView.route ||
  AppView.weather => AppPaths.hike(v.hikeTab!),
  AppView.food => AppPaths.food(from),
  AppView.bike => AppPaths.bike(from),
  AppView.data => AppPaths.data,
  AppView.rules => AppPaths.rules,
  AppView.account => AppPaths.account,
};

/// The web view a location shows (for menuOf highlighting).
AppView viewOfLocation(Uri uri) {
  final s = uri.pathSegments;
  if (s.isEmpty) return AppView.home;
  switch (s.first) {
    case 'theme':
      if (s.length >= 2) {
        if (s[1] == 'hike') {
          return (s.length >= 3 ? HikeTab.tryParse(s[2]) : null)?.view ??
              AppView.hike;
        }
        if (s[1] == 'food') return AppView.food;
        if (s[1] == 'bike') return AppView.bike;
      }
      return AppView.theme;
    case 'course':
      return AppView.course;
    case 'saved':
      return AppView.saved;
    case 'community':
      return AppView.community;
    case 'account':
      return AppView.account;
    case 'data':
      return AppView.data;
    case 'rules':
      return AppView.rules;
    default:
      return AppView.home;
  }
}

/// Query keys that open a screen directly on the web (App.tsx deepView).
const _deepKeys = ['info', 'account', 'community', 'bike', 'theme', 'rules'];

/// Whether [uri] (a start address) opens a screen directly — the web's
/// deepView() != null; then the intro and welcome modal are skipped.
bool isDeepStart(Uri uri) {
  final path = uri.path;
  if (path.isNotEmpty && path != '/' && path != AppPaths.home) {
    return AppPaths.isAppPath(path);
  }
  final q = uri.queryParameters;
  if (TravelInfoKind.tryParse(q['info']) != null) return true;
  return _deepKeys.skip(1).any(q.containsKey);
}

/// Maps a web address (`/?theme&quiz=1`, `/?community=<id>`, `/?rules=eco
/// #eco-stamps` …) to a router location; app paths pass through. Returns
/// null when [uri] is not one of ours (keeps the current location).
String? webLocation(Uri uri) {
  final path = uri.path.isEmpty ? '/' : uri.path;
  if (path != '/') {
    if (!AppPaths.isAppPath(path)) return AppPaths.home;
    // /home?info=x (old shape) → the info sub-route.
    if (path == AppPaths.home) {
      final kind = TravelInfoKind.tryParse(uri.queryParameters['info']);
      if (kind != null) return AppPaths.info(kind);
    }
    return null;
  }
  final q = uri.queryParameters;
  final info = TravelInfoKind.tryParse(q['info']);
  if (info != null) return AppPaths.info(info);
  if (q.containsKey('account')) return AppPaths.account;
  if (q.containsKey('community')) {
    final id = q['community'] ?? '';
    return id.isEmpty ? AppPaths.community : AppPaths.post(id);
  }
  if (q.containsKey('bike')) return AppPaths.bike(BackTarget.home);
  if (q.containsKey('theme')) {
    return q['quiz'] == '1' ? AppPaths.themeQuiz() : AppPaths.theme;
  }
  if (q.containsKey('rules')) {
    final rq = RulesQuery.fromQuery(q, tabKey: 'rules', anchor: uri.fragment);
    return AppPaths.rulesFor(rq);
  }
  return AppPaths.home;
}

/// The web address for a location (share links, universal links):
/// the inverse of [webLocation] where the web has one, else the site root.
Uri webAddressOf(Uri location, {String origin = 'https://www.oreumit.com'}) {
  final base = Uri.parse(origin);
  final s = location.pathSegments;
  Map<String, String>? q;
  String? fragment;
  if (s.isNotEmpty) {
    switch (s.first) {
      case 'home':
        if (s.length >= 3 && s[1] == 'info') q = {'info': s[2]};
      case 'theme':
        if (s.length >= 2 && s[1] == 'bike') {
          q = {'bike': ''};
        } else if (s.length == 1) {
          q = {
            'theme': '',
            if (location.queryParameters['quiz'] == '1') 'quiz': '1',
          };
        }
      case 'community':
        q = {'community': s.length >= 2 ? s[1] : ''};
      case 'account':
        q = {'account': ''};
      case 'rules':
        final lq = location.queryParameters;
        q = {
          'rules': lq['tab'] ?? '',
          for (final k in RulesQuery.keys)
            if (lq[k] != null) k: lq[k]!,
        };
        fragment = location.fragment.isEmpty ? null : location.fragment;
    }
  }
  return base.replace(
    path: '/',
    queryParameters: q == null || q.isEmpty ? null : q,
    fragment: fragment,
  );
}
