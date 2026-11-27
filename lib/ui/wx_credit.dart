/// 날씨 출처 표시 규칙 (src/shared/wx-credit.ts + the text builders of
/// client/components/WxCredit.tsx) — 기상청 자료 출처표시 의무.
///
/// 1. Built only from the values on screen: no KMA value → no KMA credit;
///    a KMA value on screen → always credited.
/// 2. Values OREUM IT processed carry the method ("— 오름잇 재가공(…)").
/// 3. The text itself names the source (no bare links).
///
/// Pure Dart: [WxCreditSpec] + spec builders + [wxCreditLines] /
/// [wxCreditText]. The widget is lib/ui/wx_credit_widget.dart.
library;

import '../i18n/locales.dart';
import '../i18n/msg.dart';
import '../models/json.dart';
import '../models/kma.dart';
import '../models/plan.dart';
import '../models/weather.dart';

enum KmaProduct { ncst, ufcst, short, mid, mountain, aws, warning }

enum WxOther { openMeteo, openweathermap, knps }

enum WxHow {
  combine,
  daily,
  rainMm,
  snowCm,
  gustEst,
  elev,
  derive,
  awsFix,
  merge,
  judge,
  ai,
}

/// What a screen shows from the forecast: daily rain, snow, gust.
enum WxShown { rain, snow, gust }

/// Korean labels = i18n keys (KMA_PRODUCT_KO).
const Map<KmaProduct, String> kmaProductKo = {
  KmaProduct.ncst: '초단기실황',
  KmaProduct.ufcst: '초단기예보',
  KmaProduct.short: '단기예보',
  KmaProduct.mid: '중기예보',
  KmaProduct.mountain: '산악예보',
  KmaProduct.aws: 'AWS 매분자료',
  KmaProduct.warning: '기상특보',
};

/// WX_OTHER_NAME — Open-Meteo/OpenWeather are proper nouns (not translated).
const Map<WxOther, String> wxOtherName = {
  WxOther.openMeteo: 'Open-Meteo',
  WxOther.openweathermap: 'OpenWeather',
  WxOther.knps: '한라산국립공원',
};

/// WX_HOW_KO.
const Map<WxHow, String> wxHowKo = {
  WxHow.combine: '관측·예보 조합',
  WxHow.daily: '일별 요약',
  WxHow.rainMm: '강수량 환산',
  WxHow.snowCm: '적설량 환산',
  WxHow.gustEst: '돌풍 추정',
  WxHow.elev: '고도 보정',
  WxHow.derive: '체감온도·이슬점·운고 계산',
  WxHow.awsFix: 'AWS 보정',
  WxHow.merge: '예보 종합',
  WxHow.judge: '자동 판정',
  WxHow.ai: 'AI 요약',
};

/// {kma[], others[], how[]} — always in canonical order, de-duplicated.
class WxCreditSpec {
  const WxCreditSpec._(this.kma, this.others, this.how);

  final List<KmaProduct> kma;
  final List<WxOther> others;
  final List<WxHow> how;

  static const empty = WxCreditSpec._([], [], []);

  @override
  bool operator ==(Object other) =>
      other is WxCreditSpec &&
      _eq(kma, other.kma) &&
      _eq(others, other.others) &&
      _eq(how, other.how);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(kma),
    Object.hashAll(others),
    Object.hashAll(how),
  );

  @override
  String toString() =>
      'WxCreditSpec(kma: ${kma.map((e) => e.name)}, others: ${others.map((e) => e.name)}, how: ${how.map((e) => e.name)})';
}

bool _eq<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// wxSpec — orders and de-duplicates by the enum (= web key) order.
WxCreditSpec wxSpec([
  Iterable<KmaProduct> kma = const [],
  Iterable<WxOther> others = const [],
  Iterable<WxHow> how = const [],
]) => WxCreditSpec._(
  List.unmodifiable(KmaProduct.values.where(kma.contains)),
  List.unmodifiable(WxOther.values.where(others.contains)),
  List.unmodifiable(WxHow.values.where(how.contains)),
);

WxCreditSpec mergeSpecs(Iterable<WxCreditSpec?> specs) {
  final s = specs.whereType<WxCreditSpec>().toList();
  return wxSpec(
    s.expand((x) => x.kma),
    s.expand((x) => x.others),
    s.expand((x) => x.how),
  );
}

bool hasWxSource(WxCreditSpec? s) =>
    s != null && (s.kma.isNotEmpty || s.others.isNotEmpty);

/// KMA_AWS.
final kmaAwsSpec = wxSpec([KmaProduct.aws]);

/// hasObsValue — an AWS observation with at least one real value.
bool hasObsValue(KmaAwsObs? o) => o != null && o.hasValue;

