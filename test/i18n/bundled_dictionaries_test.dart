// The dictionary snapshot in assets/i18n — the web's client/i18n/*.json at
// 2cb10b1 plus the three files its build generates with OpenCC
// (scripts/build-i18n-hant.mts: zh-TW.json, places.zh-TW.json,
// places.yue.json). The old snapshot (4d989c9) is kept as key fingerprints in
// fixtures/snapshot-4d989c9-keys.json.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/i18n/i18n.dart';

/// Key counts of the web files at 2cb10b1 (dist/public/i18n after the build).
const _webUi = {
  'en': 4807,
  'ja': 4807,
  'zh': 4807,
  'zh-TW': 4807,
  'yue': 4687,
  'th': 4800,
  'id': 4575,
  'ms': 4575,
  'ru': 4807,
  'es': 1312,
  'vi': 1312,
};
const _webPlaces = {
  'en': 1122,
  'ja': 1122,
  'zh': 1122,
  'zh-TW': 1122,
  'yue': 1122,
  'th': 1122,
  'id': 1122,
  'ms': 1122,
  'ru': 1122,
  'es': 28,
  'vi': 28,
};

Map<String, String> _read(String file) {
  final raw = jsonDecode(File('assets/i18n/$file').readAsStringSync());
  expect(raw, isA<Map<String, dynamic>>(), reason: file);
  return {
    for (final e in (raw as Map<String, dynamic>).entries)
      e.key: e.value as String,
  };
}

/// FNV-1a, 32 bits, over UTF-16 code units (the fixture's fingerprint).
int _fnv(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h;
}

final _placeholder = RegExp(r'\{[A-Za-z0-9_]+\}');
String _vars(String s) =>
    (_placeholder.allMatches(s).map((m) => m[0]!).toSet().toList()..sort())
        .join('|');

