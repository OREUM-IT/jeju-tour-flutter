/// src/shared/trip-questionnaire.ts — branching, exclusivity, validation,
/// summary and the conversions to theme answers and course-draft patches.
library;

import '../../../i18n/msg.dart';
import 'questions.dart';
import 'theme_assignment.dart';

export 'questions.dart';

QuestionnaireAnswers createAnswers() => {};

List<Question> _questions([
  QuestionnaireContext context = QuestionnaireContext.survey,
]) => [
  ...coreQuestions,
  ...preferenceQuestions,
  ...followupQuestions,
  if (context.stage == 'result') ...resultQuestions,
];

List<Question> _allQuestions() => [
  ..._questions(QuestionnaireContext.result),
  reviewQuestion,
];

/// Every field of every question (review included), by id.
final Map<String, QuestionField> allFields = {
  for (final q in _allQuestions())
    for (final f in q.fields) f.id: f,
};

/// Hidden branches are removed to a fixed point, so stale F09 cannot
/// activate F10.
QuestionnaireAnswers _activeState(
  QuestionnaireAnswers answers,
  QuestionnaireContext context,
) {
  final available = [..._questions(context), reviewQuestion];
  final active = <String, Object>{};
  for (final q in available) {
    for (final f in q.fields) {
      final v = answers[f.id];
      if (v != null) active[f.id] = v;
    }
  }
  for (var pass = 0; pass < available.length; pass++) {
    var changed = false;
    for (final q in available) {
      final shown = q.visible(active, context);
      for (final f in q.fields) {
        if ((!shown || !f.shown(active)) && active.containsKey(f.id)) {
          active.remove(f.id);
          changed = true;
        }
      }
    }
    if (!changed) break;
  }
  return active;
}

QuestionnaireAnswers getActiveAnswers(
  QuestionnaireAnswers answers, [
  QuestionnaireContext context = QuestionnaireContext.survey,
]) => _activeState(answers, context);

List<Question> visibleQuestions(
  QuestionnaireAnswers answers, [
  QuestionnaireContext context = QuestionnaireContext.survey,
]) {
  final active = _activeState(answers, context);
  return _questions(context).where((q) => q.visible(active, context)).toList();
}

/// A String toggles a multi-select option; a List explicitly replaces its
/// ranking.
QuestionnaireAnswers updateAnswer(
  QuestionnaireAnswers answers,
  String fieldId,
  Object next,
) {
  final field = allFields[fieldId];
  if (field == null) return answers;
  Object updated = next;
  if (field.type == FieldType.multi) {
    final previous = values(answers, fieldId);
    var items = next is List
        ? <String>{for (final v in next) v as String}.toList()
        : previous.contains(next)
        ? previous.where((v) => v != next).toList()
        : [...previous, next as String];
    String? chosen;
    if (next is String) {
      chosen = next;
    } else {
      for (final v in items.reversed) {
        if (!previous.contains(v)) {
          chosen = v;
          break;
        }
      }
    }
    if (chosen != null && items.contains(chosen)) {
      if (field.isExclusive(chosen)) {
        items = [chosen];
      } else {
        items = items.where((v) => !field.isExclusive(v)).toList();
      }
      if (fieldId == 'q02_companions') {
        if (chosen == 'solo') {
          items = items
              .where((v) => !const ['adults', 'children'].contains(v))
              .toList();
        } else if (const ['adults', 'children'].contains(chosen)) {
          items = items.where((v) => v != 'solo').toList();
        }
      }
    }
    final max = field.maxSelections;
    if (max != null && max > 0 && items.length > max) return answers;
    updated = items;
  }
  return {...answers, fieldId: updated};
}

final _dateShape = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final _timeShape = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

/// A real calendar date 'YYYY-MM-DD' (2027-02-30 is not).
bool isValidDate(String date) {
  if (!_dateShape.hasMatch(date)) return false;
  final y = int.parse(date.substring(0, 4));
  final m = int.parse(date.substring(5, 7));
  final d = int.parse(date.substring(8, 10));
  final t = DateTime.utc(y, m, d);
  String p(int n, int w) => n.toString().padLeft(w, '0');
  return '${p(t.year, 4)}-${p(t.month, 2)}-${p(t.day, 2)}' == date;
}

bool _isTime(String time) => _timeShape.hasMatch(time);

// ── 화면 번역용 문구 ───────────────────────────────────────────────────────

