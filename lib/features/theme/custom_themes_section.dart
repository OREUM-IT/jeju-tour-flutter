/// 나만의 테마 (client/features/theme/CustomThemesSection.tsx) — the member's
/// saved themes: 만들기 · 코스에 담기 · 편집 · 삭제.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/intents.dart';
import '../../auth/account_return.dart';
import '../../auth/auth_providers.dart';
import '../../core/api/api_exception.dart';
import '../../i18n/i18n.dart';
import '../../models/categories.dart';
import '../../models/course_place.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/containers.dart';
import '../../ui/icons/cat_icons.dart';
import '../../ui/icons/oreum_icons.dart';
import '../../ui/pressable.dart';
import '../home/home_parts.dart';
import 'custom_theme_editor.dart';
import 'custom_themes.dart';

String themeIconLabel(CourseCat c) =>
    c == CourseCat.food ? '음식' : catOf[c]!.short;

class CustomThemesSection extends ConsumerWidget {
  const CustomThemesSection({
    super.key,
    required this.places,
    required this.placesLoading,
    required this.placesError,
    this.createRequest = 0,
    required this.onCreateRequestHandled,
  });
  final List<CoursePlace> places;
  final bool placesLoading;
  final String? placesError;
  final int createRequest;
  final VoidCallback onCreateRequestHandled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider).state;
    final owner = auth.userId;
    // Keyed by owner so an account change discards private UI state.
    return _MemberThemes(
      key: ValueKey(owner ?? 'guest'),
      owner: owner,
      authLoading: auth.loading,
      places: places,
      placesLoading: placesLoading,
      placesError: placesError,
      createRequest: createRequest,
      onCreateRequestHandled: onCreateRequestHandled,
    );
  }
}

class _MemberThemes extends ConsumerStatefulWidget {
  const _MemberThemes({
    super.key,
    required this.owner,
    required this.authLoading,
    required this.places,
    required this.placesLoading,
    required this.placesError,
    required this.createRequest,
    required this.onCreateRequestHandled,
  });
  final String? owner;
  final bool authLoading;
  final List<CoursePlace> places;
  final bool placesLoading;
  final String? placesError;
  final int createRequest;
  final VoidCallback onCreateRequestHandled;

  @override
  ConsumerState<_MemberThemes> createState() => _MemberThemesState();
}

class _MemberThemesState extends ConsumerState<_MemberThemes> {
  String? _deleting;
  String? _actionError;
  String? _notice;
  int _handled = 0;
  bool _editorOpen = false;

