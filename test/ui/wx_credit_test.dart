import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/i18n/locales.dart';
import 'package:jeju_tour_flutter/ui/wx_credit.dart';

/// Golden vectors produced by running the web's src/shared/wx-credit.ts in
/// Node 24 (scratchpad webgold/gen-wx.mts): every combination of the six
/// DayWx.src tokens × summit × shown values, specFromSummit cases and the
/// Korean one-liners.
String _kebab(String camel) =>
    camel.replaceAllMapped(RegExp('[A-Z]'), (m) => '-${m[0]!.toLowerCase()}');

Map<String, List<String>> _web(WxCreditSpec s) => {
  'kma': [for (final k in s.kma) k.name],
  'others': [for (final o in s.others) _kebab(o.name)],
  'how': [for (final h in s.how) _kebab(h.name)],
};

Map<String, List<String>> _gold(Object? spec) {
  final m = spec as Map<String, dynamic>;
  return {
    for (final k in ['kma', 'others', 'how'])
      k: [for (final v in m[k] as List) v as String],
  };
}

WxShown _shown(String s) => WxShown.values.byName(s);

void main() {
  final gold =
      jsonDecode(
            File('test/ui/fixtures/gold-wx-credit.json').readAsStringSync(),
          )
          as Map<String, dynamic>;

  test('specFromSrc and wxAmountsMissing match the web', () {
    final cases = gold['cases'] as List;
    expect(cases.length, greaterThan(370));
    for (final c in cases.cast<Map<String, dynamic>>()) {
      final srcs = [for (final s in c['srcs'] as List) s as String?];
      final spec = specFromSrc(
        srcs,
        summit: c['summit'] as bool,
        show: [for (final s in c['show'] as List) _shown(s as String)],
      );
      expect(_web(spec), _gold(c['spec']), reason: '$c');
      if (srcs.length == 1) {
        expect(wxAmountsMissing(srcs.first), c['missing'], reason: '$c');
      }
    }
  });

  test('specFromSummit matches the web', () {
    for (final c in (gold['summits'] as List).cast<Map<String, dynamic>>()) {
      final spec = specFromSummit([
        for (final r in c['reasons'] as List) r as String,
      ], c['src'] as String);
      expect(_web(spec), _gold(c['spec']), reason: '$c');
    }
  });

  test('wxCreditKo matches the web', () {
    for (final c in (gold['ko'] as List).cast<Map<String, dynamic>>()) {
      final g = _gold(c['spec']);
      final spec = wxSpec(
        [for (final k in g['kma']!) KmaProduct.values.byName(k)],
        [
          for (final o in g['others']!)
            WxOther.values.firstWhere((v) => _kebab(v.name) == o),
        ],
        [
          for (final h in g['how']!)
            WxHow.values.firstWhere((v) => _kebab(v.name) == h),
        ],
      );
      expect(wxCreditKo(spec), c['text'], reason: '$c');
      expect(wxCreditKo(spec, license: true), c['lic'], reason: '$c');
    }
  });

  test('no credit line without a source; locale separators', () {
    String t(String key, [Map<String, Object?>? vars]) {
      var s = key;
      vars?.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
      return s;
    }

    expect(wxCreditText(const [WxCreditPart(null)], t, AppLocale.ko), isNull);
    expect(wxCreditText([WxCreditPart(wxSpec())], t, AppLocale.ko), isNull);
    final spec = specFromSrc(['kma+kma-mid+open-meteo']);
    expect(
      wxCreditText([WxCreditPart(spec)], t, AppLocale.ko),
      '출처: 기상청 단기예보·중기예보 · Open-Meteo — 오름잇 재가공(일별 요약·예보 종합)',
    );
    expect(wxSeparator(AppLocale.ja), '・');
    expect(wxSeparator(AppLocale.zhTW), '、');
    expect(wxSeparator(AppLocale.en), ', ');
  });
}