/// A translatable template: [key] is the Korean template with `{name}`
/// slots. A String var is user text / a number / a date (inserted as is,
/// never machine-translated); a [QText] var is app text (translated); a
/// `List<QText>` var is joined with ' / '.
class QText {
  const QText(this.key, [this.vars]);
  final String key;
  final Map<String, Object>? vars;

  @override
  bool operator ==(Object other) =>
      other is QText && other.key == key && _varsEqual(other.vars, vars);

  @override
  int get hashCode => Object.hash(key, vars?.length);

  @override
  String toString() => formatQText(this);

  Map<String, Object?> toJson() => {
    'key': key,
    if (vars != null)
      'vars': {
        for (final e in vars!.entries)
          e.key: switch (e.value) {
            final QText q => q.toJson(),
            final List<QText> l => [for (final q in l) q.toJson()],
            final v => v,
          },
      },
  };
}

bool _varsEqual(Map<String, Object>? a, Map<String, Object>? b) {
  if (a == null || b == null) return a == b;
  if (a.length != b.length) return false;
  for (final e in a.entries) {
    final o = b[e.key];
    final v = e.value;
    if (v is List && o is List) {
      if (v.length != o.length) return false;
      for (var i = 0; i < v.length; i++) {
        if (v[i] != o[i]) return false;
      }
    } else if (v != o) {
      return false;
    }
  }
  return true;
}

QText qt(String key, [Map<String, Object>? vars]) => QText(key, vars);

String _sub(String s, Map<String, Object>? vars, String Function(Object) f) {
  var out = s;
  for (final e in (vars ?? const <String, Object>{}).entries) {
    out = out.split('{${e.key}}').join(f(e.value));
  }
  return out;
}

/// The Korean sentence.
String formatQText(QText m) => _sub(
  m.key,
  m.vars,
  (v) => v is String
      ? v
      : v is List
      ? v.cast<QText>().map(formatQText).join(' / ')
      : formatQText(v as QText),
);

/// questionnaire-i18n.ts translateQText — only templates and app text go
/// through [t]; user text, numbers and dates are inserted unchanged.
String translateQText(Translate t, QText m) {
  final vars = <String, Object?>{};
  for (final e in (m.vars ?? const <String, Object>{}).entries) {
    final v = e.value;
    vars[e.key] = v is String
        ? v
        : v is List
        ? v.cast<QText>().map((x) => translateQText(t, x)).join(' / ')
        : translateQText(t, v as QText);
  }
  return t(m.key, vars);
}

List<QText> _uniqueTexts(List<QText> list) {
  final seen = <String>{};
  return list.where((m) => seen.add(formatQText(m))).toList();
}

