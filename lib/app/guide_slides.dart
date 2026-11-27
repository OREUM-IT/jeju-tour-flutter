/// 이용안내 슬라이드 (components/GuideSlides.tsx) — 9 slides, each a title,
/// why-text, optional 「열기」 link and a small mock screen drawn with tokens
/// (so it follows 화이트 · 블랙 · 한라봉). The mocks are simplified versions
/// of the web's; every visible string is the web's Korean key.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n/i18n.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../ui/buttons.dart';
import '../ui/containers.dart';
import '../ui/modal.dart';
import '../ui/pressable.dart';
import 'menus.dart';

/// challenge/peaks.ts PEAKS — [peak, place key, elevation].
const guidePeaks = <(String, String, String)>[
  ('Zero-Peak', '올레길', '0m'),
  ('600-Peak', '한라산둘레길', '600m'),
  ('1100-Peak', '어승생악·사라오름', '1,100m'),
  ('1700-Peak', '윗세오름', '1,700m'),
  ('1947-Peak', '백록담', '1,947m'),
];

enum GuideMock {
  home,
  course,
  agent,
  assistant,
  pick,
  query,
  result,
  cert,
  route,
}

class GuideSlide {
  const GuideSlide(this.title, this.why, this.mock, {this.go, this.goLabel});
  final String title;
  final String why;
  final GuideMock mock;
  final AppView? go;
  final String? goLabel;
}

const guideSlides = <GuideSlide>[
  GuideSlide(
    '테마로 제주 고르기',
    '테마에서 바다·힐링·맛집·레저·문화·드라마를 고르세요. 한라산 등반과 챌린지도 테마 안에서 열 수 있어요. 마음에 드는 장소를 담은 뒤 「코스 만들기」에서 일정을 완성하세요.',
    GuideMock.home,
    go: AppView.theme,
    goLabel: '테마 열기',
  ),
  GuideSlide(
    '코스 빌더로 일정 만들기',
    '제주 명소·맛집·카페·숙소·올레를 「+」로 담으면, 달력에서 고른 날짜와 항공·배·렌트카 설정에 맞춰 일자별 동선·도착 시각·날씨를 자동으로 계산합니다. 추천 코스 불러오기, 동선 정리, 플랜 저장도 됩니다.',
    GuideMock.course,
    go: AppView.course,
    goLabel: '코스 만들기',
  ),
  GuideSlide(
    'AI 맞춤 추천 — 설문으로 장소 후보 받기',
    '테마의 「맞춤 여행 설문」에 날짜·동행·관심 테마·피하고 싶은 것을 답한 뒤 「AI 장소 후보 확인」을 누르면, AI가 앱의 장소 가운데 조건에 맞는 곳과 고른 이유를 보여 줍니다. 마음에 드는 후보는 바로 코스에 담고, 결과는 로그인한 계정의 「AI 추천 기록」에 최근 20개까지 저장돼요. (로그인 회원 전용)',
    GuideMock.agent,
    go: AppView.theme,
    goLabel: '맞춤 여행 설문 열기',
  ),
  GuideSlide(
    'AI에게 말로 묻기 — 여행 비서 · 취향 상담',
    '「코스 만들기」의 ✨ 여행 비서에게 「부모님이랑 2박 3일, 비 오면 실내로」처럼 말하면 날씨·혼잡을 따져 코스를 짜거나 고쳐 주고, 「이 코스로 바꾸기」 한 번이면 일정에 들어갑니다. 맛집 기행의 「취향 상담」에서는 유튜버 소개와 네이버 리뷰를 바탕으로 맛집·카페를 골라 줘요. 외국어 화면이면 그 언어로, 한국어 화면에서 외국어로 물으면 물은 언어로 답하고, 가격 옆에는 자국 통화 어림값이 붙습니다.',
    GuideMock.assistant,
    go: AppView.course,
    goLabel: '여행 비서 열기',
  ),
  GuideSlide(
    '한라산 테마 — 무엇을 할지 고르기',
    '「한라산」 테마에는 등반 플래너·0 to 1947 챌린지·코스 그리기·실시간 기상이 있습니다. 등반 플래너에서는 챌린지에 참여할지, 한라산 등반 일정만 짤지 먼저 정하고, 챌린지를 고르면 도전할 단계(Zero-Peak ~ 1947-Peak)를 복수로 고를 수 있습니다.',
    GuideMock.pick,
    go: AppView.plan,
    goLabel: '등반 플래너 열기',
  ),
  GuideSlide(
    '조건 넣고 조회',
    '기간·출발일·렌터카/버스만 맞춘 뒤 「일정 조회」를 누릅니다. 가고 싶은 곳은 「상세 조건」에 넣으면 됩니다.',
    GuideMock.query,
  ),
  GuideSlide(
    '하루 동선 확인',
    '1일차·2일차 줄을 누르면 그날 시간표가 열리고, 옆 지도에 같은 동선이 표시됩니다. 완봉 날은 초록, 올레 날은 바다색입니다.',
    GuideMock.result,
  ),
  GuideSlide(
    '0 to 1947 챌린지',
    'Zero-Peak · 올레길 (0m)에서 1947-Peak · 백록담 (1,947m)까지 5단계를 하나씩 오르는 도전입니다. 일정 속 「인증하기」 또는 메뉴 「0 to 1947 챌린지」에서 출발점·도착점을 GPS·사진으로 인증하면 골드·실버·브론즈·완주 배지가 붙고, 5단계를 모두 채우면 명예의 전당에 오릅니다.',
    GuideMock.cert,
    go: AppView.cert,
    goLabel: '챌린지 열기',
  ),
  GuideSlide(
    '코스 직접 그리기',
    '플래너 동선 외에 걷거나 자전거로 가고 싶은 길이 있으면 「코스 그리기」에서 지도를 눌러 점을 찍습니다. 거리·고도·경사가 바로 계산되고, 일정을 만든 뒤에는 그날 동선도 불러올 수 있습니다.',
    GuideMock.route,
    go: AppView.route,
    goLabel: '코스 그리기 열기',
  ),
];

