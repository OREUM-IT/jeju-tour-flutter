/// 🏅 정상석 단독 인증 (cert/CertPage.tsx) — 위치와 정상석 사진으로 한 지점.
/// Admin review/delete actions are not shown in the app.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/menus.dart' show CertPrefill;
import '../../core/api/api_client.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import 'api.dart';
import 'ch_ui.dart';
import 'checkin.dart';
import 'models.dart';
import 'nickname.dart';
import 'record_access.dart';
import 'weather.dart';

const certStatus = {
  CertStatus.verified: (BadgeTone.green, '인증됨'),
  CertStatus.review: (BadgeTone.amber, '검토 중'),
  CertStatus.rejected: (BadgeTone.red, '불가'),
  CertStatus.demo: (BadgeTone.purple, '시험'),
};

/// The exact POST /api/certs body.
Map<String, Object?> certBody({
  required String nickname,
  required String targetId,
  required String route,
  required GeoPos pos,
  required String photo,
  required ExifJson? exif,
  required bool demo,
}) => {
  'nickname': nickname,
  'targetId': targetId,
  'route': route,
  'lat': pos.lat,
  'lon': pos.lon,
  'accuracy': pos.accuracy,
  'altitude': pos.altitude,
  'gpsTime': pos.time,
  'photo': photo,
  'exif': exif,
  'demo': demo,
};

typedef ExifJson = Map<String, Object?>;

class CertPage extends ConsumerStatefulWidget {
  const CertPage({
    super.key,
    required this.prefill,
    required this.nickname,
    required this.access,
    this.onChanged,
    this.onWeather,
  });
  final CertPrefill? prefill;
  final String nickname;

  /// CertHub's useRecordAccess — asked again after a certification is left
  /// (CertPage.tsx `access.reload()`); the app shows no delete button.
  final RecordAccessStore access;
  final VoidCallback? onChanged;
  final VoidCallback? onWeather;
  @override
  ConsumerState<CertPage> createState() => _CertPageState();
}

class _CertPageState extends ConsumerState<CertPage> {
  late final ApiClient api = ref.read(apiClientProvider);
  late final Fetch<List<CertTarget>> targets;
  late final Fetch<List<CertPublic>> records;
  final ck = CheckinController();
  String targetId = 'baengnokdam';
  String route = '';
  bool demo = false, submitting = false, agreed = false, howOpen = false;
  CertPublic? result;
  String? error;

  @override
  void initState() {
    super.initState();
    // Public lists: no member token (the web's useFetch(endpoint)).
    targets = Fetch(
      () async =>
          CertTarget.list(await api.get('/certs/targets', auth: ApiAuth.none)),
    )..addListener(_onTargets);
    records = Fetch(
      () async => CertPublic.list(await api.get('/certs', auth: ApiAuth.none)),
    );
    _applyPrefill();
  }

