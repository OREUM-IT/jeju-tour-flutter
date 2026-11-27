/// 맞춤 여행 설문 문항 (src/shared/trip-questionnaire.ts CORE_QUESTIONS ·
/// PREFERENCE_QUESTIONS · REVIEW_QUESTION and
/// src/shared/trip-questionnaire-followups.ts FOLLOWUP_QUESTIONS ·
/// RESULT_QUESTIONS). Every label is the web's Korean text, which is also the
/// i18n key.
library;

/// Answers keyed by field id: a String (single/text/number/date/time) or a
/// `List<String>` (multi).
typedef QuestionnaireAnswers = Map<String, Object>;

/// The supplied questionnaire is a design draft, not a validated diagnostic
/// instrument.
const questionnaireVersion = 'jeju-questionnaire-doc-v1';

/// QuestionnaireContext.
class QuestionnaireContext {
  const QuestionnaireContext({
    this.stage,
    this.candidateCount,
    this.hasPopularity,
    this.similarCandidates,
  });

  /// 'survey' | 'result'.
  final String? stage;
  final int? candidateCount;
  final bool? hasPopularity;
  final bool? similarCandidates;

  static const survey = QuestionnaireContext();
  static const result = QuestionnaireContext(stage: 'result');

  Map<String, Object?> toJson() => {
    'stage': ?stage,
    'candidateCount': ?candidateCount,
    'hasPopularity': ?hasPopularity,
    'similarCandidates': ?similarCandidates,
  };
}

enum FieldType { single, multi, text, number, date, time }

class FieldOption {
  const FieldOption(this.value, this.label);
  final String value;
  final String label;
}

typedef ShowWhen = bool Function(QuestionnaireAnswers a);
typedef QuestionWhen =
    bool Function(QuestionnaireAnswers a, QuestionnaireContext context);

class QuestionField {
  const QuestionField({
    required this.id,
    required this.label,
    required this.type,
    this.options,
    this.required = false,
    this.min,
    this.max,
    this.step,
    this.maxLength,
    this.maxSelections,
    this.ranked = false,
    this.exclusiveValues,
    this.showWhen,
    this.help,
  });
  final String id;
  final String label;
  final FieldType type;
  final List<FieldOption>? options;
  final bool required;
  final num? min;
  final num? max;
  final num? step;
  final int? maxLength;
  final int? maxSelections;
  final bool ranked;
  final List<String>? exclusiveValues;
  final ShowWhen? showWhen;
  final String? help;

  bool shown(QuestionnaireAnswers a) => showWhen == null || showWhen!(a);
  bool hasOption(String v) => options?.any((o) => o.value == v) ?? false;
  bool isExclusive(String v) => exclusiveValues?.contains(v) ?? false;
}

class Question {
  const Question({
    required this.id,
    required this.title,
    this.description,
    required this.fields,
    this.optional = false,
    this.when,
  });
  final String id;
  final String title;
  final String? description;
  final List<QuestionField> fields;
  final bool optional;
  final QuestionWhen? when;

  bool visible(QuestionnaireAnswers a, QuestionnaireContext c) =>
      when == null || when!(a, c);
}

/// value(a, key) — the string answer or ''.
String value(QuestionnaireAnswers a, String key) {
  final v = a[key];
  return v is String ? v : '';
}

/// values(a, key) — the list answer or [].
List<String> values(QuestionnaireAnswers a, String key) {
  final v = a[key];
  return v is List ? [for (final x in v) x as String] : const [];
}

FieldOption _o(String v, String l) => FieldOption(v, l);
const _unknown = FieldOption('unknown', '아직 모름');
const _preferenceNone = FieldOption('none', '선호 없음');
bool _has(QuestionnaireAnswers a, String key, String item) =>
    values(a, key).contains(item);
bool _selected(QuestionnaireAnswers a, String key) =>
    value(a, key).isNotEmpty && value(a, key) != 'unknown';

/// partyKnown — companions answered and not 'unknown'.
bool partyKnown(QuestionnaireAnswers a) =>
    values(a, 'q02_companions').isNotEmpty &&
    !_has(a, 'q02_companions', 'unknown');

/// budgetKnown — a budget band other than 'unknown'.
bool budgetKnown(QuestionnaireAnswers a) => _selected(a, 'q05_budget');
bool _walking(QuestionnaireAnswers a) =>
    value(a, 'q06_walk_minutes').isNotEmpty ||
    value(a, 'q06_walk_km').isNotEmpty;
bool _restrictions(QuestionnaireAnswers a) =>
    values(a, 'q08_items').any((v) => v != 'none' && v != 'unknown');

