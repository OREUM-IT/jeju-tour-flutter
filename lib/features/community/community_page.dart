/// 커뮤니티 목록 (client/features/community/CommunityPage.tsx).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../core/api/api_client.dart';
import '../../i18n/i18n.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/page_scroll.dart';
import '../../ui/pressable.dart';
import '../account/form_kit.dart';
import 'community_api.dart';
import 'community_composer.dart';
import 'community_model.dart';

class CommunityBoard extends ConsumerStatefulWidget {
  const CommunityBoard({super.key});

  @override
  ConsumerState<CommunityBoard> createState() => _CommunityBoardState();
}

class _CommunityBoardState extends ConsumerState<CommunityBoard> {
  String _category = '', _region = '', _search = '', _sort = 'recent';
  int _page = 1;
  final _query = TextEditingController();
  CommunityList? _data;
  bool _loading = true;
  String _error = '';
  CancelToken? _cancel;

  @override
  void initState() {
    super.initState();
    // The post page sits on top of this board (nested route): refetch after
    // its changes and on the way back, like the web list effect.
    ref.listenManual(communityChangesProvider, (_, _) {
      if (mounted) _load();
    });
    _load();
  }

  @override
  void dispose() {
    _cancel?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _cancel?.cancel();
    final cancel = _cancel = CancelToken();
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final next = await ref
          .read(communityApiProvider)
          .list(
            category: _category,
            region: _region,
            q: _search,
            sort: _sort,
            page: _page,
            cancel: cancel,
          );
      if (!cancel.isCancelled && mounted) setState(() => _data = next);
    } catch (e) {
      if (!cancel.isCancelled && mounted) {
        setState(() => _error = boardError(e));
      }
    } finally {
      if (!cancel.isCancelled && mounted) setState(() => _loading = false);
    }
  }

  void _set(VoidCallback f) {
    setState(f);
    _load();
  }

  Future<void> _compose() async {
    final id = await showCommunityComposer(context);
    if (id != null && mounted) {
      _load();
      ref.read(appIntentsProvider).openPost(id);
    }
  }

  void _reset() => _set(() {
    _category = '';
    _region = '';
    _search = '';
    _query.clear();
    _page = 1;
  });

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final intents = ref.read(appIntentsProvider);
    final current = categoryOf(_category);
    final filtered =
        _category.isNotEmpty || _region.isNotEmpty || _search.isNotEmpty;
    final md = context.screen.md;
    final lg = context.screen.lg;
    final data = _data;

    final hero = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: k.fillWeak,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: k.line),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -32,
            top: -56,
            child: ExcludeSemantics(
              child: Container(
                width: 256,
                height: 256,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: k.primary.withValues(alpha: .05),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(md ? 36 : 24),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 24,
              runSpacing: 24,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 576),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OreumIcon('chat', size: 16, color: k.textPrimary),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              t('제주 여행자들의 이야기'),
                              style: OreumType.caption
                                  .weight(FontWeight.w700)
                                  .copyWith(color: k.textPrimary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Semantics(
                        header: true,
                        child: Text(
                          t('함께 나누면, 더 좋은 제주'),
                          style: (md ? OreumType.display : OreumType.title)
                              .weight(FontWeight.w700)
                              .copyWith(color: k.fg, height: 1.25),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '${t('기억에 남는 풍경부터 나만 아는 맛집까지.')}${context.screen.sm ? '\n' : ' '}${t('서로의 경험으로 다음 여행을 채워 보세요.')}',
                        style: OreumType.label.copyWith(
                          color: k.fgMuted,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
                OreumButton(
                  key: const ValueKey('community-compose'),
                  icon: 'edit',
                  onPressed: _compose,
                  child: Text(t('이야기 쓰기')),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    Widget chip(String id, String label, String icon) {
      final on = _category == id;
      return Pressable(
        onTap: () => _set(() {
          _category = id;
          _page = 1;
        }),
        toggled: on,
        borderRadius: BorderRadius.circular(99),
        builder: (_, s) => Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: on
                ? k.primary
                : s.hovered
                ? k.fill
                : k.surface,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: on ? k.primary : k.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OreumIcon(icon, size: 16, color: on ? Colors.white : k.fgMuted),
              const SizedBox(width: 8),
              Text(
                t(label),
                style: OreumType.caption
                    .weight(FontWeight.w600)
                    .copyWith(color: on ? Colors.white : k.fgMuted),
              ),
            ],
          ),
        ),
      );
    }

    final search = Row(
      children: [
        Expanded(
          child: SearchField(
            controller: _query,
            hint: t('제목이나 내용으로 제주 이야기 찾기'),
            semanticLabel: t('이야기 검색'),
            onSubmitted: (s) => _set(() {
              _search = s.trim();
              _page = 1;
            }),
          ),
        ),
        const SizedBox(width: 8),
        OreumButton(
          variant: ButtonVariant.secondary,
          onPressed: () => _set(() {
            _search = _query.text.trim();
            _page = 1;
          }),
          child: Text(t('검색')),
        ),
      ],
    );

    final listHead = Container(
      padding: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: k.line)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [
          Text.rich(
            TextSpan(
              text: t(current?.label ?? '전체 이야기'),
              children: [
                if (!_loading && _error.isEmpty && data != null)
                  TextSpan(
                    text: '  ${groupThousands(data.total)}',
                    style: TextStyle(color: k.textPrimary),
                  ),
              ],
            ),
            style: OreumType.label
                .weight(FontWeight.w600)
                .copyWith(color: k.fg),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SizedBox(
                width: 150,
                child: OreumSelect<String>(
                  value: _region,
                  options: [
                    SelectOption('', t('모든 지역')),
                    for (final r in communityRegions)
                      SelectOption(r.$1, t(r.$2)),
                  ],
                  onChanged: (v) => _set(() {
                    _region = v;
                    _page = 1;
                  }),
                ),
              ),
              SizedBox(
                width: 130,
                child: OreumSelect<String>(
                  value: _sort,
                  options: [
                    SelectOption('recent', t('최신순')),
                    SelectOption('popular', t('공감순')),
                  ],
                  onChanged: (v) => _set(() {
                    _sort = v;
                    _page = 1;
                  }),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    Widget list;
    if (_loading) {
      list = StatusLine(
        t('여행 이야기를 불러오고 있어요'),
        center: true,
        padding: const EdgeInsets.symmetric(vertical: 80),
        style: OreumType.label.copyWith(color: k.fgSubtle),
      );
    } else if (_error.isNotEmpty) {
      list = Container(
        margin: const EdgeInsets.symmetric(vertical: 24),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: k.line),
        ),
        child: Column(
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                t(_error),
                textAlign: TextAlign.center,
                style: OreumType.label.copyWith(color: k.danger),
              ),
            ),
            const SizedBox(height: 16),
            OreumButton(
              variant: ButtonVariant.outline,
              onPressed: _load,
              child: Text(t('다시 불러오기')),
            ),
          ],
        ),
      );
    } else if (data != null && data.posts.isNotEmpty) {
      list = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < data.posts.length; i++) ...[
            if (i > 0) Divider(height: 1, color: k.line),
            _PostRow(
              post: data.posts[i],
              onTap: () => intents.openPost(data.posts[i].id),
            ),
          ],
        ],
      );
    } else {
      list = Padding(
        padding: const EdgeInsets.symmetric(vertical: 64),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: k.fill,
                borderRadius: BorderRadius.circular(16),
              ),
              child: OreumIcon(
                current?.icon ?? 'chat',
                size: 24,
                color: k.textPrimary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              t(filtered ? '아직 일치하는 이야기가 없어요' : '제주의 첫 이야기를 들려주세요'),
              textAlign: TextAlign.center,
              style: OreumType.headline
                  .weight(FontWeight.w600)
                  .copyWith(color: k.fg),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 384),
              child: Text(
                t(current?.description ?? '작은 여행 팁도 누군가에게는 꼭 필요한 정보가 될 수 있어요.'),
                textAlign: TextAlign.center,
                style: OreumType.label.copyWith(color: k.fgMuted),
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (filtered)
                  OreumButton(
                    variant: ButtonVariant.outline,
                    onPressed: _reset,
                    child: Text(t('전체 보기')),
                  ),
                OreumButton(onPressed: _compose, child: Text(t('첫 이야기 쓰기'))),
              ],
            ),
          ],
        ),
      );
    }

    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        search,
        const SizedBox(height: 16),
        listHead,
        if (_search.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(
                  t('‘{query}’ 검색 결과', {'query': _search}),
                  style: OreumType.caption.copyWith(color: k.fgMuted),
                ),
                UnderlineButton(
                  label: t('검색 해제'),
                  minHeight: 40,
                  color: k.fgMuted,
                  onPressed: () => _set(() {
                    _search = '';
                    _query.clear();
                    _page = 1;
                  }),
                ),
              ],
            ),
          ),
        list,
        if (!_loading &&
            _error.isEmpty &&
            data != null &&
            (_page > 1 || data.hasMore))
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OreumButton(
                  variant: ButtonVariant.outline,
                  onPressed: _page <= 1 ? null : () => _set(() => _page--),
                  child: Text(t('이전')),
                ),
                const SizedBox(width: 16),
                Text(
                  t('{n} 페이지', {'n': _page}),
                  style: OreumType.caption.copyWith(color: k.fgSubtle),
                ),
                const SizedBox(width: 16),
                OreumButton(
                  variant: ButtonVariant.outline,
                  onPressed: !data.hasMore ? null : () => _set(() => _page++),
                  child: Text(t('다음')),
                ),
              ],
            ),
          ),
      ],
    );

    final aside = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: k.fillWeak,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: k.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OreumIcon('navigation', size: 24, color: k.textPrimary),
              const SizedBox(height: 12),
              Text(
                t('지금, 어떤 여행 중인가요?'),
                style: OreumType.headline
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fg),
              ),
              const SizedBox(height: 8),
              Text(
                '${t('혼자여도, 함께여도 좋아요.')}\n${t('제주를 좋아하는 마음으로 만나요.')}',
                style: OreumType.caption.copyWith(
                  color: k.fgMuted,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 16),
              for (final c in communityCategories)
                Pressable(
                  onTap: () => _set(() {
                    _category = c.id;
                    _page = 1;
                  }),
                  borderRadius: BorderRadius.circular(8),
                  builder: (_, s) => Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        OreumIcon(c.icon, size: 16, color: k.textPrimary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t(c.label),
                                style: OreumType.caption
                                    .weight(FontWeight.w600)
                                    .copyWith(color: k.fg),
                              ),
                              Text(
                                t(c.description),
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
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: k.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  OreumIcon('users', size: 16, color: k.textPrimary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      t('우리의 여행 약속'),
                      style: OreumType.label
                          .weight(FontWeight.w600)
                          .copyWith(color: k.fg),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                t('회원은 회원명으로, 비회원은 글마다 익명 번호로 참여해요. 같은 글에서는 같은 번호가 유지됩니다.'),
                style: OreumType.caption.copyWith(
                  color: k.fgMuted,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                t('서로 존중하고, 직접 경험한 정보를 나눠 주세요. 광고·욕설·개인정보가 담긴 글은 신고할 수 있어요.'),
                style: OreumType.caption.copyWith(
                  color: k.fgSubtle,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return PageScroll(
      padding: EdgeInsets.only(top: md ? 40 : 24, bottom: md ? 40 : 24),
      children: [
        hero,
        const SizedBox(height: 24),
        Semantics(
          container: true,
          label: t('이야기 분류'),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              chip('', '전체 이야기', 'chat'),
              for (final c in communityCategories) chip(c.id, c.label, c.icon),
            ],
          ),
        ),
        const SizedBox(height: 28),
        if (lg)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: main),
              const SizedBox(width: 28),
              SizedBox(width: 260, child: aside),
            ],
          )
        else ...[
          main,
          const SizedBox(height: 28),
          aside,
        ],
      ],
    );
  }
}

