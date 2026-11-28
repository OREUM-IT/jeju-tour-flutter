/// 글에 붙은 일정 (client/features/community/CommunityItineraryCard.tsx).
library;

import 'package:flutter/material.dart';

import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/pressable.dart';
import 'community_model.dart';

class ItineraryCard extends StatefulWidget {
  const ItineraryCard({super.key, required this.trip});
  final CommunityItinerary trip;

  @override
  State<ItineraryCard> createState() => _ItineraryCardState();
}

class _ItineraryCardState extends State<ItineraryCard> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final trip = widget.trip;
    final day = trip.days[_index.clamp(0, trip.days.length - 1)];
    final range =
        trip.startDate.isNotEmpty &&
            trip.endDate.isNotEmpty &&
            trip.endDate != trip.startDate
        ? '${trip.startDate} – ${trip.endDate}'
        : trip.startDate;
    return Semantics(
      container: true,
      label: t('불러온 여행 일정'),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: k.fillWeak,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: k.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t(trip.kind == 'hike' ? '한라산 등반 일정' : '코스 빌더 일정'),
              style: OreumType.caption
                  .weight(FontWeight.w600)
                  .copyWith(color: k.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              trip.title,
              style: OreumType.label
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
            const SizedBox(height: 4),
            Text(
              range.isNotEmpty ? range : t('날짜가 저장되지 않은 일정'),
              style: OreumType.micro.copyWith(color: k.fgSubtle),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Semantics(
                label: t('일차'),
                child: Row(
                  children: [
                    for (var i = 0; i < trip.days.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Pressable(
                        onTap: () => setState(() => _index = i),
                        selected: i == _index,
                        borderRadius: BorderRadius.circular(99),
                        builder: (_, s) => Container(
                          constraints: const BoxConstraints(minHeight: 40),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: i == _index ? k.primary : k.surface,
                            borderRadius: BorderRadius.circular(99),
                            border: i == _index
                                ? null
                                : Border.all(color: k.line),
                          ),
                          child: Text(
                            trip.days[i].date.isNotEmpty
                                ? trip.days[i].date
                                : t('{n}일차', {'n': trip.days[i].day}),
                            style: OreumType.caption
                                .weight(FontWeight.w600)
                                .copyWith(
                                  color: i == _index ? Colors.white : k.fgMuted,
                                ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < day.stops.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 20,
                        child: Text(
                          '${i + 1}',
                          style: OreumType.caption
                              .weight(FontWeight.w600)
                              .copyWith(color: k.textPrimary),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              day.stops[i].name,
                              style: OreumType.caption
                                  .weight(FontWeight.w600)
                                  .copyWith(color: k.fg),
                            ),
                            if (day.stops[i].category.isNotEmpty)
                              Text(
                                t(day.stops[i].category),
                                style: OreumType.micro.copyWith(
                                  color: k.fgSubtle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Text(
              t('글을 쓸 때 불러온 일정입니다. 나중에 내 여행을 고쳐도 이 글의 일정은 그대로입니다.'),
              style: OreumType.micro.copyWith(color: k.fgSubtle),
            ),
          ],
        ),
      ),
    );
  }
}
