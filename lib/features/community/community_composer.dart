/// 여행 이야기 쓰기 · 수정 (client/features/community/CommunityComposer.tsx).
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../app/saved_products.dart';
import '../../auth/auth_providers.dart';
import '../../i18n/i18n.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../models/course_draft.dart';
import '../../models/plan.dart';
import '../../ui/buttons.dart';
import '../../ui/feedback.dart';
import '../../ui/inputs.dart';
import '../../ui/modal.dart';
import '../../ui/pressable.dart';
import '../account/form_kit.dart';
import '../trips/saved_plans_store.dart';
import '../trips/ticket_trips.dart';
import 'community_api.dart';
import 'community_model.dart';
import 'itinerary.dart';
import 'itinerary_card.dart';

/// Opens the composer; returns the saved post id.
Future<String?> showCommunityComposer(
  BuildContext context, {
  CommunityPost? post,
}) => showOreumModal<String>(
  context,
  title: context.t(post != null ? '여행 이야기 수정' : '여행 이야기 쓰기'),
  size: ModalSize.lg,
  builder: (_) => CommunityComposer(post: post),
);

class CommunityComposer extends ConsumerStatefulWidget {
  const CommunityComposer({super.key, this.post});
  final CommunityPost? post;

  @override
  ConsumerState<CommunityComposer> createState() => _CommunityComposerState();
}

class _CommunityComposerState extends ConsumerState<CommunityComposer> {
  late final _title = TextEditingController(text: widget.post?.title ?? '');
  late final _body = TextEditingController(text: widget.post?.body ?? '');
  late String _category = widget.post?.category ?? 'story';
  late String _region = widget.post?.region ?? 'all';
  late CommunityItinerary? _itinerary = widget.post?.itinerary;
  bool _picker = false, _busy = false;
  String _pickNote = '', _error = '';
  final _attempt = RequestAttempt();

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _chooseCourse(SavedPlan plan) {
    final places = ref.read(placesByIdProvider).value?.values.toList() ?? [];
    final next = snapshotCourse(plan, places);
    setState(() {
      if (next == null) {
        _pickNote = '이 일정의 장소 이름을 찾지 못했습니다.';
      } else {
        _itinerary = next;
        _picker = false;
        _pickNote = '';
      }
    });
  }

  void _chooseHike(SavedProduct item) {
    final next = snapshotHike(item);
    setState(() {
      if (next == null) {
        _pickNote = '이 등반 일정에서 보여줄 단계가 없습니다.';
      } else {
        _itinerary = next;
        _picker = false;
        _pickNote = '';
      }
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    final data = validateCommunityPost(
      title: _title.text,
      body: _body.text,
      category: _category,
      region: _region,
      itinerary: _itinerary,
    );
    if (data == null) {
      setState(() => _error = '제목은 2~120자, 내용은 2~10,000자로 작성해 주세요.');
      return;
    }
    final id = _attempt.idFor(jsonEncode(data.toJson()));
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final post = widget.post;
      final result = await ref
          .read(communityApiProvider)
          .write(post != null ? '/posts/${post.id}' : '/posts', {
            ...data.toJson(),
            'requestId': id,
            if (post != null) 'revision': post.revision,
          }, post != null ? 'PATCH' : 'POST');
      if (!mounted) return;
      final saved = (result is Map ? result['id'] : null)?.toString() ?? '';
      Navigator.of(context).pop(saved.isEmpty ? post?.id : saved);
    } catch (e) {
      if (mounted) setState(() => _error = boardError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.translator.fn;
    final auth = ref.watch(authControllerProvider).state;
    final member = auth.session != null;
    final nickname = member ? ref.watch(memberNicknameProvider).nickname : '';
    final field = OreumType.caption
        .weight(FontWeight.w600)
        .copyWith(color: k.fg);
    final children = <Widget>[
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: k.fill,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              member
                  ? t('{name} 님으로 작성해요', {
                      'name': nickname.isNotEmpty ? nickname : t('회원'),
                    })
                  : t('이 글에서는 익명1로 시작해요'),
              style: OreumType.caption
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
            const SizedBox(height: 4),
            Text(
              t(
                member
                    ? '회원명은 내 계정에서 설정한 이름으로 표시됩니다.'
                    : '같은 브라우저에서 쓴 댓글은 이 글 안에서 같은 번호를 사용해요. 쿠키를 지우면 이전 글을 수정·삭제할 수 없어요.',
              ),
              style: OreumType.caption.copyWith(color: k.fgMuted, height: 1.6),
            ),
          ],
        ),
      ),
      TwoColumns(
        children: [
          FieldBlock(
            small: true,
            label: t('이야기 분류'),
            gap: 8,
            child: OreumSelect<String>(
              value: _category,
              options: [
                for (final c in communityCategories)
                  SelectOption(c.id, t(c.label)),
              ],
              onChanged: _busy ? null : (v) => setState(() => _category = v),
            ),
          ),
          FieldBlock(
            small: true,
            label: t('여행 지역'),
            gap: 8,
            child: OreumSelect<String>(
              value: _region,
              options: [
                for (final r in communityRegions) SelectOption(r.$1, t(r.$2)),
              ],
              onChanged: _busy ? null : (v) => setState(() => _region = v),
            ),
          ),
        ],
      ),
      FieldBlock(
        small: true,
        label: t('제목'),
        gap: 8,
        child: OreumField(
          key: const ValueKey('community-title'),
          controller: _title,
          enabled: !_busy,
          maxLength: 120,
          hint: t('어떤 제주 이야기를 들려주실 건가요?'),
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(t('내 여행 일정'), style: field),
              if (_itinerary != null)
                UnderlineButton(
                  label: t('일정 빼기'),
                  bold: true,
                  minHeight: 40,
                  color: k.fgMuted,
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _itinerary = null;
                          _pickNote = '';
                        }),
                )
              else
                UnderlineButton(
                  label: t('내 여행 일정 불러오기'),
                  bold: true,
                  minHeight: 40,
                  color: k.textPrimary,
                  onPressed: _busy
                      ? null
                      : () => setState(() => _picker = !_picker),
                ),
            ],
          ),
          if (_itinerary != null) ...[
            const SizedBox(height: 12),
            ItineraryCard(
              key: ValueKey(
                '${_itinerary!.kind}:${_itinerary!.title}:${_itinerary!.days.length}',
              ),
              trip: _itinerary!,
            ),
          ],
          if (_picker && _itinerary == null) ...[
            const SizedBox(height: 12),
            _Picker(
              member: member,
              busy: _busy,
              onCourse: _chooseCourse,
              onHike: _chooseHike,
              note: _pickNote,
            ),
          ],
        ],
      ),
      FieldBlock(
        small: true,
        label: t('내용'),
        gap: 8,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OreumField(
              key: const ValueKey('community-body'),
              controller: _body,
              enabled: !_busy,
              maxLength: 10000,
              minLines: 8,
              maxLines: 16,
              semanticLabel: t('내용'),
              keyboardType: TextInputType.multiline,
              hint: t(
                '방문한 장소, 여행 시기, 기억에 남는 순간을 나눠 주세요.\n동행을 찾는다면 날짜와 여행 스타일을 적어 주세요.',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 4),
            Text(
              '${groupThousands(_body.text.length)} / 10,000',
              textAlign: TextAlign.right,
              style: OreumType.caption.copyWith(color: k.fgSubtle),
            ),
          ],
        ),
      ),
      Text(
        t('연락처·계좌번호 등 개인정보는 공개하지 마세요. 서로를 존중하는 여행 이야기를 나눠 주세요.'),
        style: OreumType.caption.copyWith(color: k.fgSubtle),
      ),
      if (_error.isNotEmpty)
        NoteBox(
          t(_error),
          kind: NoticeKind.error,
          action: _error == noNicknameMessage
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OreumButton(
                    size: ButtonSize.sm,
                    variant: ButtonVariant.secondary,
                    onPressed: () {
                      Navigator.of(context).pop();
                      ref.read(appIntentsProvider).openAccount();
                    },
                    child: Text(t('내 계정')),
                  ),
                )
              : null,
        ),
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          OreumButton(
            variant: ButtonVariant.secondary,
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(t('취소')),
          ),
          const SizedBox(width: 8),
          OreumButton(
            key: const ValueKey('community-submit'),
            onPressed: _busy || auth.loading ? null : _submit,
            child: Text(
              t(
                _busy
                    ? '저장 중…'
                    : widget.post != null
                    ? '수정 완료'
                    : '이야기 등록',
              ),
            ),
          ),
        ],
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 20),
          children[i],
        ],
      ],
    );
  }
}