final List<Question> coreQuestions = [
  Question(
    id: 'Q01',
    title: '언제, 며칠 동안 제주를 여행하시나요?',
    description: '출발일과 종료일을 포함한 일수예요. 제주 현지 날짜를 기준으로 답해 주세요.',
    fields: [
      QuestionField(
        id: 'q01_mode',
        label: '여행 날짜',
        type: FieldType.single,
        required: true,
        options: [
          _o('dates', '날짜 확정'),
          _o('duration', '날짜 미정 · 기간만 정했어요'),
          _o('unknown', '기간도 아직 모름'),
        ],
      ),
      QuestionField(
        id: 'q01_start',
        label: '여행 시작일',
        type: FieldType.date,
        required: true,
        showWhen: (a) => value(a, 'q01_mode') == 'dates',
      ),
      QuestionField(
        id: 'q01_end',
        label: '여행 종료일',
        type: FieldType.date,
        required: true,
        showWhen: (a) => value(a, 'q01_mode') == 'dates',
      ),
      QuestionField(
        id: 'q01_days',
        label: '총 여행 일수',
        type: FieldType.number,
        min: 1,
        max: 365,
        step: 1,
        required: true,
        showWhen: (a) => value(a, 'q01_mode') == 'duration',
      ),
    ],
  ),
  Question(
    id: 'Q02',
    title: '누구와 함께 여행하시나요?',
    description: '반려동물은 여행 인원 수에 포함하지 않아요. 이름이나 생년월일은 필요하지 않아요.',
    fields: [
      QuestionField(
        id: 'q02_companions',
        label: '함께하는 사람·동물',
        type: FieldType.multi,
        required: true,
        exclusiveValues: const ['unknown'],
        options: [
          _o('solo', '혼자'),
          _o('adults', '성인 일행'),
          _o('children', '아동 동반'),
          _o('pet', '반려동물 동반'),
          _unknown,
        ],
      ),
      for (final f in const [
        ('q02_total', '총 여행 인원', 1),
        ('q02_adults', '성인 인원', 0),
        ('q02_children', '아동 인원', 0),
      ])
        QuestionField(
          id: f.$1,
          label: f.$2,
          type: FieldType.number,
          min: f.$3,
          max: 100,
          step: 1,
          required: true,
          showWhen: (a) => partyKnown(a) && !_has(a, 'q02_companions', 'solo'),
        ),
    ],
  ),
  Question(
    id: 'Q03',
    title: '어디에서 출발하고, 주로 어느 지역에 머무르시나요?',
    description: '숙소 상세 주소 없이 대략적인 권역만 적어도 됩니다.',
    fields: [
      QuestionField(
        id: 'q03_start',
        label: '제주 안에서 출발하는 곳',
        type: FieldType.single,
        required: true,
        options: [
          _o('airport', '제주공항'),
          _o('jeju', '제주시'),
          _o('seogwipo', '서귀포시'),
          _o('east', '동부'),
          _o('west', '서부'),
          _o('other', '다른 출발 지점'),
          _unknown,
        ],
      ),
      QuestionField(
        id: 'q03_other',
        label: '다른 출발 지점',
        type: FieldType.text,
        maxLength: 100,
        required: true,
        showWhen: (a) => value(a, 'q03_start') == 'other',
      ),
      const QuestionField(
        id: 'q03_stay',
        label: '주로 머무는 권역 (선택)',
        type: FieldType.text,
        maxLength: 100,
        help: '아직 모르면 비워두세요.',
      ),
    ],
  ),
  Question(
    id: 'Q04',
    title: '주로 어떻게 이동하시나요?',
    fields: [
      QuestionField(
        id: 'q04_mode',
        label: '주요 이동수단',
        type: FieldType.single,
        required: true,
        options: [
          _o('car', '자가용·렌터카'),
          _o('bus', '버스·도보'),
          _o('taxi', '택시·도보'),
          _o('bike', '자전거·도보'),
          _o('other', '기타'),
          _o('unknown', '아직 미정'),
        ],
      ),
      QuestionField(
        id: 'q04_other',
        label: '다른 이동수단',
        type: FieldType.text,
        maxLength: 100,
        required: true,
        showWhen: (a) => value(a, 'q04_mode') == 'other',
      ),
      QuestionField(
        id: 'q04_limits',
        label: '이동 시간·택시비 한도도 확인할까요? (선택)',
        type: FieldType.single,
        options: [_o('yes', '한도 입력하기'), _o('no', '한도 없음'), _unknown],
      ),
    ],
  ),
  Question(
    id: 'Q05',
    title: '하루 1인당 얼마 정도를 쓰고 싶으신가요?',
    description: '식사·입장료·현지 이동비를 포함하고 항공·숙박은 제외해요. 희망 예산과 꼭 지킬 상한을 구분해 주세요.',
    fields: [
      QuestionField(
        id: 'q05_budget',
        label: '항공·숙박 제외 하루 1인 예산',
        type: FieldType.single,
        required: true,
        options: [
          _o('under30k', '3만 원 이하'),
          _o('30to50k', '3만 원 초과~5만 원 이하'),
          _o('50to80k', '5만 원 초과~8만 원 이하'),
          _o('80to120k', '8만 원 초과~12만 원 이하'),
          _o('custom', '직접 입력'),
          _unknown,
        ],
      ),
      QuestionField(
        id: 'q05_custom',
        label: '하루 1인 예산 (원)',
        type: FieldType.number,
        min: 0,
        max: 1000000000,
        step: 1,
        required: true,
        showWhen: (a) => value(a, 'q05_budget') == 'custom',
      ),
      QuestionField(
        id: 'q05_kind',
        label: '예산의 의미',
        type: FieldType.single,
        required: true,
        options: [_o('wish', '희망 예산'), _o('must', '꼭 지킬 상한')],
        showWhen: budgetKnown,
      ),
      QuestionField(
        id: 'q05_cap',
        label: '꼭 지킬 상한 · 1인 하루 (원)',
        type: FieldType.number,
        min: 0,
        max: 1000000000,
        step: 1,
        required: true,
        showWhen: (a) => budgetKnown(a) && value(a, 'q05_kind') == 'must',
      ),
      QuestionField(
        id: 'q05_shared',
        label: '차량비 등 공동 지출이 있나요? (선택)',
        type: FieldType.single,
        options: [_o('yes', '있어요'), _o('no', '없어요'), _unknown],
      ),
    ],
  ),
  Question(
    id: 'Q06',
    title: '하루 활동은 어느 정도가 편하신가요?',
    description: '활동 취향과 실제 걷기 한도는 별개예요. 걷기 한도는 필요할 때만 적어 주세요.',
    fields: [
      QuestionField(
        id: 'q06_pace',
        label: '원하는 활동 리듬',
        type: FieldType.single,
        required: true,
        options: [
          _o('relaxed', '여유롭게 쉬기'),
          _o('moderate', '걷기와 휴식을 적당히'),
          _o('active', '많이 움직이며 둘러보기'),
          _o('none', '상관없음'),
          _unknown,
        ],
      ),
      const QuestionField(
        id: 'q06_walk_minutes',
        label: '하루 총 걷기 한도 (분, 선택)',
        type: FieldType.number,
        min: 0,
        max: 1440,
        step: 1,
      ),
      const QuestionField(
        id: 'q06_walk_km',
        label: '하루 총 걷기 한도 (km, 선택)',
        type: FieldType.number,
        min: 0,
        max: 200,
        step: 0.1,
      ),
      QuestionField(
        id: 'q06_walk_kind',
        label: '걷기 한도의 의미',
        type: FieldType.single,
        required: true,
        options: [
          _o('wish', '가능한 한 맞추기'),
          _o('must', '꼭 지키기'),
          _o('unknown', '아직 미정'),
        ],
        showWhen: _walking,
      ),
    ],
  ),
  Question(
    id: 'Q07',
    title: '가장 끌리는 여행 테마를 순서대로 최대 3개 골라주세요.',
    description: '첫 선택이 1순위예요. 고르지 않은 테마를 싫어한다는 뜻은 아닙니다.',
    fields: [
      QuestionField(
        id: 'q07_themes',
        label: '관심 테마 · 선호 순서',
        type: FieldType.multi,
        required: true,
        ranked: true,
        maxSelections: 3,
        exclusiveValues: const ['unknown'],
        options: [
          _o('coast', '바다·해안 풍경'),
          _o('nature', '숲·자연 휴식'),
          _o('local_food', '제주 로컬 음식'),
          _o('cafe', '카페·디저트'),
          _o('culture', '역사·생활문화'),
          _o('art', '미술·전시'),
          _o('outdoor', '야외 활동'),
          _o('learning', '체험·배움'),
          _o('neighborhood', '동네 산책'),
          _o('unknown', '잘 모르겠어요'),
        ],
      ),
    ],
  ),
  Question(
    id: 'Q08',
    title: '피하고 싶은 것, 꼭 필요한 조건이 있나요?',
    description: '가능하면 피할 것과 꼭 제외할 것을 구분해 주세요. 음식·시설·포함할 경험은 이어지는 질문에서 확인해요.',
    fields: [
      QuestionField(
        id: 'q08_items',
        label: '피하거나 확인할 항목',
        type: FieldType.multi,
        required: true,
        exclusiveValues: const ['none', 'unknown'],
        options: [
          _o('walk', '긴 걷기·등산'),
          _o('crowds', '사람이 많은 곳'),
          _o('water', '물놀이·수상활동'),
          _o('animals', '동물 접촉'),
          _o('queues', '긴 대기'),
          _o('place', '특정 장소'),
          _o('food', '음식 조건'),
          _o('access', '이동·시설 접근성'),
          _o('experience', '꼭 포함할 경험'),
          _o('none', '없음'),
          _unknown,
        ],
      ),
      for (final n in const [1, 2]) ...[
        QuestionField(
          id: 'q08_avoid$n',
          label: '피할 항목 $n · 구체적인 내용 (선택)',
          type: FieldType.text,
          maxLength: 300,
          showWhen: _restrictions,
        ),
        QuestionField(
          id: 'q08_avoid${n}_kind',
          label: '피할 항목 $n의 중요도',
          type: FieldType.single,
          required: true,
          options: [_o('wish', '가능하면 피하기'), _o('must', '꼭 제외하기')],
          showWhen: (a) =>
              _restrictions(a) && value(a, 'q08_avoid$n').isNotEmpty,
        ),
      ],
      const QuestionField(
        id: 'q08_needs',
        label: '필요한 조건 또는 포함할 경험 (선택)',
        type: FieldType.text,
        maxLength: 500,
        showWhen: _restrictions,
      ),
    ],
  ),
  Question(
    id: 'Q09',
    title: '매일 몇 시부터 몇 시까지 여행할 수 있나요?',
    description: '날짜별 차이·확정 일정·휴식 시간도 적을 수 있어요. 항공편 번호는 필요하지 않습니다.',
    fields: [
      QuestionField(
        id: 'q09_mode',
        label: '여행 가능한 시간',
        type: FieldType.single,
        required: true,
        options: [_o('known', '시간 입력'), _unknown],
      ),
      QuestionField(
        id: 'q09_start',
        label: '보통 시작하는 시간',
        type: FieldType.time,
        required: true,
        showWhen: (a) => value(a, 'q09_mode') == 'known',
      ),
      QuestionField(
        id: 'q09_end',
        label: '보통 마치는 시간',
        type: FieldType.time,
        required: true,
        showWhen: (a) => value(a, 'q09_mode') == 'known',
      ),
      QuestionField(
        id: 'q09_overnight',
        label: '자정을 넘는 일정인가요?',
        type: FieldType.single,
        required: true,
        options: [_o('no', '같은 날 마침'), _o('yes', '다음 날 마침')],
        showWhen: (a) => value(a, 'q09_mode') == 'known',
      ),
      QuestionField(
        id: 'q09_next_date',
        label: '자정을 넘겨 마치는 날짜',
        type: FieldType.date,
        required: true,
        showWhen: (a) =>
            value(a, 'q09_mode') == 'known' &&
            value(a, 'q09_overnight') == 'yes',
      ),
      const QuestionField(
        id: 'q09_notes',
        label: '날짜별 차이·확정 일정·휴식 시간 (선택)',
        type: FieldType.text,
        maxLength: 500,
      ),
    ],
  ),
  Question(
    id: 'Q10',
    title: '비가 오거나 날씨가 좋지 않으면 어떻게 하고 싶으신가요?',
    description: '실제 날씨 예보나 평소 실내 선호와는 다른 질문이에요.',
    fields: [
      QuestionField(
        id: 'q10_rain',
        label: '날씨가 좋지 않을 때의 대안',
        type: FieldType.single,
        required: true,
        options: [
          _o('indoor', '실내 중심으로 바꾸기'),
          _o('outdoor', '안전한 범위에서 야외 유지'),
          _o('both', '실내·야외 대안 모두 보기'),
          _o('later', '나중에 정하기'),
        ],
      ),
    ],
  ),
];

