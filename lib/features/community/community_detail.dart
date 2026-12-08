/// 커뮤니티 글 (client/features/community/CommunityDetail.tsx) — the post,
/// 공감, comments (requestId reused on retry), owner edit/delete, report.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/locations.dart';
import '../../auth/auth_providers.dart';
import '../../i18n/i18n.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/feedback.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/modal.dart';
import '../../ui/page_scroll.dart';
import '../../ui/pressable.dart';
import '../account/form_kit.dart';
import 'community_api.dart';
import 'community_composer.dart';
import 'community_model.dart';
import 'itinerary_card.dart';

class CommunityDetailPage extends ConsumerStatefulWidget {
  const CommunityDetailPage({super.key, required this.id, this.onBack});
  final String id;

  /// Back to the list (default: go to /community).
  final VoidCallback? onBack;

  @override
  ConsumerState<CommunityDetailPage> createState() =>
      _CommunityDetailPageState();
}

class _CommunityDetailPageState extends ConsumerState<CommunityDetailPage> {
  CommunityDetail? _data;
  String _error = '', _notice = '';
  bool _loading = true, _busy = false, _moreBusy = false;
  final _comment = TextEditingController();
  final _attempt = RequestAttempt();
  int _generation = 0;

  CommunityApi get _api => ref.read(communityApiProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _generation++;
    _comment.dispose();
    super.dispose();
  }

  /// onChanged(): the board under this page refetches.
  void _changed() => ref.read(communityChangesProvider.notifier).bump();

  void _back() {
    // The web list refetches whenever the viewer returns from a post.
    _changed();
    if (widget.onBack != null) {
      widget.onBack!();
    } else {
      GoRouter.of(context).go(AppPaths.community);
    }
  }

