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
/// matching path, keeping the web's query keys. A shared link
/// https://www.oreumit.com/app/?… is read as /?… ([shareRoot]).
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

/// 공유 링크 경로 (client/lib/share-link.ts SHARE_PATH): the web publishes
/// shared links as `https://www.oreumit.com/app/?…` and opens them as `/?…`
/// (share-path-install.ts).
const sharePath = '/app/';

/// client/lib/share-link.ts isSharePath — 공유 링크의 경로인가 (/app · /app/…).
bool isSharePath(String path) => path == '/app' || path.startsWith(sharePath);

/// 로그인 복귀 값 (share-link.ts AUTH_KEYS) — never taken over from a shared
/// link.
const _authKeys = {
  'code',
  'error',
  'error_code',
  'error_description',
  'access_token',
  'refresh_token',
  'provider_token',
  'token_hash',
  'type',
  'expires_at',
  'expires_in',
  'token_type',
};

/// share-link.ts cleanHash: a fragment carrying auth-return values is dropped.
final _authFragment = RegExp(
  r'(?:^|[#&])(?:access_token|refresh_token|error|code)=',
);

/// One key or value of a query, decoded; text that cannot be decoded (a
/// cut-off or non-UTF-8 percent-escape such as `%FF` or `%E0%A4`) stays as
/// written.
String _decodeQueryPart(String text) {
  try {
    return Uri.decodeQueryComponent(text);
  } catch (_) {
    return text;
  }
}

/// The query of a link as key → value. Equal to [Uri.queryParameters] for a
/// well-formed query, but it never throws: the web reads an address with
/// URLSearchParams, which cannot fail (App.tsx deepView, share-link.ts
/// cleanQuery), so a broken percent-escape must not stop the app from
/// starting. A key or value that cannot be decoded is kept as written and
/// does not hide the other pairs (`/?%FF=1&theme` still opens 테마).
Map<String, String> queryOf(Uri uri) {
  final out = <String, String>{};
  for (final part in uri.query.split('&')) {
    final eq = part.indexOf('=');
    if (eq < 0) {
      if (part.isNotEmpty) out[_decodeQueryPart(part)] = '';
    } else if (eq > 0) {
      out[_decodeQueryPart(part.substring(0, eq))] = _decodeQueryPart(
        part.substring(eq + 1),
      );
    }
  }
  return out;
}

/// Whether [Uri.queryParameters] can read the query of [uri].
bool _queryReadable(Uri uri) {
  try {
    uri.queryParameters;
    return true;
  } catch (_) {
    return false;
  }
}

/// The address of the screen a shared link opens: `/app/?…#…` → `/?…#…`
/// without the auth-return values (share-link.ts rootPathFor · appLinkPath).
/// Null when [uri] is not on the share path. Only the path is looked at; the
/// caller decides which hosts it follows.
Uri? shareRoot(Uri uri) {
  if (!isSharePath(uri.path)) return null;
  final query = uri.query
      .split('&')
      .where((part) {
        if (part.isEmpty) return false;
        final eq = part.indexOf('=');
        final key = _decodeQueryPart(eq < 0 ? part : part.substring(0, eq));
        return !_authKeys.contains(key);
      })
      .join('&');
  final fragment = _authFragment.hasMatch(uri.fragment) ? '' : uri.fragment;
  return Uri(
    path: '/',
    query: query.isEmpty ? null : query,
    fragment: fragment.isEmpty ? null : fragment,
  );
}

/// Query keys that open a screen directly on the web (App.tsx deepView).
const _deepKeys = ['info', 'account', 'community', 'bike', 'theme', 'rules'];

/// Whether [uri] (a start address) opens a screen directly — the web's
/// deepView() != null; then the intro and welcome modal are skipped.
/// A shared link `/app/?…` counts as `/?…`.
bool isDeepStart(Uri uri) {
  uri = shareRoot(uri) ?? uri;
  final path = uri.path;
  if (path.isNotEmpty && path != '/' && path != AppPaths.home) {
    return AppPaths.isAppPath(path);
  }
  final q = queryOf(uri);
  if (TravelInfoKind.tryParse(q['info']) != null) return true;
  return _deepKeys.skip(1).any(q.containsKey);
}