Question _preference(
  String id,
  String key,
  String title,
  List<String> labels,
) => Question(
  id: id,
  title: title,
  optional: true,
  fields: [
    QuestionField(
      id: key,
      label: title,
      type: FieldType.single,
      options: [
        for (final (i, v) in const ['0', '.25', '.5', '.75', '1'].indexed)
          _o(v, labels[i]),
        _preferenceNone,
        _unknown,
      ],
    ),
  ],
);

final List<Question> preferenceQuestions = [
  _preference('PREF-C01', 'pref_c', '가고 싶은 곳이 붐빌 때, 얼마나 피하고 싶으신가요?', [
    '붐벼도 괜찮아요',
    '조금만 피하고 싶어요',
    '어느 정도 피하고 싶어요',
    '가급적 조용한 곳이 좋아요',
    '혼잡한 곳을 매우 피하고 싶어요',
  ]),
  _preference('PREF-N01', 'pref_n', '자신에게 새로운 장소·경험을 얼마나 원하시나요?', [
    '익숙한 경험 위주',
    '익숙한 경험이 조금 더 좋아요',
    '반반',
    '새로운 경험이 조금 더 좋아요',
    '새로운 경험 위주',
  ]),
  _preference('PREF-I01', 'pref_i', '날씨가 좋아도 실내와 야외 중 어느 쪽이 더 끌리시나요?', [
    '야외 위주',
    '야외가 조금 더 좋아요',
    '반반',
    '실내가 조금 더 좋아요',
    '실내 위주',
  ]),
];

