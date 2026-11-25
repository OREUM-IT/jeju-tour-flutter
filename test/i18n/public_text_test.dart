import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/i18n/public_text.dart';

/// Vectors produced by running the web's client/i18n/public-text.ts in Node
/// with a recording t() that prefixes 'T:' to keys starting with '제주'.
void main() {
  final vectors =
      (jsonDecode(
                File(
                  'test/i18n/fixtures/gold-public-text.json',
                ).readAsStringSync(),
              )
              as List)
          .cast<Map<String, dynamic>>();

  test(
    'translatePublicText / translationOf / withTranslation match the web',
    () {
      for (final v in vectors) {
        final calls = <List<Object?>>[];
        String t(String k, [Map<String, Object?>? vars]) {
          calls.add([k, vars == null || vars.isEmpty ? null : vars]);
          return k.startsWith('제주') ? 'T:$k' : k;
        }

        final s = v['s'] as String;
        expect(translatePublicText(t, s), v['r'], reason: s);
        final want = (v['calls'] as List)
            .map(
              (c) => [
                c[0],
                c[1] == null || (c[1] as Map).isEmpty ? null : c[1],
              ],
            )
            .toList();
        expect(jsonEncode(calls), jsonEncode(want), reason: s);
        expect(translationOf(t, s), v['of'], reason: s);
        expect(withTranslation(t, s), v['w'], reason: s);
      }
    },
  );

  test('numbers become {v0}… and the prefix avoids existing {v', () {
    final keys = <String>[];
    String t(String k, [Map<String, Object?>? vars]) {
      keys.add(k);
      var s = k;
      vars?.forEach((n, v) => s = s.replaceAll('{$n}', '$v'));
      return s;
    }

    expect(translatePublicText(t, '입장 10:00 · 3,000원'), '입장 10:00 · 3,000원');
    expect(keys.last, '입장 {v0} · {v1}원');
    translatePublicText(t, '값 {v0} 와 12');
    // Like the web, digits inside the existing placeholder are numbers too.
    expect(keys.last, '값 {v{v_0}} 와 {v_1}');
    expect(translatePublicText(t, 'No Hangul 12'), 'No Hangul 12');
  });
}