/// Opens the guide. [onGo] navigates after the modal closed.
Future<void> showGuideSlides(
  BuildContext context, {
  required void Function(AppView view) onGo,
}) => showOreumModal<void>(
  context,
  title: context.t('이용안내'),
  size: ModalSize.xl,
  routeSettings: const RouteSettings(name: 'guide'),
  builder: (ctx) => GuideSlidesBody(
    onGo: (v) {
      Navigator.of(ctx).pop();
      onGo(v);
    },
  ),
);

class GuideSlidesBody extends StatefulWidget {
  const GuideSlidesBody({super.key, required this.onGo});
  final void Function(AppView view) onGo;

  @override
  State<GuideSlidesBody> createState() => _GuideSlidesBodyState();
}

class _GuideSlidesBodyState extends State<GuideSlidesBody> {
  int _i = 0;

  void _to(int n) =>
      setState(() => _i = n.clamp(0, guideSlides.length - 1).toInt());

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final s = guideSlides[_i];
    final last = _i == guideSlides.length - 1;
    final dots = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var n = 0; n < guideSlides.length; n++)
          Pressable(
            onTap: () => _to(n),
            semanticLabel: context.t('{n}번째 안내', {'n': n + 1}),
            selected: n == _i,
            borderRadius: BorderRadius.circular(999),
            builder: (_, st) => SizedBox(
              height: 32,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: n == _i ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: n == _i
                          ? k.primary
                          : k.fgDisabled.withValues(
                              alpha: st.hovered ? .7 : .4,
                            ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _to(_i + 1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _to(_i - 1),
      },
      child: Focus(
        autofocus: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Kicker('${_i + 1} / ${guideSlides.length}'),
            const SizedBox(height: 4),
            Text(
              context.t(s.title),
              style: OreumType.bodyLg
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
            const SizedBox(height: 4),
            Text(
              context.t(s.why),
              style: OreumType.label.copyWith(color: k.fgMuted),
            ),
            if (s.go != null)
              Align(
                alignment: Alignment.centerLeft,
                child: OreumTextButton(
                  onPressed: () => widget.onGo(s.go!),
                  label: context.t(s.goLabel!),
                ),
              ),
            const SizedBox(height: 16),
            GuideMockScreen(s.mock),
            const SizedBox(height: 20),
            dots,
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OreumButton(
                    onPressed: _i == 0 ? null : () => _to(_i - 1),
                    variant: ButtonVariant.secondary,
                    size: ButtonSize.lg,
                    block: true,
                    child: Text(context.t('이전')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: OreumButton(
                    onPressed: last
                        ? () => widget.onGo(AppView.home)
                        : () => _to(_i + 1),
                    size: ButtonSize.lg,
                    block: true,
                    child: Text(context.t(last ? '홈으로 시작하기' : '다음')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The mock screen inside a browser frame with the primary callouts.
class GuideMockScreen extends StatelessWidget {
  const GuideMockScreen(this.mock, {super.key});
  final GuideMock mock;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    String t(String key, [Map<String, Object?>? v]) => context.t(key, v);
    String day(int n, List<String> parts) => [
      t('{n}일차', {'n': n}),
      ...parts,
    ].join(' · ');
    final peaks = [
      for (final (peak, place, elev) in guidePeaks)
        (peak, '${t(place)} ($elev)'),
    ];
    final (callouts, body) = switch (mock) {
      GuideMock.home => (
        ['① 홈에서 테마를 고르면 그 장소들이 지도·목록으로 열립니다'],
        <Widget>[
          _MockWrap([
            for (final (e, l) in const [
              ('🌊', '바다'),
              ('🌿', '힐링'),
              ('🍽️', '맛집'),
              ('🏄', '레저·스포츠'),
              ('🏛️', '문화·예술'),
              ('🎬', '드라마'),
              ('⛰️', '한라산'),
            ])
              '$e ${t(l)}',
          ]),
          _MockCard(t('지금 인기 관광지'), [
            for (final (i, n) in const ['성산일출봉', '협재해수욕장', '천지연폭포'].indexed)
              '${i + 1} ${t(n)}',
          ]),
          _MockCard(t('추천 코스'), [
            for (final n in const ['동부 해안 하루', '서귀포 하루', '한라산 완봉 2박 3일']) t(n),
          ]),
        ],
      ),
      GuideMock.course => (
        ['① 지도·목록에서 「+」로 장소를 담습니다', '② 일정 정보 입력 → 장소 담기 → 일정 생성'],
        <Widget>[
          const _MockMap(numbered: true),
          _MockCard(
            day(1, [
              t('{m}월 {d}일', {'m': 11, 'd': 16}),
            ]),
            [
              '09:40 ${t('성산일출봉')}',
              '11:50 ${t('섭지코지')}',
              '13:20 ${t('점심')} · ${t('맛집')}',
              '15:00 ${t('비자림')}',
            ],
          ),
          _MockButton(t('코스 저장')),
        ],
      ),
      GuideMock.agent => (
        ['① 설문에 날짜·동행·관심 테마를 답합니다', '② 「AI 장소 후보 확인」 → 조건에 맞는 곳과 그 이유'],
        <Widget>[
          _MockCard(t('맞춤 여행 설문'), [
            '${nightsLabel(2)} · ${t('{m}월 {d}일', {'m': 11, 'd': 22})}',
            t('부모님과 {n}명', {'n': 3}),
            [
              for (final x in const ['바다', '문화', '맛집']) t(x),
            ].join(' · '),
            t('비 오면 실내'),
          ]),
          _MockCard(t('AI 장소 후보'), [
            for (final (n, why) in const [
              ('국립제주박물관', '실내 · 부모님 동행에 맞음'),
              ('협재해수욕장', '관심 테마 1순위 바다'),
              ('동문재래시장', '맛집 · 비 와도 가능'),
            ])
              '✓ ${t(n)} — ${t(why)}',
          ]),
          _MockButton(t('AI 후보 코스에 담기')),
          _MockNote(t('내 AI 추천 기록에 자동 저장 (최근 {n}개)', {'n': 20})),
        ],
      ),
      GuideMock.assistant => (
        ['① 코스 만들기의 ✨ 여행 비서에게 말로 부탁합니다', '② 맛집 기행의 취향 상담 — 맛집 · 카페'],
        <Widget>[
          _MockBubble(t('부모님이랑 2박 3일, 비 오면 실내 위주로 짜 줘'), mine: true),
          _MockBubble(t('1일차는 실내 박물관 위주로, 2일차는 날씨 보고 바다로… 이동이 짧게 묶었어요.')),
          _MockWrap([
            for (final c in const ['국립제주박물관', '아쿠아플라넷 제주']) '📍 ${t(c)}',
          ]),
          _MockButton(t('이 코스로 바꾸기 ({n}곳)', {'n': 12})),
          _MockCard('🍜 ${t('맛집')} · ☕ ${t('카페 상담')}', [
            t('서귀포 갈치 요리, 부모님과'),
            '${t('순살 은갈치조림')} — ${t('{fare}원', {'fare': '15,000'})}',
            t('유튜버 소개 · 네이버 리뷰'),
          ]),
        ],
      ),
      GuideMock.pick => (
        ['① 챌린지에 참여할지, 등반 일정만 짤지 고릅니다'],
        <Widget>[
          _MockSegment([t('챌린지 참여'), t('등반 일정만')]),
          _MockNote(t('도전할 챌린지 단계 (복수 선택)'), strong: true),
          _MockPeaks(peaks, on: const {3, 4}),
          _MockNote(t('선택한 단계를 여행 일정 안에 배치해 드려요.')),
        ],
      ),
      GuideMock.query => (
        ['② 며칠·출발일·렌터카/버스를 고른 뒤 「일정 조회」'],
        <Widget>[
          _MockNote(t('기간 · 출발'), strong: true),
          _MockWrap([for (var n = 1; n <= 4; n++) nightsLabel(n)], on: 2),
          _MockCard('${t('출발일')} 2026-10-26', const []),
          _MockSegment([t('렌터카'), t('버스')]),
          _MockButton(t('일정 조회')),
        ],
      ),
      GuideMock.result => (
        ['③ 일차 한 줄을 누르면 그날 시간표가 열립니다', '지도에서 동선을 확인'],
        <Widget>[
          _MockCard('', [
            day(1, [t('공항'), t('동문시장')]),
            day(2, [t('백록담 (단독)')]),
            day(3, [
              t('올레 {n}코스', {'n': 8}),
              t('산방산'),
            ]),
            day(4, [t('어승생악'), t('한림')]),
          ], on: 1),
          const _MockMap(),
        ],
      ),
      GuideMock.cert => (
        ['④ 「한라산」 테마의 「0 to 1947 챌린지」에서 GPS·사진으로 인증'],
        <Widget>[
          _MockPeaks(peaks, on: const {4}),
          _MockWrap([
            for (final (e, b) in const [
              ('🥇', '골드'),
              ('🥈', '실버'),
              ('🥉', '브론즈'),
              ('🎖️', '완주'),
            ])
              '$e ${t(b)}',
          ]),
          _MockNote(t('출발점 → 도착점을 같은 날 인증하면 배지가 붙고, 내 진행 현황에 쌓입니다.')),
        ],
      ),
      GuideMock.route => (
        ['⑤ 「코스 그리기」에서 지도를 눌러 걷는 길을 직접 그립니다'],
        <Widget>[
          _MockSegment([t('걷기'), t('자전거')]),
          const _MockMap(),
        ],
      ),
    };
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: k.fillWeak,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: k.fgDisabled.withValues(alpha: .4),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                const SizedBox(width: 2),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: k.fill,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '오름잇 (OREUM IT)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OreumType.micro.copyWith(
                        fontSize: 10,
                        color: k.fgSubtle,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: k.line),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final c in callouts) _Callout(t(c))],
                ),
                for (final w in body) ...[const SizedBox(height: 8), w],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

TextStyle _mockText(OreumTokens k, {bool strong = false, Color? color}) =>
    OreumType.micro
        .copyWith(fontSize: 11, height: 1.35, color: color ?? k.fgMuted)
        .weight(strong ? FontWeight.w700 : FontWeight.w400);

class _Callout extends StatelessWidget {
  const _Callout(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      constraints: const BoxConstraints(maxWidth: 260),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: k.primary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text, style: _mockText(k, strong: true, color: Colors.white)),
    );
  }
}

class _MockWrap extends StatelessWidget {
  const _MockWrap(this.items, {this.on});
  final List<String> items;
  final int? on;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (i, s) in items.indexed)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: i == on ? k.primaryWeak : k.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: i == on ? k.primaryWeak : k.line),
            ),
            child: Text(
              s,
              style: _mockText(
                k,
                strong: i == on,
                color: i == on ? k.primaryStrong : k.fg,
              ),
            ),
          ),
      ],
    );
  }
}

