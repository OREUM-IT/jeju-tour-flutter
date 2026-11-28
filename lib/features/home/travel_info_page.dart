/// 홈 여행정보 화면 (client/features/home/TravelInfoPage.tsx) — 날씨 · 환율 ·
/// 면세점 · 시티투어 one screen each.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../app/menus.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/app_screen.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/page_scroll.dart';
import '../weather/entry.dart';
import 'duty_free.dart';
import 'exchange/exchange_parts.dart';
import 'exchange/exchange_rates.dart';
import 'home_logic.dart';
import 'home_parts.dart';
import 'places_view.dart';

const travelInfoTitle = <TravelInfoKind, String>{
  TravelInfoKind.weather: '제주 날씨',
  TravelInfoKind.exchange: '환율·환전소',
  TravelInfoKind.duty: '제주 면세점',
  TravelInfoKind.tour: '제주 시티투어',
};

class TravelInfoPage extends ConsumerWidget {
  const TravelInfoPage({super.key, required this.kind});
  final TravelInfoKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final intents = ref.read(appIntentsProvider);
    final today = ref.watch(kstClockProvider).today;
    return PageScroll(
      padding: EdgeInsets.only(top: context.screen.md ? 16 : 0, bottom: 64),
      children: [
        AppTopBar(
          title: context.t(travelInfoTitle[kind]!),
          backLabel: context.t('뒤로'),
          onBack: intents.closeTravelInfo,
        ),
        const SizedBox(height: 24),
        switch (kind) {
          TravelInfoKind.weather => Section(
            title: context.t('오늘 제주 날씨'),
            meta: dateLabel(today),
            action: OreumTextButton(
              onPressed: () => intents.goHike(HikeTab.weather),
              label: context.t('실시간 기상 보기'),
            ),
            child: const HomeWeatherBoardEntry(),
          ),
          TravelInfoKind.exchange => ExchangeRates(key: ValueKey(today)),
          TravelInfoKind.duty => const DutyFree(),
          TravelInfoKind.tour => const CityTourSection(),
        },
      ],
    );
  }
}

/// 제주 시티투어 — official tours whose stops can go into the course builder.
class CityTourSection extends ConsumerWidget {
  const CityTourSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final intents = ref.read(appIntentsProvider);
    final k = context.tokens;
    final t = context.t;
    return PlacesBuilder(
      builder: (context, res) {
        final tours = [
          for (final x in cityTours) (x, matchStops(x.stops, res.places)),
        ];
        final dt = OreumType.caption.weight(FontWeight.w500).copyWith(color: k.fgSubtle);
        final dd = OreumType.caption.copyWith(color: k.fgMuted);
        return Section(
          title: t('제주 시티투어'),
          desc: t('버스 시간에 맞춰 도는 공식 시티투어 — 경유지를 코스 빌더에 담을 수 있어요'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (res.loading && res.data == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    t('장소를 불러오는 중…'),
                    style: OreumType.label.copyWith(color: k.fgSubtle),
                  ),
                ),
              if (res.error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '${t('장소 목록을 불러오지 못했습니다')}: ${t(res.error!)}',
                    style: OreumType.label.copyWith(color: k.danger),
                  ),
                ),
              SimpleGrid(
                columns: context.screen.md ? 2 : 1,
                children: [
                  for (final (x, matched) in tours)
                    Container(
                      key: ValueKey('tour-${x.kind}'),
                      padding: EdgeInsets.all(context.screen.sm ? 20 : 16),
                      decoration: BoxDecoration(
                        color: k.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: k.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Kicker(t(x.kind)),
                          const SizedBox(height: 4),
                          Text(
                            t(x.name),
                            style: OreumType.bodyLg
                                .weight(FontWeight.w700)
                                .copyWith(color: k.fg),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [for (final g in x.tags) OreumTag(t(g))],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            t(x.route),
                            style: OreumType.label.copyWith(
                              color: k.fgMuted,
                              height: 1.625,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (final (label, value) in [
                            ('탑승', t(x.board)),
                            ('운행', x.time),
                            ('요금', t(x.fare)),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(t(label), style: dt),
                                  const SizedBox(width: 12),
                                  Expanded(child: Text(value, style: dd)),
                                ],
                              ),
                            ),
                          Expanded(
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: ExternalLink(
                                url: x.url,
                                label: '${t('홈페이지')} ↗',
                                color: k.textPrimary,
                                bold: true,
                                style: OreumType.label,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          OreumButton.icon(
                            key: ValueKey('tour-load-${x.kind}'),
                            size: ButtonSize.lg,
                            block: true,
                            icon: 'plus',
                            onPressed: matched.isEmpty
                                ? null
                                : () => intents.loadCourse([
                                    for (final p in matched) p.id,
                                  ]),
                            child: Text(t('코스빌더에 넣기')),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
