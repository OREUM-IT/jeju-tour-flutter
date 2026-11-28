/// 제주 면세점 (client/features/home/DutyFree.tsx) — GET /api/duty-free. The
/// public data has no prices: shop records and purchase-count ranks only.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../i18n/i18n.dart';
import '../../models/json.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import 'exchange/exchange_parts.dart';
import 'exchange/fetch_state.dart';

const _source = 'https://www.data.go.kr/data/15144890/openapi.do';
const _shopSite = 'https://www.jdcdutyfree.com/';

String _placeOf(JsonMap s) => [
  asString(s['location']),
  asString(s['detail']),
].where((x) => x.isNotEmpty).join(' · ');

/// A callable phone number (≥ 8 digits), else ''.
String telOf(String phone) {
  final tel = phone.replaceAll(RegExp(r'[^\d+]'), '');
  return tel.replaceAll(RegExp(r'\D'), '').length >= 8 ? tel : '';
}

/// Categories sorted for the chips ('' = 전체 first). Korean collation is
/// approximated by code-unit order (Hangul syllables sort in 가나다 order).
List<String> dutyCategories(List<JsonMap> shops) => [
  '',
  ...({
    for (final s in shops)
      if (asString(s['category']).isNotEmpty) asString(s['category']),
  }.toList()..sort()),
];

class DutyFree extends ConsumerStatefulWidget {
  const DutyFree({super.key});

  @override
  ConsumerState<DutyFree> createState() => _DutyFreeState();
}

class _DutyFreeState extends ConsumerState<DutyFree> with FetchState<DutyFree> {
  @override
  String get fetchPath => '/duty-free';