  Future<void> _load() async {
    final version = ++_generation;
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final v = await _api.detail(widget.id);
      if (_generation == version && mounted) setState(() => _data = v);
    } catch (e) {
      if (_generation == version && mounted) {
        setState(() => _error = boardError(e));
      }
    } finally {
      if (_generation == version && mounted) setState(() => _loading = false);
    }
  }

  Future<void> _perform(Future<void> Function() fn) async {
    if (_busy || ref.read(authControllerProvider).state.loading) return;
    setState(() {
      _busy = true;
      _error = '';
      _notice = '';
    });
    try {
      await fn();
    } catch (e) {
      if (mounted) setState(() => _error = boardError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _addComment() {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    _perform(() async {
      final id = _attempt.idFor(text);
      await _api.write('/posts/${widget.id}/comments', {
        'body': text,
        'requestId': id,
      });
      _comment.clear();
      _attempt.reset();
      _notice = '댓글을 등록했어요.';
      _changed();
      await _load();
    });
  }

  Future<void> _more() async {
    final d = _data;
    if (d == null || _moreBusy) return;
    final version = _generation;
    setState(() => _moreBusy = true);
    try {
      final next = await _api.detail(widget.id, page: d.commentPage + 1);
      if (_generation == version && mounted) {
        setState(
          () => _data = CommunityDetail(
            post: next.post,
            comments: [...d.comments, ...next.comments],
            commentPage: next.commentPage,
            hasMoreComments: next.hasMoreComments,
            liked: next.liked,
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = boardError(e));
    } finally {
      if (mounted) setState(() => _moreBusy = false);
    }
  }

  /// The delete confirmation ('post' or a comment id).
  Future<void> _confirmDelete(String target) async {
    final post = target == 'post';
    final ok = await confirmAction(
      context,
      context.t(
        post
            ? '글과 댓글이 커뮤니티 목록에서 보이지 않게 됩니다.'
            : '댓글 내용 대신 삭제 안내가 표시됩니다. 익명 번호는 바뀌지 않습니다.',
      ),
      title: context.t(post ? '이 글을 삭제할까요?' : '이 댓글을 삭제할까요?'),
      confirmLabel: '삭제',
      danger: true,
    );
    if (!ok || !mounted) return;
    final d = _data;
    if (d == null) return;
    await _perform(() async {
      if (post) {
        await _api.write('/posts/${widget.id}', {
          'revision': d.post.revision,
        }, 'DELETE');
        if (mounted) _back();
      } else {
        await _api.write(
          '/posts/${widget.id}/comments/$target',
          const <String, Object?>{},
          'DELETE',
        );
        _changed();
        await _load();
      }
    });
  }

  /// The report modal sends the request itself and closes only once it
  /// succeeds; a failure stays inside the modal with the typed reason.
  Future<void> _report() async {
    if (_busy) return;
    setState(() {
      _error = '';
      _notice = '';
    });
    final sent = await showOreumModal<bool>(
      context,
      title: context.t('게시글 신고'),
      builder: (_) => _ReportForm(
        submit: (reason) async {
          if (mounted) setState(() => _busy = true);
          try {
            await _api.write('/posts/${widget.id}/report', {'reason': reason});
          } finally {
            if (mounted) setState(() => _busy = false);
          }
        },
      ),
    );
    if (sent == true && mounted) {
      setState(() => _notice = '신고가 접수되었습니다.');
    }
  }

  Future<void> _edit(CommunityPost p) async {
    final id = await showCommunityComposer(context, post: p);
    if (id != null && mounted) {
      _changed();
      await _load();
    }
  }

  /// `<label htmlFor="community-comment">` — the sentence above the comment
  /// field, which is also the field's name.
  String _commentLabel({required bool member}) {
    final t = context.translator.fn;
    if (!member) return t('익명으로 댓글 남기기');
    final n = ref.watch(memberNicknameProvider).nickname;
    return t('{name} 님의 댓글', {'name': n.isNotEmpty ? n : t('회원')});
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final auth = ref.watch(authControllerProvider).state;
    final d = _data;
    final p = d?.post;
    final md = context.screen.md;
    final children = <Widget>[
      Align(
        alignment: Alignment.centerLeft,
        child: Pressable(
          onTap: _back,
          borderRadius: BorderRadius.circular(8),
          builder: (_, s) => ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OreumIcon('arrow-left', size: 16, color: k.textPrimary),
                const SizedBox(width: 4),
                Text(
                  t('커뮤니티 목록'),
                  style: OreumType.label
                      .weight(FontWeight.w600)
                      .copyWith(color: k.textPrimary),
                ),
              ],
            ),
          ),
        ),
      ),
      if (_error.isNotEmpty)
        Semantics(
          liveRegion: true,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: k.dangerWeak,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Text(
                  t(_error),
                  style: OreumType.label.copyWith(color: k.danger),
                ),
                UnderlineButton(
                  label: t('다시 불러오기'),
                  color: k.danger,
                  minHeight: 32,
                  style: OreumType.label,
                  onPressed: _load,
                ),
              ],
            ),
          ),
        ),
      if (_notice.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Semantics(
            liveRegion: true,
            child: Text(
              t(_notice),
              style: OreumType.label.copyWith(color: k.textPrimary),
            ),
          ),
        ),
    ];
    if (_loading && p == null) {
      children.add(
        Semantics(label: t('이야기를 불러오는 중'), child: const PageLoading()),
      );
    } else if (p != null && d != null) {
      final owner = p.author.isOwner;
      children.addAll([
        const SizedBox(height: 20),
        Container(
          padding: EdgeInsets.all(md ? 32 : 20),
          decoration: BoxDecoration(
            color: k.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: k.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: k.primaryWeak,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      t(categoryOf(p.category)?.label ?? ''),
                      style: OreumType.caption
                          .weight(FontWeight.w600)
                          .copyWith(color: k.primaryStrong),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OreumIcon('map-pin', size: 14, color: k.fgSubtle),
                      const SizedBox(width: 4),
                      Text(
                        t(regionLabel(p.region)),
                        style: OreumType.caption.copyWith(color: k.fgSubtle),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Semantics(
                header: true,
                child: Text(
                  p.title,
                  style: OreumType.title
                      .weight(FontWeight.w700)
                      .copyWith(color: k.fg),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: k.line)),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: k.fill,
                          ),
                          child: OreumIcon(
                            'user',
                            size: 16,
                            color: k.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                text: authorName(p.author, t),
                                children: [
                                  TextSpan(
                                    text:
                                        '  ${t(p.author.member ? '회원' : '익명')}',
                                    style: OreumType.micro.copyWith(
                                      color: k.fgSubtle,
                                    ),
                                  ),
                                ],
                              ),
                              style: OreumType.label
                                  .weight(FontWeight.w700)
                                  .copyWith(color: k.fg),
                            ),
                            Text(
                              '${displayDate(p.createdAt, context.appLocale)}${p.revision > 0 ? ' ${t('· 수정됨')}' : ''}',
                              style: OreumType.caption.copyWith(
                                color: k.fgSubtle,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 4,
                      children: owner
                          ? [
                              OreumButton(
                                key: const ValueKey('post-edit'),
                                size: ButtonSize.sm,
                                variant: ButtonVariant.ghost,
                                onPressed: _busy || _loading
                                    ? null
                                    : () => _edit(p),
                                child: Text(t('수정')),
                              ),
                              OreumButton(
                                key: const ValueKey('post-delete'),
                                size: ButtonSize.sm,
                                variant: ButtonVariant.ghost,
                                onPressed: _busy || _loading
                                    ? null
                                    : () => _confirmDelete('post'),
                                child: Text(t('삭제')),
                              ),
                            ]
                          : [
                              OreumButton(
                                key: const ValueKey('post-report'),
                                size: ButtonSize.sm,
                                variant: ButtonVariant.ghost,
                                onPressed: _busy ? null : _report,
                                child: Text(t('신고')),
                              ),
                            ],
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 180),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: SelectableText(
                    p.body,
                    style: OreumType.body.copyWith(color: k.fg, height: 2),
                  ),
                ),
              ),
              if (p.itinerary != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 28),
                  child: ItineraryCard(trip: p.itinerary!),
                ),
              Container(
                padding: const EdgeInsets.only(top: 20),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: k.line)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OreumButton(
                      key: const ValueKey('post-like'),
                      variant: d.liked
                          ? ButtonVariant.soft
                          : ButtonVariant.outline,
                      icon: 'heart',
                      onPressed: _busy || _loading
                          ? null
                          : () => _perform(() async {
                              await _api.write('/posts/${widget.id}/like', {
                                'liked': !d.liked,
                              }, 'PUT');
                              _changed();
                              await _load();
                            }),
                      child: Text('${t('공감')} ${p.likeCount}'),
                    ),
                    Text(
                      '${t('댓글')} ${p.commentCount}',
                      style: OreumType.caption.copyWith(color: k.fgSubtle),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        Text.rich(
          TextSpan(
            text: t('여행자들의 대화'),
            children: [
              TextSpan(
                text: ' ${p.commentCount}',
                style: TextStyle(color: k.textPrimary),
              ),
            ],
          ),
          style: OreumType.headline
              .weight(FontWeight.w700)
              .copyWith(color: k.fg),
        ),
        const SizedBox(height: 16),
        Container(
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
                _commentLabel(member: auth.session != null),
                style: OreumType.caption
                    .weight(FontWeight.w600)
                    .copyWith(color: k.fg),
              ),
              const SizedBox(height: 8),
              OreumField(
                key: const ValueKey('comment-field'),
                semanticLabel: _commentLabel(member: auth.session != null),
                controller: _comment,
                enabled: !_busy,
                maxLength: 2000,
                minLines: 4,
                maxLines: 10,
                keyboardType: TextInputType.multiline,
                hint: t('따뜻한 한마디, 도움이 되는 여행 정보를 남겨 주세요.'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text(
                    t('같은 비회원은 이 글에서 같은 익명 번호를 사용해요.'),
                    style: OreumType.micro.copyWith(color: k.fgSubtle),
                  ),
                  OreumButton(
                    key: const ValueKey('comment-submit'),
                    onPressed:
                        _busy || auth.loading || _comment.text.trim().isEmpty
                        ? null
                        : _addComment,
                    child: Text(t(_busy ? '처리 중…' : '댓글 등록')),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < d.comments.length; i++) ...[
          if (i > 0) Divider(height: 1, color: k.line),
          _CommentRow(
            comment: d.comments[i],
            busy: _busy,
            onDelete: () => _confirmDelete(d.comments[i].id),
          ),
        ],
        if (d.comments.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Text(
              t('첫 번째 댓글로 이야기를 이어 주세요.'),
              textAlign: TextAlign.center,
              style: OreumType.label.copyWith(color: k.fgSubtle),
            ),
          ),
        if (d.hasMoreComments)
          OreumButton(
            block: true,
            variant: ButtonVariant.outline,
            onPressed: _moreBusy ? null : _more,
            child: Text(t(_moreBusy ? '불러오는 중…' : '댓글 더 보기')),
          ),
      ]);
    }
    return PageScroll(
      maxWidth: 860,
      padding: EdgeInsets.only(top: md ? 40 : 24, bottom: md ? 40 : 24),
      children: children,
    );
  }
}