const reviewQuestion = Question(
  id: 'REVIEW',
  title: '추천 전 내 응답 확인',
  optional: true,
  fields: [
    QuestionField(
      id: 'review_priority',
      label: '이번 여행에서 가장 중요한 것 (선택)',
      type: FieldType.text,
      maxLength: 500,
    ),
    QuestionField(
      id: 'review_required',
      label: '꼭 지켜야 할 조건 (선택)',
      type: FieldType.text,
      maxLength: 500,
    ),
    QuestionField(
      id: 'review_unknown',
      label: '아직 정하지 못한 것 (선택)',
      type: FieldType.text,
      maxLength: 500,
    ),
    QuestionField(
      id: 'review_changes',
      label: '수정할 내용 메모 (선택)',
      type: FieldType.text,
      maxLength: 500,
      help: '추천에 반영할 답변은 위 문항의 수정 버튼으로 직접 바꿔 주세요. 이 메모만으로 앞선 답변이 바뀌지는 않아요.',
    ),
  ],
);

// ── follow-ups (trip-questionnaire-followups.ts) ──────────────────────────

bool _filled(QuestionnaireAnswers a, List<String> keys) =>
    keys.any((k) => value(a, k).trim().isNotEmpty);
const _wishOrMust = [FieldOption('wish', '희망'), FieldOption('must', '필수')];
const _peopleScope = [
  FieldOption('person', '1인 기준'),
  FieldOption('group', '일행 전체'),
];
bool _f09Chosen(QuestionnaireAnswers a) =>
    values(a, 'f09_options').any((c) => !const ['none', 'unknown'].contains(c));

