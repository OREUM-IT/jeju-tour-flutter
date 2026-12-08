// 간편 로그인 buttons (client/features/auth/SocialAuth.tsx render, web
// commits 6c102c0 · 461c945): the places do not wait for the answers.
// Google · 카카오 can be pressed from the start; 네이버 · LINE are shown but
// not pressable until an answer says they are on, and go away when both
// answers say they are off. '준비 중' is only for Google · 카카오 after a
// settings answer.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/features/account/entry.dart';
import 'package:jeju_tour_flutter/ui/pressable.dart';

import 'wp9_harness.dart';

/// A backend whose Supabase settings and /api/config answers wait until the
/// test lets them through.
class Gated extends MockBackend {
  Gated({Object? settings, Object? config, this.settingsStatus = 200})
    : super([
        (r) => r.url.path.endsWith('/auth/v1/settings')
            ? jsonResponse(
                settings ??
                    {
                      'external': {'google': true, 'kakao': true},
                    },
                settingsStatus,
              )
            : null,
        (r) => r.path == '/config' ? ok(config ?? {}) : null,
      ]);

  final int settingsStatus;
  final settingsGate = Completer<void>();
  final configGate = Completer<void>();

  /// The two reads as they were sent (before their gates).
  final asked = <String>[];

  @override
  MockClient client() {
    final inner = super.client();
    return MockClient((request) async {
      if (request.url.path.endsWith('/auth/v1/settings')) {
        asked.add('settings');
        await settingsGate.future;
      }
      if (request.url.path == '/api/config') {
        asked.add('config');
        await configGate.future;
      }
      final copy = http.Request(request.method, request.url)
        ..headers.addAll(request.headers)
        ..bodyBytes = request.bodyBytes;
      return http.Response.fromStream(await inner.send(copy));
    });
  }
}

Finder social(String id) => find.byKey(ValueKey('social-$id'));

/// Whether the brand button can be pressed.
bool pressable(WidgetTester tester, String id) =>
    tester
        .widget<Pressable>(
          find.descendant(of: social(id), matching: find.byType(Pressable)),
        )
        .onTap !=
    null;

