/// 제주 환전소 (client/features/home/JejuExchangeGuide.tsx).
library;

import 'package:flutter/material.dart';

import '../../../i18n/i18n.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import 'exchange_parts.dart';

const _airportSource =
    'https://www.airport.co.kr/jeju/cms/frCon/index.do?MENU_ID=160&acd=A1103';

class ExchangeDesk {
  const ExchangeDesk({
    required this.id,
    required this.area,
    required this.name,
    required this.address,
    required this.location,
    required this.hours,
    this.note = '',
    required this.phone,
    required this.source,
  });
  final String id, area, name, address, location, hours, note, phone, source;

  String get mapUrl =>
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('$name $address')}';
  String get tel => 'tel:${phone.replaceAll('-', '')}';
}

const exchangeDesks = <ExchangeDesk>[
  ExchangeDesk(
    id: 'jeju-bank-airport',
    area: 'airport',
    name: '제주은행 제주공항 환전소',
    address: '제주시 공항로 2',
    location: '국제선 1층 · 일반구역',
    hours: '평일 09:00–16:00',
    phone: '+82-64-746-0607',
    source: _airportSource,
  ),
  ExchangeDesk(
    id: 'shinhan-airport',
    area: 'airport',
    name: '신한은행 제주공항 환전소',
    address: '제주시 공항로 2',
    location: '국제선 1층 · 일반구역',
    hours: '평일 09:00–16:00',
    note: '점심시간에는 운영하지 않습니다. 정확한 시간은 전화로 확인하세요.',
    phone: '+82-64-747-3825',
    source: _airportSource,
  ),
  ExchangeDesk(
    id: 'moneybox-jeju',
    area: 'city',
    name: '머니박스 제주지점',
    address: '제주시 원노형4길 1, 에코메르 102호',
    location: '노형동 · 외화 현찰을 원화로 환전',
    hours: '월–토 10:00–20:00 · 일 10:00–18:00',
    phone: '+82-64-743-8887',
    source: 'https://m-box.com/branch/jeju',
  ),
  ExchangeDesk(
    id: 'moneybox-dongmun',
    area: 'city',
    name: '머니박스 제주동문시장점',
    address: '제주시 관덕로 64, 명가빌딩 1층',
    location: '동문시장 · 외화 현찰을 원화로 환전',
    hours: '매일 09:30–21:00',
    phone: '+82-64-755-8881',
    source: 'https://m-box.com/branch/jeju-dongmun-market',
  ),
];

class JejuExchangeGuide extends StatefulWidget {
  const JejuExchangeGuide({super.key});

  @override
  State<JejuExchangeGuide> createState() => _JejuExchangeGuideState();
}

class _JejuExchangeGuideState extends State<JejuExchangeGuide> {
  String _area = 'airport';

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final micro = OreumType.micro.copyWith(color: k.fgSubtle, height: 1.625);
    return Column(
      key: const ValueKey('jeju-exchange-guide'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Text(
          t('제주에서 외화를 원화로 바꾸기'),
          style: OreumType.caption
              .weight(FontWeight.w600)
              .copyWith(color: k.fg),
        ),
        const SizedBox(height: 4),
        Text(
          t('여권 등 신분증을 준비하고, 방문 전 취급 통화·권종과 영업시간을 확인하세요.'),
          style: OreumType.micro.copyWith(color: k.fgMuted, height: 1.625),
        ),
        const SizedBox(height: 12),
        PressGroup<String>(
          value: _area,
          options: [('airport', t('제주공항')), ('city', t('제주시내'))],
          onChanged: (v) => setState(() => _area = v),
        ),
        for (final d in exchangeDesks.where((d) => d.area == _area))
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: k.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t(d.name),
                  style: OreumType.caption
                      .weight(FontWeight.w600)
                      .copyWith(color: k.fg),
                ),
                const SizedBox(height: 4),
                Text(
                  t(d.location),
                  style: OreumType.micro
                      .weight(FontWeight.w500)
                      .copyWith(color: k.primary),
                ),
                const SizedBox(height: 8),
                Text(
                  t(d.address),
                  style: OreumType.micro.copyWith(color: k.fgMuted),
                ),
                const SizedBox(height: 4),
                Text(
                  t(d.hours),
                  style: OreumType.micro.copyWith(color: k.fgMuted),
                ),
                if (d.note.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(t(d.note), style: micro),
                  ),
                ExternalLink(url: d.tel, label: d.phone, color: k.fg),
                Wrap(
                  spacing: 16,
                  children: [
                    ExternalLink(
                      url: d.mapUrl,
                      label: t('지도 보기'),
                      color: k.primary,
                      bold: true,
                    ),
                    ExternalLink(url: d.source, label: t('공식 안내')),
                  ],
                ),
              ],
            ),
          ),
        if (_area == 'airport')
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: k.fill,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              t(
                '위 공항 창구는 일반구역에 있습니다. 국제선 출국장·면세구역 환전소는 항공편과 출입 조건에 따라 이용이 제한됩니다.',
              ),
              style: OreumType.micro.copyWith(color: k.fgMuted, height: 1.625),
            ),
          ),
        const SizedBox(height: 12),
        Text(
          t('각 환전소의 환율과 수수료는 다릅니다. 한국은행·하나은행 표시 환율로 거래를 보장하지 않습니다.'),
          style: micro,
        ),
        const SizedBox(height: 4),
        Text(t('영업시간은 한국시간이며 공휴일·현장 사정에 따라 달라질 수 있습니다.'), style: micro),
        const SizedBox(height: 4),
        Text(t('공식 안내 확인: {date}', {'date': '2026-11-18'}), style: micro),
      ],
    );
  }
}
