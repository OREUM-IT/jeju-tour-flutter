// 로그인 수단이 켜져 있는지 (client/features/auth/SocialAuth.tsx on() /
// waiting(), web commits 6c102c0 · 461c945): Supabase /auth/v1/settings
// (Google · 카카오) and the server's /api/config (네이버 · LINE) are asked at
// the same time and each answer is used when it arrives. Google · 카카오 can
// be pressed until a settings answer says otherwise (or the call fails);
// 네이버 · LINE only after an answer that they are on.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jeju_tour_flutter/auth/auth_controller.dart';
import 'package:jeju_tour_flutter/auth/social_auth.dart';
import 'package:jeju_tour_flutter/auth/social_auth_service.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/data/config_repository.dart';
import 'package:jeju_tour_flutter/models/meta.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'social_auth_test.dart' show FakeBackend, api, json;

const google = SocialProvider.google;
const kakao = SocialProvider.kakao;
const naver = SocialProvider.naver;
const line = SocialProvider.line;
const lineTw = SocialProvider.lineTw;
const lineTh = SocialProvider.lineTh;
const lines = [line, lineTw, lineTh];

AppConfig cfg(Map<String, Object?> raw) => AppConfig.fromJson(raw);

void main() {
  group('rule', () {
    const start = SocialSwitches();

    test('no answer yet: Google · 카카오 on, 네이버 · LINE waiting', () {
      expect(start.on(google), isTrue);
      expect(start.on(kakao), isTrue);
      for (final p in [naver, ...lines]) {
        expect(start.on(p), isFalse, reason: p.id);
        expect(start.waiting(p), isTrue, reason: p.id);
      }
      // '준비 중' needs a settings answer.
      expect(start.notReady(google), isFalse);
      expect(start.notReady(kakao), isFalse);
    });

    test('settings pending, config answered: /api/config alone turns '
        '네이버 · LINE on', () {
      final s = start.withConfig(
        cfg({
          'naverLogin': true,
          'lineProviders': ['custom:line', 'custom:line-th'],
        }),
      );
      expect(s.on(google), isTrue, reason: 'still no settings answer');
      expect(s.on(kakao), isTrue);
      expect(s.on(naver), isTrue);
      expect(s.on(line), isTrue);
      expect(s.on(lineTh), isTrue);
      expect(s.on(lineTw), isFalse);
      // Not listed by the server, but Supabase may still list it.
      expect(s.waiting(lineTw), isTrue);
      expect(s.waiting(naver), isFalse);
    });

    test('settings pending, config says off: the places still wait for '
        'the settings answer', () {
      final s = start.withConfig(cfg({'naverLogin': false}));
      expect(s.on(naver), isFalse);
      expect(s.waiting(naver), isTrue);
      expect(lines.every(s.waiting), isTrue);
      final failed = start.withConfig(null);
      expect(failed.waiting(naver), isTrue);
    });

    test('config pending, settings answered: Google · 카카오 follow the '
        'answer, 네이버 · LINE wait for /api/config', () {
      final s = start.withSettings({
        'external': {'google': true, 'kakao': false, 'custom:line-tw': true},
      });
      expect(s.on(google), isTrue);
      expect(s.on(kakao), isFalse);
      expect(s.notReady(kakao), isTrue);
      expect(s.notReady(google), isFalse);
      expect(s.on(lineTw), isTrue, reason: 'listed by Supabase');
      expect(s.waiting(lineTw), isFalse);
      expect(s.on(naver), isFalse);
      expect(s.waiting(naver), isTrue);
      expect(s.waiting(line), isTrue);
      expect(s.notReady(naver), isFalse, reason: 'never 준비 중 for 네이버');
    });

    test('both answered "off": nothing custom is on or waiting', () {
      final s = start
          .withSettings({
            'external': {'google': true, 'kakao': true},
          })
          .withConfig(cfg({'naverLogin': false, 'lineLogin': false}));
      for (final p in [naver, ...lines]) {
        expect(s.on(p), isFalse, reason: p.id);
        expect(s.waiting(p), isFalse, reason: p.id);
      }
      // The same when /api/config could not be read.
      final unread = start.withSettings({'external': {}}).withConfig(null);
      expect(unread.waiting(naver), isFalse);
      expect(unread.on(google), isFalse);
      expect(unread.notReady(google), isTrue);
    });

    test('settings failed: Google · 카카오 off without 준비 중; 네이버 · '
        'LINE follow /api/config alone', () {
      final failed = start.withSettingsError();
      expect(failed.on(google), isFalse);
      expect(failed.on(kakao), isFalse);
      expect(failed.notReady(google), isFalse);
      expect(failed.notReady(kakao), isFalse);
      expect(failed.waiting(naver), isTrue, reason: 'config still pending');
      final on = failed.withConfig(
        cfg({'naverLogin': true, 'lineLogin': true}),
      );
      expect(on.on(naver), isTrue);
      expect(on.on(line), isTrue, reason: 'lineLogin without lineProviders');
      expect(on.on(lineTw), isFalse);
      expect(on.waiting(lineTw), isFalse);
      final off = failed.withConfig(cfg({}));
      expect([naver, ...lines].any(off.on), isFalse);
      expect([naver, ...lines].any(off.waiting), isFalse);
    });

    test('lineLogin is the old single switch: ignored once the server '
        'lists lineProviders', () {
      final s = start.withConfig(
        cfg({
          'lineLogin': true,
          'lineProviders': ['custom:line-tw'],
        }),
      );
      expect(s.on(line), isFalse);
      expect(s.on(lineTw), isTrue);
      final empty = start.withConfig(
        cfg({'lineLogin': true, 'lineProviders': <String>[]}),
      );
      expect(empty.on(line), isFalse);
    });

    test('a settings body without a usable `external` counts as all off', () {
      for (final body in [
        null,
        'x',
        <Object?>[],
        {'external': 3},
      ]) {
        final s = start.withSettings(body);
        expect(s.external, isEmpty);
        expect(s.on(google), isFalse);
        expect(s.notReady(google), isTrue);
      }
    });
  });

  group('service', () {
    late SharedPreferences prefs;
    late Completer<http.Response> settings;
    late Completer<http.Response> config;
    late List<String> asked;
    late List<Uri> opened;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      settings = Completer();
      config = Completer();
      asked = [];
      opened = [];
    });

    SocialAuthService service() => SocialAuthService(
      auth: AuthController(null),
      prefs: prefs,
      backend: FakeBackend()..user = null,
      client: MockClient((req) {
        expect(req.url.toString(), '${ApiConfig.supabaseUrl}/auth/v1/settings');
        asked.add('settings');
        return settings.future;
      }),
      config: ConfigRepository(
        api((req) {
          expect(req.url.path, '/api/config');
          asked.add('config');
          return config.future;
        }),
      ),
      open: (url, p) async {
        opened.add(url);
        return true;
      },
    );

    http.Response configBody(Map<String, Object?> data) =>
        json({'success': true, 'data': data});

    /// Lets the pending answers reach the service.
    Future<void> flush() => Future<void>.delayed(Duration.zero);

    test('both sources are asked at once; the config answer does not wait '
        'for Supabase', () async {
      final s = service();
      var notified = 0;
      s.addListener(() => notified++);
      final done = s.loadProviders();
      await flush();
      expect(asked, unorderedEquals(['settings', 'config']));
      expect(s.on(google), isTrue);
      expect(s.waiting(naver), isTrue);

      config.complete(
        configBody({
          'naverLogin': true,
          'lineProviders': ['custom:line'],
        }),
      );
      await flush();
      expect(s.on(naver), isTrue, reason: 'settings still pending');
      expect(s.on(line), isTrue);
      expect(s.switches.external, isNull);
      expect(s.settingsError, isFalse);
      final before = notified;

      settings.complete(
        json({
          'external': {'google': true, 'kakao': false},
        }),
      );
      await done;
      expect(notified, greaterThan(before));
      expect(s.providers, {
        google: true,
        kakao: false,
        naver: true,
        line: true,
        lineTw: false,
        lineTh: false,
      });
      expect(s.switches.notReady(kakao), isTrue);
    });

    test('settings pending: Google starts at once, 네이버 does not', () async {
      final s = service();
      unawaited(s.loadProviders());
      await flush();
      await s.start(naver);
      expect(opened, isEmpty);
      expect(s.busy, isNull);
      await s.start(google);
      expect(opened.single.toString(), 'https://auth.example/login');
      expect(s.readAttempt()?.provider, google);
      settings.complete(json({'external': {}}));
      config.complete(configBody({}));
    });

    test('settings failed: Google · 카카오 are refused, 네이버 from '
        '/api/config still starts; a retry starts over', () async {
      final s = service();
      final first = s.loadProviders();
      settings.complete(http.Response('nope', 500));
      config.complete(configBody({'naverLogin': true}));
      await first;
      expect(s.settingsError, isTrue);
      expect(s.on(google), isFalse);
      expect(s.on(kakao), isFalse);
      expect(s.on(naver), isTrue);
      await s.start(google);
      expect(opened, isEmpty);
      await s.start(naver);
      expect(opened, hasLength(1));

      // 로그인 옵션 다시 불러오기: back to "no answer yet"; Supabase is asked
      // again (the config answer is kept by ConfigRepository for the session).
      settings = Completer();
      asked.clear();
      final second = s.loadProviders();
      expect(s.settingsError, isFalse);
      expect(s.on(google), isTrue);
      expect(s.on(naver), isFalse, reason: 'the config answer is asked again');
      expect(s.waiting(naver), isTrue);
      settings.complete(
        json({
          'external': {'google': true, 'kakao': true},
        }),
      );
      await second;
      expect(asked, contains('settings'));
      expect(s.settingsError, isFalse);
      expect(s.on(google), isTrue);
      expect(s.on(naver), isTrue);
    });

    test('config pending: 네이버 · LINE wait; an unreadable /api/config '
        'clears the places once Supabase has answered', () async {
      final s = service();
      final done = s.loadProviders();
      settings.complete(
        json({
          'external': {'google': true, 'kakao': true},
        }),
      );
      await flush();
      expect(s.switches.external, isNotNull);
      expect(s.waiting(naver), isTrue);
      expect(lines.every(s.waiting), isTrue);
      await s.start(naver);
      expect(opened, isEmpty);

      config.complete(json({'success': false, 'message': '요청 실패'}, 500));
      await done;
      expect(s.switches.configAnswered, isTrue);
      expect(s.switches.config, isNull);
      expect([naver, ...lines].any(s.on), isFalse);
      expect([naver, ...lines].any(s.waiting), isFalse);
      expect(s.settingsError, isFalse, reason: 'only the settings call counts');
    });

    test('config says off: no 네이버 · LINE after both answers', () async {
      final s = service();
      final done = s.loadProviders();
      config.complete(configBody({'naverLogin': false, 'lineLogin': false}));
      await flush();
      expect(s.waiting(naver), isTrue, reason: 'Supabase may still list it');
      settings.complete(
        json({
          'external': {'google': true, 'kakao': true, 'custom:naver': false},
        }),
      );
      await done;
      expect(s.on(naver), isFalse);
      expect(s.waiting(naver), isFalse);
      expect(lines.any((p) => s.on(p) || s.waiting(p)), isFalse);
      await s.start(naver);
      expect(opened, isEmpty);
    });

    test('an answer to an earlier load is ignored after a reload', () async {
      final s = service();
      final stale = settings;
      final first = s.loadProviders();
      await flush();
      settings = Completer();
      final second = s.loadProviders();
      await flush();
      stale.complete(http.Response('nope', 500));
      await flush();
      expect(s.settingsError, isFalse, reason: 'the old failure is not ours');
      expect(s.on(google), isTrue);
      settings.complete(
        json({
          'external': {'google': false, 'kakao': true},
        }),
      );
      config.complete(configBody({}));
      await Future.wait([first, second]);
      expect(s.on(google), isFalse);
      expect(s.on(kakao), isTrue);
      expect(s.settingsError, isFalse);
    });

    test('without a config source the custom providers follow Supabase '
        'alone', () async {
      final s = SocialAuthService(
        auth: AuthController(null),
        prefs: prefs,
        backend: FakeBackend(),
        client: MockClient(
          (_) async => json({
            'external': {'google': true, 'custom:naver': true},
          }),
        ),
      );
      await s.loadProviders();
      expect(s.on(naver), isTrue);
      expect(s.on(kakao), isFalse);
      expect(s.waiting(line), isFalse);
    });
  });
}
