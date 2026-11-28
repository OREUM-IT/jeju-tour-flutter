/// 환율 정보 (client/features/home/ExchangeRates.tsx) — 참고 환율 · 은행
/// 고시환율 · 제주 환전소 tabs, the converter, the app-wide display-currency
/// choice and the trend chart. Provider calls are the server's; the
/// converter runs locally.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../i18n/i18n.dart';
import '../../../models/exchange.dart';
import '../../../models/json.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import 'bank_exchange_panel.dart';
import 'exchange_logic.dart';
import 'exchange_parts.dart';
import 'fetch_state.dart';
import 'jeju_exchange_guide.dart';
import 'trend_chart.dart';

enum ExchangeTab { reference, bank, guide }

const _tabLabels = {
  ExchangeTab.reference: '참고 환율',
  ExchangeTab.bank: '은행 고시환율',
  ExchangeTab.guide: '제주 환전소',
};

const _tab = [FontFeature.tabularFigures()];

class ExchangeRates extends ConsumerStatefulWidget {
  const ExchangeRates({super.key});

  @override
  ConsumerState<ExchangeRates> createState() => _ExchangeRatesState();
}

class _ExchangeRatesState extends ConsumerState<ExchangeRates>
    with FetchState<ExchangeRates> {
  @override
  String get fetchPath => '/exchange-rates';

  ExchangeTab _tabValue = ExchangeTab.reference;
  ({AppLocale locale, String currency})? _selection;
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
    final result = fetchData == null
        ? null
        : ExchangeRatesResult(asMap(fetchData));
    final snapshot = result?.snapshot;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Semantics(
                header: true,
                child: Text(
                  t('환율 정보'),
                  style: OreumType.bodyLg
                      .weight(FontWeight.w700)
                      .copyWith(color: k.fg),
                ),
              ),
              if (_tabValue == ExchangeTab.reference && snapshot != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: k.fill,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    t('기준일 {date}', {'date': snapshot.basisDate}),
                    key: const ValueKey('exchange-basis-date'),
                    style: OreumType.micro
                        .weight(FontWeight.w600)
                        .copyWith(color: k.fgMuted, fontFeatures: _tab),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          PressGroup<ExchangeTab>(
            label: t('환율 정보'),
            value: _tabValue,
            options: [
              for (final e in ExchangeTab.values) (e, t(_tabLabels[e]!)),
            ],
            onChanged: (v) => setState(() => _tabValue = v),
          ),
          switch (_tabValue) {
            ExchangeTab.bank => const BankExchangePanel(),
            ExchangeTab.guide => const JejuExchangeGuide(),
            ExchangeTab.reference => _reference(context, result),
          },
        ],
      ),
    );
  }

  Widget _reference(BuildContext context, ExchangeRatesResult? result) {
    final k = context.tokens;
    final t = context.t;
    final locale = context.appLocale;
    if (fetchLoading) return LoadingLine(t('환율을 불러오는 중…'));
    final snapshot = result?.snapshot;
    final rates = validRates(snapshot);
    if (snapshot == null || rates.isEmpty) {
      return FillNotice(
        children: [
          Text(t('환율 정보를 불러오지 못했습니다.')),
          const SizedBox(height: 8),
          TextAction(label: t('다시 불러오기'), onPressed: reload),
        ],
      );
    }
    final requested = _selection?.locale == locale
        ? _selection!.currency
        : defaultCurrency[locale]!;
    final selected = pickRate(rates, requested, (r) => r.currency);
    final amount = _amount!.text;
    final converted = selected == null
        ? double.nan
        : convert(amount, selected.krw, selected.unit);
    final invalid = invalidAmount(amount, converted, hasRate: selected != null);
    String name(String c) =>
        currencyNames[c] != null ? t(currencyNames[c]!) : c;
    final home = I18nScope.of(context).currency;
    final pref = home.pref;
    final localeCur = pref == 'auto' ? home.currencyFor(locale.code) : null;
    final sourceName = switch (snapshot.provider) {
      'customs' => t('관세청'),
      'bok' => t('한국은행'),
      'frankfurter' => 'Frankfurter',
      _ => asString(snapshot.source['title']),
    };
    final micro = OreumType.micro.copyWith(color: k.fgSubtle, height: 1.625);
    final label = OreumType.micro
        .weight(FontWeight.w500)
        .copyWith(color: k.fgMuted);
    final divider = BoxDecoration(
      border: Border(top: BorderSide(color: k.line)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (result!.stale)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
        for (var i = 0; i < featuredCurrencies.length; i++)
          Container(
            key: ValueKey('rate-${featuredCurrencies[i].$1}'),
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: i == 0 ? null : divider,
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      CurrencyFlag(featuredCurrencies[i].$1),
                      Text(
                        '${featuredCurrencies[i].$2} ${featuredCurrencies[i].$1}',
                        style: OreumType.caption
                            .weight(FontWeight.w600)
                            .copyWith(color: k.fg, fontFeatures: _tab),
                      ),
                      Text(
                        name(featuredCurrencies[i].$1),
                        style: OreumType.micro.copyWith(color: k.fgSubtle),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Builder(
                  builder: (_) {
                    final (code, unit) = featuredCurrencies[i];
                    final r = rates
                        .where((x) => x.currency == code)
                        .firstOrNull;
                    return Text(
                      r == null ? '—' : krwMoney(r.krw / r.unit * unit, locale),
                      semanticsLabel: r == null
                          ? t('환율이 제공되지 않는 통화입니다.')
                          : null,
                      style: OreumType.label
                          .weight(FontWeight.w600)
                          .copyWith(color: k.fg, fontFeatures: _tab),
                    );
                  },
                ),
              ],
            ),
          ),
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.only(top: 12),
          decoration: divider,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(t('환산할 통화'), style: label),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            if (selected != null) ...[
                              CurrencyFlag(selected.currency),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: SmallSelect<String>(
                                key: const ValueKey('exchange-currency'),
                                semanticLabel: t('환산할 통화'),
                                value: selected?.currency ?? '',
                                items: [
                                  for (final r in rates)
                                    (
                                      r.currency,
                                      '${r.currency} · ${name(r.currency)}',
                                    ),
                                ],
                                onChanged: (v) => setState(
                                  () => _selection = (
                                    locale: locale,
                                    currency: v,
                                  ),
                                ),
                              ),
                            ),
                          ],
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
                          key: const ValueKey('exchange-amount'),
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
              if (invalid)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    t(
                      parseAmount(amount) < 0
                          ? '0 이상의 금액을 입력하세요.'
                          : '유효한 금액을 입력하세요.',
                    ),
                    style: OreumType.micro.copyWith(color: k.danger),
                  ),
                ),
              Container(
                margin: const EdgeInsets.only(top: 8),
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: k.fill,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Text(
                      t('예상 원화'),
                      style: OreumType.caption.copyWith(color: k.fgMuted),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        converted.isFinite
                            ? krwMoney(converted, locale, decimals: 0)
                            : '—',
                        key: const ValueKey('exchange-converted'),
                        style: OreumType.body
                            .weight(FontWeight.w700)
                            .copyWith(color: k.fg, fontFeatures: _tab),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // 원화 옆 자국 통화 — 앱의 가격 글(「12,000원」) 옆에 고른 통화의 어림값.
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.only(top: 12),
          decoration: divider,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t('원화 옆에 함께 보일 통화'), style: label),
              const SizedBox(height: 4),
              SmallSelect<String>(
                key: const ValueKey('home-currency'),
                semanticLabel: t('원화 옆에 함께 보일 통화'),
                value: pref,
                items: [
                  (
                    'auto',
                    localeCur != null
                        ? t('화면 언어에 맞춤 ({currency})', {'currency': localeCur})
                        : t('화면 언어에 맞춤 (표시 안 함)'),
                  ),
                  ('off', t('표시하지 않음')),
                  for (final code in homeCurrencies)
                    (
                      code,
                      currencyNames[code] != null
                          ? '$code · ${t(currencyNames[code]!)}'
                          : code,
                    ),
                ],
                onChanged: (v) => setState(() => home.setPref(v)),
              ),
              const SizedBox(height: 4),
              Text(
                t(
                  '앱의 가격 옆에 고른 통화의 어림값을 붙여요. 기준일 {date} 환율이며, 실제 결제 금액과 다를 수 있어요.',
                  {'date': snapshot.basisDate},
                ),
                style: micro,
              ),
            ],
          ),
        ),
        if (snapshot.provider != 'bok' ||
            snapshot.validUntil != null ||
            result.stale)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (snapshot.validUntil != null)
                  Text(
                    t('적용 기간 {start}–{end}', {
                      'start': snapshot.basisDate,
                      'end': snapshot.validUntil,
                    }),
                    style: micro.copyWith(fontFeatures: _tab),
                  ),
                if (snapshot.provider != 'bok')
                  ExternalLink(
                    url: asString(snapshot.source['url']),
                    label: snapshot.provider == 'exchangerate'
                        ? 'Rates By Exchange Rate API'
                        : t('출처: {source}', {'source': sourceName}),
                  ),
                if (result.stale)
                  TextAction(label: t('다시 불러오기'), onPressed: reload),
              ],
            ),
          ),
        ExchangeTrendChart(
          snapshot: snapshot,
          currency: selected?.currency ?? requested,
        ),
      ],
    );
  }
}