  CustomThemesStore get _store => ref.read(customThemesProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final store = _store;
      store.accountChanged();
      if (widget.owner != null && !widget.authLoading) {
        store.reload().catchError((_) {});
      }
    });
  }

  bool _isCurrent() =>
      mounted && ref.read(authControllerProvider).userId == widget.owner;

  void _maybeHandleCreate(CustomThemesState s) {
    if (widget.owner == null ||
        widget.authLoading ||
        s.loading ||
        widget.createRequest == 0 ||
        _handled == widget.createRequest) {
      return;
    }
    _handled = widget.createRequest;
    final atLimit = s.themes.length >= maxCustomThemes;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!atLimit) _openEditor(null);
      widget.onCreateRequestHandled();
    });
  }

  void _openCreate() {
    if (widget.owner == null) {
      ref.read(appIntentsProvider).openAccount(AccountReturn.themeCreate);
      return;
    }
    setState(() {
      _notice = null;
      _actionError = null;
      _deleting = null;
    });
    _openEditor(null);
  }

  Future<void> _openEditor(CustomTheme? theme) async {
    if (_editorOpen) return;
    _editorOpen = true;
    final saved = await showCustomThemeEditor(context, theme: theme);
    _editorOpen = false;
    if (saved == true && _isCurrent()) {
      setState(() => _notice = '테마를 저장했습니다.');
    }
  }

  Future<void> _delete(CustomTheme theme) async {
    setState(() => _actionError = null);
    try {
      await _store.remove(theme);
      if (!_isCurrent()) return;
      setState(() {
        _deleting = null;
        _notice = '테마를 삭제했습니다.';
      });
    } catch (e) {
      if (_isCurrent()) {
        setState(
          () => _actionError = e is CustomThemeError
              ? e.message
              : '테마를 삭제하지 못했습니다. 다시 시도해 주세요.',
        );
      }
    }
  }

  Future<void> _apply(CustomTheme theme) async {
    if (!_isCurrent()) return;
    setState(() => _actionError = null);
    try {
      await ref
          .read(appIntentsProvider)
          .applyCustomTheme(
            name: theme.name,
            placeIds: theme.placeIds,
            places: theme.places,
          );
    } catch (e) {
      if (_isCurrent()) {
        // CustomThemesSection.tsx:85-87 — the error's own text, else generic.
        final own = switch (e) {
          CustomThemeError(:final message) => message,
          ApiException(:final message) => message,
          _ => null,
        };
        setState(
          () => _actionError = own != null && own.trim().isNotEmpty
              ? own
              : '테마를 코스에 담지 못했습니다. 다시 시도해 주세요.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final store = ref.watch(customThemesProvider);
    final sameOwner = store.owner == widget.owner;
    final s = sameOwner
        ? store.state
        : CustomThemesState(loading: widget.owner != null);
    final loading = widget.authLoading || s.loading;
    _maybeHandleCreate(s);
    final themes = s.themes;
    final atLimit = themes.length >= maxCustomThemes;
    final available = {for (final p in widget.places) p.id};
    final screen = context.screen;
    final caption = OreumType.caption;
    final cards = <Widget>[
      _CreateTile(
        key: const ValueKey('custom-theme-create'),
        enabled: !(s.busy || loading || atLimit),
        onPressed: _openCreate,
      ),
      for (final theme in themes) _card(context, theme, available, s.busy),
    ];
    return Section(
      title: t('나만의 테마'),
      desc: t('좋아하는 장소를 모아 내 계정에 저장하고, 여행 코스에 담아 보세요.'),
      meta: widget.owner != null ? t('{n}개', {'n': themes.length}) : null,
      child: Column(
        key: const ValueKey('custom-themes-section'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.owner == null)
            _line(
              t('로그인하면 나만의 테마를 만들고 다른 기기에서도 볼 수 있어요.'),
              caption.copyWith(color: k.fgMuted),
              bottom: 16,
            ),
          if (loading)
            _line(
              t('내 테마를 불러오는 중…'),
              caption.copyWith(color: k.fgMuted),
              bottom: 16,
            ),
          if (s.error != null && sameOwner)
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: k.fill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t(s.error!), style: caption.copyWith(color: k.danger)),
                  const SizedBox(height: 8),
                  OreumButton(
                    size: ButtonSize.sm,
                    variant: ButtonVariant.secondary,
                    onPressed: s.busy || s.loading
                        ? null
                        : () => store.reload().catchError((_) {}),
                    child: Text(t('다시 시도')),
                  ),
                ],
              ),
            ),
          if (_actionError != null)
            _line(
              t(_actionError!),
              caption.copyWith(color: k.danger),
              bottom: 12,
            ),
          if (_notice != null)
            _line(t(_notice!), caption.copyWith(color: k.primary), bottom: 12),
          if (atLimit)
            _line(
              t('테마는 최대 {n}개까지 저장할 수 있어요.', {'n': maxCustomThemes}),
              caption.copyWith(color: k.fgMuted),
              bottom: 12,
            ),
          SimpleGrid(
            columns: screen.md ? 3 : 2,
            gap: screen.lg ? 24 : (screen.md ? 16 : 12),
            children: cards,
          ),
        ],
      ),
    );
  }

  static Widget _line(String text, TextStyle style, {double bottom = 0}) =>
      Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: Text(text, style: style),
      );

  Widget _card(
    BuildContext context,
    CustomTheme theme,
    Set<String> available,
    bool busy,
  ) {
    final k = context.tokens;
    final t = context.t;
    final missing = theme.placeIds.any(
      (id) => !available.contains(id) && !theme.places.any((p) => p.id == id),
    );
    final preview = [
      for (final id in theme.placeIds.take(2))
        if ((widget.places.where((p) => p.id == id).firstOrNull ??
                theme.places.where((p) => p.id == id).firstOrNull)
            case final p?)
          p.id.startsWith('hub-') ? p.name : t(p.name),
    ];
    final caption = OreumType.caption;
    return Container(
      key: ValueKey('custom-theme-card-${theme.id}'),
      padding: EdgeInsets.all(context.screen.md ? 16 : 12),
      decoration: BoxDecoration(
        color: k.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: k.fill,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: CatGlyph(theme.icon, size: 24),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t(themeIconLabel(theme.icon)),
                  style: caption.copyWith(color: k.fgMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Personal names and descriptions are private user content, never
          // translation keys.
          Text(
            theme.name,
            style: OreumType.bodyLg
                .weight(FontWeight.w700)
                .copyWith(color: k.fg),
          ),
          if (theme.description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                theme.description,
                style: caption.copyWith(color: k.fgMuted),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            t('{n}곳', {'n': theme.placeIds.length}),
            style: caption.copyWith(color: k.fgSubtle),
          ),
          if (preview.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                preview.join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: caption.copyWith(color: k.fgSubtle),
              ),
            ),
          if (!widget.placesLoading && missing)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                t('이용할 수 없는 장소가 있어요. 편집에서 확인해 주세요.'),
                style: caption.copyWith(color: k.danger),
              ),
            ),
          const Spacer(),
          const SizedBox(height: 16),
          OreumButton(
            block: true,
            size: ButtonSize.sm,
            variant: ButtonVariant.secondary,
            onPressed: busy || widget.placesLoading || missing
                ? null
                : () => _apply(theme),
            child: Text(t('코스에 담기')),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 4,
            children: [
              OreumButton(
                variant: ButtonVariant.ghost,
                size: ButtonSize.sm,
                onPressed: busy
                    ? null
                    : () {
                        setState(() {
                          _deleting = null;
                          _notice = null;
                          _actionError = null;
                        });
                        _openEditor(theme);
                      },
                child: Text(t('편집')),
              ),
              OreumButton(
                variant: ButtonVariant.ghost,
                size: ButtonSize.sm,
                onPressed: busy
                    ? null
                    : () => setState(() {
                        _deleting = theme.id;
                        _actionError = null;
                        _notice = null;
                      }),
                child: Text(t('삭제')),
              ),
            ],
          ),
          if (_deleting == theme.id)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: k.fill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('이 테마를 삭제할까요?'),
                    style: caption
                        .weight(FontWeight.w600)
                        .copyWith(color: k.fg),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      OreumButton(
                        variant: ButtonVariant.secondary,
                        size: ButtonSize.sm,
                        onPressed: busy
                            ? null
                            : () => setState(() => _deleting = null),
                        child: Text(t('취소')),
                      ),
                      OreumButton(
                        key: ValueKey('custom-theme-delete-${theme.id}'),
                        variant: ButtonVariant.danger,
                        size: ButtonSize.sm,
                        onPressed: busy ? null : () => _delete(theme),
                        child: Text(t(busy ? '삭제 중…' : '테마 삭제')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CreateTile extends StatelessWidget {
  const _CreateTile({
    super.key,
    required this.enabled,
    required this.onPressed,
  });
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    return Pressable(
      onTap: enabled ? onPressed : null,
      borderRadius: BorderRadius.circular(16),
      semanticLabel: t('나만의 테마 만들기'),
      builder: (_, s) => CustomPaint(
        painter: _DashedBorder(k.line),
        child: Container(
          constraints: const BoxConstraints(minHeight: 208),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
          decoration: BoxDecoration(
            color: s.hovered ? k.fill : k.fillWeak,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: k.fill,
                  shape: BoxShape.circle,
                ),
                child: OreumIcon('plus', size: 24, color: k.primary),
              ),
              const SizedBox(height: 12),
              Text(
                t('나만의 테마 만들기'),
                textAlign: TextAlign.center,
                style: OreumType.label
                    .weight(FontWeight.w700)
                    .copyWith(color: k.fg),
              ),
              const SizedBox(height: 12),
              Text(
                t('장소를 골라 나만의 여행 테마로'),
                textAlign: TextAlign.center,
                style: OreumType.caption.copyWith(color: k.fgMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  _DashedBorder(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(16),
    ).deflate(.5);
    final path = Path()..addRRect(rr);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 7) {
        canvas.drawPath(m.extractPath(d, d + 4), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
