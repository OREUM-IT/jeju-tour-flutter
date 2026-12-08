/// 나만의 테마 편집 창 (client/features/theme/CustomThemeEditor.tsx) — name ·
/// description · icon · up to 50 ordered places. Closing with unsaved
/// changes asks first; a retry after an uncertain network result keeps the
/// same record id.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../i18n/i18n.dart';
import '../../models/categories.dart';
import '../../models/course_place.dart';
import '../../stores/place_query.dart';
import '../../theme/breakpoints.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/buttons.dart';
import '../../ui/icons/cat_icons.dart';
import '../../ui/inputs.dart';
import '../../ui/pressable.dart';
import '../home/exchange/exchange_parts.dart';
import '../home/places_view.dart';
import 'custom_themes.dart';
import 'custom_themes_section.dart' show themeIconLabel;

/// Opens the editor; resolves true after a successful save.
Future<bool?> showCustomThemeEditor(
  BuildContext context, {
  CustomTheme? theme,
}) => showDialog<bool>(
  context: context,
  useRootNavigator: true,
  barrierColor: const Color(0x80191F28),
  barrierLabel: context.t('닫기'),
  builder: (_) => CustomThemeEditor(theme: theme),
);

class CustomThemeEditor extends ConsumerStatefulWidget {
  const CustomThemeEditor({super.key, this.theme});
  final CustomTheme? theme;

  @override
  ConsumerState<CustomThemeEditor> createState() => _CustomThemeEditorState();
}

class _CustomThemeEditorState extends ConsumerState<CustomThemeEditor> {
  late final String _recordId = widget.theme?.id ?? const Uuid().v4();
  late final _name = TextEditingController(text: widget.theme?.name ?? '');
  late final _desc = TextEditingController(
    text: widget.theme?.description ?? '',
  );
  late final _query = TextEditingController();
  final _nameFocus = FocusNode();
  late CourseCat _icon = widget.theme?.icon ?? CourseCat.sea;
  late List<String> _placeIds = [...?widget.theme?.placeIds];
  CourseCat? _category;
  int _limit = 20;
  String? _error;
  bool _saving = false;
  bool _confirmClose = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nameFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _query.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  bool get _dirty {
    final th = widget.theme;
    return _name.text != (th?.name ?? '') ||
        _desc.text != (th?.description ?? '') ||
        _icon != (th?.icon ?? CourseCat.sea) ||
        _placeIds.join('\u0000') != (th?.placeIds ?? const []).join('\u0000');
  }

  /// The live catalogue (usePlaces) merged with the theme's own portable
  /// places, read on every build like CustomThemeEditor.tsx:48.
  List<CoursePlace> _available(List<CoursePlace> places) {
    final m = <String, CoursePlace>{};
    for (final p in [...?widget.theme?.places, ...places]) {
      m[p.id] = p;
    }
    return m.values.toList();
  }

  void _requestClose(bool locked) {
    if (locked) return;
    if (_dirty) {
      setState(() => _confirmClose = true);
    } else {
      Navigator.of(context).pop(false);
    }
  }

  void _toggle(String key) {
    setState(() {
      _error = null;
      if (_placeIds.contains(key)) {
        _placeIds = _placeIds.where((v) => v != key).toList();
      } else if (_placeIds.length < maxThemePlaces) {
        _placeIds = [..._placeIds, key];
      }
    });
  }

  void _move(int i, int d) => setState(() {
    final next = [..._placeIds];
    final x = next[i];
    next[i] = next[i + d];
    next[i + d] = x;
    _placeIds = next;
  });

