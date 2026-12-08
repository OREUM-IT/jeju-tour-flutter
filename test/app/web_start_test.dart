// The Flutter web build's start (lib/app/locations.dart webStart, used by
// main()): the router starts at the browser address, except an app path whose
// query cannot be read (/theme?quiz=%FF, a cut-off link) — go_router keeps the
// address it started from and reads its query whenever it compares it with a
// location on the same path (information_provider.dart _valueHasChanged),
// which throws. The web opens its screen for any such address
// (URLSearchParams cannot fail).
//
// A VM test cannot be the web build, so the app is built here the way main()
// builds it there: the browser address is the platform's default route (what
// the engine hands the router) and the two providers get what webStart
// answers for the page address.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jeju_tour_flutter/app/app.dart';
import 'package:jeju_tour_flutter/app/locations.dart';
import 'package:jeju_tour_flutter/app/router.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_harness.dart';

const origin = 'https://www.oreumit.com';

/// The app started in a browser at [address] (path, query and fragment under
/// [origin]). [asMain]: with the start main() takes from [webStart]; without
/// it the router is left with the browser address alone, as before.
Future<GoRouter> startInBrowser(
  WidgetTester tester,
  String address, {
  bool asMain = true,
}) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  // PathUrlStrategy.getPath: pathname + search, no fragment.
  tester.platformDispatcher.defaultRouteNameTestValue = address
      .split('#')
      .first;
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  final page = Uri.parse('$origin$address');
  ShellState.resetForTest(deep: isDeepStart(page));
  final start = asMain
      ? webStart(page, baseHref: '$origin/')
      : (location: AppPaths.home, overridePlatformDefault: false);
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        apiClientProvider.overrideWithValue(
          ApiClient(
            client: mockHttp(),
            cookies: CommunityCookieJar(storage: MemorySecretStorage()),
          ),
        ),
        initialLocationProvider.overrideWithValue(start.location),
        overridePlatformStartProvider.overrideWithValue(
          start.overridePlatformDefault,
        ),
      ],
      child: const OreumApp(listenAppLinks: false),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(OreumApp)),
  ).read(routerProvider);
}

