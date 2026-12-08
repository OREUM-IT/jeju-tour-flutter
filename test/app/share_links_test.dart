// 공유 링크 https://www.oreumit.com/app/?… — the vectors of the web's
// scripts/test-app-links.ts that apply to the app (client/lib/share-link.ts
// rootPathFor · appLinkPath · AUTH_KEYS). The app publishes no link of its own
// and binds no address, so the shareLinkFor, assetlinks.json and
// AndroidManifest vectors have no counterpart here.
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/app/locations.dart';
import 'package:jeju_tour_flutter/app/shell_state.dart';
import 'package:jeju_tour_flutter/features/theme/entry.dart';

import 'app_harness.dart';

const _site = 'https://www.oreumit.com';

String? _root(String s) => shareRoot(Uri.parse(s))?.toString();
String? _map(String s) => webLocation(Uri.parse(s));
bool _deep(String s) => isDeepStart(Uri.parse(s));

void main() {
  test('웹: /app/?… 로 들어오면 /?… 로 바꾸고, 다른 경로는 그대로', () {
    expect(_root('/app/?rules=report#x'), '/?rules=report#x');
    expect(_root('/app'), '/');
    expect(_root('/?rules=report'), isNull);
    expect(_root('/app.js'), isNull);
    expect(_root('/apple'), isNull);
    expect(isSharePath('/app'), isTrue);
    expect(isSharePath('/app/'), isTrue);
    expect(isSharePath('/'), isFalse);
    expect(isSharePath('/app.js'), isFalse);
    expect(isSharePath('/apple'), isFalse);
  });

  test('앱: 받은 공유 링크 → 앱 안 주소, 다른 주소는 받지 않는다', () {
    expect(_root('$_site/app/?rules=cards&card=x'), '/?rules=cards&card=x');
    expect(_root('$_site/app'), '/');
    expect(_root('$_site/app/?account=1&code=c#access_token=t'), '/?account=1');
    for (final url in [
      '$_site/?account=1&code=c',
      '$_site/apple',
      'com.oreumit://auth-callback?code=c',
      'not a url',
      '',
    ]) {
      expect(_root(url), isNull, reason: url);
    }
  });

  test('공유 링크에서 로그인 복귀 값은 옮기지 않는다 (AUTH_KEYS · cleanHash)', () {
    expect(_root('/app/?account=1&code=abc&error=x'), '/?account=1');
    expect(
      _root('/app/?account=1#access_token=t&refresh_token=r'),
      '/?account=1',
    );
    // An anchor of the screen stays.
    expect(_root('/app/?theme=#eco-stamps'), '/?theme=#eco-stamps');
    for (final key in [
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
    ]) {
      expect(
        _root('/app/?rules=eco&$key=v&scope=jeju'),
        '/?rules=eco&scope=jeju',
        reason: key,
      );
      expect(_root('/app/?$key'), '/', reason: key);
    }
    // Keys that only look alike stay, values are not touched.
    expect(
      _root('/app/?community=code&codex=1&card=a%20b'),
      '/?community=code&codex=1&card=a%20b',
    );
    for (final hash in ['error=x', 'code=c', 'a=1&refresh_token=r']) {
      expect(_root('/app/?rules=eco#$hash'), '/?rules=eco', reason: hash);
    }
  });

  test('a shared link opens the screen of the same /?… address', () {
    expect(_map('/app'), '/home');
    expect(_map('/app/'), '/home');
    expect(_map('/app/?info=exchange'), '/home/info/exchange');
    expect(_map('/app/?account=1&code=abc'), '/account');
    expect(_map('/app/?community'), '/community');
    expect(_map('/app/?community=123'), '/community/123');
    expect(_map('/app/?bike'), '/theme/bike?from=home');
    expect(_map('/app/?theme'), '/theme');
    expect(_map('/app/?theme&quiz=1'), '/theme?quiz=1');
    expect(_map('/app/?rules=eco#eco-stamps'), '/rules?tab=eco#eco-stamps');
    expect(
      _map('/app/?rules=report&scope=jeju'),
      '/rules?tab=report&scope=jeju',
    );
    expect(_map('$_site/app/?rules=cards&card=x'), '/rules?tab=cards&card=x');
    expect(_map('$_site/app/?community=123'), '/community/123');
    // An auth-return fragment is not taken for the screen's anchor.
    expect(_map('/app/?rules=eco#access_token=t'), '/rules?tab=eco');
    // Only /app and /app/… are the share path.
    expect(_map('/apple?theme'), '/home');
    expect(_map('/app.js?theme'), '/home');
  });

  test('a shared link to a screen is a deep start', () {
    expect(_deep('/app'), isFalse);
    expect(_deep('/app/'), isFalse);
    expect(_deep('/app/?code=abc'), isFalse);
    expect(_deep('/app/?info=weather'), isTrue);
    expect(_deep('/app/?info=x'), isFalse);
    expect(_deep('/app/?account=1'), isTrue);
    expect(_deep('/app/?community=123'), isTrue);
    expect(_deep('/app/?bike'), isTrue);
    expect(_deep('/app/?theme'), isTrue);
    expect(_deep('$_site/app/?rules=eco'), isTrue);
    expect(_deep('/apple?theme'), isFalse);
  });

  test('the web address of a screen, moved under /app/, maps back', () {
    for (final location in [
      '/home',
      '/home/info/tour',
      '/theme',
      '/theme?quiz=1',
      '/theme/bike?from=home',
      '/community',
      '/community/9',
      '/account',
      '/rules?tab=eco#eco-stamps',
      '/rules?tab=report&scope=jeju&zone=e',
    ]) {
      final shared = webAddressOf(Uri.parse(location)).replace(path: sharePath);
      expect(shared.toString(), startsWith('$_site/app/'), reason: location);
      expect(webLocation(shared), location, reason: location);
    }
  });

  // The web reads an address with URLSearchParams, which cannot fail; a
  // percent-escape cut off by a messenger must not stop the app either.
  test('a broken percent-escape in a shared link hides only its own pair', () {
    expect(_map('/app/?%FF=1&theme'), '/theme');
    expect(_deep('/app/?%FF=1&theme'), isTrue);
    expect(_map('/app/?theme&x=%E0%A4'), '/theme');
    expect(_deep('/app/?theme&x=%E0%A4'), isTrue);
    expect(_map('$_site/app/?x=%E0%A4&community=123'), '/community/123');
    // Nothing else in it: the home screen, with the intro.
    expect(_map('/app/?%FF=1'), '/home');
    expect(_deep('/app/?%FF=1'), isFalse);
    // The auth-return values still go, the unreadable pair stays as written.
    expect(_root('/app/?x=%E0%A4&code=c&rules=eco'), '/?x=%E0%A4&rules=eco');
    expect(_root('/app/?%FF=1&c%6Fde=c&theme'), '/?%FF=1&theme');
    expect(_map('/app/?x=%E0%A4&code=c&rules=eco'), '/rules?tab=eco');
  });

  testWidgets('the router opens a shared link with a broken percent-escape '
      'on its screen', (tester) async {
    ShellState.resetForTest(deep: true);
    await pumpApp(tester, width: 1280, location: '/app/?%FF=1&theme&quiz=1');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final theme = tester.widget<ThemeEntry>(find.byType(ThemeEntry));
    expect(theme.openQuiz, isTrue);
    await unpumpApp(tester);
  });

  testWidgets('the router opens a shared link on its screen', (tester) async {
    ShellState.resetForTest(deep: true);
    await pumpApp(tester, width: 1280, location: '/app/?theme&quiz=1');
    await tester.pumpAndSettle();
    final theme = tester.widget<ThemeEntry>(find.byType(ThemeEntry));
    expect(theme.openQuiz, isTrue);
    await unpumpApp(tester);
  });
}
