import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../i18n/locale_controller.dart';
import '../../../theme/tokens.dart';
import '../../../ui/icons/oreum_icons.dart';
import '../../../ui/inputs.dart';
import '../logic/trip_questionnaire.dart';
import 'parts.dart';

/// QuestionnaireFields.tsx — keeps unknown, no preference and an unanswered
/// field distinct.
class QuestionnaireFields extends StatelessWidget {
  const QuestionnaireFields({
    super.key,
    required this.question,
    required this.answers,
    required this.onChange,
  });
  final Question question;
  final QuestionnaireAnswers answers;
  final void Function(String field, Object value) onChange;

  @override
  Widget build(BuildContext context) {
    final fields = question.fields.where((f) => f.shown(answers)).toList();
    return Column(
      key: ValueKey('question-${question.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, f) in fields.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 20),
            child: f.type == FieldType.single || f.type == FieldType.multi
                ? _ChoiceField(field: f, answers: answers, onChange: onChange)
                : _InputField(field: f, answers: answers, onChange: onChange),
          ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.field, {required this.choice});
  final QuestionField field;
  final bool choice;
  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    return Text.rich(
      TextSpan(
        text: t(field.label),
        style: QText2.label(k, w: FontWeight.w600),
        children: [
          if (field.required)
            TextSpan(
              text: ' ${t(choice ? '(선택 필요)' : '(입력 필요)')}',
              style: QText2.caption(
                k,
                c: k.fgSubtle,
              ).copyWith(fontWeight: FontWeight.w400),
            ),
        ],
      ),
    );
  }
}

class _ChoiceField extends StatelessWidget {
  const _ChoiceField({
    required this.field,
    required this.answers,
    required this.onChange,
  });
  final QuestionField field;
  final QuestionnaireAnswers answers;
  final void Function(String field, Object value) onChange;

