/// 0 to 1947 챌린지 공간 (challenge/CertHub.tsx) — 소개 · 내 진행 현황 · 단계
/// 인증 · 안전 하산 인증 · 명예의 전당.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/menus.dart' show CertPrefill;
import '../../auth/auth_providers.dart';
import '../../core/api/api_client.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/page_scroll.dart';
import '../../ui/pressable.dart';
import 'api.dart';
import 'cert_page.dart';
import 'ch_ui.dart';
import 'challenge_page.dart';
import 'elevation_mountain.dart';
import 'hall_of_fame.dart';
import 'intro.dart';
import 'models.dart';
import 'my_progress.dart';
import 'nickname.dart';
import 'record_access.dart';
import 'weather.dart';
import '../hike/entry.dart' show hikeRecordsProvider;

/// 'single' is 1947-Peak 단독 인증 (정상석만) inside 단계 인증.
enum HubTab { stage, single, weather, hall }

const _sections = [
  (HubTab.stage, '1', '단계 인증', '출발점과 도착점에서 위치·사진을 남깁니다'),
  (HubTab.weather, '2', '안전 하산 인증', '통제·기상으로 내려왔다면 증빙을 남깁니다'),
  (HubTab.hall, '3', '명예의 전당', '누가 어디까지 올랐는지 봅니다'),
];

class CertHub extends ConsumerStatefulWidget {
  const CertHub({super.key, this.prefill});
  final CertPrefill? prefill;
  @override
  ConsumerState<CertHub> createState() => CertHubState();
}

class CertHubState extends ConsumerState<CertHub> {
  late final ApiClient api = ref.read(apiClientProvider);
  late final Fetch<List<HallEntry>> hall;
  late final Fetch<ChallengeMeta> meta;

  /// useRecordAccess — which records this viewer left; the three screens
  /// share it.
  late final RecordAccessStore access;
  late final TextEditingController nickCtl;
  final _certKey = GlobalKey();
  late HubTab tab;
  String? singleTarget;
  late String nickname;