/// Validation problems as translatable templates (validateQuestion makes the
/// Korean sentences).
List<QText> questionIssues(Question question, QuestionnaireAnswers answers) {
  final errors = <QText>[];
  QText about(String key, QuestionField field, [Map<String, Object>? vars]) =>
      qt(key, {'label': qt(field.label), ...?vars});
  for (final field in question.fields) {
    if (!field.shown(answers)) continue;
    final raw = answers[field.id];
    final empty =
        raw == null ||
        (raw is List ? raw.isEmpty : (raw is String && raw.trim().isEmpty));
    if (empty) {
      if (field.required) errors.add(about('{label}을(를) 입력해 주세요.', field));
      continue;
    }
    if (field.type == FieldType.multi) {
      if (raw is! List ||
          raw.toSet().length != raw.length ||
          raw.any((v) => v is! String || !field.hasOption(v))) {
        errors.add(about('{label}의 선택을 확인해 주세요.', field));
      } else if ((field.maxSelections != null &&
              field.maxSelections! > 0 &&
              raw.length > field.maxSelections!) ||
          (raw.length > 1 && raw.any((v) => field.isExclusive(v as String)))) {
        errors.add(about('{label}에서 함께 선택할 수 없는 항목이 있어요.', field));
      }
      continue;
    }
    if (raw is! String) {
      errors.add(about('{label}의 입력 형식을 확인해 주세요.', field));
      continue;
    }
    if (field.type == FieldType.single && !field.hasOption(raw)) {
      errors.add(about('{label}의 선택을 확인해 주세요.', field));
    }
    if (field.type == FieldType.text && raw.length > (field.maxLength ?? 500)) {
      errors.add(
        about('{label}을(를) {max}자 이내로 적어 주세요.', field, {
          'max': '${field.maxLength ?? 500}',
        }),
      );
    }
    if (field.type == FieldType.number) {
      final n = jsNumber(raw);
      if (!n.isFinite ||
          (field.min != null && n < field.min!) ||
          (field.max != null && n > field.max!) ||
          (field.step == 1 && n != n.truncateToDouble())) {
        errors.add(about('{label}의 숫자 범위를 확인해 주세요.', field));
      }
    }
    if (field.type == FieldType.date && !isValidDate(raw)) {
      errors.add(about('{label}에 실제 날짜를 입력해 주세요.', field));
    }
    if (field.type == FieldType.time && !_isTime(raw)) {
      errors.add(about('{label}을(를) 올바른 시각으로 입력해 주세요.', field));
    }
  }
  final a = answers;
  num n(String k) => jsNumber(value(a, k));
  if (question.id == 'Q01' &&
      value(a, 'q01_mode') == 'dates' &&
      isValidDate(value(a, 'q01_start')) &&
      isValidDate(value(a, 'q01_end')) &&
      value(a, 'q01_end').compareTo(value(a, 'q01_start')) < 0) {
    errors.add(qt('종료일은 시작일과 같거나 뒤여야 해요.'));
  }
  if (question.id == 'Q02' && partyKnown(a)) {
    final companions = values(a, 'q02_companions');
    if (companions.contains('solo') &&
        companions.any((v) => const ['adults', 'children'].contains(v))) {
      errors.add(qt('혼자 여행과 성인·아동 일행은 함께 선택할 수 없어요.'));
    }
    if (!companions.contains('solo') &&
        const [
          'q02_total',
          'q02_adults',
          'q02_children',
        ].every((k) => value(a, k) != '')) {
      if (n('q02_total') != n('q02_adults') + n('q02_children')) {
        errors.add(qt('총인원은 성인과 아동 인원의 합과 같아야 해요.'));
      }
      if (companions.contains('children') != (n('q02_children') > 0)) {
        errors.add(qt('아동 동반 선택과 아동 인원을 함께 확인해 주세요.'));
      }
      if (companions.contains('adults') && n('q02_adults') < 2) {
        errors.add(qt('성인 일행을 선택했다면 성인 인원을 2명 이상 입력해 주세요.'));
      }
    }
  }
  if (question.id == 'Q05' &&
      budgetKnown(a) &&
      value(a, 'q05_kind') == 'must' &&
      value(a, 'q05_cap').trim().isNotEmpty) {
    final cap = n('q05_cap');
    const bounds = <String, (num, num)>{
      'under30k': (-1, 30000),
      '30to50k': (30000, 50000),
      '50to80k': (50000, 80000),
      '80to120k': (80000, 120000),
    };
    final range = bounds[value(a, 'q05_budget')];
    if ((range != null && !(cap > range.$1 && cap <= range.$2)) ||
        (value(a, 'q05_budget') == 'custom' &&
            value(a, 'q05_custom').trim().isNotEmpty &&
            cap != n('q05_custom'))) {
      errors.add(qt('선택한 예산과 상한 금액이 달라요. 예산 구간 또는 직접 입력 금액을 함께 확인해 주세요.'));
    }
  }
  if (question.id == 'Q09' && value(a, 'q09_mode') == 'known') {
    if (value(a, 'q09_overnight') == 'no' &&
        _isTime(value(a, 'q09_start')) &&
        _isTime(value(a, 'q09_end')) &&
        value(a, 'q09_end').compareTo(value(a, 'q09_start')) <= 0) {
      errors.add(qt('마치는 시간이 시작 시간보다 늦어야 해요. 자정을 넘기면 다음 날 마침을 선택해 주세요.'));
    }
    if (value(a, 'q09_overnight') == 'yes' &&
        value(a, 'q01_mode') == 'dates' &&
        isValidDate(value(a, 'q09_next_date')) &&
        value(a, 'q09_next_date').compareTo(value(a, 'q01_start')) <= 0) {
      errors.add(qt('자정을 넘겨 마치는 날짜는 여행 시작일 다음 날 이후여야 해요.'));
    }
  }
  if (question.id == 'F02' &&
      value(a, 'f02_status') == 'limits' &&
      value(a, 'f02_travel_minutes').trim().isEmpty &&
      value(a, 'f02_taxi_cost').trim().isEmpty) {
    errors.add(qt('한도 있음을 선택했다면 이동시간 또는 택시비 한도를 입력해 주세요.'));
  }
  if (question.id == 'F06' &&
      value(a, 'f06_period') == 'date' &&
      isValidDate(value(a, 'f06_date')) &&
      value(a, 'q01_mode') == 'dates' &&
      isValidDate(value(a, 'q01_start')) &&
      isValidDate(value(a, 'q01_end')) &&
      (value(a, 'f06_date').compareTo(value(a, 'q01_start')) < 0 ||
          value(a, 'f06_date').compareTo(value(a, 'q01_end')) > 0)) {
    errors.add(qt('상한을 적용할 날짜는 여행 기간 안으로 입력해 주세요.'));
  }
  if (question.id == 'F10' &&
      value(a, 'f10_duration_kind') == 'known' &&
      value(a, 'f10_duration_unit') == 'hours' &&
      n('f10_duration') > 24) {
    errors.add(qt('하나의 활동 시간은 24시간 이내로 입력해 주세요.'));
  }
  return errors;
}

