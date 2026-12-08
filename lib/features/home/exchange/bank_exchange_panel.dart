/// 은행 고시환율 (client/features/home/BankExchangePanel.tsx) — GET
/// /api/exchange-rates/bank (하나은행).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../i18n/i18n.dart';
import '../../../models/json.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import 'exchange_logic.dart';
import 'exchange_parts.dart';
import 'fetch_state.dart';

enum BankTransaction { cashSell, cashBuy, remitReceive, remitSend }

const bankTransactions =
    <(BankTransaction, String label, String description, bool receives)>[
      (BankTransaction.cashSell, '현찰 팔 때', '외화 현찰을 주고 원화를 받아요.', true),
      (BankTransaction.cashBuy, '현찰 살 때', '원화를 내고 외화 현찰을 사요.', false),
      (BankTransaction.remitReceive, '송금 받을 때', '외화 송금을 원화로 받아요.', true),
      (BankTransaction.remitSend, '송금 보낼 때', '원화를 내고 외화를 송금해요.', false),
    ];

const bankSourceUrl =
    'https://www.kebhana.com/cont/mall/mall15/mall1501/index.jsp';

/// One posted rate (KRW per `unit`, customer's perspective).
class BankRate {
  const BankRate(this.raw);
  final JsonMap raw;
  String get currency => asString(raw['currency']);
  int get unit => asInt(raw['unit'], 1);
  double get base => asDouble(raw['base']);
  double? of(BankTransaction t) => asDoubleOrNull(raw[t.name]);
}

const _tab = [FontFeature.tabularFigures()];

/// 고시 시각 in KST, formatted like BankExchangePanel.tsx:35
/// Intl.DateTimeFormat(LOCALE_TAG[locale], {year:'numeric', month/day/hour/
/// minute:'2-digit', hourCycle:'h23'}) — the ICU output per screen language
/// (th-TH shows the Buddhist year, as the web does).
String postedKst(String iso, [AppLocale locale = AppLocale.ko]) {
  final t = DateTime.tryParse(iso);
  if (t == null) return iso;
  final k = t.toUtc().add(const Duration(hours: 9));
  String p(int v) => '$v'.padLeft(2, '0');
  final y = k.year,
      m = p(k.month),
      d = p(k.day),
      hm = '${p(k.hour)}:${p(k.minute)}';
  return switch (locale) {
    AppLocale.ko => '$y. $m. $d. $hm',
    AppLocale.en => '$m/$d/$y, $hm',
    AppLocale.ja || AppLocale.zh || AppLocale.zhTW => '$y/$m/$d $hm',
    AppLocale.yue => '$d/$m/$y $hm',
    AppLocale.th => '$d/$m/${y + 543} $hm',
    AppLocale.id => '$d/$m/$y, ${p(k.hour)}.${p(k.minute)}',
    AppLocale.ms || AppLocale.es => '$d/$m/$y, $hm',
    AppLocale.ru => '$d.$m.$y, $hm',
    AppLocale.vi => '$hm $d/$m/$y',
  };
}

class BankExchangePanel extends ConsumerStatefulWidget {
  const BankExchangePanel({super.key});

  @override
  ConsumerState<BankExchangePanel> createState() => _BankExchangePanelState();
}