/// specFromSrc — daily forecast `DayWx.src` tokens ('kma+open-meteo',
/// 'kma-mid', 'kma+aws-bias' …) → spec. [summit] = summit values (lapse-rate
/// corrected); [show] = values on screen that need a conversion note.
WxCreditSpec specFromSrc(
  Iterable<String?> srcs, {
  bool summit = false,
  List<WxHow> how = const [],
  List<WxShown> show = const [],
}) {
  final tok = <String>{
    for (final s in srcs)
      if (s != null && s.isNotEmpty) ...s.split('+'),
  };
  final kma = <KmaProduct>[];
  final others = <WxOther>[];
  final h = <WxHow>[...how];
  if (tok.contains('kma')) kma.add(KmaProduct.short);
  if (tok.contains('kma-mid')) kma.add(KmaProduct.mid);
  if (tok.contains('kma-mountain')) kma.add(KmaProduct.mountain);
  if (tok.contains('aws-bias')) {
    kma.add(KmaProduct.aws);
    h.add(WxHow.awsFix);
  }
  if (tok.contains('open-meteo')) others.add(WxOther.openMeteo);
  if (tok.contains('openweathermap')) others.add(WxOther.openweathermap);
  final grid = tok.contains('kma') || tok.contains('kma-mountain');
  if (grid || tok.contains('kma-mid')) h.add(WxHow.daily);
  if (grid && show.contains(WxShown.rain)) h.add(WxHow.rainMm);
  if (grid && show.contains(WxShown.snow)) h.add(WxHow.snowCm);
  if (grid && show.contains(WxShown.gust)) h.add(WxHow.gustEst);
  if (kma.isNotEmpty && summit) h.add(WxHow.elev);
  if ((kma.isNotEmpty ? 1 : 0) + others.length > 1) h.add(WxHow.merge);
  return wxSpec(kma, others, h);
}

/// wxAmountsMissing — mid-range-only days: rain/wind/gust/snow are server
/// zeros, never shown as values.
bool wxAmountsMissing(String? src) =>
    src != null &&
    src.isNotEmpty &&
    src.split('+').every((s) => s == 'kma-mid' || s == 'aws-bias');

/// shownIn — the forecast values a verdict text quotes.
List<WxShown> shownIn(Iterable<String> reasons) => [
  if (reasons.any((r) => r.contains('강수'))) WxShown.rain,
  if (reasons.any((r) => r.contains('적설'))) WxShown.snow,
  if (reasons.any((r) => r.contains('돌풍'))) WxShown.gust,
];

/// specFromSummit — summit forecast + the verdict made from it (incl.
/// warning / park-control overrides).
WxCreditSpec specFromSummit(List<String>? assessReasons, String? rawSrc) {
  final reasons = assessReasons ?? const <String>[];
  final s = mergeSpecs([
    specFromSrc([rawSrc], summit: true, show: shownIn(reasons)),
    wxSpec(
      reasons.any((r) => r.startsWith('기상특보')) ? [KmaProduct.warning] : [],
      reasons.any((r) => r.startsWith('한라산국립공원')) ? [WxOther.knps] : [],
    ),
  ]);
  return assessReasons != null && hasWxSource(s)
      ? mergeSpecs([
          s,
          wxSpec([], [], [WxHow.judge]),
        ])
      : s;
}

/// [specFromSummit] for typed models.
WxCreditSpec specFromSummitAssess(SummitAssess? assess, DayWx? raw) =>
    specFromSummit(assess?.reasons, raw?.src);

/// specFromPlanDay — summit and coast credited separately.
({WxCreditSpec summit, WxCreditSpec coast}) specFromPlanDay(PlanDay? day) {
  final coast = specFromSrc([day?.coastRaw?.src], show: const [WxShown.rain]);
  return (
    summit: specFromSummitAssess(day?.summit, day?.summitRaw),
    coast: day?.coast != null && hasWxSource(coast)
        ? mergeSpecs([
            coast,
            wxSpec([], [], [WxHow.judge]),
          ])
        : coast,
  );
}

/// specFromPlan — every day's summit and coast.
WxCreditSpec specFromPlan(Iterable<PlanDay> days) => mergeSpecs([
  for (final d in days)
    ...() {
      final p = specFromPlanDay(d);
      return [p.summit, p.coast];
    }(),
]);

/// specFromEntry — one challenge weather evidence (WeatherEntry JSON):
/// observed (KMA AWS ± models) · today's summit forecast · warnings · park
/// control → automatic verdict.
WxCreditSpec specFromEntry(JsonMap? w) {
  if (w == null) return wxSpec();
  final observed = asMap(w['observed']);
  final simulated = asBool(observed['simulated']);
  final src = observed.isNotEmpty && !simulated
      ? asString(observed['source'])
      : '';
  final aws = src.startsWith('기상청 AWS');
  final others = <WxOther>[
    if (src.contains('Open-Meteo')) WxOther.openMeteo,
    if (src.contains('OpenWeatherMap')) WxOther.openweathermap,
  ];
  final today = asMap(w['summitToday']);
  final auto = asMap(w['auto']);
  final autoReasons = asStrings(auto['reasons']);
  final official = asMap(w['official']);
  final all = mergeSpecs([
    wxSpec(
      aws ? [KmaProduct.aws] : [],
      others,
      aws && others.isNotEmpty ? [WxHow.merge] : [],
    ),
    asString(today['src']).isNotEmpty
        ? specFromSrc(
            [asString(today['src'])],
            summit: true,
            show: shownIn([
              ...asStrings(today['reasons']),
              ...autoReasons.where((r) => r.contains('정상부 예보')),
            ]),
          )
        : null,
    wxSpec(
      asList(official['warnings']).isNotEmpty ? [KmaProduct.warning] : [],
      autoReasons.any((r) => r.startsWith('한라산국립공원')) ? [WxOther.knps] : [],
    ),
  ]);
  return hasWxSource(all)
      ? mergeSpecs([
          all,
          wxSpec([], [], [WxHow.judge]),
        ])
      : all;
}

