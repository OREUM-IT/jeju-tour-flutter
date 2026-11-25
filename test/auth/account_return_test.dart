import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/auth/account_return.dart';
import 'package:jeju_tour_flutter/auth/social_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('remember / read / take with the four internal targets', () {
    var now = DateTime(2026, 11, 25, 10);
    final store = AccountReturnStore(prefs, clock: () => now);
    expect(store.read(), isNull);
    for (final t in AccountReturn.values) {
      store.remember(t);
      expect(store.read(), t);
    }
    expect(AccountReturn.values.map((t) => t.id), [
      'course-save',
      'saved',
      'theme-create',
      'eco-stamps',
    ]);
    store.remember(AccountReturn.courseSave);
    final saved = jsonDecode(prefs.getString('oreum-account-return')!) as Map;
    expect(saved['target'], 'course-save');
    expect(saved['at'], now.millisecondsSinceEpoch);
    expect(store.take(), AccountReturn.courseSave);
    expect(store.read(), isNull);
    expect(prefs.containsKey('oreum-account-return'), isFalse);
  });

  test(
    'expires after 30 minutes; future, unknown or broken values are ignored',
    () async {
      var now = DateTime(2026, 11, 25, 10);
      final store = AccountReturnStore(prefs, clock: () => now);
      store.remember(AccountReturn.saved);
      now = now.add(const Duration(minutes: 29, seconds: 59));
      expect(store.read(), AccountReturn.saved);
      now = now.add(const Duration(seconds: 1));
      expect(store.read(), isNull);
      now = DateTime(2026, 11, 25, 9);
      expect(store.read(), isNull, reason: 'stored in the future');
      await prefs.setString(
        'oreum-account-return',
        jsonEncode({'target': '/evil', 'at': now.millisecondsSinceEpoch}),
      );
      expect(store.read(), isNull);
      await prefs.setString('oreum-account-return', '{broken');
      expect(store.read(), isNull);
    },
  );

  test('social attempts persist with the same 30-minute rule', () {
    final now = DateTime(2026, 11, 25, 10);
    final a = SocialAttempt(
      provider: SocialProvider.naver,
      owner: null,
      startedAt: now.millisecondsSinceEpoch,
    );
    final back = SocialAttempt.decode(a.encode(), now: now);
    expect(back?.provider, SocialProvider.naver);
    expect(back?.owner, isNull);
    expect(
      SocialAttempt.decode(
        a.encode(),
        now: now.add(const Duration(minutes: 30)),
      ),
      isNull,
    );
    expect(
      SocialAttempt.decode(
        jsonEncode({'provider': 'facebook', 'owner': null, 'startedAt': 1}),
        now: now,
      ),
      isNull,
    );
    expect(
      SocialAttempt.decode(
        jsonEncode({
          'provider': 'kakao',
          'owner': 5,
          'startedAt': now.millisecondsSinceEpoch,
        }),
        now: now,
      ),
      isNull,
    );
  });
}