  @override
  void initState() {
    super.initState();
    final p = widget.prefill;
    tab = p?.targetId != null && p?.courseId == null
        ? HubTab.single
        : HubTab.stage;
    // 예전에 21자 넘게 저장한 이름도 기록 이름(20자)으로.
    nickname = challengeNick(ref.read(peakNickProvider).value);
    nickCtl = TextEditingController(text: nickname);
    // The public lists go out without the member token, as the web's
    // useFetch(endpoint) does.
    hall = Fetch(
      () async =>
          HallEntry.list(await api.get('/challenge/hall', auth: ApiAuth.none)),
    );
    meta = Fetch(
      () async => ChallengeMeta(
        Map<String, dynamic>.from(
          await api.get('/challenge/meta', auth: ApiAuth.none) as Map,
        ),
      ),
    );
    // Asked once the hub opens (the member token is hooked by the auth
    // controller, so that is read first) and again when the account changes.
    ref.listenManual(
      authControllerProvider.select((auth) => auth.userId),
      (_, _) => access.identityChanged(),
    );
    access = RecordAccessStore(api);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(peakNickProvider).set(nickname);
    });
  }

  @override
  void didUpdateWidget(CertHub oldWidget) {
    super.didUpdateWidget(oldWidget);
    final p = widget.prefill;
    if (p != null && p.at != oldWidget.prefill?.at) {
      if (p.courseId != null) {
        tab = HubTab.stage;
      } else if (p.targetId != null) {
        singleTarget = null;
        tab = HubTab.single;
      }
    }
  }

  @override
  void dispose() {
    hall.dispose();
    meta.dispose();
    access.dispose();
    nickCtl.dispose();
    super.dispose();
  }

  void setTab(HubTab next) {
    setState(() => tab = next);
    hall.reload();
  }

  void goCert(HubTab next, [String? targetId]) {
    setState(() {
      if (targetId != null) singleTarget = targetId;
      tab = next;
    });
    hall.reload();
    Future.delayed(const Duration(milliseconds: 50), () {
      final c = _certKey.currentContext;
      if (c != null && c.mounted) {
        Scrollable.ensureVisible(
          c,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void onNickname(String v) {
    setState(() => nickname = v);
    ref.read(peakNickProvider).set(v);
  }

  CertPrefill? get singlePrefill => singleTarget != null
      ? CertPrefill(targetId: singleTarget)
      : widget.prefill;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([hall, meta]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final k = context.tokens;
    final w = MediaQuery.sizeOf(context).width;
    final sm = w >= 640, md = w >= 768, lg = w >= 1024;
    final nick = challengeNick(nickname);
    HallEntry? me;
    if (nick.isNotEmpty) {
      for (final p in hall.data ?? const <HallEntry>[]) {
        if (p.nickname == nick) {
          me = p;
          break;
        }
      }
    }
    final shown = tab == HubTab.single ? HubTab.stage : tab;
    // grow sm:grow-0 md:grow lg:grow-0
    final grow = !sm || (md && !lg);
    final buttons = [
      OreumButton(
        size: ButtonSize.lg,
        block: grow,
        onPressed: () => goCert(HubTab.stage),
        child: Text(context.t('단계 인증하기')),
      ),
      OreumButton(
        size: ButtonSize.lg,
        variant: ButtonVariant.outline,
        block: grow,
        onPressed: () => goCert(HubTab.single, 'baengnokdam'),
        child: Text(context.t('1947-Peak 단독 인증')),
      ),
    ];
    final intro = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Kicker('CHALLENGE'),
        const SizedBox(height: 4),
        Semantics(
          header: true,
          child: Text(
            context.t('0 to 1947 챌린지'),
            style: OreumType.title
                .weight(FontWeight.w700)
                .copyWith(color: k.fg, letterSpacing: -0.025 * 26),
          ),
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: Text(
            context.t(
              'Zero-Peak · 올레길 (0m)에서 1947-Peak · 백록담 (1,947m)까지 다섯 단계를 위치와 사진으로 인증합니다. 출발·도착 구간을 인증하거나, 백록담은 정상만 단독 인증할 수 있어요. 날씨 때문에 내려온 경우도 남길 수 있습니다.',
            ),
            style: OreumType.label.copyWith(color: k.fgMuted, height: 1.625),
          ),
        ),
        const SizedBox(height: 20),
        if (grow)
          Row(
            children: [
              Expanded(child: buttons[0]),
              const SizedBox(width: 8),
              Expanded(child: buttons[1]),
            ],
          )
        else
          Wrap(spacing: 8, runSpacing: 8, children: buttons),
        const OfficialCerts(),
      ],
    );
    final mountain = ElevationMountain(
      achieved: me?.stages.keys.toSet() ?? const {},
    );
    final header = md
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(flex: 10, child: intro),
              const SizedBox(width: 40),
              Expanded(flex: 12, child: mountain),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [intro, const SizedBox(height: 24), mountain],
          );

    Widget menuRow((HubTab, String, String, String) s) {
      final on = shown == s.$1;
      return Semantics(
        selected: on,
        button: true,
        child: Pressable(
          onTap: () => setTab(s.$1),
          focusInset: true,
          builder: (_, st) => AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            color: on
                ? k.primaryWeak
                : st.pressed
                ? k.fill
                : st.hovered
                ? k.fillWeak
                : Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  child: Text(
                    s.$2,
                    textAlign: TextAlign.center,
                    style: OreumType.bodyLg
                        .weight(FontWeight.w700)
                        .copyWith(
                          color: on ? k.primaryStrong : k.textPrimary,
                          fontFeatures: tabular,
                        ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.t(s.$3),
                        style: OreumType.body
                            .weight(FontWeight.w600)
                            .copyWith(color: on ? k.primaryStrong : k.fg),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.t(s.$4),
                        style: OreumType.caption.copyWith(
                          color: on
                              ? k.primaryStrong.withValues(alpha: .8)
                              : k.fgMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (on) ...[
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: OreumIcon(
                      'check',
                      size: 20,
                      color: k.primaryStrong,
                      strokeWidth: 2.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final menuRows = [for (final s in _sections) menuRow(s)];
    final menu = Semantics(
      label: context.t('챌린지 메뉴'),
      container: true,
      child: sm
          ? Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: k.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: k.line),
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < menuRows.length; i++) ...[
                      if (i > 0)
                        VerticalDivider(width: 1, thickness: 1, color: k.line),
                      Expanded(child: menuRows[i]),
                    ],
                  ],
                ),
              ),
            )
          : ListCard(children: menuRows),
    );

    final single = singlePrefill;
    final singleTitle = (single?.targetId ?? 'baengnokdam') == 'baengnokdam'
        ? context.t('1947-Peak 단독 인증')
        : context.t('정상석 단독 인증');

    return PageScroll(
      padding: const EdgeInsets.only(top: 32, bottom: 64),
      children: [
        header,
        const SizedBox(height: 32),
        ChallengeIntro(meta: meta.data),
        const SizedBox(height: 40),
        const ChallengeSteps(),
        const SizedBox(height: 40),
        MyProgress(
          controller: nickCtl,
          nickname: nickname,
          onNickname: onNickname,
          me: me,
          loading: hall.loading,
        ),
        const SizedBox(height: 40),
        menu,
        const SizedBox(height: 24),
        KeyedSubtree(
          key: _certKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Visibility(
                visible: tab == HubTab.stage,
                maintainState: true,
                child: ChallengePage(
                  prefill: widget.prefill,
                  nickname: nickname,
                  meta: meta.data,
                  access: access,
                  onChanged: hall.reload,
                  onWeather: () => setTab(HubTab.weather),
                  onSingle: (id) => goCert(HubTab.single, id),
                ),
              ),
              Visibility(
                visible: tab == HubTab.single,
                maintainState: true,
                child: Gap(
                  gap: 20,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            singleTitle,
                            style: UiText.sectionTitle(k),
                          ),
                        ),
                        OreumButton(
                          size: ButtonSize.sm,
                          variant: ButtonVariant.outline,
                          icon: 'arrow-left',
                          onPressed: () => setTab(HubTab.stage),
                          child: Text(context.t('출발·도착 단계 인증으로')),
                        ),
                      ],
                    ),
                    CertPage(
                      prefill: single,
                      nickname: nickname,
                      access: access,
                      onChanged: hall.reload,
                      onWeather: () => setTab(HubTab.weather),
                    ),
                  ],
                ),
              ),
              if (tab == HubTab.weather)
                WeatherClaimPage(
                  nickname: nickname,
                  meta: meta.data,
                  access: access,
                  onChanged: hall.reload,
                ),
              if (tab == HubTab.hall)
                HallOfFame(live: liveHall ? hall.data ?? const [] : null),
            ],
          ),
        ),
      ],
    );
  }
}