void main() {
  testWidgets('before any answer: Google · 카카오 can be pressed, 네이버 · '
      'LINE hold their places; each answer is used as it arrives', (
    tester,
  ) async {
    final b = Gated(
      config: {
        'naverLogin': true,
        'lineProviders': ['custom:line', 'custom:line-tw'],
      },
    );
    await pumpWp9(tester, const AccountEntry(), backend: b);
    await settle(tester);
    // Both were asked without waiting for each other.
    expect(b.asked, unorderedEquals(['settings', 'config']));
    for (final id in ['google', 'kakao', 'custom:naver', 'line']) {
      expect(social(id), findsOneWidget, reason: id);
    }
    expect(pressable(tester, 'google'), isTrue);
    expect(pressable(tester, 'kakao'), isTrue);
    expect(pressable(tester, 'custom:naver'), isFalse);
    expect(pressable(tester, 'line'), isFalse);
    expect(find.text('준비 중'), findsNothing);
    expect(find.text('로그인 옵션 다시 불러오기'), findsNothing);
    expectClean(tester);

    // /api/config alone turns 네이버 · LINE on.
    b.configGate.complete();
    await settle(tester);
    expect(pressable(tester, 'custom:naver'), isTrue);
    expect(pressable(tester, 'line'), isTrue);
    expect(find.text('준비 중'), findsNothing);

    b.settingsGate.complete();
    await settle(tester);
    for (final id in ['google', 'kakao', 'custom:naver', 'line']) {
      expect(pressable(tester, id), isTrue, reason: id);
    }
    // Two LINE regions are on: the button opens the region sheet.
    await tapIn(tester, social('line'));
    await settle(tester);
    expect(find.text('LINE 계정을 만든 지역을 고르세요'), findsOneWidget);
    expect(find.byKey(const ValueKey('line-jp')), findsOneWidget);
    expect(find.byKey(const ValueKey('line-tw')), findsOneWidget);
    expect(find.byKey(const ValueKey('line-th')), findsNothing);
    expectClean(tester);
  });

  testWidgets('config says off: the 네이버 · LINE places stay until Supabase '
      'has answered too, then go away', (tester) async {
    final b = Gated(config: {'naverLogin': false, 'lineLogin': false});
    b.configGate.complete();
    await pumpWp9(tester, const AccountEntry(), backend: b);
    await settle(tester);
    expect(social('custom:naver'), findsOneWidget);
    expect(social('line'), findsOneWidget);
    expect(pressable(tester, 'custom:naver'), isFalse);
    expect(pressable(tester, 'line'), isFalse);

    b.settingsGate.complete();
    await settle(tester);
    expect(social('custom:naver'), findsNothing);
    expect(social('line'), findsNothing);
    expect(pressable(tester, 'google'), isTrue);
    expect(pressable(tester, 'kakao'), isTrue);
    expectClean(tester);
  });

  testWidgets('config pending after the settings answer: 준비 중 only on the '
      'Google · 카카오 button that is off; 네이버 · LINE keep waiting', (
    tester,
  ) async {
    final b = Gated(
      settings: {
        'external': {'google': true, 'kakao': false},
      },
    );
    b.settingsGate.complete();
    await pumpWp9(tester, const AccountEntry(), backend: b);
    await settle(tester);
    expect(pressable(tester, 'google'), isTrue);
    expect(pressable(tester, 'kakao'), isFalse);
    expect(find.text('준비 중'), findsOneWidget);
    expect(
      find.descendant(of: social('kakao'), matching: find.text('준비 중')),
      findsOneWidget,
    );
    expect(social('custom:naver'), findsOneWidget);
    expect(pressable(tester, 'custom:naver'), isFalse);
    expect(social('line'), findsOneWidget);
    expect(pressable(tester, 'line'), isFalse);

    b.configGate.complete();
    await settle(tester);
    expect(social('custom:naver'), findsNothing);
    expect(social('line'), findsNothing);
    expect(find.text('준비 중'), findsOneWidget);
    expectClean(tester);
  });

  testWidgets('settings failed: Google · 카카오 are off without 준비 중, the '
      'retry link shows, and 네이버 from /api/config still works', (tester) async {
    final b = Gated(settingsStatus: 500, config: {'naverLogin': true});
    b.settingsGate.complete();
    b.configGate.complete();
    await pumpWp9(tester, const AccountEntry(), backend: b);
    await settle(tester);
    expect(pressable(tester, 'google'), isFalse);
    expect(pressable(tester, 'kakao'), isFalse);
    expect(find.text('준비 중'), findsNothing);
    expect(find.text('로그인 옵션 다시 불러오기'), findsOneWidget);
    expect(pressable(tester, 'custom:naver'), isTrue);
    expect(social('line'), findsNothing);
    expectClean(tester);

    // 로그인 옵션 다시 불러오기 asks Supabase again.
    await tapIn(tester, find.text('로그인 옵션 다시 불러오기'));
    await settle(tester);
    expect(
      b.requests.where((r) => r.url.path.endsWith('/auth/v1/settings')),
      hasLength(2),
    );
  });

  testWidgets('linking view (signed in): the same rule, with the 연결 labels', (
    tester,
  ) async {
    final b = Gated(config: {'naverLogin': true});
    await pumpWp9(
      tester,
      const AccountEntry(),
      backend: b,
      auth: FakeAuth(user: 'member-1'),
    );
    await settle(tester, 20);
    expect(find.text('Google 계정 연결'), findsOneWidget);
    expect(find.text('네이버 계정 연결'), findsOneWidget);
    expect(find.text('LINE 계정 연결'), findsOneWidget);
    expect(pressable(tester, 'google'), isTrue);
    expect(pressable(tester, 'custom:naver'), isFalse);
    b.configGate.complete();
    b.settingsGate.complete();
    await settle(tester);
    expect(pressable(tester, 'custom:naver'), isTrue);
    expect(social('line'), findsNothing);
    expectClean(tester);
  });
}