/// The location on screen.
String shown(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.toString();

void main() {
  test('only an app path whose query cannot be read replaces the browser '
      'address; every other start keeps it', () {
    ({String location, bool overridePlatformDefault}) start(
      String address, {
      String base = '/',
    }) => webStart(Uri.parse('$origin$address'), baseHref: '$origin$base');
    const kept = (location: '/home', overridePlatformDefault: false);

    expect(start('/theme?quiz=%FF'), (
      location: '/theme?quiz=%25FF',
      overridePlatformDefault: true,
    ));
    // The readable pairs stay, a cut-off escape too; the fragment is kept.
    expect(start('/course?tab=map&cat=%E0%A4'), (
      location: '/course?tab=map&cat=%25E0%25A4',
      overridePlatformDefault: true,
    ));
    expect(start('/rules?tab=eco&x=%FF#eco-stamps'), (
      location: '/rules?tab=eco&x=%25FF#eco-stamps',
      overridePlatformDefault: true,
    ));
    expect(start('/account?x=%FF'), (
      location: '/account?x=%25FF',
      overridePlatformDefault: true,
    ));
    expect(start('/home?info=duty&x=%FF'), (
      location: '/home/info/duty',
      overridePlatformDefault: true,
    ));
    // What webStart answers is an address the router can read.
    for (final address in ['/theme?quiz=%FF', '/course?tab=%FF&n=1#top']) {
      final location = Uri.parse(start(address).location);
      expect(() => location.queryParameters, returnsNormally);
      expect(webLocation(location), isNull, reason: 'no second redirect');
    }

    // Readable app paths, with or without a query or fragment.
    expect(start('/theme'), kept);
    expect(start('/theme?quiz=1'), kept);
    expect(start('/course?tab=map&cat=sea&n=1'), kept);
    expect(start('/rules?tab=eco#eco-stamps'), kept);
    expect(start('/theme/hike/cert'), kept);
    // The site root and its query addresses (the redirect changes the path),
    // share links and unknown paths — readable or not.
    expect(start('/'), kept);
    expect(start(''), kept);
    expect(start('/?theme&quiz=1'), kept);
    expect(start('/?%FF=1&theme'), kept);
    expect(start('/?account=1&code=abc'), kept);
    expect(start('/#access_token=a'), kept);
    expect(start('/app/?theme&x=%FF'), kept);
    expect(start('/app?x=%FF'), kept);
    expect(start('/somewhere?x=%FF'), kept);
    expect(start('/themes?x=%FF'), kept);
  });

  test('a build served under a base href: the base is taken off the address '
      'as the engine does', () {
    ({String location, bool overridePlatformDefault}) start(
      String address,
      String? base,
    ) => webStart(
      Uri.parse('$origin$address'),
      baseHref: base == null ? null : '$origin$base',
    );
    const kept = (location: '/home', overridePlatformDefault: false);

    expect(start('/web/theme?quiz=%FF', '/web/'), (
      location: '/theme?quiz=%25FF',
      overridePlatformDefault: true,
    ));
    expect(start('/a/b/course?tab=%FF#x', '/a/b/'), (
      location: '/course?tab=%25FF#x',
      overridePlatformDefault: true,
    ));
    // The base itself is the root of the app.
    expect(start('/web/?x=%FF', '/web/'), kept);
    expect(start('/web?x=%FF', '/web/'), kept);
    expect(start('/web/theme?quiz=1', '/web/'), kept);
    expect(start('/web/app/?theme&x=%FF', '/web/'), kept);
    // Not under the base, or no base known: the address as it is.
    expect(start('/theme?quiz=%FF', '/web/'), (
      location: '/theme?quiz=%25FF',
      overridePlatformDefault: true,
    ));
    expect(start('/web/theme?quiz=%FF', null), kept);
    expect(start('/theme?quiz=%FF', null), (
      location: '/theme?quiz=%25FF',
      overridePlatformDefault: true,
    ));
  });

  test('the router flag changes nothing unless it is set', () {
    final plain = buildRouter('/theme');
    addTearDown(plain.dispose);
    expect(plain.overridePlatformDefaultLocation, isFalse);
    final overriding = buildRouter('/theme', overridePlatformDefault: true);
    addTearDown(overriding.dispose);
    expect(overriding.overridePlatformDefaultLocation, isTrue);
  });

  for (final (address, path, readable) in [
    ('/theme?quiz=%FF', '/theme', '/theme?quiz=%25FF'),
    ('/course?tab=%FF', '/course', '/course?tab=%25FF'),
    ('/account?x=%FF', '/account', '/account?x=%25FF'),
  ]) {
    testWidgets('a browser start at $address: the screen opens without an '
        'error and the same path can be opened again', (tester) async {
      final router = await startInBrowser(tester, address);
      expect(tester.takeException(), isNull);
      expect(shown(router), readable);
      // What the router holds as the browser's address is readable too.
      final held = router.routeInformationProvider.value.uri;
      expect(held.toString(), readable);
      expect(() => held.queryParameters, returnsNormally);

      // The menu item of the screen one is on, and a link into it.
      router.go(path);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(shown(router), path);
      router.go('$path?quiz=1');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(shown(router), '$path?quiz=1');
      await unpumpApp(tester);
    });
  }

  // What webStart is for. If this stops failing (a later go_router), the
  // override is no longer needed.
  testWidgets('left with the browser address alone, go_router throws on '
      '/theme?quiz=%FF and on the next go() to that path', (tester) async {
    final router = await startInBrowser(
      tester,
      '/theme?quiz=%FF',
      asMain: false,
    );
    expect(tester.takeException(), isFormatException);
    expect(shown(router), '/theme?quiz=%25FF');
    expect(
      router.routeInformationProvider.value.uri.toString(),
      '/theme?quiz=%FF',
    );
    expect(() => router.go('/theme'), throwsFormatException);
    await unpumpApp(tester);
  });

  for (final (address, opens) in [
    ('/theme?quiz=1', '/theme?quiz=1'),
    ('/?theme&quiz=1', '/theme?quiz=1'),
    ('/?%FF=1&theme', '/theme'),
    ('/course?tab=map', '/course?tab=map'),
    ('/', '/home'),
  ]) {
    testWidgets('a browser start at $address still starts from the browser '
        'address ($opens)', (tester) async {
      final start = webStart(Uri.parse('$origin$address'));
      expect(start.overridePlatformDefault, isFalse);
      final router = await startInBrowser(tester, address);
      expect(router.overridePlatformDefaultLocation, isFalse);
      expect(tester.takeException(), isNull);
      expect(shown(router), opens);
      router.go(Uri.parse(opens).path);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await unpumpApp(tester);
    });
  }
}