class _BankExchangePanelState extends ConsumerState<BankExchangePanel>
    with FetchState<BankExchangePanel> {
  @override
  String get fetchPath => '/exchange-rates/bank';

  ({AppLocale locale, String currency})? _selection;
  BankTransaction _tx = BankTransaction.cashSell;
  TextEditingController? _amount;

  @override
  void dispose() {
    _amount?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final locale = context.appLocale;
    _amount ??= TextEditingController(text: defaultAmount(locale));
    if (fetchLoading) return LoadingLine(t('은행 고시환율을 불러오는 중…'));
    final snap = asMapOrNull(asMap(fetchData)['snapshot']);
    final rates = [for (final r in asMaps(snap?['rates'])) BankRate(r)];
    final requested = _selection?.locale == locale
        ? _selection!.currency
        : defaultCurrency[locale]!;
    final rate = pickRate(rates, requested, (r) => r.currency);
    if (snap == null || rate == null) {
      return FillNotice(
        children: [
          Text(t('은행 고시환율을 불러오지 못했습니다.')),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            children: [
              TextAction(label: t('다시 불러오기'), onPressed: reload),
              ExternalLink(url: bankSourceUrl, label: t('하나은행 환율 확인')),
            ],
          ),
        ],
      );
    }
    final kind = bankTransactions.firstWhere((x) => x.$1 == _tx);
    final value = rate.of(_tx);
    final amount = _amount!.text;
    final converted = value == null || value == 0
        ? double.nan
        : convert(amount, value, rate.unit);
    final invalid = invalidAmount(
      amount,
      converted,
      hasRate: value != null && value != 0,
    );
    String money(double v, [int d = 2]) => krwMoney(v, locale, decimals: d);
    final micro = OreumType.micro.copyWith(
      color: k.fgSubtle,
      fontFeatures: _tab,
    );
    final label = OreumType.micro
        .weight(FontWeight.w500)
        .copyWith(color: k.fgMuted);
    final notice = asString(snap['noticeNumber']);
    return Column(
      key: const ValueKey('bank-exchange-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Text(
          t('하나은행 고시환율'),
          style: OreumType.caption
              .weight(FontWeight.w600)
              .copyWith(color: k.fg),
        ),
        const SizedBox(height: 4),
        Text(
          t('기준일 {date}', {'date': asString(snap['basisDate'])}),
          style: micro,
        ),
        const SizedBox(height: 4),
        Text(
          '${t('고시 {time} (한국시간)', {'time': postedKst(asString(snap['publishedAt']), I18nScope.of(context).locale)})}'
          '${notice.isNotEmpty ? ' · ${t('{n}회차', {'n': notice})}' : ''}',
          style: micro,
        ),
        const SizedBox(height: 4),
        Text(t('일별 동기화 · 휴일에는 최근 영업일 고시를 표시합니다.'), style: micro),
        if (asBool(asMap(fetchData)['stale']))
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: k.fill,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              t('최신 환율을 불러오지 못해 마지막 확인 자료를 표시합니다.'),
              style: OreumType.micro.copyWith(color: k.fgMuted),
            ),
          ),
        const SizedBox(height: 12),
        Text(t('환산할 통화'), style: label),
        const SizedBox(height: 4),
        Row(
          children: [
            CurrencyFlag(rate.currency),
            const SizedBox(width: 8),
            Expanded(
              child: SmallSelect<String>(
                semanticLabel: t('환산할 통화'),
                value: rate.currency,
                items: [for (final r in rates) (r.currency, r.currency)],
                onChanged: (v) =>
                    setState(() => _selection = (locale: locale, currency: v)),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              t('{unit} {currency} 기준', {
                'unit': rate.unit,
                'currency': rate.currency,
              }),
              style: OreumType.micro.copyWith(
                color: k.fgMuted,
                fontFeatures: _tab,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Semantics(
          label: t('고객 기준 현찰·송금 환율표'),
          container: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: k.line)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        t('거래 종류'),
                        style: OreumType.micro
                            .weight(FontWeight.w500)
                            .copyWith(color: k.fgSubtle),
                      ),
                    ),
                    Text(
                      t('원화 (KRW)'),
                      style: OreumType.micro
                          .weight(FontWeight.w500)
                          .copyWith(color: k.fgSubtle),
                    ),
                  ],
                ),
              ),
              for (final x in bankTransactions)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: _tx == x.$1 ? k.fill : null,
                    border: Border(bottom: BorderSide(color: k.line)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          t(x.$2),
                          style: OreumType.caption
                              .weight(FontWeight.w500)
                              .copyWith(color: k.fg),
                        ),
                      ),
                      Text(
                        rate.of(x.$1) == null ? '—' : money(rate.of(x.$1)!),
                        style: OreumType.caption
                            .weight(FontWeight.w600)
                            .copyWith(color: k.fg, fontFeatures: _tab),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: Text(t('매매기준율'), style: micro)),
            Text(money(rate.base), style: micro),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t('환전·송금 방식'), style: label),
                  const SizedBox(height: 4),
                  SmallSelect<BankTransaction>(
                    semanticLabel: t('환전·송금 방식'),
                    value: _tx,
                    items: [for (final x in bankTransactions) (x.$1, t(x.$2))],
                    onChanged: (v) => setState(() => _tx = v),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t('외화 금액'), style: label),
                  const SizedBox(height: 4),
                  AmountField(
                    controller: _amount!,
                    invalid: invalid,
                    semanticLabel: t('외화 금액'),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(t(kind.$3), style: OreumType.micro.copyWith(color: k.fgMuted)),
        if (invalid)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              t(
                parseAmount(amount) < 0 ? '0 이상의 금액을 입력하세요.' : '유효한 금액을 입력하세요.',
              ),
              style: OreumType.micro.copyWith(color: k.danger),
            ),
          ),
        Container(
          margin: const EdgeInsets.only(top: 8),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: k.fill,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                t(kind.$4 ? '예상 받는 원화' : '예상 내는 원화'),
                style: OreumType.caption.copyWith(color: k.fgMuted),
              ),
              Text(
                converted.isFinite ? money(converted, 0) : '—',
                style: OreumType.body
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg, fontFeatures: _tab),
              ),
            ],
          ),
        ),
        if (value == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              t('이 통화는 선택한 거래의 고시환율이 없습니다.'),
              style: OreumType.micro.copyWith(color: k.fgMuted),
            ),
          ),
        const SizedBox(height: 12),
        Text(
          t('하나은행 일반 고시 기준이며, 제주 환전소의 적용 환율·우대율·수수료는 다를 수 있습니다.'),
          style: OreumType.micro.copyWith(color: k.fgSubtle, height: 1.625),
        ),
        const SizedBox(height: 4),
        Text(
          t('환율 우대와 별도 송금 수수료는 계산에 포함되지 않습니다.'),
          style: OreumType.micro.copyWith(color: k.fgSubtle, height: 1.625),
        ),
        ExternalLink(
          url: asString(asMap(snap['source'])['url'], bankSourceUrl),
          label: t('출처: {source}', {'source': t('하나은행')}),
        ),
      ],
    );
  }
}