  List<String> _toggle(List<String> previous, String v) {
    if (previous.contains(v)) return previous.where((c) => c != v).toList();
    if (field.isExclusive(v)) return [v];
    return [...previous.where((c) => !field.isExclusive(c)), v];
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final multiple = field.type == FieldType.multi;
    final raw = answers[field.id];
    final choices = raw is List
        ? [for (final c in raw) c as String]
        : <String>[];
    final text = raw is String ? raw : '';
    final ranked = choices.where((c) => !field.isExclusive(c)).toList();
    final tiles = [
      for (final o in field.options ?? const <FieldOption>[])
        () {
          final selected = multiple
              ? choices.contains(o.value)
              : text == o.value;
          final disabled =
              multiple &&
              !selected &&
              !field.isExclusive(o.value) &&
              field.maxSelections != null &&
              ranked.length >= field.maxSelections!;
          final rank = ranked.indexOf(o.value);
          return ChoiceTile(
            key: ValueKey('${field.id}-${o.value}'),
            label: t(o.label),
            selected: selected,
            multiple: multiple,
            disabled: disabled,
            onTap: () => onChange(
              field.id,
              multiple ? _toggle(choices, o.value) : o.value,
            ),
            trailing: field.ranked && selected && rank >= 0
                ? Semantics(
                    label: t('{n}순위', {'n': rank + 1}),
                    child: Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: k.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${rank + 1}',
                        style: QText2.caption(
                          k,
                          w: FontWeight.w700,
                          c: Colors.white,
                        ).copyWith(height: 1),
                      ),
                    ),
                  )
                : null,
          );
        }(),
    ];
    return Column(
      key: ValueKey('field-${field.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Legend(field, choice: true),
        const SizedBox(height: 8),
        if (field.help != null) ...[
          Text(t(field.help!), style: QText2.caption(k)),
          const SizedBox(height: 12),
        ],
        if (field.ranked)
          LayoutBuilder(
            builder: (_, c) {
              final w = (c.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tile in tiles) SizedBox(width: w, child: tile),
                ],
              );
            },
          )
        else
          for (final (i, tile) in tiles.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: tile,
            ),
        if (field.ranked)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 20),
                child: Text(
                  ranked
                      .map(
                        (c) => t(
                          field.options
                                  ?.where((o) => o.value == c)
                                  .firstOrNull
                                  ?.label ??
                              c,
                        ),
                      )
                      .join(' → '),
                  style: QText2.caption(k),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _InputField extends StatefulWidget {
  const _InputField({
    required this.field,
    required this.answers,
    required this.onChange,
  });
  final QuestionField field;
  final QuestionnaireAnswers answers;
  final void Function(String field, Object value) onChange;

  @override
  State<_InputField> createState() => _InputFieldState();
}

class _InputFieldState extends State<_InputField> {
  late final TextEditingController _c = TextEditingController(text: _value);

  String get _value {
    final v = widget.answers[widget.field.id];
    return v is String ? v : '';
  }

  @override
  void didUpdateWidget(_InputField old) {
    super.didUpdateWidget(old);
    // A restored or reset draft replaces the text.
    if (_c.text != _value) {
      _c.value = TextEditingValue(
        text: _value,
        selection: TextSelection.collapsed(offset: _value.length),
      );
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _set(String v) => widget.onChange(widget.field.id, v);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final current = DateTime.tryParse(_value);
    final initial = current == null
        ? DateTime(now.year, now.month, now.day)
        : DateTime(current.year, current.month, current.day);
    // The web's native date input has no year window, so widen the picker's
    // range to include whatever date was typed or restored from a draft.
    var first = DateTime(now.year - 1);
    var last = DateTime(now.year + 5, 12, 31);
    if (initial.isBefore(first)) first = initial;
    if (initial.isAfter(last)) last = initial;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked == null) return;
    String p(int n) => n.toString().padLeft(2, '0');
    _set(
      '${picked.year.toString().padLeft(4, '0')}-${p(picked.month)}-${p(picked.day)}',
    );
  }

  Future<void> _pickTime() async {
    final m = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(_value);
    final picked = await showTimePicker(
      context: context,
      initialTime: m == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay(hour: int.parse(m[1]!), minute: int.parse(m[2]!)),
    );
    if (picked == null) return;
    String p(int n) => n.toString().padLeft(2, '0');
    _set('${p(picked.hour)}:${p(picked.minute)}');
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final f = widget.field;
    final picker = switch (f.type) {
      FieldType.date => ('calendar', _pickDate, 'YYYY-MM-DD'),
      FieldType.time => ('clock', _pickTime, 'HH:MM'),
      _ => null,
    };
    return Column(
      key: ValueKey('field-${f.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Legend(f, choice: false),
        const SizedBox(height: 8),
        // `<label htmlFor={field.id}>` — the legend above names the input,
        // its '(입력 필요)' included: the web's input has no `required`
        // attribute, so the name is where the field says it is required.
        FieldName(
          f.required ? '${t(f.label)} ${t('(입력 필요)')}' : t(f.label),
          child: TextField(
            key: ValueKey('input-${f.id}'),
            controller: _c,
            onChanged: _set,
            maxLength: f.type == FieldType.text ? (f.maxLength ?? 500) : null,
            minLines: f.type == FieldType.text ? 2 : 1,
            maxLines: f.type == FieldType.text ? 6 : 1,
            keyboardType: switch (f.type) {
              FieldType.number => TextInputType.numberWithOptions(
                decimal: f.step != 1,
                signed: (f.min ?? 0) < 0,
              ),
              FieldType.date => TextInputType.datetime,
              FieldType.time => TextInputType.datetime,
              _ => TextInputType.multiline,
            },
            inputFormatters: f.type == FieldType.number
                ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.eE+-]'))]
                : null,
            style: QText2.body(k),
            decoration: oreumFieldDecoration(
              context,
              hint: picker?.$3,
              suffixIcon: picker == null
                  ? null
                  : IconButton(
                      tooltip: t(f.label),
                      onPressed: picker.$2,
                      icon: OreumIcon(picker.$1, size: 18, color: k.fgMuted),
                    ),
            ),
          ),
        ),
        if (f.help != null) ...[
          const SizedBox(height: 8),
          Text(t(f.help!), style: QText2.caption(k)),
        ],
      ],
    );
  }
}