void main() {
  test('exactly the 22 web files are bundled', () {
    final files = [
      for (final f in Directory('assets/i18n').listSync())
        f.uri.pathSegments.last,
    ]..sort();
    expect(
      files,
      [
        for (final l in mtTargets) ...[
          DictionaryLoader.uiFile(l),
          DictionaryLoader.placesFile(l),
        ],
      ]..sort(),
    );
    expect(files, hasLength(22));
    expect(_webUi.keys.toSet(), {for (final l in mtTargets) l.code});
    expect(_webPlaces.keys.toSet(), _webUi.keys.toSet());
  });

  test(
    'every file parses to text → text and has at least the web key count',
    () {
      for (final l in mtTargets) {
        for (final (file, want) in [
          (DictionaryLoader.uiFile(l), _webUi[l.code]!),
          (DictionaryLoader.placesFile(l), _webPlaces[l.code]!),
        ]) {
          final text = File('assets/i18n/$file').readAsStringSync();
          final d = _read(file);
          expect(d.length, greaterThanOrEqualTo(want), reason: file);
          expect(parseDictionary(text), d, reason: file);
          for (final e in d.entries) {
            expect(e.key.trim(), isNotEmpty, reason: file);
            expect(e.value.trim(), isNotEmpty, reason: '$file: ${e.key}');
          }
        }
      }
    },
  );

  test('no key of the old snapshot disappeared, except the one the web '
      'removed', () {
    final fx =
        jsonDecode(
              File(
                'test/i18n/fixtures/snapshot-4d989c9-keys.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final union = {
      'ui': (fx['ui'] as List).cast<int>(),
      'places': (fx['places'] as List).cast<int>(),
    };
    final counts = (fx['counts'] as Map).cast<String, int>();
    final absent = (fx['absent'] as Map).cast<String, dynamic>();
    final removed = (fx['removedByWeb'] as List).cast<String>();
    expect(removed, [
      '그린 경로·완봉 인증·챌린지 기록은 회원 계정과 연결되지 않음(인증·챌린지는 닉네임으로만 구분) — 계정별 기록 모음은 아직 없음',
    ]);
    final removedHashes = removed.map(_fnv).toSet();
    // The sixteen files of the old snapshot.
    expect(counts, hasLength(16));
    expect(counts.keys.toSet(), absent.keys.toSet());

    final lost = <String, int>{};
    counts.forEach((file, oldCount) {
      final list = union[file.startsWith('places.') ? 'places' : 'ui']!;
      final missing = (absent[file] as List).cast<int>().toSet();
      final old = {
        for (var i = 0; i < list.length; i++)
          if (!missing.contains(i)) list[i],
      };
      expect(old, hasLength(oldCount), reason: 'fixture: $file');
      final now = _read(file).keys.map(_fnv).toSet();
      final gone = old.difference(now);
      expect(
        gone.difference(removedHashes),
        isEmpty,
        reason: '$file lost keys the web still has',
      );
      lost[file] = gone.length;
      expect(now.length, greaterThanOrEqualTo(oldCount - gone.length));
    });
    // The web deleted that one sentence from every language that had it;
    // zh-TW (built one commit later) never had it, places files lost nothing.
    expect(lost, {
      for (final f in counts.keys)
        f:
            const {
              'en.json',
              'ja.json',
              'zh.json',
              'th.json',
              'yue.json',
              'id.json',
              'ms.json',
            }.contains(f)
            ? 1
            : 0,
    });
    for (final l in mtTargets) {
      expect(
        _read(DictionaryLoader.uiFile(l)).containsKey(removed.single),
        isFalse,
        reason: l.code,
      );
    }
  });

  test('Russian is complete; Spanish and Vietnamese are partial by design', () {
    final en = _read('en.json');
    final ru = _read('ru.json');
    expect(ru.keys.toSet(), en.keys.toSet());
    expect(
      _read('places.ru.json').keys.toSet(),
      _read('places.en.json').keys.toSet(),
    );
    for (final code in ['es', 'vi']) {
      final d = _read('$code.json');
      expect(d.length, lessThan(en.length ~/ 2), reason: code);
      // The shell's own strings are there, so the first screen is translated.
      for (final k in ['홈', '코스', '언어', '자동 번역', '이전 달', '다음 달']) {
        expect(d[k], isNotNull, reason: '$code: $k');
      }
      // Most of the app falls through to machine translation, then English.
      expect(d.containsKey('제주 전역'), isFalse);
      expect(en['제주 전역'], isNotNull);
    }
    expect(_read('es.json').keys.toSet(), _read('vi.json').keys.toSet());
    expect(
      _read('places.es.json').keys.toSet(),
      _read('places.vi.json').keys.toSet(),
    );
  });

  test('ru · es · vi translations: no Korean left, placeholders and line '
      'breaks kept', () {
    final hangul = RegExp('[가-힣]');
    for (final code in ['ru', 'es', 'vi']) {
      for (final file in ['$code.json', 'places.$code.json']) {
        final d = _read(file);
        for (final e in d.entries) {
          final why = '$file: ${e.key}';
          expect(hangul.hasMatch(e.value), isFalse, reason: why);
          expect(_vars(e.value), _vars(e.key), reason: why);
          expect(
            '\n'.allMatches(e.value).length,
            '\n'.allMatches(e.key).length,
            reason: why,
          );
        }
      }
    }
    // Each language is written in its own letters.
    final ru = _read('ru.json').values;
    expect(
      ru.where(RegExp('[а-яё]').hasMatch).length,
      greaterThan(ru.length * 9 ~/ 10),
    );
    expect(
      _read('vi.json').values
          .where(
            RegExp(
              '[ăâđêôơưạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹ]',
            ).hasMatch,
          )
          .length,
      greaterThan(1000),
    );
    expect(
      _read('es.json').values.where(RegExp('[áéíóúñ¿¡]').hasMatch).length,
      greaterThan(400),
    );
  });

  test(
    'the OpenCC-built Traditional files follow their Simplified sources',
    () {
      final zh = _read('zh.json'), tw = _read('zh-TW.json');
      expect(tw.keys.toSet(), zh.keys.toSet());
      final placesZh = _read('places.zh.json');
      for (final f in ['places.zh-TW.json', 'places.yue.json']) {
        expect(_read(f).keys.toSet(), placesZh.keys.toSet(), reason: f);
      }
      // Characters that only Simplified Chinese writes.
      final simplified = RegExp('[这们说为国时来会个发经现过对还进动种样间机关开门问题见长车东马鸟鱼龙]');
      expect(zh.values.where(simplified.hasMatch).length, greaterThan(2000));
      for (final f in ['zh-TW.json', 'places.zh-TW.json', 'places.yue.json']) {
        expect(_read(f).values.where(simplified.hasMatch), isEmpty, reason: f);
      }
      // cn → twp also swaps Taiwan's words; cn → hk keeps Hong Kong forms.
      final key = zh.keys.firstWhere((k) => zh[k]!.contains('观'));
      expect(tw[key], contains('觀'));
      expect(
        tw.keys.where((k) => tw[k] != zh[k]).length,
        greaterThan(tw.length ~/ 2),
      );
    },
  );
}
