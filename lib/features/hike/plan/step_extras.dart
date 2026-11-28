/// 일정 단계에 붙는 정보 (client/features/plan/StepExtras.tsx) — 숙소 예약
/// 링크 · 0 to 1947 챌린지 구간 인증 · 챌린지 배치 요약.
library;

import 'package:flutter/material.dart';

import '../../../app/menus.dart' show CertPrefill;
import '../../../i18n/i18n.dart';
import '../../../models/json.dart';
import '../../../models/plan.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/buttons.dart';
import '../../../ui/containers.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/pressable.dart';
import '../peaks.dart';
import '../widgets.dart';

/// bookingLinks — the booking sites' search pages for the stay (Naver /
/// Kakao open the place when ids are known). Labels are Korean keys.
List<({String label, String url})> bookingLinks(JsonMap b) {
  final name = asString(b['name']);
  final q = Uri.encodeComponent(name);
  final checkIn = asString(b['checkIn']);
  final checkOut = asString(b['checkOut']);
  final guests = jsString(b['guests']);
  final nid = asText(b['nid'] is num ? jsString(b['nid']) : b['nid']);
  final kid = asText(b['kid'] is num ? jsString(b['kid']) : b['kid']);
  return [
    (
      label: '네이버 예약',
      url: nid != null
          ? 'https://map.naver.com/p/entry/place/$nid'
          : 'https://map.naver.com/p/search/${Uri.encodeComponent('제주 $name')}',
    ),
    (
      label: 'Booking.com',
      url:
          'https://www.booking.com/searchresults.ko.html?ss=$q&checkin=$checkIn&checkout=$checkOut&group_adults=$guests&no_rooms=1',
    ),
    (
      label: 'Agoda',
      url:
          'https://www.agoda.com/ko-kr/search?textToSearch=$q&checkIn=$checkIn&los=1&rooms=1&adults=$guests',
    ),
    (
      label: '여기어때',
      url:
          'https://www.yeogi.com/domestic-accommodations?keyword=$q&checkIn=$checkIn&checkOut=$checkOut&personal=$guests',
    ),
    if (kid != null) (label: '카카오맵', url: 'https://place.map.kakao.com/$kid'),
  ];
}

class BookingLinks extends StatelessWidget {
  const BookingLinks({super.key, required this.booking});
  final JsonMap booking;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final l in bookingLinks(booking))
            Pressable(
              onTap: () => hikeOpenUrl(l.url),
              borderRadius: BorderRadius.circular(12),
              semanticLabel: context.t(l.label),
              builder: (context, s) => Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: s.hovered ? k.line : k.fill,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.t(l.label),
                      style: OreumType.caption
                          .weight(FontWeight.w500)
                          .copyWith(color: s.hovered ? k.fg : k.fgMuted),
                    ),
                    const SizedBox(width: 4),
                    OreumIcon('external-link', size: 14, color: k.fgSubtle),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 일정의 챌린지 단계: 출발점 → 도착점 · 인증하러 가기.
class ChallengeStepInfo extends StatelessWidget {
  const ChallengeStepInfo({super.key, required this.c, this.onCertify});
  final JsonMap c;
  final ValueChanged<CertPrefill>? onCertify;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final p = peakOf(asStringOrNull(c['stage']));
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (p != null) OreumBadge(peakName(p, t), tone: BadgeTone.green),
          Text(
            '${translatePublicText(t, asString(c['start']))} → ${translatePublicText(t, asString(c['end']))}',
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
          if (onCertify != null)
            OreumButton(
              size: ButtonSize.sm,
              variant: ButtonVariant.soft,
              onPressed: () => onCertify!(
                CertPrefill(courseId: asStringOrNull(c['courseId'])),
              ),
              child: Text(t('인증하기')),
            ),
        ],
      ),
    );
  }
}

typedef Placed = ({int day, int idx, String courseName, String? substitute});

/// planPlacements — which plan days carry each stage (stage id → days).
Map<String, List<Placed>> planPlacements(Plan plan) {
  final out = <String, List<Placed>>{};
  final ch = plan.challenge;
  if (ch != null) {
    final byDay = asMaps(ch['byDay']);
    for (var i = 0; i < byDay.length; i++) {
      final d = byDay[i];
      for (final s in asMaps(d['stages'])) {
        final stage = asText(s['stage']);
        if (stage == null) continue;
        (out[stage] ??= []).add((
          day: asInt(d['day']),
          idx: i,
          courseName: asString(s['courseName']),
          substitute: asStringOrNull(s['substitute']),
        ));
      }
    }
  } else {
    final days = plan.days;
    for (var i = 0; i < days.length; i++) {
      for (final s in days[i].steps) {
        final c = s.challenge;
        final stage = asText(c?['stage']);
        if (c == null || stage == null) continue;
        (out[stage] ??= []).add((
          day: days[i].day,
          idx: i,
          courseName: asString(c['courseName']),
          substitute: asStringOrNull(c['substitute']),
        ));
      }
    }
  }
  return out;
}