/// Maps a web address (`/?theme&quiz=1`, `/?community=<id>`, `/?rules=eco
/// #eco-stamps` …) to a router location; app paths pass through. A shared
/// link `/app/?…` maps like `/?…`, without its auth-return values
/// ([shareRoot]). Returns null when [uri] is not one of ours (keeps the
/// current location). The query is read with [queryOf], so no address makes
/// this throw; an app path whose query the router's pages could not read
/// (`/course?tab=%FF`) comes back with the query as [queryOf] reads it.
String? webLocation(Uri uri) {
  uri = shareRoot(uri) ?? uri;
  final path = uri.path.isEmpty ? '/' : uri.path;
  final q = queryOf(uri);
  if (path != '/') {
    if (!AppPaths.isAppPath(path)) return AppPaths.home;
    // /home?info=x (old shape) → the info sub-route.
    if (path == AppPaths.home) {
      final kind = TravelInfoKind.tryParse(q['info']);
      if (kind != null) return AppPaths.info(kind);
    }
    if (_queryReadable(uri)) return null;
    return Uri(
      path: path,
      queryParameters: q.isEmpty ? null : q,
      fragment: uri.fragment.isEmpty ? null : uri.fragment,
    ).toString();
  }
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

/// Where the router starts on the Flutter web build, and whether that takes
/// the place of the browser's own address.
///
/// The router starts from the address the browser is at (go_router's platform
/// default) and its redirect maps it with [webLocation]; that is kept for
/// every start but one kind. An app path whose query cannot be read
/// (`/theme?quiz=%FF`, a cut-off link) is answered by the redirect with the
/// readable form on the same path, and go_router, comparing the two, reads
/// the query of the address it started from (information_provider.dart
/// `_valueHasChanged`) and throws — after the first frame and at every later
/// go() to that path. For such a start the router is given the readable
/// location instead (`GoRouter.overridePlatformDefaultLocation`), fragment
/// included; its first report then puts that form in the address bar.
///
/// [address] is the page's address (`Uri.base`) and [baseHref] the
/// document's base (`<base href>`: where the build is served). The engine
/// takes the base's path off the address before the router sees it
/// (PathUrlStrategy.getPath), so the same is done here: under `/web/` the
/// address `/web/theme?quiz=%FF` is the app path `/theme`.
({String location, bool overridePlatformDefault}) webStart(
  Uri address, {
  String? baseHref,
}) {
  const platformDefault = (
    location: AppPaths.home,
    overridePlatformDefault: false,
  );
  var path = address.path;
  var base = baseHref == null ? '' : (Uri.tryParse(baseHref)?.path ?? '');
  if (base.endsWith('/')) base = base.substring(0, base.length - 1);
  if (base.isNotEmpty && path.startsWith(base)) {
    path = path.substring(base.length);
  }
  if (!path.startsWith('/')) path = '/$path';
  if (path == '/' || isSharePath(path) || !AppPaths.isAppPath(path)) {
    return platformDefault;
  }
  final start = Uri(
    path: path,
    query: address.hasQuery ? address.query : null,
    fragment: address.hasFragment ? address.fragment : null,
  );
  if (_queryReadable(start)) return platformDefault;
  final location = webLocation(start);
  if (location == null) return platformDefault;
  return (location: location, overridePlatformDefault: true);
}

/// The web address of the screen at a location: the inverse of
/// [webLocation] where the web has one, else the site root. The link the web
/// hands out for sharing is this query under [sharePath] (share-link.ts
/// shareLinkFor); the app has no share action yet.
Uri webAddressOf(Uri location, {String origin = 'https://www.oreumit.com'}) {
  final base = Uri.parse(origin);
  final s = location.pathSegments;
  final lq = queryOf(location);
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
          q = {'theme': '', if (lq['quiz'] == '1') 'quiz': '1'};
        }
      case 'community':
        q = {'community': s.length >= 2 ? s[1] : ''};
      case 'account':
        q = {'account': ''};
      case 'rules':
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