class _Picker extends ConsumerWidget {
  const _Picker({
    required this.member,
    required this.busy,
    required this.onCourse,
    required this.onHike,
    required this.note,
  });
  final bool member;
  final bool busy;
  final ValueChanged<SavedPlan> onCourse;
  final ValueChanged<SavedProduct> onHike;
  final String note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.tokens;
    final t = context.translator.fn;
    final children = <Widget>[];
    if (!member) {
      children.add(
        Text(
          t('로그인하면 내 여행에 저장한 일정을 이 글에 붙일 수 있어요.'),
          style: OreumType.caption.copyWith(color: k.fgMuted, height: 1.6),
        ),
      );
    } else {
      final plans = ref.watch(savedPlansProvider);
      final hikes = ref.watch(savedProductsProvider);
      final placesLoading = ref.watch(placesByIdProvider).isLoading;
      if (plans.loading || hikes.loading) {
        children.add(StatusLine(t('저장한 일정을 불러오는 중…')));
      }
      if (plans.error != null || hikes.error != null) {
        children.add(
          Text(
            t('저장한 일정을 불러오지 못했습니다. 다시 시도해 주세요.'),
            style: OreumType.caption.copyWith(color: k.danger),
          ),
        );
      }
      if (!plans.loading &&
          !hikes.loading &&
          plans.plans.isEmpty &&
          hikes.items.isEmpty) {
        children.add(
          Text(
            t('저장한 일정이 없습니다. 내 여행에 일정을 저장한 뒤 불러올 수 있어요.'),
            style: OreumType.caption.copyWith(color: k.fgMuted, height: 1.6),
          ),
        );
      }
      Widget item(String title, String sub, VoidCallback? onTap) => Pressable(
        onTap: onTap,
        builder: (_, s) => Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OreumType.caption
                          .weight(FontWeight.w600)
                          .copyWith(color: k.fg),
                    ),
                    Text(
                      sub,
                      style: OreumType.micro.copyWith(color: k.fgSubtle),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                t('불러오기'),
                style: OreumType.caption
                    .weight(FontWeight.w600)
                    .copyWith(color: k.textPrimary),
              ),
            ],
          ),
        ),
      );
      for (final p in plans.plans) {
        children.add(
          item(
            p.name,
            '${t('코스 빌더')} · ${t('{n}곳', {'n': p.draft.placeIds.length})}',
            busy || placesLoading ? null : () => onCourse(p),
          ),
        );
      }
      for (final h in hikes.items) {
        final start = h.request.startDate;
        children.add(
          item(
            h.title,
            '${t('한라산 등반')}${start.isNotEmpty ? ' · $start' : ''}',
            busy ? null : () => onHike(h),
          ),
        );
      }
    }
    if (note.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            t(note),
            style: OreumType.caption.copyWith(color: k.danger),
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}
