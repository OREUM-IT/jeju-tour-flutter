/// 네이버에서 업체 찾기 (NaverPlaceSearch.tsx) — POST /api/naver-search
/// {query}, gated on GET /api/naver-search/status (production answers
/// configured:false and the POST 503s). The direct 네이버 link always stays.
/// Results are display-only: never stored and never passed on.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import '../../models/course_place.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/bilingual.dart';
import '../../ui/inputs.dart';
import '../../ui/pressable.dart';
import 'links.dart';

Future<bool>? _status;

/// Asked once per session; a failure counts as not configured (and is asked
/// again next time).
Future<bool> naverSearchConfigured(ApiClient api) => _status ??= api
    .get('/naver-search/status')
    .then((s) => asBool(asMap(s)['configured']))
    .catchError((Object _) {
      _status = null;
      return false;
    });

/// safeLink — http(s) only.
String? safeLink(String value) {
  final u = Uri.tryParse(value);
  return u != null &&
          (u.scheme == 'https' || u.scheme == 'http') &&
          u.host.isNotEmpty
      ? u.toString()
      : null;
}

/// SearchText — only the documented `<b>…</b>` emphasis, never HTML.
List<TextSpan> searchSpans(String value) {
  final out = <TextSpan>[];
  final re = RegExp(r'<b>(.*?)</b>');
  var last = 0;
  for (final m in re.allMatches(value)) {
    if (m.start > last) out.add(TextSpan(text: value.substring(last, m.start)));
    out.add(
      TextSpan(
        text: m.group(1),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
    last = m.end;
  }
  if (last < value.length) out.add(TextSpan(text: value.substring(last)));
  return out;
}

class NaverPlaceSearch extends ConsumerStatefulWidget {
  const NaverPlaceSearch({super.key, required this.place});
  final CoursePlace place;
  @override
  ConsumerState<NaverPlaceSearch> createState() => _NaverPlaceSearchState();
}

class _NaverPlaceSearchState extends ConsumerState<NaverPlaceSearch> {
  bool _open = false, _busy = false;
  String _error = '';
  bool? _configured;
  late final _query = TextEditingController(text: '제주 ${widget.place.name}');
  List<JsonMap>? _items;
  CancelToken? _cancel;

  @override
  void initState() {
    super.initState();
    naverSearchConfigured(ref.read(apiClientProvider)).then((ok) {
      if (mounted) setState(() => _configured = ok);
    });
  }

  @override
  void dispose() {
    _cancel?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_cancel != null || _query.text.trim().isEmpty) return;
    final cancel = _cancel = CancelToken();
    setState(() {
      _busy = true;
      _error = '';
      _items = null;
    });
    try {
      final data = await ref.read(apiClientProvider).post('/naver-search', {
        'query': _query.text,
      }, cancel: cancel);
      if (!cancel.isCancelled && mounted) {
        setState(() => _items = asMaps(asMap(data)['items']));
      }
    } catch (e) {
      if (!cancel.isCancelled && mounted) {
        setState(
          () => _error = e is ApiException ? e.message : '네이버 검색에 연결하지 못했습니다.',
        );
      }
    } finally {
      if (identical(_cancel, cancel)) {
        _cancel = null;
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  void _close() {
    _cancel?.cancel();
    _cancel = null;
    setState(() {
      _open = false;
      _busy = false;
      _items = null;
      _error = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator;
    final label = OreumType.label.copyWith(color: k.fg, height: 1.625);
    final items = _items;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Pressable(
              onTap: () => _open ? _close() : setState(() => _open = true),
              toggled: _open,
              builder: (_, _) => ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: 1,
                  child: Text(
                    t(_open ? '네이버 검색 닫기' : '네이버에서 업체 찾기'),
                    style: OreumType.label
                        .weight(FontWeight.w600)
                        .copyWith(color: k.textPrimary),
                  ),
                ),
              ),
            ),
          ),
          if (_open) ...[
            Text(
              t('업체명과 주소를 비교해 확인하세요. 영업시간·요금은 이 검색에서 제공되지 않습니다.'),
              style: label,
            ),
            if (_configured == true) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      label: t('네이버 업체 검색어'),
                      textField: true,
                      child: TextField(
                        controller: _query,
                        enabled: !_busy,
                        maxLength: 120,
                        onChanged: (_) => setState(() => _items = null),
                        onSubmitted: (_) => _search(),
                        style: OreumType.label.copyWith(color: k.fg),
                        decoration: oreumFieldDecoration(
                          context,
                          radius: 8,
                        ).copyWith(counterText: ''),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Pressable(
                    onTap: _busy || _query.text.trim().isEmpty ? null : _search,
                    borderRadius: BorderRadius.circular(8),
                    disabledOpacity: .5,
                    builder: (_, _) => Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: k.fill,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(t(_busy ? '검색 중…' : '검색'), style: label),
                    ),
                  ),
                ],
              ),
            ],
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(t(_error), style: label),
                ),
              ),
            SheetLink(
              label: '${t('네이버에서 직접 확인')} ↗',
              url:
                  'https://search.naver.com/search.naver?query=${Uri.encodeComponent(_query.text)}',
              external: false,
              underline: true,
              minHeight: 44,
              style: OreumType.label.weight(FontWeight.w400),
            ),
            if (items != null)
              Container(
                padding: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: k.line)),
                ),
                child: Semantics(
                  container: true,
                  label: t('네이버 검색 결과'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        t('네이버 검색 결과'),
                        style: label.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (items.isEmpty)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            t('검색 결과가 없습니다. 업체명이나 지역을 바꿔 검색하세요.'),
                            style: label,
                          ),
                        ),
                      for (final item in items)
                        Container(
                          margin: const EdgeInsets.only(top: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: k.fill,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text.rich(
                                TextSpan(
                                  children: searchSpans(
                                    asString(item['title']),
                                  ),
                                ),
                                style: label.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(asString(item['category']), style: label),
                              Bilingual(
                                asText(item['roadAddress']) ??
                                    asString(item['address']),
                                style: label,
                              ),
                              if (asText(item['description']) != null)
                                Text.rich(
                                  TextSpan(
                                    children: searchSpans(
                                      asString(item['description']),
                                    ),
                                  ),
                                  style: label,
                                ),
                              if (safeLink(asString(item['link']))
                                  case final url?)
                                SheetLink(
                                  label: '${t('검색 결과 원본 보기')} ↗',
                                  url: url,
                                  external: false,
                                  underline: true,
                                  minHeight: 44,
                                  style: OreumType.label.weight(
                                    FontWeight.w400,
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