class _PostRow extends StatelessWidget {
  const _PostRow({required this.post, required this.onTap});
  final CommunityPost post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final p = post;
    final sm = context.screen.sm;
    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      semanticLabel: p.title,
      builder: (_, s) => Container(
        padding: EdgeInsets.symmetric(vertical: 24, horizontal: sm ? 12 : 0),
        decoration: BoxDecoration(
          color: s.hovered ? k.fillWeak : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: k.primaryWeak,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    t(categoryOf(p.category)?.label ?? ''),
                    style: OreumType.micro
                        .weight(FontWeight.w600)
                        .copyWith(color: k.primaryStrong),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OreumIcon('map-pin', size: 12, color: k.fgSubtle),
                    const SizedBox(width: 4),
                    Text(
                      t(regionLabel(p.region)),
                      style: OreumType.micro.copyWith(color: k.fgSubtle),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              p.title,
              style: OreumType.headline
                  .weight(FontWeight.w600)
                  .copyWith(color: s.hovered ? k.textPrimary : k.fg),
            ),
            if ((p.itinerary?.days.length ?? 0) > 0) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: k.fill,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  t('여행 일정 {n}일', {'n': p.itinerary!.days.length}),
                  style: OreumType.micro
                      .weight(FontWeight.w600)
                      .copyWith(color: k.textPrimary),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              p.body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: OreumType.label.copyWith(color: k.fgMuted, height: 1.6),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: authorName(p.author, t),
                        style: OreumType.caption
                            .weight(FontWeight.w500)
                            .copyWith(color: k.fgMuted),
                      ),
                      TextSpan(
                        text:
                            ' · ${displayDate(p.createdAt, context.appLocale)}',
                      ),
                    ],
                  ),
                  style: OreumType.caption.copyWith(color: k.fgSubtle),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OreumIcon('heart', size: 14, color: k.fgSubtle),
                    const SizedBox(width: 4),
                    Semantics(
                      label: '${t('공감')} ${p.likeCount}',
                      child: Text(
                        '${p.likeCount}',
                        style: OreumType.caption.copyWith(color: k.fgSubtle),
                      ),
                    ),
                    const SizedBox(width: 16),
                    OreumIcon('chat', size: 14, color: k.fgSubtle),
                    const SizedBox(width: 4),
                    Semantics(
                      label: '${t('댓글')} ${p.commentCount}',
                      child: Text(
                        '${p.commentCount}',
                        style: OreumType.caption.copyWith(color: k.fgSubtle),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// While the auth state loads (the web shows a spinner, then remounts the
/// board per identity).
class CommunityLoading extends StatelessWidget {
  const CommunityLoading({super.key});
  @override
  Widget build(BuildContext context) =>
      Semantics(label: context.t('커뮤니티를 준비하는 중'), child: const PageLoading());
}
