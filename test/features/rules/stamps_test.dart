// 에코 스탬프 — device copy (oreum-eco-stamps), account CRUD with optimistic
// toggles, explicit import (device copy cleared only after a successful POST)
// and the error-code → sentence mapping. Mirrors the web's rules.spec.ts
// stamp scenario against a fake /api/member/eco-stamps.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jeju_tour_flutter/app/menus.dart';
import 'package:jeju_tour_flutter/core/api/api_client.dart';
import 'package:jeju_tour_flutter/features/rules/data/place_links.g.dart';
import 'package:jeju_tour_flutter/features/rules/data/regulation_data.g.dart';
import 'package:jeju_tour_flutter/features/rules/engine/eco_stamps.dart';
import 'package:jeju_tour_flutter/features/rules/engine/stamps_api.dart';
import 'package:jeju_tour_flutter/features/rules/ui/rules_page.dart';
import 'package:jeju_tour_flutter/features/rules/ui/stamps_controller.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

class FakeServer {
  final account = <String, String>{'practice:T2': '2026-11-01'};
  final sent = <String>[];
  bool failNext = false;
  int status = 200;
  String? code;

  Future<http.Response> handle(http.Request req) async {
    final p = Uri.decodeComponent(
      req.url.path.replaceFirst('/api/member/eco-stamps', ''),
    );
    sent.add('${req.method} $p');
    expect(req.headers['Authorization'], 'Bearer test-token');
    http.Response fail(int s, String c) => http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'success': false,
          'code': c,
          'message': '서버 저장소에 연결하지 못했습니다.',
        }),
      ),
      s,
      headers: {'content-type': 'application/json'},
    );
    if (failNext && req.method != 'GET') {
      failNext = false;
      return fail(status, code ?? 'stamps_unavailable');
    }
    if (req.method == 'GET' && p == '/') return okJson({'stamps': account});
    if (req.method == 'POST' && p == '/import') {
      final body = (jsonDecode(req.body) as Map)['stamps'] as Map;
      var added = 0;
      body.forEach((k, d) {
        if (!account.containsKey(k)) {
          account['$k'] = '$d';
          added++;
        }
      });
      return okJson({
        'stamps': account,
        'added': added,
        'skipped': 0,
        'limited': 0,
      });
    }
    if (req.method == 'PUT') {
      final key = p.substring(1);
      account.putIfAbsent(
        key,
        () => (jsonDecode(req.body) as Map)['date'] as String,
      );
      return okJson({'key': key, 'date': account[key]});
    }
    if (req.method == 'DELETE' && p == '/') {
      final n = account.length;
      account.clear();
      return okJson({'removed': n});
    }
    if (req.method == 'DELETE') {
      account.remove(p.substring(1));
      return okJson({'key': p.substring(1)});
    }
    return http.Response('', 404);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const today = '2026-11-25';

  Future<SharedPreferences> prefsWith([
    Map<String, Object> v = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(v);
    return SharedPreferences.getInstance();
  }

  test(
    'signed out: toggles persist in oreum-eco-stamps (removed when empty)',
    () async {
      final prefs = await prefsWith();
      final c = StampsController(
        device: DeviceStamps(prefs),
        api: null,
        today: today,
      );
      await c.setUser(null, authLoading: false);
      expect(c.ready, isTrue);
      await c.toggle('practice:T1');
      expect(jsonDecode(prefs.getString(stampStorageKey)!), {
        'practice:T1': today,
      });
      await c.toggle('item:oreum-reopened-walk');
      expect((jsonDecode(prefs.getString(stampStorageKey)!) as Map).length, 2);
      await c.toggle('practice:T1');
      await c.toggle('item:oreum-reopened-walk');
      expect(prefs.containsKey(stampStorageKey), isFalse);
      // A broken stored value is ignored, not thrown.
      await prefs.setString(stampStorageKey, '{nope');
      await c.setUser(null, authLoading: false, force: true);
      expect(c.book, isEmpty);
    },
  );

  test(
    'signed in: account book, optimistic PUT keeps the server date, rollback on failure',
    () async {
      final prefs = await prefsWith({
        stampStorageKey: jsonEncode({'practice:T1': '2026-11-20'}),
      });
      final server = FakeServer();
      final api = StampsApi(
        fakeApi((r) => server.handle(r)),
        (owner) async => {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer test-token',
        },
      );
      final c = StampsController(
        device: DeviceStamps(prefs),
        api: api,
        today: today,
      );
      await c.setUser('user-1', authLoading: false);
      expect(c.book, {'practice:T2': '2026-11-01'});
      expect(c.deviceCount, 1, reason: '「계정으로 옮기기」 offered');
      // The device copy is not touched by toggles while signed in.
      await c.toggle('practice:T3');
      expect(c.book['practice:T3'], today);
      expect(server.sent.last, 'PUT /practice:T3');
      // Failure rolls back and maps to the dictionary sentence.
      server.failNext = true;
      server.status = 503;
      await c.toggle('practice:T4');
      expect(c.book.containsKey('practice:T4'), isFalse);
      expect(c.error?.key, '스탬프를 계정에 저장하지 못했어요. 잠시 후 다시 시도해 주세요.');
      expect(jsonDecode(prefs.getString(stampStorageKey)!), {
        'practice:T1': '2026-11-20',
      });
    },
  );

  test('import clears the device copy only after a successful POST', () async {
    final prefs = await prefsWith({
      stampStorageKey: jsonEncode({'practice:T1': '2026-11-20'}),
    });
    final server = FakeServer();
    final api = StampsApi(
      fakeApi((r) => server.handle(r)),
      (owner) async => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer test-token',
      },
    );
    final c = StampsController(
      device: DeviceStamps(prefs),
      api: api,
      today: today,
    );
    await c.setUser('user-1', authLoading: false);
    // First attempt fails → the device copy stays.
    server.failNext = true;
    server.status = 503;
    await c.importDevice();
    expect(prefs.getString(stampStorageKey), isNotNull);
    expect(c.deviceCount, 1);
    expect(c.error, isNotNull);
    // Second attempt succeeds → account book replaced, device copy removed.
    await c.importDevice();
    expect(server.sent.where((s) => s == 'POST /import').length, 2);
    expect(c.book, {'practice:T2': '2026-11-01', 'practice:T1': '2026-11-20'});
    expect(prefs.containsKey(stampStorageKey), isFalse);
    expect(c.deviceCount, 0);
    expect(c.error, isNull);
  });

  test(
    'stamp_quota and 401 map to their sentences; never the raw server text',
    () async {
      final quota = stampErrorKey(
        ApiException('x', status: 409, code: 'stamp_quota'),
      );
      expect(quota.key, '스탬프는 {n}개까지 모을 수 있어요.');
      expect(quota.vars, {'n': 200});
      final i18n = i18nFor(AppLocale.ko);
      expect(i18n.t(quota.key, quota.vars), '스탬프는 200개까지 모을 수 있어요.');
      expect(
        stampErrorKey(ApiException('x', status: 401)).key,
        '로그인이 끝났어요. 다시 로그인해 주세요.',
      );
      expect(
        stampErrorKey(ApiException(ApiClient.signInMessage)).key,
        '로그인이 끝났어요. 다시 로그인해 주세요.',
      );
      expect(
        stampErrorKey(StateError('boom')).key,
        '스탬프를 계정에 저장하지 못했어요. 잠시 후 다시 시도해 주세요.',
      );
      final en = dictionary(AppLocale.en);
      for (final k in [
        '스탬프는 {n}개까지 모을 수 있어요.',
        '로그인이 끝났어요. 다시 로그인해 주세요.',
        '스탬프를 계정에 저장하지 못했어요. 잠시 후 다시 시도해 주세요.',
        '스탬프는 {n}개까지 모을 수 있어 일부는 옮기지 못했어요.',
      ]) {
        expect(en.containsKey(k), isTrue, reason: k);
      }
    },
  );

  test('quota on PUT shows the quota sentence', () async {
    final prefs = await prefsWith();
    final server = FakeServer()
      ..failNext = true
      ..status = 409
      ..code = 'stamp_quota';
    final api = StampsApi(
      fakeApi((r) => server.handle(r)),
      (owner) async => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer test-token',
      },
    );
    final c = StampsController(
      device: DeviceStamps(prefs),
      api: api,
      today: today,
    );
    await c.setUser('user-1', authLoading: false);
    await c.toggle('practice:T1');
    expect(c.error?.key, '스탬프는 {n}개까지 모을 수 있어요.');
    expect(c.book.containsKey('practice:T1'), isFalse);
  });

  test('a response for a previous user is ignored', () async {
    final prefs = await prefsWith();
    final server = FakeServer();
    final api = StampsApi(
      fakeApi((r) => server.handle(r)),
      (owner) async => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer test-token',
      },
    );
    final c = StampsController(
      device: DeviceStamps(prefs),
      api: api,
      today: today,
    );
    final first = c.setUser('user-1', authLoading: false);
    await c.setUser(null, authLoading: false);
    await first;
    expect(c.owner, isNull);
    expect(
      c.book,
      isEmpty,
      reason: 'user-1 book must not land on the signed-out screen',
    );
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets(
      'stamp button toggles and saves on the device (${width.toInt()} px)',
      (tester) async {
        final prefs = await pumpRules(
          tester,
          const RulesPage(query: RulesQuery(tab: 'eco'), updateAddress: false),
          width: width,
        );
        final button = find.byKey(const ValueKey('eco-stamp-T1'));
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
        await tester.pump();
        expect((jsonDecode(prefs.getString(stampStorageKey)!) as Map).keys, [
          'practice:T1',
        ]);
        expect(find.byKey(const ValueKey('eco-stamps-clear')), findsOneWidget);
        expect(find.byKey(const ValueKey('cycle-nature-lit')), findsOneWidget);
        // Clear all asks first.
        await tester.ensureVisible(
          find.byKey(const ValueKey('eco-stamps-clear')),
        );
        await tester.tap(find.byKey(const ValueKey('eco-stamps-clear')));
        await tester.pumpAndSettle();
        expect(find.text('스탬프를 모두 지울까요?'), findsOneWidget);
        await tester.tap(find.text('확인'));
        await tester.pumpAndSettle();
        expect(prefs.containsKey(stampStorageKey), isFalse);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('assets/rules copies equal the embedded snapshot', () {
    final asset = jsonDecode(
      File('assets/rules/regulation-data.json').readAsStringSync(),
    );
    final links = jsonDecode(
      File('assets/rules/place-links.json').readAsStringSync(),
    );
    expect(asset, jsonDecode(regulationDataJson));
    expect(links, jsonDecode(placeLinksJson));
    expect(
      (asset as Map)['source']['commit'],
      '736e8a5db1756aaccb0b09b9c64f5bcfab0107dd',
    );
    expect(
      (links as Map)['source']['commit'],
      '736e8a5db1756aaccb0b09b9c64f5bcfab0107dd',
    );
  });
}