/// Validation problems as Korean sentences.
List<String> validateQuestion(
  Question question,
  QuestionnaireAnswers answers,
) => questionIssues(question, answers).map(formatQText).toList();

// ── summary ─────────────────────────────────────────────────────────────

/// One value piece: [app] = an option label (translated), else typed text.
class SummaryPart {
  const SummaryPart(this.text, this.app);
  final String text;
  final bool app;
  @override
  bool operator ==(Object other) =>
      other is SummaryPart && other.text == text && other.app == app;
  @override
  int get hashCode => Object.hash(text, app);
}

class SummaryItem {
  const SummaryItem({
    required this.label,
    required this.value,
    required this.parts,
    required this.joiner,
  });
  final String label;
  final String value;
  final List<SummaryPart> parts;
  final String joiner;
}

class QuestionSummary {
  const QuestionSummary(this.id, this.title, this.items);
  final String id;
  final String title;
  final List<SummaryItem> items;
}

List<QuestionSummary> summary(
  QuestionnaireAnswers answers, [
  QuestionnaireContext context = QuestionnaireContext.survey,
]) {
  final active = getActiveAnswers(answers, context);
  final out = <QuestionSummary>[];
  for (final q in [...visibleQuestions(active, context), reviewQuestion]) {
    final items = <SummaryItem>[];
    for (final f in q.fields) {
      if (!f.shown(active)) continue;
      final v = active[f.id];
      if (v == null) continue;
      if (v is List ? v.isEmpty : value(active, f.id).isEmpty) continue;
      SummaryPart part(String x) {
        final label = f.options
            ?.where((o) => o.value == x)
            .map((o) => o.label)
            .firstOrNull;
        return label == null ? SummaryPart(x, false) : SummaryPart(label, true);
      }

      final parts = v is List
          ? [for (final x in v) part(x as String)]
          : [part(value(active, f.id))];
      final joiner = f.ranked ? ' → ' : ' · ';
      items.add(
        SummaryItem(
          label: f.label,
          value: parts.map((p) => p.text).join(joiner),
          parts: parts,
          joiner: joiner,
        ),
      );
    }
    if (q.id == 'Q02' && values(active, 'q02_companions').contains('solo')) {
      items.add(
        const SummaryItem(
          label: '총 여행 인원',
          value: '1명',
          parts: [SummaryPart('1명', true)],
          joiner: '',
        ),
      );
    }
    if (items.isNotEmpty) out.add(QuestionSummary(q.id, q.title, items));
  }
  return out;
}

/// questionnaire-i18n.ts summaryValue — chosen options translated, typed
/// answers unchanged.
String summaryValue(Translate t, SummaryItem item) =>
    item.parts.map((p) => p.app ? t(p.text) : p.text).join(item.joiner);

// ── conversions ─────────────────────────────────────────────────────────

ThemeAnswers toThemeAnswers(QuestionnaireAnswers answers) {
  final a = getActiveAnswers(answers);
  final themes = values(a, 'q07_themes').where(themeIds.contains);
  double? scalar(String key) =>
      const ['0', '.25', '.5', '.75', '1'].contains(value(a, key))
      ? jsNumber(value(a, key))
      : null;
  return ThemeAnswers(
    rankedThemes: themes.toSet().take(3).toList(),
    pace: const {
      'relaxed': 0.0,
      'moderate': .5,
      'active': 1.0,
    }[value(a, 'q06_pace')],
    crowdAvoidance: scalar('pref_c'),
    novelty: scalar('pref_n'),
    indoorPreference: scalar('pref_i'),
  );
}