/// 일정 결과의 0 to 1947 챌린지 단계 배치.
class ChallengePlanCard extends StatelessWidget {
  const ChallengePlanCard({
    super.key,
    required this.plan,
    required this.onDay,
    this.onGo,
    this.review = false,
  });
  final Plan plan;
  final ValueChanged<int> onDay;
  final VoidCallback? onGo;
  final bool review;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final placedAt = planPlacements(plan);
    final count = placedAt.length;
    final ch = plan.challenge;
    final selected = asStrings(ch?['selected']);
    final unplaced = asList(ch?['unplaced']);
    final wide = context.screen.sm;

    Widget item(Peak p) {
      final at = placedAt[p.id];
      final sel = selected.contains(p.id);
      final circle = Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: at != null
              ? k.primary
              : sel
              ? k.warningWeak
              : k.fill,
        ),
        child: OreumIcon(
          at != null
              ? 'check'
              : sel
              ? 'alert'
              : 'minus',
          size: 14,
          strokeWidth: at != null ? 3 : 2.4,
          color: at != null
              ? Colors.white
              : sel
              ? k.warning
              : k.fgDisabled,
        ),
      );
      final names = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            p.peak,
            style: OreumType.label
                .weight(FontWeight.w700)
                .copyWith(color: at != null ? k.primaryStrong : k.fg),
          ),
          Text(
            '${t(p.place)} (${p.elev})',
            style: OreumType.caption.copyWith(color: k.fgSubtle),
          ),
        ],
      );
      final days = Wrap(
        spacing: 4,
        runSpacing: 4,
        alignment: wide ? WrapAlignment.start : WrapAlignment.end,
        children: at != null
            ? [
                for (final a in at)
                  Pressable(
                    onTap: () => onDay(a.idx),
                    borderRadius: BorderRadius.circular(8),
                    semanticLabel: t('{n}일차', {'n': a.day}),
                    builder: (context, s) => Container(
                      constraints: const BoxConstraints(minHeight: 32),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: s.hovered ? k.fillWeak : k.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: k.line),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            t('{n}일차', {'n': a.day}),
                            style: OreumType.caption
                                .weight(FontWeight.w600)
                                .copyWith(color: k.textPrimary),
                          ),
                          OreumIcon(
                            'chevron-right',
                            size: 14,
                            color: k.textPrimary,
                          ),
                        ],
                      ),
                    ),
                  ),
              ]
            : [
                Text(
                  sel ? t('불가') : '—',
                  style: OreumType.caption
                      .weight(FontWeight.w500)
                      .copyWith(color: sel ? k.warning : k.fgDisabled),
                ),
              ],
      );
      return Padding(
        padding: wide
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 12)
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: wide
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  circle,
                  const SizedBox(height: 8),
                  names,
                  const SizedBox(height: 8),
                  days,
                ],
              )
            : Row(
                children: [
                  circle,
                  const SizedBox(width: 12),
                  Expanded(child: names),
                  const SizedBox(width: 12),
                  Flexible(child: days),
                ],
              ),
      );
    }

    final list = Container(
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: wide
          ? IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < peaks.length; i++) ...[
                    if (i > 0) VerticalDivider(width: 1, color: k.line),
                    Expanded(child: item(peaks[i])),
                  ],
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < peaks.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: k.line),
                  item(peaks[i]),
                ],
              ],
            ),
    );

    return Container(
      padding: EdgeInsets.all(wide ? 20 : 16),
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
            spacing: 12,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text.rich(
                    TextSpan(
                      style: OreumType.bodyLg
                          .weight(FontWeight.w700)
                          .copyWith(color: k.fg),
                      children: [
                        TextSpan(text: t('0 to 1947 챌린지')),
                        TextSpan(
                          text: '  ${t('{n}/5단계', {'n': count})}',
                          style: OreumType.label
                              .weight(FontWeight.w600)
                              .copyWith(color: k.textPrimary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    review
                        ? t('이 일정에 들어 있는 단계입니다.')
                        : t('이 일정에서 인증할 수 있는 단계입니다. 일차를 누르면 그날 일정이 열립니다.'),
                    style: UiText.desc(k),
                  ),
                ],
              ),
              if (onGo != null)
                OreumButton(
                  size: ButtonSize.sm,
                  variant: ButtonVariant.secondary,
                  onPressed: onGo,
                  child: Text(t('챌린지 보기')),
                ),
            ],
          ),
          const SizedBox(height: 16),
          list,
          if (unplaced.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                t('일부 코스는 이 기간에 넣을 수 없습니다.'),
                style: OreumType.caption.copyWith(color: k.warning),
              ),
            ),
          if (!review && ch == null && count < 5)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                t('올레길·한라산둘레길·윗세오름 등을 더 담으려면 「상세 조건」의 산 코스에서 단계를 고르세요.'),
                style: OreumType.caption.copyWith(color: k.fgSubtle),
              ),
            ),
        ],
      ),
    );
  }
}