class _CommentRow extends StatelessWidget {
  const _CommentRow({
    required this.comment,
    required this.busy,
    required this.onDelete,
  });
  final CommunityComment comment;
  final bool busy;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final c = comment;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      authorName(c.author, t),
                      style: OreumType.caption
                          .weight(FontWeight.w600)
                          .copyWith(color: k.fg),
                    ),
                    if (c.isPostAuthor)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: k.primaryWeak,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          t('글쓴이'),
                          style: OreumType.micro.copyWith(
                            color: k.primaryStrong,
                          ),
                        ),
                      ),
                    Text(
                      displayDate(c.createdAt, context.appLocale),
                      style: OreumType.caption.copyWith(color: k.fgSubtle),
                    ),
                  ],
                ),
              ),
              if (c.author.isOwner && !c.deleted)
                UnderlineButton(
                  key: ValueKey('comment-delete-${c.id}'),
                  label: t('삭제'),
                  minHeight: 40,
                  color: k.fgSubtle,
                  onPressed: busy ? null : onDelete,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            c.deleted ? t(c.body) : c.body,
            style: OreumType.label.copyWith(
              color: c.deleted ? k.fgSubtle : k.fgMuted,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportForm extends StatefulWidget {
  const _ReportForm({required this.submit});

  /// POST /community/posts/:id/report; throws on failure.
  final Future<void> Function(String reason) submit;
  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  final _reason = TextEditingController();
  bool _busy = false;
  String _error = '';

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await widget.submit(_reason.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = boardError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.translator.fn;
    final ok = _reason.text.trim().runes.length >= 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldBlock(
          label: t('신고 사유'),
          weight: FontWeight.w400,
          gap: 12,
          child: OreumField(
            key: const ValueKey('report-reason'),
            controller: _reason,
            maxLength: 500,
            minLines: 5,
            maxLines: 8,
            hint: t('광고, 욕설, 개인정보 노출 등 사유를 알려 주세요.'),
            enabled: !_busy,
            onChanged: (_) => setState(() {}),
          ),
        ),
        if (_error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(
              liveRegion: true,
              child: Text(
                t(_error),
                key: const ValueKey('report-error'),
                style: OreumType.label.copyWith(color: context.tokens.danger),
              ),
            ),
          ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: OreumButton(
            key: const ValueKey('report-submit'),
            onPressed: ok && !_busy ? _submit : null,
            child: Text(t(_busy ? '접수 중…' : '신고 접수')),
          ),
        ),
      ],
    );
  }
}