/// QuestionnaireTripPatch — what the course draft takes from the answers.
class QuestionnaireTripPatch {
  const QuestionnaireTripPatch({this.startDate, this.endDate, this.local});
  final String? startDate;
  final String? endDate;

  /// 'driving' | 'transit'.
  final String? local;

  bool get isEmpty => startDate == null && endDate == null && local == null;

  Map<String, String> toJson() => {
    'startDate': ?startDate,
    'endDate': ?endDate,
    'local': ?local,
  };

  @override
  bool operator ==(Object other) =>
      other is QuestionnaireTripPatch &&
      other.startDate == startDate &&
      other.endDate == endDate &&
      other.local == local;
  @override
  int get hashCode => Object.hash(startDate, endDate, local);
  @override
  String toString() => 'QuestionnaireTripPatch(${toJson()})';
}

/// [wide] is the current draft's wide mode name ('air' | 'ship' | 'own').
QuestionnaireTripPatch toTripPatch(
  QuestionnaireAnswers answers, {
  String? wide,
}) {
  final a = getActiveAnswers(answers);
  String? start, end, local;
  if (value(a, 'q01_mode') == 'dates' &&
      validateQuestion(coreQuestions[0], a).isEmpty) {
    final s = DateTime.parse('${value(a, 'q01_start')}T00:00:00Z');
    final e = DateTime.parse('${value(a, 'q01_end')}T00:00:00Z');
    final days = e.difference(s).inMilliseconds / 86400000 + 1;
    if (days <= 14) {
      start = value(a, 'q01_start');
      end = value(a, 'q01_end');
    }
  }
  if (wide != 'own') {
    if (value(a, 'q04_mode') == 'car') local = 'driving';
    if (value(a, 'q04_mode') == 'bus') local = 'transit';
  }
  return QuestionnaireTripPatch(startDate: start, endDate: end, local: local);
}

List<String> tripPatchWarnings(QuestionnaireAnswers answers, {String? wide}) {
  final a = getActiveAnswers(answers);
  final patch = toTripPatch(a, wide: wide);
  final warnings = <String>[];
  if (value(a, 'q01_mode') == 'dates' && patch.startDate == null) {
    warnings.add('코스 빌더의 일정은 최대 14일이에요. 여행 날짜를 나누어 직접 설정해 주세요.');
  }
  if (const ['taxi', 'bike', 'other'].contains(value(a, 'q04_mode'))) {
    warnings.add('이 이동수단은 코스 빌더에 자동 적용되지 않아요. 이동 방법과 시간을 직접 확인해 주세요.');
  }
  if (wide == 'own' && value(a, 'q04_mode') == 'bus') {
    warnings.add(
      '기존 코스의 자가용·카페리 설정과 달라 버스 이동은 자동 적용하지 않았어요. 일정 정보에서 이동 설정을 바꿔 주세요.',
    );
  }
  if (value(a, 'q09_mode') == 'known') {
    warnings.add('여행 가능한 시간은 답변에 남겨두었어요. 날짜별 일정에서 직접 확인해 주세요.');
  }
  return warnings;
}