class _MockCard extends StatelessWidget {
  const _MockCard(this.title, this.rows, {this.on});
  final String title;
  final List<String> rows;
  final int? on;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
              child: Text(
                title,
                style: _mockText(k, strong: true, color: k.fg),
              ),
            ),
          for (final (i, r) in rows.indexed)
            Container(
              color: i == on ? k.primaryWeak : null,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                r,
                style: _mockText(
                  k,
                  strong: i == on,
                  color: i == on ? k.primaryStrong : null,
                ),
              ),
            ),
          if (rows.isNotEmpty) const SizedBox(height: 2),
        ],
      ),
    );
  }
}

class _MockButton extends StatelessWidget {
  const _MockButton(this.label);
  final String label;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: k.primary,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: _mockText(k, strong: true, color: Colors.white),
      ),
    );
  }
}

class _MockNote extends StatelessWidget {
  const _MockNote(this.text, {this.strong = false});
  final String text;
  final bool strong;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Text(
      text,
      style: _mockText(k, strong: strong, color: strong ? k.fg : k.fgSubtle),
    );
  }
}

class _MockSegment extends StatelessWidget {
  const _MockSegment(this.items);
  final List<String> items;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: k.fill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          for (final (i, s) in items.indexed)
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 4),
                alignment: Alignment.center,
                decoration: i == 0
                    ? BoxDecoration(
                        color: k.surface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: k.line),
                      )
                    : null,
                child: Text(
                  s,
                  style: _mockText(
                    k,
                    strong: i == 0,
                    color: i == 0 ? k.fg : null,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MockPeaks extends StatelessWidget {
  const _MockPeaks(this.peaks, {required this.on});
  final List<(String, String)> peaks;
  final Set<int> on;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Row(
      children: [
        for (final (i, (peak, place)) in peaks.indexed) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
              decoration: BoxDecoration(
                color: on.contains(i) ? k.primaryWeak : k.fill,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Column(
                children: [
                  Text(
                    peak,
                    textAlign: TextAlign.center,
                    style: _mockText(
                      k,
                      strong: true,
                      color: on.contains(i) ? k.primaryStrong : k.fg,
                    ).copyWith(fontSize: 9),
                  ),
                  Text(
                    place,
                    textAlign: TextAlign.center,
                    style: _mockText(k).copyWith(fontSize: 8),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MockBubble extends StatelessWidget {
  const _MockBubble(this.text, {this.mine = false});
  final String text;
  final bool mine;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: .85,
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: mine ? k.primary : k.fill,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            text,
            style: _mockText(k, color: mine ? Colors.white : k.fg),
          ),
        ),
      ),
    );
  }
}

/// 가짜 지도 — fill background, two faint roads and the primary route.
class _MockMap extends StatelessWidget {
  const _MockMap({this.numbered = false});
  final bool numbered;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 96,
        child: CustomPaint(
          painter: _MockMapPainter(k, numbered: numbered),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _MockMapPainter extends CustomPainter {
  _MockMapPainter(this.k, {required this.numbered});
  final OreumTokens k;
  final bool numbered;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = k.fill);
    final road = Paint()
      ..color = k.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    canvas.drawPath(
      Path()
        ..moveTo(-10, h * .25)
        ..cubicTo(w * .25, h * .4, w * .6, h * .05, w + 10, h * .3),
      road,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * .2, h + 10)
        ..cubicTo(w * .35, h * .7, w * .75, h * .8, w * .95, -10),
      road..strokeWidth = 5,
    );
    final route = Paint()
      ..color = k.primaryBright
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final a = Offset(w * .1, h * .8), b = Offset(w * .9, h * .25);
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(w * .3, h * .2, w * .6, h * .9, b.dx, b.dy),
      route,
    );
    canvas.drawCircle(a, 4, Paint()..color = k.success);
    canvas.drawCircle(b, 4, Paint()..color = k.primary);
    if (numbered) {
      for (final (i, f) in const [.2, .4, .6, .8].indexed) {
        final c = Offset(w * f, h * (i.isEven ? .45 : .62));
        canvas.drawCircle(c, 9, Paint()..color = k.primaryBright);
        final tp = TextPainter(
          text: TextSpan(
            text: '${i + 1}',
            style: const TextStyle(
              fontFamily: OreumType.family,
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(_MockMapPainter old) =>
      old.k != k || old.numbered != numbered;
}