/// wxCreditKo — the Korean one-liner (ko screens, API attribution.text).
String? wxCreditKo(WxCreditSpec spec, {bool license = false}) {
  if (!hasWxSource(spec)) return null;
  final parts = [
    if (spec.kma.isNotEmpty)
      '기상청 ${spec.kma.map((k) => kmaProductKo[k]).join('·')}',
    for (final o in spec.others)
      o == WxOther.openMeteo && license
          ? 'Open-Meteo(CC BY 4.0)'
          : wxOtherName[o]!,
  ];
  final sources = parts.join(' · ');
  return spec.how.isNotEmpty
      ? '출처: $sources — 오름잇 재가공(${spec.how.map((h) => wxHowKo[h]).join('·')})'
      : '출처: $sources';
}

/// Locale list separators (WxCredit.tsx SEP).
String wxSeparator(AppLocale locale) => switch (locale) {
  AppLocale.ko => '·',
  AppLocale.ja => '・',
  AppLocale.zh || AppLocale.zhTW || AppLocale.yue => '、',
  _ => ', ',
};

/// wxSourcesText — "기상청 단기예보·중기예보 · Open-Meteo"; [brief] gives the
/// agency names only.
String wxSourcesText(
  WxCreditSpec spec,
  Translate t,
  AppLocale locale, {
  bool brief = false,
}) {
  final sep = wxSeparator(locale);
  final parts = <String>[
    if (spec.kma.isNotEmpty)
      brief
          ? t('기상청')
          : t('기상청 {products}', {
              'products': spec.kma.map((k) => t(kmaProductKo[k]!)).join(sep),
            }),
    for (final o in spec.others)
      o == WxOther.knps ? t(wxOtherName[o]!) : wxOtherName[o]!,
  ];
  return parts.join(' · ');
}

/// One credited part — [label] for named parts (정상부 / 해안).
class WxCreditPart {
  const WxCreditPart(this.spec, {this.label});
  final WxCreditSpec? spec;
  final String? label;
}

String _howText(WxCreditSpec spec, Translate t, AppLocale locale) =>
    spec.how.map((h) => t(wxHowKo[h]!)).join(wxSeparator(locale));

/// wxCreditLines — one line per named part (so processing notes do not mix),
/// otherwise a single merged line. Null when nothing is credited.
List<String>? wxCreditLines(
  List<WxCreditPart> parts,
  Translate t,
  AppLocale locale, {
  bool brief = false,
}) {
  final shown = parts.where((p) => hasWxSource(p.spec)).toList();
  if (shown.isEmpty) return null;
  if (!brief && shown.any((p) => p.label != null)) {
    return [
      for (final p in shown)
        () {
          final spec = p.spec!;
          final sources = wxSourcesText(spec, t, locale);
          if (p.label == null) {
            return spec.how.isNotEmpty
                ? t('출처: {sources} — 오름잇 재가공({how})', {
                    'sources': sources,
                    'how': _howText(spec, t, locale),
                  })
                : t('출처: {sources}', {'sources': sources});
          }
          return spec.how.isNotEmpty
              ? t('{label} 출처: {sources} — 오름잇 재가공({how})', {
                  'label': p.label,
                  'sources': sources,
                  'how': _howText(spec, t, locale),
                })
              : t('{label} 출처: {sources}', {
                  'label': p.label,
                  'sources': sources,
                });
        }(),
    ];
  }
  final merged = mergeSpecs(shown.map((p) => p.spec));
  final sources = brief
      ? wxSourcesText(merged, t, locale, brief: true)
      : shown.map((p) => wxSourcesText(p.spec!, t, locale)).join(' / ');
  if (merged.how.isEmpty) {
    return [
      t('출처: {sources}', {'sources': sources}),
    ];
  }
  if (brief) {
    return [
      t('출처: {sources} (일부 값은 오름잇 재가공)', {'sources': sources}),
    ];
  }
  return [
    t('출처: {sources} — 오름잇 재가공({how})', {
      'sources': sources,
      'how': _howText(merged, t, locale),
    }),
  ];
}

/// wxCreditText — the lines joined with ' / '.
String? wxCreditText(
  List<WxCreditPart> parts,
  Translate t,
  AppLocale locale, {
  bool brief = false,
}) => wxCreditLines(parts, t, locale, brief: brief)?.join(' / ');