final List<Question> followupQuestions = [
  Question(
    id: 'F01',
    title: '방문 가능 여부를 확인할 조건을 골라주세요.',
    description: '시설 정책 확인에 필요한 조건만 적어주세요. 이름이나 생년월일은 필요하지 않습니다.',
    when: (a, _) =>
        _has(a, 'q02_companions', 'children') ||
        _has(a, 'q02_companions', 'pet'),
    fields: [
      const QuestionField(
        id: 'f01_status',
        label: '해당하는 동반 조건',
        type: FieldType.multi,
        required: true,
        options: [
          FieldOption('children', '아동 동반'),
          FieldOption('pet', '반려동물 동반'),
          FieldOption('none', '해당 없음'),
          FieldOption('unknown', '아직 모름'),
        ],
        exclusiveValues: ['none', 'unknown'],
      ),
      QuestionField(
        id: 'f01_child_age',
        label: '아동 연령대 (선택)',
        type: FieldType.text,
        maxLength: 100,
        showWhen: (a) => _has(a, 'f01_status', 'children'),
        help: '예: 미취학, 초등학생. 이름·생년월일은 적지 마세요.',
      ),
      QuestionField(
        id: 'f01_supports',
        label: '확인이 필요한 동반 조건',
        type: FieldType.multi,
        options: const [
          FieldOption('stroller', '유모차 이용'),
          FieldOption('pet_allowed', '반려동물 동반 가능 필요'),
          FieldOption('unknown', '아직 모름'),
        ],
        exclusiveValues: const ['unknown'],
        showWhen: (a) =>
            _has(a, 'f01_status', 'children') || _has(a, 'f01_status', 'pet'),
      ),
    ],
  ),
  Question(
    id: 'F02',
    title: '이동 시간이나 택시비에 꼭 지켜야 할 한도가 있나요?',
    when: (a, _) =>
        value(a, 'q04_mode') == 'taxi' || value(a, 'q04_limits') == 'yes',
    fields: [
      const QuestionField(
        id: 'f02_status',
        label: '이동 한도',
        type: FieldType.single,
        required: true,
        options: [
          FieldOption('none', '한도 없음'),
          FieldOption('unknown', '아직 모름'),
          FieldOption('limits', '아래 한도 있음'),
        ],
      ),
      QuestionField(
        id: 'f02_travel_minutes',
        label: '편도 이동시간 최대 (분)',
        type: FieldType.number,
        min: 1,
        max: 1440,
        step: 1,
        showWhen: (a) => value(a, 'f02_status') == 'limits',
      ),
      QuestionField(
        id: 'f02_travel_kind',
        label: '편도 이동시간 한도의 의미',
        type: FieldType.single,
        required: true,
        options: _wishOrMust,
        showWhen: (a) =>
            value(a, 'f02_status') == 'limits' &&
            _filled(a, ['f02_travel_minutes']),
      ),
      QuestionField(
        id: 'f02_taxi_cost',
        label: '하루 택시비 최대 (원)',
        type: FieldType.number,
        min: 0,
        max: 100000000,
        step: 1,
        showWhen: (a) => value(a, 'f02_status') == 'limits',
      ),
      QuestionField(
        id: 'f02_taxi_scope',
        label: '택시비 한도 대상',
        type: FieldType.single,
        required: true,
        options: _peopleScope,
        showWhen: (a) =>
            value(a, 'f02_status') == 'limits' && _filled(a, ['f02_taxi_cost']),
      ),
      QuestionField(
        id: 'f02_taxi_kind',
        label: '택시비 한도의 의미',
        type: FieldType.single,
        required: true,
        options: _wishOrMust,
        showWhen: (a) =>
            value(a, 'f02_status') == 'limits' && _filled(a, ['f02_taxi_cost']),
      ),
    ],
  ),
  Question(
    id: 'F03',
    title: '장소를 고를 때 확인해야 할 시설 조건은 무엇인가요?',
    description: '질병명 없이 필요한 시설·이동 조건만 적어주세요. 시설 정보가 없으면 확인 필요로 표시합니다.',
    when: (a, _) =>
        _has(a, 'q08_items', 'access') ||
        _has(a, 'q08_items', 'walk') ||
        _filled(a, ['q06_walk_minutes', 'q06_walk_km']),
    fields: [
      const QuestionField(
        id: 'f03_features',
        label: '확인할 시설',
        type: FieldType.multi,
        options: [
          FieldOption('step_free', '계단 없는 동선'),
          FieldOption('wheelchair', '휠체어 접근 가능한 출입구'),
          FieldOption('toilet', '접근 가능한 화장실'),
          FieldOption('seating', '자주 앉아 쉴 곳'),
          FieldOption('none', '해당 없음'),
          FieldOption('unknown', '아직 모름'),
        ],
        exclusiveValues: ['none', 'unknown'],
      ),
      QuestionField(
        id: 'f03_other',
        label: '그 밖의 시설 조건',
        type: FieldType.text,
        maxLength: 300,
        showWhen: (a) =>
            !_has(a, 'f03_features', 'none') &&
            !_has(a, 'f03_features', 'unknown'),
      ),
      QuestionField(
        id: 'f03_required',
        label: '필수로 필요한 시설 항목',
        type: FieldType.text,
        maxLength: 300,
        showWhen: (a) =>
            !_has(a, 'f03_features', 'none') &&
            !_has(a, 'f03_features', 'unknown'),
        help: '확인되지 않은 필수 시설을 이용 가능하다고 표시하지 않습니다.',
      ),
      const QuestionField(
        id: 'f03_walk_minutes',
        label: '걷기 최대 시간 (분)',
        type: FieldType.number,
        min: 0,
        max: 1440,
        step: 1,
      ),
      const QuestionField(
        id: 'f03_walk_km',
        label: '걷기 최대 거리 (km)',
        type: FieldType.number,
        min: 0,
        max: 1000,
        step: 0.1,
      ),
      QuestionField(
        id: 'f03_walk_scope',
        label: '걷기 한도 적용 범위',
        type: FieldType.single,
        required: true,
        options: const [
          FieldOption('day', '하루 총합'),
          FieldOption('segment', '한 구간'),
          FieldOption('place', '한 장소'),
        ],
        showWhen: (a) => _filled(a, ['f03_walk_minutes', 'f03_walk_km']),
      ),
      QuestionField(
        id: 'f03_walk_kind',
        label: '위 걷기 한도의 의미',
        type: FieldType.single,
        required: true,
        options: const [..._wishOrMust, FieldOption('unknown', '아직 미정')],
        showWhen: (a) => _filled(a, ['f03_walk_minutes', 'f03_walk_km']),
      ),
    ],
  ),
  Question(
    id: 'F04',
    title: '이번 여행에서는 어느 쪽이 더 마음에 드나요?',
    optional: true,
    description: '테마가 잘 떠오르지 않을 때만 답해주세요. 이 답으로 고정된 성격 유형을 판단하지 않습니다.',
    when: (a, _) => _has(a, 'q07_themes', 'unknown'),
    fields: const [
      QuestionField(
        id: 'f04_comparison1',
        label: '비교 1 · 휴식과 활동',
        type: FieldType.single,
        options: [
          FieldOption('nature', '조용한 자연에서 쉬기'),
          FieldOption('activity', '새로운 활동 체험하기'),
          FieldOption('both', '둘 다'),
          FieldOption('neither', '둘 다 아님'),
          FieldOption('unknown', '아직 모름'),
        ],
      ),
      QuestionField(
        id: 'f04_comparison2',
        label: '비교 2 · 음식과 문화 (선택)',
        type: FieldType.single,
        options: [
          FieldOption('food', '지역 음식 즐기기'),
          FieldOption('culture', '전시·문화 감상하기'),
          FieldOption('both', '둘 다'),
          FieldOption('neither', '둘 다 아님'),
          FieldOption('unknown', '아직 모름'),
        ],
      ),
    ],
  ),
  Question(
    id: 'F05',
    title: '음식점 추천에 꼭 반영할 조건만 골라주세요.',
    description:
        '메뉴 소개만으로 교차 접촉 등 식사 안전을 보장할 수 없습니다. 확인되지 않은 조건은 음식점에 추가 확인이 필요합니다.',
    when: (a, _) => _has(a, 'q08_items', 'food'),
    fields: [
      const QuestionField(
        id: 'f05_options',
        label: '음식 조건',
        type: FieldType.multi,
        required: true,
        options: [
          FieldOption('exclude_ingredient', '특정 재료 제외'),
          FieldOption('vegetarian', '채식 형태·허용 재료'),
          FieldOption('meal_type', '식사 형태 직접 입력'),
          FieldOption('exclude_restaurants', '음식점 추천 제외'),
          FieldOption('none', '조건 없음'),
          FieldOption('unknown', '아직 모름'),
        ],
        exclusiveValues: ['exclude_restaurants', 'none', 'unknown'],
      ),
      QuestionField(
        id: 'f05_ingredients',
        label: '제외할 특정 재료',
        type: FieldType.text,
        required: true,
        maxLength: 300,
        showWhen: (a) => _has(a, 'f05_options', 'exclude_ingredient'),
      ),
      QuestionField(
        id: 'f05_vegetarian',
        label: '채식 형태·허용 재료 상세',
        type: FieldType.text,
        required: true,
        maxLength: 300,
        showWhen: (a) => _has(a, 'f05_options', 'vegetarian'),
      ),
      QuestionField(
        id: 'f05_meal_type',
        label: '원하는 식사 형태',
        type: FieldType.text,
        required: true,
        maxLength: 300,
        showWhen: (a) => _has(a, 'f05_options', 'meal_type'),
      ),
      QuestionField(
        id: 'f05_must',
        label: '꼭 지켜야 할 음식 항목',
        type: FieldType.text,
        maxLength: 300,
        showWhen: (a) => const [
          'exclude_ingredient',
          'vegetarian',
          'meal_type',
        ].any((c) => _has(a, 'f05_options', c)),
      ),
    ],
  ),
  Question(
    id: 'F06',
    title: '상한과 공동 지출을 확인해주세요.',
    description: 'Q05와 다른 금액을 적었다면 최종 상한을 다시 확인해주세요. 공동비용을 중복 합산하지 않도록 구분합니다.',
    when: (a, _) =>
        value(a, 'q05_kind') == 'must' || value(a, 'q05_shared') == 'yes',
    fields: [
      const QuestionField(
        id: 'f06_cap',
        label: '최종 지출 상한 (원)',
        type: FieldType.number,
        min: 0,
        max: 100000000,
        step: 1,
        help: '다른 상한이 없다면 비워 두어 Q05의 1인 하루 상한을 유지할 수 있습니다.',
      ),
      QuestionField(
        id: 'f06_scope',
        label: '최종 상한 대상',
        type: FieldType.single,
        required: true,
        options: _peopleScope,
        showWhen: (a) => _filled(a, ['f06_cap']),
      ),
      QuestionField(
        id: 'f06_period',
        label: '최종 상한 적용 기간',
        type: FieldType.single,
        required: true,
        options: const [
          FieldOption('day', '하루'),
          FieldOption('trip', '여행 전체'),
          FieldOption('date', '특정 날짜'),
        ],
        showWhen: (a) => _filled(a, ['f06_cap']),
      ),
      QuestionField(
        id: 'f06_date',
        label: '상한을 적용할 특정 날짜',
        type: FieldType.date,
        required: true,
        showWhen: (a) =>
            _filled(a, ['f06_cap']) && value(a, 'f06_period') == 'date',
      ),
      QuestionField(
        id: 'f06_confirmation',
        label: 'Q05와 다른 상한을 확인해 주세요',
        type: FieldType.single,
        required: true,
        options: const [
          FieldOption('use_f06', 'F06 금액으로 변경'),
          FieldOption('keep_q05', 'Q05 금액 유지'),
        ],
        showWhen: (a) =>
            value(a, 'q05_kind') == 'must' &&
            value(a, 'f06_scope') == 'person' &&
            value(a, 'f06_period') == 'day' &&
            _filled(a, ['f06_cap']) &&
            _filled(a, ['q05_cap']) &&
            jsNumber(value(a, 'f06_cap')) != jsNumber(value(a, 'q05_cap')),
      ),
      const QuestionField(
        id: 'f06_shared_cost',
        label: '공동 차량비·고정비 (원)',
        type: FieldType.number,
        min: 0,
        max: 100000000,
        step: 1,
      ),
      QuestionField(
        id: 'f06_shared_period',
        label: '공동비용 적용 기간',
        type: FieldType.text,
        required: true,
        maxLength: 100,
        help: '예: 여행 전체, 하루, 11월 20일.',
        showWhen: (a) => _filled(a, ['f06_shared_cost']),
      ),
      QuestionField(
        id: 'f06_shared_inclusion',
        label: '공동비용과 위 상한의 관계',
        type: FieldType.single,
        required: true,
        options: const [
          FieldOption('included', '상한에 포함'),
          FieldOption('separate', '상한과 별도'),
          FieldOption('unknown', '아직 모름'),
        ],
        showWhen: (a) => _filled(a, ['f06_shared_cost']),
      ),
      const QuestionField(
        id: 'f06_excluded',
        label: '그 밖에 제외할 지출',
        type: FieldType.text,
        maxLength: 300,
      ),
    ],
  ),
  Question(
    id: 'F09',
    title: '이번 일정에 넣고 싶은 경험을 골라주세요.',
    description:
        '‘반드시 포함’은 기본적으로 여행 전체에서 최소 한 번입니다. 매일 또는 특정 날짜를 원하면 횟수·날짜 조건에 적어주세요. 카페·디저트와 식사는 별개입니다.',
    when: (a, _) =>
        _has(a, 'q08_items', 'experience') || _has(a, 'q07_themes', 'outdoor'),
    fields: [
      const QuestionField(
        id: 'f09_options',
        label: '포함하고 싶은 경험',
        type: FieldType.multi,
        required: true,
        options: [
          FieldOption('food', '음식 한 끼'),
          FieldOption('cafe', '카페·디저트'),
          FieldOption('olle', '올레 걷기'),
          FieldOption('halla', '한라산 탐방'),
          FieldOption('leisure', '레저·스포츠'),
          FieldOption('other', '특정 경험 직접 입력'),
          FieldOption('none', '없음'),
          FieldOption('unknown', '아직 모름'),
        ],
        exclusiveValues: ['none', 'unknown'],
      ),
      QuestionField(
        id: 'f09_other',
        label: '특정 경험',
        type: FieldType.text,
        required: true,
        maxLength: 300,
        showWhen: (a) => _has(a, 'f09_options', 'other'),
      ),
      for (final index in const [1, 2, 3]) ...[
        QuestionField(
          id: 'f09_experience$index',
          label: '경험 $index · 구체적인 내용',
          type: FieldType.text,
          maxLength: 300,
          showWhen: _f09Chosen,
        ),
        QuestionField(
          id: 'f09_experience${index}_kind',
          label: '경험 $index의 포함 조건',
          type: FieldType.single,
          required: true,
          options: const [
            FieldOption('wish', '가능하면 포함'),
            FieldOption('must', '반드시 포함'),
          ],
          showWhen: (a) =>
              _f09Chosen(a) && _filled(a, ['f09_experience$index']),
        ),
      ],
      const QuestionField(
        id: 'f09_frequency',
        label: '포함 경험의 횟수·날짜 조건',
        type: FieldType.text,
        maxLength: 300,
        showWhen: _f09Chosen,
      ),
    ],
  ),
  Question(
    id: 'F10',
    title: '원하는 활동·걷기·탐방 조건을 알려주세요.',
    description:
        '올레·한라산·레저를 선택했을 때만 작성합니다. 예약 필요 여부와 운영·통제 상태는 별도로 확인합니다. 선택만으로 정상 등정 의향이나 체력을 추정하지 않습니다.',
    when: (a, _) =>
        (_has(a, 'q08_items', 'experience') ||
            _has(a, 'q07_themes', 'outdoor')) &&
        const [
          'olle',
          'halla',
          'leisure',
        ].any((c) => _has(a, 'f09_options', c)),
    fields: [
      const QuestionField(
        id: 'f10_activity',
        label: '희망 활동·코스·구간',
        type: FieldType.text,
        maxLength: 300,
      ),
      const QuestionField(
        id: 'f10_duration_kind',
        label: '원하는 활동 시간',
        type: FieldType.single,
        options: [
          FieldOption('known', '시간 입력'),
          FieldOption('unknown', '아직 모름'),
        ],
      ),
      QuestionField(
        id: 'f10_duration',
        label: '희망 활동 시간 값',
        type: FieldType.number,
        required: true,
        min: 0,
        max: 1440,
        step: 0.5,
        showWhen: (a) => value(a, 'f10_duration_kind') == 'known',
      ),
      QuestionField(
        id: 'f10_duration_unit',
        label: '희망 활동 시간 단위',
        type: FieldType.single,
        required: true,
        options: const [
          FieldOption('minutes', '분'),
          FieldOption('hours', '시간'),
        ],
        showWhen: (a) => value(a, 'f10_duration_kind') == 'known',
      ),
      const QuestionField(
        id: 'f10_max_km',
        label: '활동 최대 거리 (km)',
        type: FieldType.number,
        min: 0,
        max: 1000,
        step: 0.1,
      ),
      const QuestionField(
        id: 'f10_max_minutes',
        label: '활동 최대 시간 (분)',
        type: FieldType.number,
        min: 0,
        max: 1440,
        step: 1,
      ),
      QuestionField(
        id: 'f10_limit_kind',
        label: '활동 거리·시간 한도의 의미',
        type: FieldType.single,
        required: true,
        options: _wishOrMust,
        showWhen: (a) => _filled(a, ['f10_max_km', 'f10_max_minutes']),
      ),
      QuestionField(
        id: 'f10_limit_scope',
        label: '활동 한도 적용 범위',
        type: FieldType.single,
        required: true,
        options: const [
          FieldOption('activity', '한 코스·활동'),
          FieldOption('day', '하루 총합'),
          FieldOption('other', '기타'),
        ],
        showWhen: (a) => _filled(a, ['f10_max_km', 'f10_max_minutes']),
      ),
      QuestionField(
        id: 'f10_limit_other',
        label: '기타 한도 적용 범위',
        type: FieldType.text,
        required: true,
        maxLength: 200,
        showWhen: (a) =>
            _filled(a, ['f10_max_km', 'f10_max_minutes']) &&
            value(a, 'f10_limit_scope') == 'other',
      ),
      const QuestionField(
        id: 'f10_transfers',
        label: '활동 출발·도착 방식',
        type: FieldType.text,
        maxLength: 300,
      ),
      const QuestionField(
        id: 'f10_reservation',
        label: '예약 상태',
        type: FieldType.single,
        options: [
          FieldOption('confirmed', '확인 완료'),
          FieldOption('needs_check', '확인 필요'),
          FieldOption('unknown', '아직 모름'),
          FieldOption('none', '해당 없음'),
        ],
      ),
    ],
  ),
];