  String _category = '';
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final raw = asMapOrNull(fetchData);
    final data = raw != null && asString(raw['status']) == 'ok' ? raw : null;
    final kakao = asString(data?['source']) == 'kakao';
    final shops = asMaps(data?['shops']);
    final categories = data == null ? const <String>[] : dutyCategories(shops);
    final list = shops
        .where((s) => _category.isEmpty || asString(s['category']) == _category)
        .toList();
    final visible = _expanded ? list : list.take(8).toList();
    final ranks = asMaps(data?['ranks']);
    final rankDate = asString(data?['rankDate']);
    final columns = 4;
    return Container(
      key: const ValueKey('duty-free'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              t('제주 면세점'),
              style: OreumType.bodyLg
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            t(
              kakao
                  ? '카카오맵에 등록된 제주 면세점입니다. 상품 가격은 없습니다.'
                  : '제주국제공항 JDC면세점의 브랜드, 판매 품목, 위치, 전화번호입니다. 상품 가격은 이 공공데이터에 없습니다.',
            ),
            style: OreumType.caption.copyWith(color: k.fgMuted),
          ),
          if (fetchLoading)
            LoadingLine(t('면세점 정보를 불러오는 중…'), height: 128)
          else if (data == null)
            FillNotice(
              children: [
                Text(
                  t(
                    asString(raw?['reason']) == 'key'
                        ? '면세점 자료를 보려면 공공데이터포털 인증키가 필요합니다.'
                        : '면세점 정보를 불러오지 못했습니다.',
                  ),
                ),
                const SizedBox(height: 8),
                TextAction(label: t('다시 불러오기'), onPressed: reload),
              ],
            )
          else ...[
            if (categories.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: LayoutBuilder(
                  builder: (context, c) {
                    final gap = context.screen.sm ? 8.0 : 6.0;
                    final w = (c.maxWidth - gap * (columns - 1)) / columns;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final item in categories)
                          SizedBox(
                            width: w,
                            child: _GridChip(
                              label: item.isEmpty ? t('전체') : t(item),
                              active: _category == item,
                              onPressed: () => setState(() {
                                _category = item;
                                _expanded = false;
                              }),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            if (visible.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < visible.length; i++)
                      _ShopRow(shop: visible[i], first: i == 0),
                  ],
                ),
              ),
            if (list.length > 8)
              Align(
                alignment: Alignment.centerLeft,
                child: TextAction(
                  label: t(_expanded ? '접기' : '매장 더 보기'),
                  onPressed: () => setState(() => _expanded = !_expanded),
                ),
              ),
            if (ranks.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                t('많이 팔린 상품'),
                style: OreumType.label
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg),
              ),
              const SizedBox(height: 4),
              Text(
                '${t('구매수량 기준입니다. 가격이 아닙니다.')}${rankDate.isNotEmpty ? ' $rankDate' : ''}',
                style: OreumType.micro.copyWith(color: k.fgSubtle),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < ranks.length; i++)
                Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: i == 0
                      ? null
                      : BoxDecoration(
                          border: Border(top: BorderSide(color: k.line)),
                        ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              asString(ranks[i]['name']),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: OreumType.caption
                                  .weight(FontWeight.w600)
                                  .copyWith(color: k.fg),
                            ),
                            Text(
                              [
                                asString(ranks[i]['brand']),
                                asString(ranks[i]['category']),
                                asStrings(ranks[i]['ages']).join('·'),
                              ].where((x) => x.isNotEmpty).join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: OreumType.micro.copyWith(
                                color: k.fgSubtle,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        t('{n}개', {'n': asInt(ranks[i]['quantity'])}),
                        style: OreumType.micro
                            .weight(FontWeight.w600)
                            .copyWith(color: k.fg),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                ExternalLink(
                  url: _shopSite,
                  label: t('JDC면세점 안내'),
                  color: k.primary,
                  bold: true,
                ),
                ExternalLink(
                  url: kakao ? 'https://map.kakao.com/' : _source,
                  label: t(kakao ? '출처: 카카오맵' : '출처: 제주국제자유도시개발센터'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _GridChip extends StatelessWidget {
  const _GridChip({
    required this.label,
    required this.active,
    required this.onPressed,
  });
  final String label;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final sm = context.screen.sm;
    return Semantics(
      button: true,
      toggled: active,
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: sm ? 8 : 4, vertical: 6),
          decoration: BoxDecoration(
            color: active ? k.primaryWeak : k.fill,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: (sm ? OreumType.label : OreumType.caption)
                .weight(active ? FontWeight.w600 : FontWeight.w500)
                .copyWith(
                  color: active ? k.primaryStrong : k.fgMuted,
                  height: 1.25,
                ),
          ),
        ),
      ),
    );
  }
}

class _ShopRow extends StatelessWidget {
  const _ShopRow({required this.shop, required this.first});
  final JsonMap shop;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final brand = asString(shop['brand']);
    final url = asString(shop['url']);
    final phone = asString(shop['phone']);
    final tel = telOf(phone);
    final sub = [
      asString(shop['category']),
      _placeOf(shop),
      asString(shop['store']),
    ].where((x) => x.isNotEmpty).join(' · ');
    final nameStyle = OreumType.caption
        .weight(FontWeight.w600)
        .copyWith(color: k.fg);
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: first
          ? null
          : BoxDecoration(
              border: Border(top: BorderSide(color: k.line)),
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (url.isNotEmpty)
                  ExternalLink(
                    url: url,
                    label: brand,
                    color: k.fg,
                    bold: true,
                    style: OreumType.caption,
                  )
                else
                  Text(
                    brand.isEmpty ? t('브랜드 미기재') : brand,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: nameStyle,
                  ),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OreumType.micro.copyWith(color: k.fgSubtle),
                ),
              ],
            ),
          ),
          if (tel.isNotEmpty)
            ExternalLink(
              url: 'tel:$tel',
              label: phone,
              color: k.primary,
              bold: true,
            )
          else if (phone.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                phone,
                style: OreumType.micro.copyWith(color: k.fgSubtle),
              ),
            ),
        ],
      ),
    );
  }
}
