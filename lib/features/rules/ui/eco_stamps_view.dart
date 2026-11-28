/// 에코 스탬프(참여형) (client/features/rules/EcoStamps.tsx) — practice stamps
/// T1–T5 and participation stamps; stored on the account when signed in,
/// else on the device. No location or behaviour tracking; not a government
/// certification.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/intents.dart';
import '../../../auth/account_return.dart';
import '../../../auth/auth_providers.dart';
import '../../../auth/member_headers.dart';
import '../../../data/providers.dart';
import '../../../i18n/i18n.dart';
import '../../../theme/breakpoints.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/containers.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/pressable.dart';
import '../engine/data.dart';
import '../engine/eco.dart';
import '../engine/eco_stamps.dart';
import '../engine/stamps_api.dart';
import 'parts.dart';
import 'stamps_controller.dart';

class EcoStampsView extends ConsumerStatefulWidget {
  const EcoStampsView({
    super.key,
    required this.today,
    required this.onOpenCard,
  });
  final String today;
  final ValueChanged<String> onOpenCard;

  @override
  ConsumerState<EcoStampsView> createState() => _EcoStampsViewState();
}

class _EcoStampsViewState extends ConsumerState<EcoStampsView> {
  late final StampsController c;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authControllerProvider);
    SharedPreferences? prefs;
    try {
      prefs = ref.read(sharedPreferencesProvider);
    } catch (_) {
      prefs = null; // No prefs override (previews): keep stamps in memory.
    }
    c = StampsController(
      device: DeviceStamps(prefs),
      api: StampsApi(
        ref.read(apiClientProvider),
        (owner) => memberHeaders(auth, owner),
      ),
      today: widget.today,
    );
    c.addListener(_changed);
    _sync();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _sync() {
    final auth = ref.read(authControllerProvider).state;
    c.setUser(auth.userId, authLoading: auth.loading);
  }

  @override
  void didUpdateWidget(EcoStampsView old) {
    super.didUpdateWidget(old);
    c.today = widget.today;
  }

  @override
  void dispose() {
    c.removeListener(_changed);
    c.dispose();
    super.dispose();
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(ctx.t('스탬프를 모두 지울까요?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.t('취소')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ctx.t('확인')),
          ),
        ],
      ),
    );
    if (ok == true) await c.clear();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authControllerProvider, (_, _) => _sync());
    final auth = ref.watch(authControllerProvider).state;
    final k = context.tokens;
    final signedIn = c.owner != null;
    final practices = practiceStamps();
    final rows = ecoRows(widget.today).rows;
    final items = [
      for (final r in rows)
        if (offersStamp(r.badge) || c.book.containsKey(itemKey(r.id))) r,
    ];
    final lit = litCycles(c.book, practices, rows);
    final practiceDone = practices
        .where((p) => c.book.containsKey(p.key))
        .length;
    String nameOf(String text) {
      if (context.appLocale == AppLocale.ko) return text;
      final tr = translationOf(context.translator.fn, text);
      return tr.isEmpty ? text : tr;
    }

    final caption = OreumType.caption.copyWith(color: k.fgMuted);
    final storage = Wrap(
      key: ValueKey('eco-stamps-storage-${signedIn ? 'account' : 'device'}'),
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: signedIn
          ? [
              Text(
                context.t('로그인한 계정에 저장돼요. 다른 기기에서도 이어서 모아요.'),
                style: caption,
              ),
            ]
          : [
              Text(context.t('이 기기에만 저장돼요.'), style: caption),
              if (!auth.loading)
                TextLinkButton(
                  key: const ValueKey('eco-stamps-login'),
                  minHeight: 32,
                  small: true,
                  onTap: () => ref
                      .read(appIntentsProvider)
                      .openAccount(AccountReturn.ecoStamps),
                  child: Text(context.t('로그인하고 계정에 저장하기')),
                ),
            ],
    );

    final practiceList = _TwoCol(
      children: [
        for (final p in practices)
          _StampRow(
            key: ValueKey('stamp-${p.key}'),
            button: StampButton(
              key: ValueKey('eco-stamp-${p.id}'),
              on: c.book.containsKey(p.key),
              date: c.book[p.key],
              label: nameOf(p.name),
              disabled: !c.ready || c.pending.contains(p.key),
              onToggle: () => c.toggle(p.key),
            ),
            children: [
              Original(
                p.name,
                style: OreumType.label
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fg),
              ),
              Original(p.action),
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final id in p.cycle) OreumTag(context.t(cycleLabel(id))),
                ],
              ),
              for (final id in p.relatedCards)
                if (rulesData.getCard(id) case final card?)
                  TextLinkButton(
                    minHeight: 32,
                    small: true,
                    onTap: () => widget.onOpenCard(id),
                    child: Original(card.title, pair: true),
                  ),
            ],
          ),
      ],
    );

    final itemList = items.isEmpty
        ? DashedBox(
            radius: 12,
            padding: const EdgeInsets.all(12),
            child: Text(context.t('지금 스탬프를 주는 아이템이 없어요.'), style: caption),
          )
        : _TwoCol(
            children: [
              for (final r in items)
                _StampRow(
                  key: ValueKey('stamp-${itemKey(r.id)}'),
                  center: true,
                  button: StampButton(
                    key: ValueKey('eco-stamp-item-${r.id}'),
                    on: c.book.containsKey(itemKey(r.id)),
                    date: c.book[itemKey(r.id)],
                    label: nameOf(r.item['name'] as String? ?? ''),
                    disabled: !c.ready || c.pending.contains(itemKey(r.id)),
                    onToggle: () => c.toggle(itemKey(r.id)),
                  ),
                  children: [
                    Original(
                      r.item['name'] as String? ?? '',
                      pair: true,
                      style: OreumType.label
                          .weight(FontWeight.w600)
                          .copyWith(color: k.fg),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        OreumBadge(
                          context.t(ecoLevelLabel[r.badge.level]!),
                          tone: BadgeTone.blue,
                        ),
                        for (final id in participationCycle(r.badge))
                          OreumTag(context.t(cycleLabel(id))),
                      ],
                    ),
                    if (!offersStamp(r.badge))
                      Text(
                        context.t(
                          '지금은 스탬프를 주지 않는 아이템이에요(보류 등). 전에 찍은 스탬프는 남겨 둬요.',
                        ),
                        style: TextStyle(color: k.fgSubtle),
                      ),
                  ],
                ),
            ],
          );

    final stampsColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${context.t('실천 스탬프')}  '),
              TextSpan(
                text: '$practiceDone/${practices.length}',
                style: UiText.meta(k),
              ),
            ],
          ),
          style: OreumType.body.weight(FontWeight.w700).copyWith(color: k.fg),
        ),
        const SizedBox(height: 8),
        practiceList,
        if (practices.isNotEmpty && practiceDone == practices.length) ...[
          const SizedBox(height: 8),
          NoteBox(
            key: const ValueKey('eco-stamps-complete'),
            color: k.successWeak,
            child: Row(
              children: [
                OreumIcon('trophy', size: 20, color: k.success),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.t('실천 스탬프를 모두 모았어요!'),
                    style: OreumType.label
                        .weight(FontWeight.w600)
                        .copyWith(color: k.success),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${context.t('참여 스탬프')}  '),
              TextSpan(
                text:
                    '${items.where((r) => c.book.containsKey(itemKey(r.id))).length}',
                style: UiText.meta(k),
              ),
            ],
          ),
          style: OreumType.body.weight(FontWeight.w700).copyWith(color: k.fg),
        ),
        const SizedBox(height: 4),
        Text(context.t('뱃지 1단계 이상이고 보류가 아닌 에코 아이템만 스탬프를 줘요.'), style: caption),
        const SizedBox(height: 8),
        itemList,
        if (c.count > 0) ...[
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: Pressable(
              key: const ValueKey('eco-stamps-clear'),
              onTap: c.busy || !c.ready ? null : _confirmClear,
              borderRadius: BorderRadius.circular(8),
              builder: (context, s) => ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 32),
                child: Align(
                  widthFactor: 1,
                  child: Text(
                    context.t('스탬프 모두 지우기'),
                    style: OreumType.caption
                        .weight(FontWeight.w500)
                        .copyWith(
                          color: s.hovered ? k.danger : k.fgMuted,
                          decoration: s.hovered
                              ? TextDecoration.underline
                              : null,
                        ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );

    final cyc = _Cycle(lit: lit, count: c.count);
    final lg = context.screen.lg;
    return OreumCard.compact(
      key: const ValueKey('eco-stamps'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(context.t('에코 스탬프'), style: UiText.sectionTitle(k)),
              ),
              OreumBadge(context.t('참여형'), tone: BadgeTone.green),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            context.t('스스로 에코투어리즘을 실천했거나 기준을 채운 에코 아이템에 참여했다면, 눌러서 스탬프를 찍어요.'),
            style: OreumType.label.copyWith(color: k.fg),
          ),
          const SizedBox(height: 6),
          storage,
          const SizedBox(height: 6),
          Text(context.t('위치나 행동은 추적하지 않고, 정부 인증이 아니에요.'), style: caption),
          if (signedIn && c.ready && c.deviceCount > 0) ...[
            const SizedBox(height: 16),
            NoteBox(
              key: const ValueKey('eco-stamps-import'),
              color: k.primaryWeak,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Text(
                    context.t(
                      '이 기기에 저장된 스탬프가 {n}개 있어요. 계정으로 옮기면 다른 기기에서도 볼 수 있어요.',
                      {'n': c.deviceCount},
                    ),
                    style: OreumType.label.copyWith(color: k.fg),
                  ),
                  Pressable(
                    key: const ValueKey('eco-stamps-import-button'),
                    onTap: c.busy ? null : c.importDevice,
                    borderRadius: BorderRadius.circular(8),
                    builder: (context, s) => Container(
                      constraints: const BoxConstraints(minHeight: 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: k.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        context.t('계정으로 옮기기'),
                        style: OreumType.caption
                            .weight(FontWeight.w600)
                            .copyWith(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (c.status == StampStatus.loading && signedIn) ...[
            const SizedBox(height: 16),
            Text(context.t('계정의 스탬프를 불러오는 중이에요.'), style: caption),
          ],
          if (c.error != null) ...[
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: NoteBox(
                key: const ValueKey('eco-stamps-error'),
                color: k.dangerWeak,
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      context.t(c.error!.key, c.error!.vars),
                      style: OreumType.label.copyWith(color: k.danger),
                    ),
                    if (c.status == StampStatus.error)
                      Pressable(
                        onTap: c.retry,
                        borderRadius: BorderRadius.circular(8),
                        builder: (context, s) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            context.t('다시 시도'),
                            style: OreumType.label
                                .weight(FontWeight.w600)
                                .copyWith(
                                  color: k.danger,
                                  decoration: TextDecoration.underline,
                                ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (lg)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 272, child: cyc),
                const SizedBox(width: 24),
                Expanded(child: stampsColumn),
              ],
            )
          else ...[
            cyc,
            const SizedBox(height: 24),
            stampsColumn,
          ],
        ],
      ),
    );
  }
}

class _TwoCol extends StatelessWidget {
  const _TwoCol({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final two = context.screen.sm;
      final w = two ? (box.maxWidth - 8) / 2 : box.maxWidth;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final c in children) SizedBox(width: w, child: c)],
      );
    },
  );
}

class _StampRow extends StatelessWidget {
  const _StampRow({
    super.key,
    required this.button,
    required this.children,
    this.center = false,
  });
  final Widget button;
  final List<Widget> children;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: k.fillWeak,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: center
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          button,
          const SizedBox(width: 12),
          Expanded(
            child: DefaultTextStyle.merge(
              style: OreumType.caption.copyWith(color: k.fgMuted),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 스탬프 한 칸 — 누르면 찍고, 다시 누르면 지운다.
class StampButton extends StatelessWidget {
  const StampButton({
    super.key,
    required this.on,
    required this.label,
    required this.onToggle,
    this.date,
    this.disabled = false,
  });
  final bool on;
  final String? date;
  final String label;
  final VoidCallback onToggle;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final mmdd = date != null && date!.length >= 10
        ? date!.substring(5).replaceFirst('-', '.')
        : '';
    return Pressable(
      onTap: disabled ? null : onToggle,
      toggled: on,
      disabledOpacity: .6,
      semanticLabel: '$label — ${context.t(on ? '스탬프 지우기' : '스탬프 찍기')}',
      borderRadius: BorderRadius.circular(32),
      builder: (context, s) {
        final inner = Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: on
              ? [
                  const OreumIcon('check', size: 24, color: Colors.white),
                  Text(
                    mmdd,
                    style: OreumType.micro
                        .weight(FontWeight.w700)
                        .copyWith(
                          color: Colors.white,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                ]
              : [
                  Text(
                    context.t('찍기'),
                    style: OreumType.micro
                        .weight(FontWeight.w700)
                        .copyWith(color: s.hovered ? k.primary : k.fgSubtle),
                  ),
                ],
        );
        return SizedBox(
          width: 64,
          height: 64,
          child: on
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    color: k.primary,
                    shape: BoxShape.circle,
                  ),
                  child: inner,
                )
              : DashedBox(
                  circle: true,
                  width: 2,
                  color: s.hovered ? k.primaryBright : k.line,
                  child: SizedBox.expand(child: inner),
                ),
        );
      },
    );
  }
}

/// 생태관광 가운데, 다섯 효과가 둘레에.
class _Cycle extends StatelessWidget {
  const _Cycle({required this.lit, required this.count});
  final Set<CycleId> lit;
  final int count;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    const box = 272.0, r = 104.0, node = 76.0;
    return Column(
      key: const ValueKey('eco-stamp-cycle'),
      children: [
        SizedBox(
          width: box,
          height: box,
          child: Stack(
            children: [
              Positioned.fill(
                child: ExcludeSemantics(
                  child: CustomPaint(painter: _RingPainter(k.line, r)),
                ),
              ),
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: k.successWeak,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: k.success.withValues(alpha: .3),
                      width: 2,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        context.t('생태관광'),
                        textAlign: TextAlign.center,
                        style: OreumType.label
                            .weight(FontWeight.w700)
                            .copyWith(color: k.success, height: 1.2),
                      ),
                      Text(
                        context.t('스탬프 {n}개', {'n': count}),
                        style: OreumType.micro
                            .weight(FontWeight.w600)
                            .copyWith(color: k.success),
                      ),
                    ],
                  ),
                ),
              ),
              // <ul aria-label="생태관광이 이어지는 효과">
              Positioned.fill(
                child: Semantics(
                  container: true,
                  explicitChildNodes: true,
                  label: context.t('생태관광이 이어지는 효과'),
                  child: Stack(
                    children: [
                      for (final (i, c) in cycle.indexed)
                        () {
                          final angle = (-90 + i * 72) * math.pi / 180;
                          final on = lit.contains(c.id);
                          return Positioned(
                            key: ValueKey(
                              'cycle-${c.id.name}-${on ? 'lit' : 'off'}',
                            ),
                            left:
                                box / 2 +
                                (math.cos(angle) * r).roundToDouble() -
                                node / 2,
                            top:
                                box / 2 +
                                (math.sin(angle) * r).roundToDouble() -
                                node / 2,
                            width: node,
                            height: node,
                            child: Semantics(
                              label:
                                  '${context.t(c.label)} — ${context.t(on ? '스탬프로 이어졌어요' : '아직 이어진 스탬프가 없어요')}',
                              child: ExcludeSemantics(
                                child: Container(
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: on ? k.primaryWeak : k.fill,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: on
                                          ? k.primaryBright.withValues(
                                              alpha: .6,
                                            )
                                          : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                  child: Text(
                                    context.t(c.label),
                                    textAlign: TextAlign.center,
                                    style: OreumType.micro
                                        .weight(FontWeight.w600)
                                        .copyWith(
                                          color: on
                                              ? k.primaryStrong
                                              : k.fgSubtle,
                                          height: 1.2,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.t(
            '개념: 환경부 「생태순환의 선순환구조」. 스탬프와 효과를 잇는 것은 이 화면의 설명이고, 효과의 크기를 재지는 않아요.',
          ),
          textAlign: TextAlign.center,
          style: OreumType.micro.copyWith(color: k.fgSubtle),
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.color, this.r);
  final Color color;
  final double r;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final c = size.center(Offset.zero);
    final circumference = 2 * math.pi * r;
    for (var d = 0.0; d < circumference; d += 10) {
      final a0 = d / r, a1 = (d + 3) / r;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        a0,
        a1 - a0,
        false,
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.color != color;
}