/// Result-stage questions require actual candidate context, never a guessed
/// shortage.
final List<Question> resultQuestions = [
  Question(
    id: 'F07',
    title: '많이 알려진 장소와 덜 알려진 장소 중 어느 쪽을 더 원하시나요?',
    optional: true,
    description: '후보가 비슷하고 인기도 근거가 있을 때만 활용합니다. 나에게 새로운 경험인지는 별도 선호 문항에서 답합니다.',
    when: (_, c) =>
        c.stage == 'result' &&
        c.hasPopularity == true &&
        c.similarCandidates == true &&
        (c.candidateCount ?? 0) > 1,
    fields: const [
      QuestionField(
        id: 'f07_popularity',
        label: '장소 인지도 선호',
        type: FieldType.single,
        options: [
          FieldOption('known', '많이 알려진 곳'),
          FieldOption('less_known', '덜 알려진 곳'),
          FieldOption('mixed', '섞어서'),
          FieldOption('none', '상관없음'),
          FieldOption('unknown', '아직 모름'),
        ],
      ),
    ],
  ),
  Question(
    id: 'F08',
    title: '추천 후보가 부족합니다. 무엇을 바꿔볼까요?',
    optional: true,
    description:
        '변경 내용을 검토한 뒤 앞 문항을 직접 수정해 주세요. 변경을 확인하기 전에는 필수 조건을 완화하지 않습니다.',
    when: (a, c) =>
        c.stage == 'result' &&
        c.candidateCount == 0 &&
        values(a, 'q07_themes').any((t) => t != 'unknown'),
    fields: [
      const QuestionField(
        id: 'f08_change',
        label: '다시 살펴볼 조건',
        type: FieldType.multi,
        options: [
          FieldOption('range', '이동 범위'),
          FieldOption('budget', '희망 예산'),
          FieldOption('theme', '테마'),
          FieldOption('duration', '일정 길이'),
          FieldOption('keep', '현재 조건 유지'),
        ],
        exclusiveValues: ['keep'],
      ),
      QuestionField(
        id: 'f08_details',
        label: '바꾸려는 내용',
        type: FieldType.text,
        maxLength: 300,
        showWhen: (a) => values(a, 'f08_change').any((c) => c != 'keep'),
      ),
    ],
  ),
];

/// JavaScript `Number(text)` for form values: '' and blanks are 0, decimal /
/// exponent / hex / Infinity forms parse, anything else is NaN.
double jsNumber(String text) {
  final s = text.trim();
  if (s.isEmpty) return 0;
  final hex = RegExp(r'^0[xX]([0-9a-fA-F]+)$').firstMatch(s);
  if (hex != null) return int.parse(hex.group(1)!, radix: 16).toDouble();
  final bin = RegExp(r'^0[bB]([01]+)$').firstMatch(s);
  if (bin != null) return int.parse(bin.group(1)!, radix: 2).toDouble();
  final oct = RegExp(r'^0[oO]([0-7]+)$').firstMatch(s);
  if (oct != null) return int.parse(oct.group(1)!, radix: 8).toDouble();
  if (RegExp(r'^[+-]?Infinity$').hasMatch(s)) {
    return s.startsWith('-') ? double.negativeInfinity : double.infinity;
  }
  if (!RegExp(r'^[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?$').hasMatch(s)) {
    return double.nan;
  }
  return double.parse(s);
}
