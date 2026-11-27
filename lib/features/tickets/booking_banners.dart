/// 제주 티켓·예약 둘러보기 (client/features/tickets/BookingBanners.tsx) — the
/// curated booking catalogue (assets/data/booking-catalogue.json). Booking
/// always happens on the provider's site (external browser).
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../i18n/i18n.dart';
import '../../models/json.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/pressable.dart';
import 'ticket_model.dart';

class BookingSource {
  const BookingSource(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get kind => asString(raw['kind']);
  String get title => asString(raw['title']);
  String get provider => asString(raw['provider']);
  String get url => asString(raw['url']);

  /// 'book' | 'guide'.
  String get action => asString(raw['action']);
  String get summary => asString(raw['summary']);
  String get check => asString(raw['check']);
  List<String> get tags => asStrings(raw['tags']);
  String get verifiedOn => asString(raw['verifiedOn']);
}

const bookingAsset = 'assets/data/booking-catalogue.json';

final bookingCatalogueProvider = FutureProvider<List<BookingSource>>((
  ref,
) async {
  final raw = jsonDecode(await rootBundle.loadString(bookingAsset));
  return [for (final m in asMaps(raw)) BookingSource(m)];
});

String _norm(String s) => s.replaceAll(RegExp(r'[\s·().-]'), '').toLowerCase();

/// Sources for [kind] ('all' or a ticket kind), the ones whose tags match a
/// trip place first (stable).
List<BookingSource> bookingList(
  List<BookingSource> all,
  String kind,
  List<String> places,
) {
  final names = places.map(_norm).toList();
  bool matches(BookingSource b) =>
      b.tags.any((tag) => names.any((n) => n.contains(_norm(tag))));
  final list = all.where((b) => kind == 'all' || b.kind == kind).toList();
  final on = list.where(matches).toList();
  return [...on, ...list.where((b) => !matches(b))];
}

bool bookingMatches(BookingSource b, List<String> places) {
  final names = places.map(_norm).toList();
  return b.tags.any((tag) => names.any((n) => n.contains(_norm(tag))));
}

class BookingBanners extends ConsumerStatefulWidget {
  const BookingBanners({super.key, required this.places, required this.onAdd});
  final List<String> places;
  final ValueChanged<TicketInput> onAdd;

  @override
  ConsumerState<BookingBanners> createState() => _BookingBannersState();
}

class _BookingBannersState extends ConsumerState<BookingBanners> {
  String _kind = 'all';
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final all = ref.watch(bookingCatalogueProvider).value ?? const [];
    final list = bookingList(all, _kind, widget.places);
    final shown = _expanded ? list : list.take(6).toList();
    final w = MediaQuery.sizeOf(context).width;
    final cols = w >= Breakpoints.xl
        ? 3
        : w >= Breakpoints.sm
        ? 2
        : 1;
    return Section(
      title: t('제주 티켓·예약 둘러보기'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('공식 예매처와 운영사 안내를 모았어요. 예매는 해당 사이트·앱에서 진행하며, 완료한 티켓은 직접 추가해 주세요.'),
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
          const SizedBox(height: 12),
          Semantics(
            label: t('예매 종류'),
            container: true,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in [
                  const MapEntry('all', '전체'),
                  ...ticketKinds.entries.where((e) => e.key != 'other'),
                ])
                  ScopeChip(
                    label: t(e.value),
                    on: _kind == e.key,
                    onPressed: () => setState(() {
                      _kind = e.key;
                      _expanded = false;
                    }),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _Grid(
            columns: cols,
            children: [
              for (final b in shown)
                _BookingCard(
                  source: b,
                  related: bookingMatches(b, widget.places),
                  onAdd: () => widget.onAdd(
                    TicketInput.empty.copyWith(
                      kind: b.kind,
                      title: b.title,
                      provider: b.provider,
                      url: b.url,
                      status: 'planned',
                    ),
                  ),
                ),
            ],
          ),
          if (list.length > 6) ...[
            const SizedBox(height: 16),
            OreumButton(
              block: true,
              variant: ButtonVariant.outline,
              onPressed: () => setState(() => _expanded = !_expanded),
              child: Text(
                '${t(_expanded ? '접기' : '예매처 더 보기')}${_expanded ? '' : ' (${list.length - 6})'}',
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            t('가격·잔여석·운영일·취소 조건은 예매처에서 확인하세요. 무료 탐방 예약과 현장 발권 안내도 포함돼 있어요.'),
            style: OreumType.caption.copyWith(color: k.fgSubtle),
          ),
        ],
      ),
    );
  }
}

/// `min-h-11 rounded-xl px-3 text-caption font-semibold` toggle
/// (aria-pressed).
class ScopeChip extends StatelessWidget {
  const ScopeChip({
    super.key,
    required this.label,
    required this.on,
    required this.onPressed,
  });
  final String label;
  final bool on;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onPressed,
      toggled: on,
      borderRadius: BorderRadius.circular(12),
      builder: (_, s) => Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: on ? k.primaryWeak : k.fill,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: OreumType.caption
                  .weight(FontWeight.w600)
                  .copyWith(color: on ? k.primaryStrong : k.fgMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.columns, required this.children});
  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (columns == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            IntrinsicHeight(child: children[i]),
          ],
        ],
      );
    }
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 12));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = 0; j < columns; j++) ...[
                if (j > 0) const SizedBox(width: 12),
                Expanded(
                  child: i + j < children.length
                      ? children[i + j]
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({
    required this.source,
    required this.related,
    required this.onAdd,
  });
  final BookingSource source;
  final bool related;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final b = source;
    final open = b.action == 'book'
        ? (b.kind == 'reservation' ? '공식 예약처 열기' : '공식 예매처 열기')
        : '공식 이용·예약 안내';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: k.fillWeak,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              OreumIcon(
                b.kind == 'flight'
                    ? 'air'
                    : b.kind == 'ferry'
                    ? 'ship'
                    : 'ticket',
                size: 20,
                color: k.textPrimary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t(ticketKinds[b.kind] ?? b.kind),
                  style: OreumType.caption.copyWith(color: k.textPrimary),
                ),
              ),
              if (related)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: k.primaryWeak,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    t('여행 관련'),
                    style: OreumType.micro
                        .weight(FontWeight.w600)
                        .copyWith(color: k.textPrimary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            t(b.title),
            style: OreumType.bodyLg
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
          ),
          const SizedBox(height: 4),
          Text(
            t(b.summary),
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
          const SizedBox(height: 12),
          Text(t(b.check), style: OreumType.caption.copyWith(color: k.fgMuted)),
          const Spacer(),
          const SizedBox(height: 16),
          Pressable(
            onTap: () => launchUrl(
              Uri.parse(b.url),
              mode: LaunchMode.externalApplication,
            ),
            borderRadius: BorderRadius.circular(12),
            semanticLabel: '${t(open)} ${t('새 창')}',
            builder: (_, s) => Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: k.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: k.line),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      t(open),
                      style: OreumType.label
                          .weight(FontWeight.w600)
                          .copyWith(color: k.textPrimary),
                    ),
                  ),
                  OreumIcon('external-link', size: 16, color: k.textPrimary),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          OreumButton(
            block: true,
            size: ButtonSize.sm,
            variant: ButtonVariant.ghost,
            onPressed: onAdd,
            child: Text(t('예매 예정으로 담기')),
          ),
          const SizedBox(height: 8),
          Text(
            '${t(b.provider)} · ${t('확인')} ${b.verifiedOn}',
            style: OreumType.micro.copyWith(color: k.fgSubtle),
          ),
        ],
      ),
    );
  }
}