  Future<void> _save(bool locked, Map<String, CoursePlace> byId) async {
    if (locked) return;
    setState(() => _error = null);
    if (_name.text.trim().isEmpty || _placeIds.isEmpty) {
      setState(() => _error = '테마 이름과 한 곳 이상의 장소를 선택해 주세요.');
      if (_name.text.trim().isEmpty) _nameFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    try {
      final portable = [
        for (final key in _placeIds)
          if (key.startsWith('hub-') && byId[key] != null) byId[key]!,
      ];
      final input = CustomThemeInput(
        name: _name.text,
        description: _desc.text,
        icon: _icon,
        placeIds: _placeIds,
        places: portable,
        revision: widget.theme?.revision ?? 0,
      );
      await ref.read(customThemesProvider).save(input, _recordId);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is CustomThemeError
              ? e.message
              : '테마를 저장하지 못했습니다. 다시 시도해 주세요.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PlacesBuilder(
    builder: (context, v) => _build(
      context,
      places: v.places,
      placesLoading: v.loading && v.data == null,
      placesError: v.error,
    ),
  );

  Widget _build(
    BuildContext context, {
    required List<CoursePlace> places,
    required bool placesLoading,
    required String? placesError,
  }) {
    final k = context.tokens;
    final t = context.t;
    final store = ref.watch(customThemesProvider);
    final locked = store.state.busy || _saving;
    final available = _available(places);
    final byId = {for (final p in available) p.id: p};
    final selected = _placeIds.toSet();
    final q = _query.text;
    final filtered = [
      for (final p in available)
        if ((_category == null || p.cat == _category) &&
            (q.trim().isEmpty ||
                matchesPlaceQuery(p, q) ||
                (!p.id.startsWith('hub-') &&
                    matchesPlaceQuery(
                      p.copyWith(name: t(p.name), nameKo: p.nameKo ?? p.name),
                      q,
                    ))))
          p,
    ];
    final missingHub = _placeIds.any(
      (key) => key.startsWith('hub-') && !byId.containsKey(key),
    );
    final md = context.screen.md;
    final size = MediaQuery.sizeOf(context);
    final label = OreumType.label.weight(FontWeight.w600).copyWith(color: k.fg);
    final caption = OreumType.caption;

    // FIELD (rounded-xl border border-line bg-surface px-3 py-2.5
    // text-label · UI.focus): the text field draws its one outline itself.
    // Every state is set, or the theme's enabled and focused outlines show
    // as a second one; a locked field keeps the line. The padding holds the
    // web border's pixel, as the outline here takes no room. [name] is the
    // text of the web's <label> around the input.
    OutlineInputBorder outline(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
          gapPadding: 0,
        );
    final fieldRest = outline(k.line);
    final fieldFocused = outline(k.primaryBright, 2);
    Widget field(
      TextEditingController c, {
      required String name,
      int lines = 1,
      int? max,
      String? hint,
      FocusNode? focus,
    }) => Semantics(
      label: name,
      child: TextField(
        controller: c,
        focusNode: focus,
        enabled: !locked,
        minLines: lines,
        maxLines: lines == 1 ? 1 : null,
        maxLength: max,
        onChanged: (_) => setState(() {}),
        style: OreumType.label.copyWith(color: k.fg),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: k.surface,
          hoverColor: Colors.transparent,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 13,
            vertical: 11,
          ),
          border: fieldRest,
          enabledBorder: fieldRest,
          disabledBorder: fieldRest,
          errorBorder: fieldRest,
          focusedBorder: fieldFocused,
          focusedErrorBorder: fieldFocused,
          counterText: '',
          hintText: hint,
          hintStyle: OreumType.label.copyWith(color: k.fgDisabled),
        ),
      ),
    );

    Widget counterLabel(String text, int n, int max) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(child: Text(text, style: label)),
          Text('$n/$max', style: caption.copyWith(color: k.fgSubtle)),
        ],
      ),
    );

    final iconCols = md ? 5 : 4;
    final search = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t('장소 선택'),
          style: OreumType.label.weight(FontWeight.w700).copyWith(color: k.fg),
        ),
        const SizedBox(height: 8),
        SearchField(
          controller: _query,
          hint: t('장소 이름으로 검색'),
          semanticLabel: t('장소 검색'),
          onChanged: (_) => setState(() => _limit = 20),
        ),
        const SizedBox(height: 8),
        SmallSelect<CourseCat?>(
          semanticLabel: t('장소 분류'),
          value: _category,
          items: [
            (null, t('전체 장소')),
            for (final c in cats) (c.key, t(c.label)),
          ],
          onChanged: (v) => setState(() {
            _category = v;
            _limit = 20;
          }),
        ),
        const SizedBox(height: 8),
        if (placesLoading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              t('장소를 불러오는 중…'),
              style: caption.copyWith(color: k.fgMuted),
            ),
          ),
        if (placesError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(
                  t('장소 목록을 불러오지 못했습니다'),
                  style: caption.copyWith(color: k.danger),
                ),
                OreumButton(
                  size: ButtonSize.sm,
                  variant: ButtonVariant.secondary,
                  onPressed: () => reloadPlaces(ref),
                  child: Text(t('다시 시도')),
                ),
              ],
            ),
          ),
        if (!placesLoading && filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              t('검색 결과가 없습니다.'),
              style: caption.copyWith(color: k.fgMuted),
            ),
          ),
        if (filtered.isNotEmpty)
          Container(
            constraints: const BoxConstraints(maxHeight: 256),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: k.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final p in filtered.take(_limit))
                  _PlaceCheck(
                    key: ValueKey('pick-${p.id}'),
                    place: p,
                    label: p.id.startsWith('hub-') ? p.name : t(p.name),
                    on: selected.contains(p.id),
                    enabled:
                        !locked &&
                        (selected.contains(p.id) ||
                            _placeIds.length < maxThemePlaces),
                    onPressed: () => _toggle(p.id),
                  ),
              ],
            ),
          ),
        if (filtered.length > _limit)
          OreumButton(
            variant: ButtonVariant.ghost,
            size: ButtonSize.sm,
            block: true,
            onPressed: () => setState(() => _limit += 20),
            child: Text(t('장소 더 보기')),
          ),
      ],
    );

    final chosen = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 8,
          children: [
            Text(
              t('선택한 장소'),
              style: OreumType.label
                  .weight(FontWeight.w700)
                  .copyWith(color: k.fg),
            ),
            Text(
              t('{n}/{max}곳 선택', {
                'n': _placeIds.length,
                'max': maxThemePlaces,
              }),
              style: caption.copyWith(color: k.fgMuted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          t('선택한 순서대로 코스에 담습니다.'),
          style: caption.copyWith(color: k.fgMuted),
        ),
        const SizedBox(height: 12),
        if (_placeIds.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
            decoration: BoxDecoration(
              color: k.fill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              t('테마에 담을 장소를 선택해 주세요.'),
              style: caption.copyWith(color: k.fgMuted),
            ),
          ),
        for (var i = 0; i < _placeIds.length; i++)
          Builder(
            builder: (_) {
              final key = _placeIds[i];
              final p = byId[key];
              final name = p == null
                  ? t('현재 이용할 수 없는 장소')
                  : p.id.startsWith('hub-')
                  ? p.name
                  : t(p.name);
              return Container(
                key: ValueKey('selected-$key'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: k.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${i + 1}',
                          style: OreumType.label
                              .weight(FontWeight.w700)
                              .copyWith(color: k.primary),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            name,
                            style: OreumType.label.copyWith(color: k.fg),
                          ),
                        ),
                      ],
                    ),
                    if (p == null)
                      Text(
                        key,
                        style: OreumType.micro.copyWith(color: k.fgSubtle),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OreumIconButton(
                          icon: 'chevron-up',
                          small: true,
                          label: t('{name} 위로 이동', {'name': name}),
                          onPressed: i == 0 || locked
                              ? null
                              : () => _move(i, -1),
                        ),
                        OreumIconButton(
                          icon: 'chevron-down',
                          small: true,
                          label: t('{name} 아래로 이동', {'name': name}),
                          onPressed: i == _placeIds.length - 1 || locked
                              ? null
                              : () => _move(i, 1),
                        ),
                        OreumIconButton(
                          icon: 'x',
                          small: true,
                          label: t('{name} 제거', {'name': name}),
                          onPressed: locked ? null : () => _toggle(key),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        if (missingHub)
          Text(
            t('정보가 없는 장소를 제거한 뒤 저장해 주세요.'),
            style: caption.copyWith(color: k.danger),
          ),
      ],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestClose(locked);
      },
      child: Dialog(
        key: const ValueKey('custom-theme-editor'),
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        backgroundColor: k.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 768,
            maxHeight: size.height * .92,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: md ? 24 : 16,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: k.line)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t(
                              widget.theme != null ? '나만의 테마 편집' : '나만의 테마 만들기',
                            ),
                            style: OreumType.bodyLg
                                .weight(FontWeight.w700)
                                .copyWith(color: k.fg),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            t('가고 싶은 장소를 골라 나만의 테마로 저장하세요.'),
                            style: caption.copyWith(color: k.fgMuted),
                          ),
                        ],
                      ),
                    ),
                    OreumIconButton(
                      icon: 'x',
                      label: t('닫기'),
                      onPressed: locked ? null : () => _requestClose(locked),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: md ? 24 : 16,
                    vertical: 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_confirmClose)
                        Container(
                          margin: const EdgeInsets.only(bottom: 20),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: k.fill,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t('저장하지 않은 변경사항을 버릴까요?'), style: label),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  OreumButton(
                                    variant: ButtonVariant.secondary,
                                    size: ButtonSize.sm,
                                    onPressed: locked
                                        ? null
                                        : () {
                                            setState(
                                              () => _confirmClose = false,
                                            );
                                            _nameFocus.requestFocus();
                                          },
                                    child: Text(t('계속 편집')),
                                  ),
                                  Pressable(
                                    onTap: locked
                                        ? null
                                        : () =>
                                              Navigator.of(context).pop(false),
                                    autofocus: true,
                                    borderRadius: BorderRadius.circular(12),
                                    builder: (_, _) => Container(
                                      constraints: const BoxConstraints(
                                        minHeight: 40,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        t('변경사항 버리기'),
                                        style: OreumType.label
                                            .weight(FontWeight.w600)
                                            .copyWith(color: k.danger),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      Opacity(
                        opacity: locked ? .7 : 1,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            counterLabel(
                              t('테마 이름'),
                              _name.text.length,
                              maxThemeName,
                            ),
                            field(
                              _name,
                              name: t('테마 이름'),
                              max: maxThemeName,
                              hint: t('예: 바다와 카페가 있는 하루'),
                              focus: _nameFocus,
                            ),
                            const SizedBox(height: 12),
                            counterLabel(
                              t('테마 설명 (선택)'),
                              _desc.text.length,
                              maxThemeDescription,
                            ),
                            field(
                              _desc,
                              name: t('테마 설명 (선택)'),
                              lines: 2,
                              max: maxThemeDescription,
                            ),
                            const SizedBox(height: 12),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(t('테마 아이콘'), style: label),
                            ),
                            LayoutBuilder(
                              builder: (context, c) {
                                final w =
                                    (c.maxWidth - 6 * (iconCols - 1)) /
                                    iconCols;
                                return Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final key in customThemeIcons)
                                      SizedBox(
                                        width: w,
                                        child: _IconChoice(
                                          cat: key,
                                          label: t(themeIconLabel(key)),
                                          on: _icon == key,
                                          onPressed: locked
                                              ? null
                                              : () =>
                                                    setState(() => _icon = key),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 20),
                            if (md)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: search),
                                  const SizedBox(width: 20),
                                  Expanded(child: chosen),
                                ],
                              )
                            else ...[
                              search,
                              const SizedBox(height: 20),
                              chosen,
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: md ? 24 : 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: k.line)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          t(_error!),
                          style: caption.copyWith(color: k.danger),
                        ),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OreumButton(
                          variant: ButtonVariant.secondary,
                          onPressed: locked
                              ? null
                              : () => _requestClose(locked),
                          child: Text(t('취소')),
                        ),
                        const SizedBox(width: 8),
                        OreumButton(
                          key: const ValueKey('custom-theme-save'),
                          onPressed: locked || missingHub
                              ? null
                              : () => _save(locked, byId),
                          child: Text(t(locked ? '저장 중…' : '테마 저장')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconChoice extends StatelessWidget {
  const _IconChoice({
    required this.cat,
    required this.label,
    required this.on,
    required this.onPressed,
  });
  final CourseCat cat;
  final String label;
  final bool on;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: onPressed,
      toggled: on,
      focusInset: true,
      disabledOpacity: 1,
      borderRadius: BorderRadius.circular(12),
      builder: (_, _) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        decoration: BoxDecoration(
          color: on ? k.primaryWeak : k.fill,
          borderRadius: BorderRadius.circular(12),
          border: on ? Border.all(color: k.primaryBright) : null,
        ),
        child: Column(
          children: [
            CatGlyph(cat, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: OreumType.caption
                  .weight(on ? FontWeight.w700 : FontWeight.w400)
                  .copyWith(color: on ? k.primaryStrong : k.fgMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaceCheck extends StatelessWidget {
  const _PlaceCheck({
    super.key,
    required this.place,
    required this.label,
    required this.on,
    required this.enabled,
    required this.onPressed,
  });
  final CoursePlace place;
  final String label;
  final bool on;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Pressable(
      onTap: enabled ? onPressed : null,
      toggled: on,
      focusInset: true,
      builder: (_, s) => Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: on ? k.primaryWeak : (s.hovered ? k.fill : null),
          border: Border(bottom: BorderSide(color: k.line)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: Checkbox(
                value: on,
                onChanged: enabled ? (_) => onPressed() : null,
                activeColor: k.primary,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: OreumType.label.copyWith(color: k.fg)),
                  Text(
                    context.t(catOf[place.cat]!.label),
                    style: OreumType.caption.copyWith(color: k.fgMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