/// OfficialCerts (CertHub.tsx) — the member's uploaded 1947-Peak official
/// certificates (내 탐방 기록 with a file), from the shared hike-records
/// store. Nothing when signed out or when there is none.
class OfficialCerts extends ConsumerStatefulWidget {
  const OfficialCerts({super.key});
  @override
  ConsumerState<OfficialCerts> createState() => _OfficialCertsState();
}

class _OfficialCertsState extends ConsumerState<OfficialCerts> {
  @override
  void initState() {
    super.initState();
    // useHikeRecords: the first visit fetches the member's list.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(hikeRecordsProvider).ensureLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final certs = ref
        .watch(hikeRecordsProvider)
        .view()
        .records
        .where((r) => r.hasCert)
        .toList();
    if (certs.isEmpty) return const SizedBox.shrink();
    final style = OreumType.caption.weight(FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        key: const ValueKey('official-certs'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: k.successWeak,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text:
                    '🏅 ${context.t('1947-Peak 공식 등정인증서 {n}건', {'n': certs.length})} ',
              ),
              TextSpan(
                text: '· ${certs.take(3).map((r) => r.hikeDate).join(' · ')}',
                style: style.weight(FontWeight.w400).copyWith(color: k.fgMuted),
              ),
            ],
          ),
          style: style.copyWith(color: k.success),
        ),
      ),
    );
  }
}