  @override
  void didUpdateWidget(CertPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.prefill?.at != widget.prefill?.at ||
        oldWidget.prefill?.targetId != widget.prefill?.targetId) {
      _applyPrefill();
    }
  }

  void _applyPrefill() {
    final p = widget.prefill;
    if (p == null) return;
    if (p.targetId != null) {
      targetId = p.targetId!;
      _defaultRoute();
    }
    // CertPage.tsx `if (prefill.route)` — an empty route is no route.
    if (p.route?.isNotEmpty ?? false) route = p.route!;
  }

  void _onTargets() => _defaultRoute();

  /// 지점이 바뀔 때만 기본 루트로.
  void _defaultRoute() {
    final t = target;
    if (t != null &&
        t.routes.isNotEmpty &&
        !t.routes.contains(route) &&
        (widget.prefill?.route ?? '').isEmpty) {
      route = t.routes.first;
    }
  }

  @override
  void dispose() {
    targets.dispose();
    records.dispose();
    ck.dispose();
    super.dispose();
  }

  CertTarget? get target {
    for (final x in targets.data ?? const <CertTarget>[]) {
      if (x.id == targetId) return x;
    }
    return null;
  }

  CertPoint? get point {
    final t = target;
    if (t == null) return null;
    return CertPoint({
      'id': t.id,
      'name': t.name,
      'lat': t.lat,
      'lon': t.lon,
      'radius': t.radius,
      'reviewRadius': t.reviewRadius,
      'elev': t.elev - 4, // 가상 위치 고도 (target.elev - 4)
    });
  }

  Future<void> submit() async {
    setState(() {
      error = null;
      result = null;
    });
    final nick = challengeNick(widget.nickname);
    final pos = ck.pos;
    if (nick.isEmpty) {
      setState(() => error = '위쪽 "내 진행 현황"에 이름을 입력하세요.');
      return;
    }
    if (pos == null) {
      setState(() => error = '먼저 현재 위치를 측정하세요.');
      return;
    }
    if (ck.photo == null) {
      setState(() => error = '정상석이 보이게 인증 사진을 찍어 주세요.');
      return;
    }
    if (!pos.demo &&
        DateTime.now().millisecondsSinceEpoch - pos.time >
            const Duration(minutes: 2).inMilliseconds) {
      setState(() => error = '위치를 다시 측정해 주세요. 인증에는 최근 2분 이내 위치를 사용합니다.');
      return;
    }
    if (!agreed) {
      setState(() => error = '전송 동의를 확인해 주세요.');
      return;
    }
    setState(() => submitting = true);
    try {
      // No await between the checks above and this body (CertPage.tsx
      // submit): the form stays live while the request is on its way. The
      // post goes out by the owner cookie alone (postOutcome).
      final o = await postOutcome(
        api,
        '/certs',
        certBody(
          nickname: nick,
          targetId: targetId,
          route: route,
          pos: pos,
          photo: ck.photo!.dataUrl,
          exif: ck.exif?.toJson(),
          demo: demo,
        ),
      );
      if (!mounted) return;
      final cert = CertPublic.of(o.data);
      setState(() {
        if (cert != null) {
          result = cert;
        } else if (!o.ok) {
          error = o.message ?? '인증 요청 실패';
        }
      });
      if (o.ok) {
        records.reload();
        widget.access.reload();
        widget.onChanged?.call();
        ck.clearPhoto();
      }
    } on ApiException {
      if (mounted) setState(() => error = '서버에 연결하지 못했습니다.');
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([targets, records, ck]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final k = context.tokens;
    final sm = MediaQuery.sizeOf(context).width >= 640;
    final list = records.data ?? const <CertPublic>[];
    final verified = list.where((c) => c.status == CertStatus.verified).length;
    final t = target;
    final pos = ck.pos;
    final dist = pos != null && t != null
        ? havM(pos.lat, pos.lon, t.lat, t.lon)
        : null;
    final routes = {...?t?.routes, route}.where((r) => r.isNotEmpty).toList();

    final steps = ListCard(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StepHead(
                icon: 'map-pin',
                title: context.t('위치'),
                actions: [
                  OreumButton(
                    size: ButtonSize.sm,
                    variant: pos != null
                        ? ButtonVariant.secondary
                        : ButtonVariant.primary,
                    onPressed: ck.locating || t == null
                        ? null
                        : () => ck.locate(point, demo: demo),
                    child: ck.locating
                        ? busyLabel(context, context.t('측정 중…'))
                        : Text(
                            context.t(
                              pos != null
                                  ? '다시 측정'
                                  : demo
                                  ? '가상 위치'
                                  : '위치 측정',
                            ),
                          ),
                  ),
                ],
              ),
              if (ck.locError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    context.t(ck.locError!),
                    style: OreumType.caption.copyWith(color: k.danger),
                  ),
                ),
              if (pos != null && dist != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: MeasureGrid(
                    children: measureCells(
                      context,
                      pos,
                      dist: dist,
                      radius: t!.radius,
                      reviewRadius: t.reviewRadius,
                    ),
                  ),
                ),
              if (pos == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    context.t(
                      '정상석 근처, 하늘이 트인 곳에서 측정하세요. 위치는 인증 판정과 기록에만 쓰입니다.',
                    ),
                    style: OreumType.caption.copyWith(color: k.fgSubtle),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StepHead(
                icon: 'camera',
                title: context.t('사진'),
                actions: [
                  if (demo)
                    OreumButton(
                      size: ButtonSize.sm,
                      variant: ButtonVariant.secondary,
                      onPressed: () => ck.demoPhoto(t?.name ?? ''),
                      child: Text(context.t('가상 사진')),
                    ),
                  OreumButton(
                    size: ButtonSize.sm,
                    variant: ck.photo != null
                        ? ButtonVariant.secondary
                        : ButtonVariant.primary,
                    onPressed: ck.busy ? null : ck.pickPhoto,
                    semanticLabel: context.t('인증 사진 선택'),
                    child: ck.busy
                        ? busyLabel(context, context.t('처리 중…'))
                        : Text(context.t(ck.photo != null ? '다시 찍기' : '사진 선택')),
                  ),
                ],
              ),
              if (ck.photoError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    context.t(ck.photoError!),
                    style: OreumType.caption.copyWith(color: k.danger),
                  ),
                ),
              if (ck.photo != null)
                PhotoPreview(
                  photo: ck.photo!,
                  alt: context.t('인증 사진 미리보기'),
                  wide: sm,
                  distTo: t == null ? null : (lat: t.lat, lon: t.lon),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    context.t('정상석과 얼굴이 함께 나오게 찍어 주세요. 같은 사진은 두 번 인증할 수 없습니다.'),
                    style: OreumType.caption.copyWith(color: k.fgSubtle),
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    final left = Gap(
      children: [
        GridCols(
          cols: sm ? 2 : 1,
          stretch: false,
          children: [
            OreumSelect<String>(
              label: context.t('인증 지점'),
              value: targetId,
              options: [
                for (final x in targets.data ?? const <CertTarget>[])
                  SelectOption(x.id, context.t(x.name)),
              ],
              onChanged: (v) => setState(() {
                targetId = v;
                result = null;
                final nt = target;
                if (nt != null &&
                    nt.routes.isNotEmpty &&
                    !nt.routes.contains(route)) {
                  route = nt.routes.first;
                }
              }),
            ),
            OreumSelect<String>(
              label: context.t('등반 루트'),
              value: route,
              options: [for (final r in routes) SelectOption(r, context.t(r))],
              onChanged: (v) => setState(() => route = v),
            ),
          ],
        ),
        ChCheck(
          value: demo,
          onChanged: (v) => setState(() {
            demo = v;
            ck.clearPos();
            result = null;
          }),
          label: context.t('집에서 시험하기 (가상 위치)'),
        ),
        if (widget.onWeather != null)
          WeatherClaimLink(onTap: widget.onWeather!),
        steps,
        ConsentCheck(
          value: agreed,
          onChanged: (v) => setState(() => agreed = v),
        ),
        if (error != null) ChError(context.t(error!)),
        OreumButton(
          size: ButtonSize.lg,
          block: true,
          onPressed: submitting ? null : submit,
          child: submitting
              ? busyLabel(context, context.t('확인 중…'))
              : Text(context.t('인증 제출')),
        ),
      ],
    );

    final r = result;
    final right = Gap(
      children: [
        MapFrame(
          height: 288,
          child: CertMap(targets: targets.data, targetId: targetId, pos: pos),
        ),
        if (r != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Gap(
              gap: 12,
              children: [
                ChCardHead(
                  title: context.t('검증 결과'),
                  badge: OreumBadge(
                    context.t(certStatus[r.status]!.$2),
                    tone: certStatus[r.status]!.$1,
                  ),
                ),
                if (r.status != CertStatus.rejected) Certificate(cert: r),
                CheckList(checks: r.checks),
                if (r.status == CertStatus.review)
                  Text(
                    context.t('일부 항목이 기준에 못 미쳐 관리자 검토 후 인증됩니다.'),
                    style: OreumType.caption.copyWith(color: k.warning),
                  ),
                if (r.status == CertStatus.rejected)
                  Text(
                    context.t('인증 지점 근처에서 위치를 다시 측정하고 새 사진으로 제출하세요.'),
                    style: OreumType.caption.copyWith(color: k.danger),
                  ),
              ],
            ),
          )
        else
          _HowTo(
            open: howOpen,
            onToggle: () => setState(() => howOpen = !howOpen),
          ),
      ],
    );

    Widget recordsBody;
    if (records.loading && records.data == null) {
      recordsBody = Row(
        children: [
          const Spinner(),
          const SizedBox(width: 6),
          Text(
            context.t('불러오는 중…'),
            style: OreumType.label.copyWith(color: k.fgSubtle),
          ),
        ],
      );
    } else if (list.isEmpty) {
      recordsBody = EmptyState(
        icon: 'flag',
        title: context.t('아직 기록이 없습니다'),
        desc: context.t('정상석에서 위치와 사진을 남기세요.'),
      );
    } else {
      recordsBody = GridCols(
        cols: recordCols(context),
        children: [
          for (final c in list)
            RecordCard(
              children: [
                ApiPhoto(
                  url: apiUrl(api, c.photoUrl),
                  height: 144,
                  alt: context.t('{name} 인증 사진', {'name': c.nickname}),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: DefaultTextStyle.merge(
                    style: OreumType.caption.copyWith(color: k.fgMuted),
                    child: Gap(
                      gap: 4,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                c.nickname,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: OreumType.body
                                    .weight(FontWeight.w600)
                                    .copyWith(color: k.fg),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OreumBadge(
                              context.t(certStatus[c.status]!.$2),
                              tone: certStatus[c.status]!.$1,
                            ),
                          ],
                        ),
                        Text(
                          '${c.targetName}${c.route != null ? ' · ${c.route}' : ''}',
                        ),
                        Text(
                          '${c.submittedAt} · ${c.certNo} · ${c.distanceM}m',
                          style: TextStyle(
                            color: k.fgSubtle,
                            fontFeatures: tabular,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Wrap(
                            children: [
                              OreumButton(
                                size: ButtonSize.sm,
                                variant: ButtonVariant.ghost,
                                onPressed: () => setState(() => result = c),
                                child: Text(context.t('상세')),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
        ],
      );
    }

    return Gap(
      gap: 40,
      children: [
        Gap(
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text:
                        '${context.t('위치와 정상석 사진으로 한 지점을 남깁니다. 인증되면 해당 단계(백록담은 1,947m)의 기록으로 올라갑니다.')} ',
                  ),
                  TextSpan(
                    text: context.t('기록 {n}건', {'n': verified}),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: k.fg,
                      fontFeatures: tabular,
                    ),
                  ),
                ],
              ),
              style: OreumType.label.copyWith(color: k.fgMuted),
            ),
            TwoPane(left: left, right: right),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [ChSectionTitle(context.t('지점 기록')), recordsBody],
        ),
      ],
    );
  }
}

/// 인증이 통과되는 조건 (details).
class _HowTo extends StatelessWidget {
  const _HowTo({required this.open, required this.onToggle});
  final bool open;
  final VoidCallback onToggle;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggle,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    OreumIcon('info', size: 16, color: k.fgSubtle),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.t('인증이 통과되는 조건'),
                        style: OreumType.label
                            .weight(FontWeight.w600)
                            .copyWith(color: k.fg),
                      ),
                    ),
                    AnimatedRotation(
                      turns: open ? .5 : 0,
                      duration: const Duration(milliseconds: 150),
                      child: OreumIcon(
                        'chevron-down',
                        size: 20,
                        color: k.fgSubtle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (open)
            Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: k.line)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
              child: Gap(
                gap: 4,
                children: [
                  for (final s in [
                    '지점 반경 안에서 위치를 측정합니다.',
                    '사진은 정상석이 보이게, 같은 사진은 다시 쓸 수 없습니다.',
                    '백록담은 하산 통제 시각 전에 제출합니다.',
                  ])
                    Text(
                      '•  ${context.t(s)}',
                      style: OreumType.label.copyWith(color: k.fgMuted),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Certificate — 인증서 카드.
class Certificate extends ConsumerWidget {
  const Certificate({super.key, required this.cert});
  final CertPublic cert;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.tokens;
    final api = ref.read(apiClientProvider);
    final st = certStatus[cert.status]!;
    return RecordCard(
      children: [
        ApiPhoto(
          url: apiUrl(api, cert.photoUrl),
          height: 192,
          alt: context.t('{name}의 {target} 인증 사진', {
            'name': cert.nickname,
            'target': cert.targetName,
          }),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Kicker(context.t(st.$2)),
              const SizedBox(height: 4),
              Text(
                cert.targetName,
                style: OreumType.headline
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg),
              ),
              const SizedBox(height: 4),
              Text(
                '${cert.nickname} · ${cert.submittedAt.length >= 10 ? cert.submittedAt.substring(0, 10) : cert.submittedAt}'
                '${cert.route != null ? ' · ${cert.route}' : ''}',
                style: OreumType.label.copyWith(color: k.fgMuted),
              ),
              const SizedBox(height: 8),
              Text(
                context.t('번호 {no} · 지점까지 {m}m', {
                  'no': cert.certNo,
                  'm': cert.distanceM,
                }),
                style: OreumType.caption.copyWith(
                  color: k.fgSubtle,
                  fontFeatures: tabular,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