/// Conditions the schedule must keep — pending checks, never verified
/// passes. User text is inserted unchanged.
List<QText> requiredConditionTexts(QuestionnaireAnswers answers) {
  final a = getActiveAnswers(answers);
  final result = <QText>[];
  void add(String label, String key) {
    if (value(a, key).trim().isNotEmpty) {
      result.add(
        qt('{label}: {value}', {
          'label': qt(label),
          'value': value(a, key).trim(),
        }),
      );
    }
  }

  QText pick(Map<String, String> map, String key, String fallback) {
    final m = map[value(a, key)];
    return qt(m == null || m.isEmpty ? fallback : m);
  }

  List<QText> limits(List<(String, String)> parts) => [
    for (final (unit, n) in parts)
      if (n.isNotEmpty) qt(unit, {'n': n}),
  ];
  final replacesDailyCap = value(a, 'f06_confirmation') == 'use_f06';
  if (value(a, 'q05_kind') == 'must' && !replacesDailyCap) {
    result.add(qt('하루 1인 예산 상한: {cap}원', {'cap': value(a, 'q05_cap')}));
  }
  if (value(a, 'f06_cap').isNotEmpty &&
      value(a, 'f06_confirmation') != 'keep_q05') {
    final scope = qt(value(a, 'f06_scope') == 'group' ? '일행 전체' : '1인');
    final Object period =
        value(a, 'f06_period') == 'date' && value(a, 'f06_date').isNotEmpty
        ? value(a, 'f06_date')
        : pick({'day': '하루', 'trip': '여행 전체'}, 'f06_period', '기간 확인 필요');
    result.add(
      qt('최종 지출 상한 ({scope} · {period}): {cap}원', {
        'scope': scope,
        'period': period,
        'cap': value(a, 'f06_cap'),
      }),
    );
  }
  if ((value(a, 'q05_kind') == 'must' || value(a, 'f06_cap').isNotEmpty) &&
      value(a, 'f06_shared_cost').isNotEmpty) {
    final inclusion = pick(
      {'included': '상한에 포함', 'separate': '상한과 별도', 'unknown': '상한 포함 여부 미정'},
      'f06_shared_inclusion',
      '상한 포함 여부 확인 필요',
    );
    final Object period = value(a, 'f06_shared_period').isNotEmpty
        ? value(a, 'f06_shared_period')
        : qt('적용 기간 확인 필요');
    result.add(
      qt('공동 차량비·고정비 ({period} · {inclusion}): {cost}원', {
        'period': period,
        'inclusion': inclusion,
        'cost': value(a, 'f06_shared_cost'),
      }),
    );
  }
  if (value(a, 'q06_walk_kind') == 'must') {
    result.add(
      qt('하루 총 걷기 한도: {limit}', {
        'limit': limits([
          ('{n}분', value(a, 'q06_walk_minutes')),
          ('{n}km', value(a, 'q06_walk_km')),
        ]),
      }),
    );
  }
  for (final n in const [1, 2]) {
    if (value(a, 'q08_avoid${n}_kind') == 'must') add('꼭 제외', 'q08_avoid$n');
  }
  add('필요한 조건·포함 경험 확인', 'q08_needs');
  if (values(a, 'f01_supports').contains('pet_allowed')) {
    result.add(qt('반려동물 동반 가능 여부'));
  }
  if (value(a, 'f02_travel_kind') == 'must') {
    add('편도 이동시간 한도 (분)', 'f02_travel_minutes');
  }
  if (value(a, 'f02_taxi_kind') == 'must') {
    add(
      value(a, 'f02_taxi_scope') == 'group'
          ? '하루 택시비 한도 (일행 전체 · 원)'
          : '하루 택시비 한도 (1인 · 원)',
      'f02_taxi_cost',
    );
  }
  add('필수 시설·접근성', 'f03_required');
  if (value(a, 'f03_walk_kind') == 'must') {
    result.add(
      qt('추가 걷기 한도 ({scope}): {limit}', {
        'scope': pick(
          {'day': '하루 총합', 'segment': '한 구간', 'place': '한 장소'},
          'f03_walk_scope',
          '범위 확인 필요',
        ),
        'limit': limits([
          ('{n}분', value(a, 'f03_walk_minutes')),
          ('{n}km', value(a, 'f03_walk_km')),
        ]),
      }),
    );
  }
  add('제외할 음식 재료', 'f05_ingredients');
  add('채식·허용 재료', 'f05_vegetarian');
  add('식사 형태 조건', 'f05_meal_type');
  add('필수 음식 조건', 'f05_must');
  for (final n in const [1, 2, 3]) {
    if (value(a, 'f09_experience${n}_kind') == 'must') {
      add('반드시 포함할 경험', 'f09_experience$n');
    }
  }
  if (value(a, 'f10_limit_kind') == 'must') {
    final Object scope =
        value(a, 'f10_limit_scope') == 'other' &&
            value(a, 'f10_limit_other').isNotEmpty
        ? value(a, 'f10_limit_other')
        : pick(
            {'activity': '한 코스·활동', 'day': '하루 총합'},
            'f10_limit_scope',
            '범위 확인 필요',
          );
    result.add(
      qt('활동 한도 ({scope}): {limit}', {
        'scope': scope,
        'limit': limits([
          ('{n}km', value(a, 'f10_max_km')),
          ('{n}분', value(a, 'f10_max_minutes')),
        ]),
      }),
    );
  }
  add('최종 확인 필수 조건', 'review_required');
  return _uniqueTexts(result);
}

/// Korean sentences of [requiredConditionTexts].
List<String> requiredConditions(QuestionnaireAnswers answers) =>
    requiredConditionTexts(answers).map(formatQText).toList();
