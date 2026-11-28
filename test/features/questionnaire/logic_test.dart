// Ports of the web's scripts/test-trip-questionnaire.ts,
// test-theme-assignment.ts and test-agent-place-reasons.ts.
import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/agent_place_reasons.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/questionnaire_draft.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/theme_assignment.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/trip_questionnaire.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';

Question _q(String id) =>
    [...coreQuestions, ...followupQuestions].firstWhere((q) => q.id == id);

const QuestionnaireAnswers plain = {
  'q01_mode': 'dates',
  'q01_start': '2027-05-11',
  'q01_end': '2027-05-13',
  'q02_companions': ['solo'],
  'q03_start': 'airport',
  'q04_mode': 'car',
  'q05_budget': 'unknown',
  'q06_pace': 'relaxed',
  'q07_themes': ['coast', 'cafe'],
  'q08_items': ['none'],
  'q09_mode': 'unknown',
  'q10_rain': 'both',
};

QuestionnaireAnswers w(Map<String, Object> patch) => {...plain, ...patch};

void _close(double actual, double expected) => expect(
  (actual - expected).abs() < 1e-10,
  isTrue,
  reason: '$actual != $expected',
);

CoursePlace place(
  String id, {
  String? name,
  CourseCat cat = CourseCat.herit,
  String? kind,
  String zone = 'JC',
  double lat = 33.5,
  int? popRank,
  List<CourseBadge> badges = const [],
  bool auto = true,
}) => CoursePlace(
  id: id,
  name: name ?? id,
  lat: lat,
  lon: 126.5,
  cat: cat,
  kind: kind,
  zone: zone,
  popRank: popRank,
  badges: badges,
  auto: auto,
);

void main() {
  group('trip questionnaire', () {
    test('ten core questions and three optional preferences', () {
      expect(coreQuestions.map((q) => q.id), [
        for (var i = 1; i <= 10; i++) 'Q${'$i'.padLeft(2, '0')}',
      ]);
      expect(preferenceQuestions.map((q) => q.id), [
        'PREF-C01',
        'PREF-N01',
        'PREF-I01',
      ]);
      for (final q in coreQuestions) {
        expect(validateQuestion(q, plain), isEmpty, reason: q.id);
      }
      expect(visibleQuestions(plain).length, 13);
    });

    test('real dates, ordering and the fourteen-day builder limit', () {
      expect(
        validateQuestion(_q('Q01'), w({'q01_start': '2027-02-30'})),
        isNotEmpty,
      );
      expect(validateQuestion(_q('Q01'), w({'q01_end': '2027-05-10'})), [
        '종료일은 시작일과 같거나 뒤여야 해요.',
      ]);
      expect(
        toTripPatch(plain),
        const QuestionnaireTripPatch(
          startDate: '2027-05-11',
          endDate: '2027-05-13',
          local: 'driving',
        ),
      );
      expect(toTripPatch(w({'q01_end': '2027-05-24'})).endDate, '2027-05-24');
      final fifteen = w({'q01_end': '2027-05-25'});
      expect(validateQuestion(_q('Q01'), fifteen), isEmpty);
      expect(toTripPatch(fifteen).startDate, isNull);
      expect(tripPatchWarnings(fifteen).any((s) => s.contains('14일')), isTrue);
      expect(toTripPatch(w({'q01_mode': 'unknown'})).startDate, isNull);
    });

    test('unknown, no preference and rain fallback stay missing', () {
      final unknown = w({
        'pref_c': 'unknown',
        'pref_n': 'none',
        'pref_i': 'unknown',
        'q10_rain': 'indoor',
      });
      final c = toThemeAnswers(unknown);
      expect(
        [c.crowdAvoidance, c.novelty, c.indoorPreference],
        [null, null, null],
      );
      expect(getActiveAnswers(unknown)['pref_n'], 'none');
      expect(toThemeAnswers(w({...unknown, 'pref_n': '.5'})).novelty, .5);
      expect(assignTheme(c).coverage, .75);
      expect(toThemeAnswers(w({...unknown, 'q06_pace': 'none'})).pace, isNull);
    });

    test('exclusive answers, ranked choices and solo travel with a pet', () {
      var a = updateAnswer(
        {
          'q08_items': ['food', 'walk'],
        },
        'q08_items',
        'none',
      );
      expect(a['q08_items'], ['none']);
      a = updateAnswer(a, 'q08_items', 'access');
      expect(a['q08_items'], ['access']);
      const ranked = {
        'q07_themes': ['coast', 'cafe', 'nature'],
      };
      expect(updateAnswer(ranked, 'q07_themes', 'art'), same(ranked));
      expect(updateAnswer(ranked, 'q07_themes', 'unknown')['q07_themes'], [
        'unknown',
      ]);
      expect(
        updateAnswer(
          {
            'q02_companions': ['adults', 'pet'],
          },
          'q02_companions',
          'solo',
        )['q02_companions'],
        ['pet', 'solo'],
      );
      expect(
        updateAnswer(
          {
            'q02_companions': ['adults', 'pet'],
          },
          'q02_companions',
          ['adults', 'pet', 'solo'],
        )['q02_companions'],
        ['pet', 'solo'],
      );
      expect(
        validateQuestion(_q('Q02'), {
          'q02_companions': ['solo', 'pet'],
        }),
        isEmpty,
      );
      expect(
        validateQuestion(_q('Q02'), {
          'q02_companions': ['adults', 'children'],
          'q02_total': '3',
          'q02_adults': '2',
          'q02_children': '2',
        }),
        ['총인원은 성인과 아동 인원의 합과 같아야 해요.'],
      );
    });

    test('changing parent answers removes stale hard conditions', () {
      final old = w({
        'q05_kind': 'must',
        'q05_cap': '30000',
        'f06_cap': '25000',
        'f06_scope': 'person',
        'f06_period': 'day',
        'f05_options': ['exclude_ingredient'],
        'f05_ingredients': '땅콩',
        'f09_options': ['halla'],
        'f09_experience1': '한라산 정상',
        'f09_experience1_kind': 'must',
        'f10_max_minutes': '90',
        'f10_limit_kind': 'must',
        'f10_limit_scope': 'activity',
      });
      final active = getActiveAnswers(old);
      for (final k in [
        'q05_kind',
        'q05_cap',
        'f06_cap',
        'f05_ingredients',
        'f09_options',
        'f10_max_minutes',
      ]) {
        expect(active[k], isNull, reason: k);
      }
      expect(requiredConditions(old), isEmpty);
      expect(summary(old).any((g) => g.id.startsWith('F')), isFalse);
    });

    test(
      'hard constraints are pending checks; soft ones never become guarantees',
      () {
        final soft = w({'q06_walk_minutes': '30', 'q06_walk_kind': 'wish'});
        expect(requiredConditions(soft), isEmpty);
        final hard = {
          ...soft,
          'q06_walk_kind': 'must',
          'review_required': '반드시 계단 없는 출입구',
        };
        expect(requiredConditions(hard), [
          '하루 총 걷기 한도: 30분',
          '최종 확인 필수 조건: 반드시 계단 없는 출입구',
        ]);
        final food = w({
          'q08_items': ['food'],
          'f05_options': ['exclude_ingredient'],
          'f05_ingredients': '땅콩',
        });
        expect(requiredConditions(food), ['제외할 음식 재료: 땅콩']);
        expect(
          requiredConditions({
            ...food,
            'f05_options': ['none'],
          }),
          isEmpty,
        );
      },
    );

    test('taxi/bike are not mapped to bus; zero costs are real limits', () {
      for (final m in ['taxi', 'bike', 'other', 'unknown']) {
        expect(toTripPatch(w({'q04_mode': m})).local, isNull);
      }
      expect(toTripPatch(w({'q04_mode': 'bus'})).local, 'transit');
      expect(toTripPatch(w({'q04_mode': 'bus'}), wide: 'own').local, isNull);
      expect(
        tripPatchWarnings(
          w({'q04_mode': 'bus'}),
          wide: 'own',
        ).any((s) => s.contains('자가용·카페리')),
        isTrue,
      );
      expect(toTripPatch(plain, wide: 'own').local, isNull);
      expect(validateQuestion(_q('F02'), {'f02_status': 'limits'}), [
        '한도 있음을 선택했다면 이동시간 또는 택시비 한도를 입력해 주세요.',
      ]);
      expect(
        validateQuestion(_q('F02'), {
          'f02_status': 'limits',
          'f02_taxi_cost': '0',
          'f02_taxi_scope': 'group',
          'f02_taxi_kind': 'must',
        }),
        isEmpty,
      );
    });

    test('overnight schedules need an explicit next-day date', () {
      final evening = w({
        'q09_mode': 'known',
        'q09_start': '20:00',
        'q09_end': '02:00',
        'q09_overnight': 'no',
      });
      expect(validateQuestion(_q('Q09'), evening), [
        '마치는 시간이 시작 시간보다 늦어야 해요. 자정을 넘기면 다음 날 마침을 선택해 주세요.',
      ]);
      expect(
        validateQuestion(_q('Q09'), {...evening, 'q09_overnight': 'yes'}),
        ['자정을 넘겨 마치는 날짜을(를) 입력해 주세요.'],
      );
      expect(
        validateQuestion(_q('Q09'), {
          ...evening,
          'q09_overnight': 'yes',
          'q09_next_date': '2027-05-12',
        }),
        isEmpty,
      );
      expect(
        validateQuestion(_q('Q09'), {
          ...evening,
          'q09_overnight': 'yes',
          'q09_next_date': '2027-05-11',
        }),
        ['자정을 넘겨 마치는 날짜는 여행 시작일 다음 날 이후여야 해요.'],
      );
    });

    test('F07/F08 need actual result context', () {
      bool has(QuestionnaireAnswers a, QuestionnaireContext c, String id) =>
          visibleQuestions(a, c).any((q) => q.id == id);
      expect(has(plain, QuestionnaireContext.survey, 'F07'), isFalse);
      expect(
        has(
          plain,
          const QuestionnaireContext(
            stage: 'result',
            candidateCount: 4,
            hasPopularity: true,
          ),
          'F07',
        ),
        isFalse,
      );
      expect(
        has(
          plain,
          const QuestionnaireContext(
            stage: 'result',
            candidateCount: 4,
            hasPopularity: true,
            similarCandidates: true,
          ),
          'F07',
        ),
        isTrue,
      );
      const empty = QuestionnaireContext(stage: 'result', candidateCount: 0);
      expect(has(plain, empty, 'F08'), isTrue);
      expect(
        has(
          w({
            'q07_themes': ['unknown'],
          }),
          empty,
          'F08',
        ),
        isFalse,
      );
    });

    test('budget amounts need explicit confirmation and scope', () {
      final cap = w({
        'q05_budget': 'under30k',
        'q05_kind': 'must',
        'q05_cap': '30000',
        'f06_cap': '25000',
        'f06_scope': 'person',
        'f06_period': 'day',
      });
      expect(validateQuestion(_q('F06'), cap), [
        'Q05와 다른 상한을 확인해 주세요을(를) 입력해 주세요.',
      ]);
      const mismatch = '선택한 예산과 상한 금액이 달라요. 예산 구간 또는 직접 입력 금액을 함께 확인해 주세요.';
      expect(validateQuestion(_q('Q05'), {...cap, 'q05_cap': '50000'}), [
        mismatch,
      ]);
      expect(
        validateQuestion(_q('Q05'), {
          ...cap,
          'q05_budget': 'custom',
          'q05_custom': '29000',
        }),
        [mismatch],
      );
      expect(
        validateQuestion(_q('Q05'), {
          ...cap,
          'q05_budget': '30to50k',
          'q05_cap': '50000',
        }),
        isEmpty,
      );
      expect(validateQuestion(_q('Q05'), {...cap, 'q05_budget': '30to50k'}), [
        mismatch,
      ]);
      expect(requiredConditions({...cap, 'f06_confirmation': 'use_f06'}), [
        '최종 지출 상한 (1인 · 하루): 25000원',
      ]);
      expect(requiredConditions({...cap, 'f06_confirmation': 'keep_q05'}), [
        '하루 1인 예산 상한: 30000원',
      ]);
      final group = w({
        'q05_shared': 'yes',
        'f06_cap': '100000',
        'f06_scope': 'group',
        'f06_period': 'trip',
        'f06_shared_cost': '10000',
        'f06_shared_period': '여행 전체',
        'f06_shared_inclusion': 'included',
      });
      expect(requiredConditions(group), [
        '최종 지출 상한 (일행 전체 · 여행 전체): 100000원',
        '공동 차량비·고정비 (여행 전체 · 상한에 포함): 10000원',
      ]);
      expect(
        validateQuestion(_q('F06'), {
          ...group,
          'f06_period': 'date',
          'f06_date': '2027-06-01',
        }),
        ['상한을 적용할 날짜는 여행 기간 안으로 입력해 주세요.'],
      );
    });

    test('every remaining cross-field message', () {
      expect(
        validateQuestion(_q('Q02'), {
          'q02_companions': ['adults'],
          'q02_total': '1',
          'q02_adults': '1',
          'q02_children': '0',
        }),
        ['성인 일행을 선택했다면 성인 인원을 2명 이상 입력해 주세요.'],
      );
      expect(
        validateQuestion(_q('Q02'), {
          'q02_companions': ['adults', 'pet'],
          'q02_total': '3',
          'q02_adults': '2',
          'q02_children': '1',
        }),
        ['아동 동반 선택과 아동 인원을 함께 확인해 주세요.'],
      );
      expect(
        validateQuestion(_q('Q02'), {
          'q02_companions': ['solo', 'adults'],
        }),
        ['혼자 여행과 성인·아동 일행은 함께 선택할 수 없어요.'],
      );
      expect(
        validateQuestion(_q('F10'), {
          'f10_duration_kind': 'known',
          'f10_duration': '30',
          'f10_duration_unit': 'hours',
        }),
        ['하나의 활동 시간은 24시간 이내로 입력해 주세요.'],
      );
      expect(
        validateQuestion(
          _q('Q01'),
          w({'q01_mode': 'duration', 'q01_days': '1.5'}),
        ),
        ['총 여행 일수의 숫자 범위를 확인해 주세요.'],
      );
      expect(
        validateQuestion(
          _q('Q03'),
          w({'q03_start': 'other', 'q03_other': 'z' * 101}),
        ),
        ['다른 출발 지점을(를) 100자 이내로 적어 주세요.'],
      );
      expect(
        validateQuestion(
          _q('Q09'),
          w({
            'q09_mode': 'known',
            'q09_start': '24:00',
            'q09_end': '09:00',
            'q09_overnight': 'no',
          }),
        ),
        ['보통 시작하는 시간을(를) 올바른 시각으로 입력해 주세요.'],
      );
      expect(validateQuestion(_q('Q01'), w({'q01_start': 'bad'})), [
        '여행 시작일에 실제 날짜를 입력해 주세요.',
      ]);
      expect(validateQuestion(_q('Q04'), w({'q04_mode': 'bogus'})), [
        '주요 이동수단의 선택을 확인해 주세요.',
      ]);
      expect(
        validateQuestion(
          _q('Q08'),
          w({
            'q08_items': ['none', 'walk'],
          }),
        ),
        ['피하거나 확인할 항목에서 함께 선택할 수 없는 항목이 있어요.'],
      );
    });

    test('templates translate; typed answers never reach the engine', () {
      final asked = <String>[];
      String fake(String key, [Map<String, Object?>? vars]) {
        asked.add(key);
        var s = '<$key>';
        for (final e in (vars ?? const {}).entries) {
          s = s.split('{${e.key}}').join('${e.value}');
        }
        return s;
      }

      final issues = questionIssues(_q('Q01'), w({'q01_start': ''}));
      expect(issues.first, qt('{label}을(를) 입력해 주세요.', {'label': qt('여행 시작일')}));
      expect(translateQText(fake, issues.first), '<<여행 시작일>을(를) 입력해 주세요.>');
      const typed = '땅콩 · 우리 가족 비밀 메모';
      final hard = w({
        'q06_walk_minutes': '30',
        'q06_walk_km': '2',
        'q06_walk_kind': 'must',
        'review_required': typed,
      });
      expect(requiredConditions(hard), [
        '하루 총 걷기 한도: 30분 / 2km',
        '최종 확인 필수 조건: $typed',
      ]);
      asked.clear();
      final shown = requiredConditionTexts(
        hard,
      ).map((m) => translateQText(fake, m)).toList();
      expect(asked.any((k) => k.contains('땅콩') || k.contains('비밀')), isFalse);
      expect(asked, containsAll(['{label}: {value}', '최종 확인 필수 조건', '{n}분']));
      expect(shown[1], contains(typed));
      final item = summary(
        w({'review_required': typed}),
      ).expand((g) => g.items).firstWhere((i) => i.value == typed);
      expect(item.parts, const [SummaryPart(typed, false)]);
      asked.clear();
      expect(summaryValue(fake, item), typed);
      expect(asked, isEmpty);
    });
  });

  group('questionnaire draft', () {
    test(
      'parse keeps valid drafts and rejects unknown or malformed fields',
      () {
        expect(parseQuestionnaireAnswers(plain), plain);
        expect(parseQuestionnaireAnswers({'nope': 'x'}), isNull);
        expect(parseQuestionnaireAnswers({'q04_mode': 'bogus'}), isNull);
        expect(parseQuestionnaireAnswers({'q04_mode': ''}), {'q04_mode': ''});
        expect(
          parseQuestionnaireAnswers({
            'q08_items': ['none', 'walk'],
          }),
          isNull,
        );
        expect(
          parseQuestionnaireAnswers({
            'q07_themes': ['coast', 'coast'],
          }),
          isNull,
        );
        expect(parseQuestionnaireAnswers({'q03_stay': 'a\u0000b'}), isNull);
        expect(parseQuestionnaireAnswers({'q03_stay': 'a\uD800b'}), isNull);
        expect(parseQuestionnaireAnswers({'q03_stay': '🍊'}), {
          'q03_stay': '🍊',
        });
        expect(parseQuestionnaireAnswers({'q03_stay': 'x' * 101}), isNull);
        expect(parseQuestionnaireAnswers([1]), isNull);
      },
    );

    test('restore step: results need review, hidden steps restart at Q01', () {
      expect(restoreQuestionnaireStep('result', plain), 'review');
      expect(restoreQuestionnaireStep('review', plain), 'review');
      expect(restoreQuestionnaireStep('preferences', plain), 'preferences');
      expect(restoreQuestionnaireStep('Q05', plain), 'Q05');
      expect(restoreQuestionnaireStep('F05', plain), 'Q01');
      expect(
        restoreQuestionnaireStep(
          'F05',
          w({
            'q08_items': ['food'],
          }),
        ),
        'F05',
      );
      expect(restoreQuestionnaireStep(3, plain), 'Q01');
    });
  });

  group('theme assignment', () {
    ThemeAnswers a({
      List<String> themes = const [],
      double? pace,
      double? crowd,
      double? novelty,
      double? indoor,
    }) => ThemeAnswers(
      rankedThemes: themes,
      pace: pace,
      crowdAvoidance: crowd,
      novelty: novelty,
      indoorPreference: indoor,
    );

    test('ranked answers reproduce all eight Python reference scores', () {
      final r = assignTheme(
        a(
          themes: ['coast', 'cafe', 'nature'],
          pace: 0,
          crowd: .75,
          novelty: .25,
          indoor: 0,
        ),
      );
      const expected = [
        ('P01', 91.95106972929338),
        ('P08', 58.19438717061496),
        ('P02', 57.02021445376091),
        ('P07', 55.15831326714997),
        ('P03', 40.58330208348563),
        ('P04', 33.75733496507826),
        ('P05', 28.99894907791176),
        ('P06', 28.893500599725396),
      ];
      expect(r.version, themeAssignmentVersion);
      expect(r.status, AssignmentStatus.matched);
      expect(r.coverage, 1);
      _close(r.margin!, 33.75668255867842);
      expect(r.ranked.map((m) => m.id), expected.map((e) => e.$1));
      for (final (i, e) in expected.indexed) {
        _close(r.ranked[i].score, e.$2);
      }
      expect(r.primaryCategory, CourseCat.sea);
      expect(r.secondaryCategory, CourseCat.cafe);
    });

    test('missing vs explicit middle answers; no theme, no category', () {
      final empty = assignTheme(a());
      expect(empty.status, AssignmentStatus.insufficient);
      expect(empty.coverage, 0);
      expect(empty.ranked, isEmpty);
      expect(empty.margin, isNull);
      final themesOnly = assignTheme(a(themes: ['coast']));
      expect(themesOnly.status, AssignmentStatus.insufficient);
      _close(themesOnly.coverage, .6);
      _close(themesOnly.ranked[0].score, 90.32867169124053);
      expect(themesOnly.ranked[0].contributions.keys, ['themes']);
      final scalars = assignTheme(
        a(pace: .5, crowd: .5, novelty: .5, indoor: .5),
      );
      expect(scalars.status, AssignmentStatus.insufficient);
      _close(scalars.coverage, .4);
      expect(scalars.primaryCategory, isNull);
      expect(scalars.ranked[0].id, 'P03');
      _close(scalars.ranked[0].score, 86.875);
      expect(scalars.ranked.sublist(3, 7).map((m) => m.id), [
        'P01',
        'P02',
        'P07',
        'P08',
      ]);
      expect(
        assignTheme(a(themes: ['coast'], indoor: .5)).status,
        AssignmentStatus.insufficient,
      );
      final boundary = assignTheme(a(themes: ['nature'], crowd: 0));
      _close(boundary.coverage, .7);
      expect(boundary.status, AssignmentStatus.matched);
      _close(boundary.ranked[0].score, 82.14930670812893);
    });

    test(
      'mixed and exploratory states; a low top score wins over a small gap',
      () {
        final mixed = assignTheme(
          a(
            themes: ['coast', 'nature', 'outdoor'],
            pace: 1,
            crowd: 0,
            novelty: .5,
            indoor: 0,
          ),
        );
        expect(mixed.status, AssignmentStatus.mixed);
        expect(mixed.ranked.take(2).map((m) => m.id), ['P01', 'P05']);
        _close(mixed.ranked[0].score, 68.23653748636926);
        _close(mixed.margin!, 4.229423484186697);
        final exploratory = assignTheme(
          a(
            themes: ['coast', 'nature', 'local_food'],
            pace: 1,
            crowd: 0,
            novelty: 0,
            indoor: 1,
          ),
        );
        expect(exploratory.status, AssignmentStatus.exploratory);
        _close(exploratory.ranked[0].score, 63.23653748636925);
        final low = assignTheme(
          a(
            themes: ['learning', 'cafe', 'coast'],
            pace: 0,
            crowd: 1,
            novelty: 0,
            indoor: 0,
          ),
        );
        expect(low.ranked[0].score < 65 && low.margin! < 5, isTrue);
        expect(low.status, AssignmentStatus.exploratory);
      },
    );

    test('invalid, duplicate and non-finite input cannot become a match', () {
      for (final bad in [
        a(themes: ['coast', 'coast']),
        a(themes: ['not-a-theme']),
        a(themes: ['coast', 'nature', 'cafe', 'art']),
        a(pace: double.nan),
        a(pace: double.infinity),
        a(pace: -0.1),
        a(pace: 1.1),
      ]) {
        expect(() => assignTheme(bad), throwsArgumentError);
      }
    });

    test('rank edits recompute categories', () {
      final first = assignTheme(
        a(themes: ['coast', 'local_food', 'cafe'], pace: .5),
      );
      final changed = assignTheme(
        a(themes: ['local_food', 'cafe', 'coast'], pace: .5),
      );
      expect(first.primaryCategory, CourseCat.sea);
      expect(changed.primaryCategory, CourseCat.food);
      expect(first.ranked[0].id, isNot(changed.ranked[0].id));
      expect(
        assignTheme(
          a(themes: ['culture', 'neighborhood', 'art']),
        ).secondaryCategory,
        CourseCat.art,
      );
      expect(themeOptions.length, 9);
    });

    test('place candidates use the reviewed map and ordered overrides', () {
      final candidates = [
        place('culture'),
        place('market', name: '제주 시장', cat: CourseCat.food),
        place('street', name: '문화거리'),
        place('cafe-market', name: '시장', cat: CourseCat.cafe),
        place('forest', cat: CourseCat.heal),
        place('walk', cat: CourseCat.hike, kind: '하영올레'),
        place('private', name: '사유거리', auto: false),
        place('no-coordinates', lat: double.nan, name: '거리'),
      ];
      final answers = a(themes: ['neighborhood']);
      expect(rankThemePlaces(answers, candidates).map((p) => p.id), [
        'street',
        'market',
        'forest',
      ]);
      expect(
        rankThemePlaces(
          a(themes: ['neighborhood'], indoor: 1, crowd: 1),
          candidates,
        ).map((p) => p.id),
        rankThemePlaces(answers, candidates).map((p) => p.id),
      );
    });

    test('candidate rank follows theme order and never invents places', () {
      final candidates = [
        place('sea', cat: CourseCat.sea),
        place('food', cat: CourseCat.food),
        place('hike', cat: CourseCat.hike),
        place('stay', cat: CourseCat.stay),
        place('sea', cat: CourseCat.sea),
      ];
      final x = a(themes: ['coast', 'local_food']);
      expect(rankThemePlaces(x, candidates).map((p) => p.id), ['sea', 'food']);
      expect(
        rankThemePlaces(
          a(themes: ['local_food', 'coast']),
          candidates,
        ).map((p) => p.id),
        ['food', 'sea'],
      );
      expect(rankThemePlaces(a(), candidates), isEmpty);
      expect(rankThemePlaces(a(themes: ['outdoor']), candidates), isEmpty);
      expect(rankThemePlaces(x, candidates, 1).length, 1);
      expect(rankThemePlaces(x, candidates, 0), isEmpty);
      for (final limit in [-1, 21]) {
        expect(() => rankThemePlaces(x, candidates, limit), throwsRangeError);
      }
    });
  });

  group('agent place reasons', () {
    test('version and cut', () {
      expect(placeSurveyNoteVersion, 'survey-match-v1');
      expect(themeMatchMin, 0.5);
    });

    test('highest-ranked Q07 theme with weight >= 0.5 is cited', () {
      final notes = placeSurveyNotes(
        [
          place('sea', cat: CourseCat.sea),
          place('heritage'),
          place('art', cat: CourseCat.art),
        ],
        {
          'q07_themes': ['coast', 'culture'],
        },
      );
      expect(
        notes[0].match,
        const SurveyMatch.theme(
          value: 'coast',
          rank: 1,
          label: '바다·해안 풍경',
          weight: .8,
        ),
      );
      expect(
        notes[1].match,
        const SurveyMatch.theme(
          value: 'culture',
          rank: 2,
          label: '역사·생활문화',
          weight: .8,
        ),
      );
      expect(notes[2].match, isNull);
    });

    test('F09 experiences count only while F09 is active', () {
      final cafe = place('cafe', cat: CourseCat.cafe);
      final shown = <String, Object>{
        'q07_themes': ['coast'],
        'q08_items': ['experience'],
        'f09_options': ['cafe'],
      };
      expect(
        placeSurveyNotes([cafe], shown)[0].match,
        const SurveyMatch.experience(value: 'cafe', label: '카페·디저트'),
      );
      expect(
        placeSurveyNotes(
          [cafe],
          {
            ...shown,
            'q08_items': ['none'],
          },
        )[0].match,
        isNull,
      );
      expect(
        placeSurveyNotes(
          [cafe],
          {
            ...shown,
            'q07_themes': ['cafe'],
          },
        )[0].match?.questionId,
        'Q07',
      );
      final notes = placeSurveyNotes(
        [
          place('olle-1', cat: CourseCat.hike, kind: '올레'),
          place('halla', cat: CourseCat.hike, name: '한라산 성판악 탐방로'),
        ],
        {
          'q07_themes': ['art'],
          'q08_items': ['experience'],
          'f09_options': ['olle', 'halla'],
        },
      );
      expect(notes.map((n) => n.match?.value), ['olle', 'halla']);
    });

    test('facts: official designations, positive ranks and the zone', () {
      final note = placeSurveyNotes(
        [place('listed', badges: CourseBadge.values, popRank: 12, zone: 'E')],
        {
          'q07_themes': ['culture'],
        },
      ).single;
      expect(note.badges, [
        CourseBadge.k100,
        CourseBadge.unesco,
        CourseBadge.drama,
      ]);
      expect(note.popRank, 12);
      expect(note.zone, 'E');
      for (final r in [null, 0, -1]) {
        expect(
          placeSurveyNotes([place('r', popRank: r)], {})[0].popRank,
          isNull,
        );
      }
    });

    test('Korean particles follow the final consonant', () {
      expect(withParticle('바다·해안 풍경'), '과');
      expect(withParticle('역사·생활문화'), '와');
      expect(withParticle('카페·디저트'), '와');
      expect(withParticle('체험·배움'), '과');
      expect(withParticle('한라산 탐방'), '과');
      expect(withParticle('Cafe'), '와');
      expect(withParticle(''), '와');
    });

    test('a stored result resolves against today\'s catalogue', () {
      final sea = place('sea', cat: CourseCat.sea),
          food = place('food', cat: CourseCat.food);
      final answers = <String, Object>{
        'q07_themes': ['coast'],
        'q08_items': ['food'],
        'f05_options': ['exclude_restaurants'],
      };
      final r = historyPlaces(
        ['sea', 'removed-place', 'food'],
        [food, sea],
        answers,
      );
      expect(r.places.map((p) => p.id), ['sea']);
      expect([r.missingCount, r.omittedCount], [1, 1]);
      expect(r.notes.map((n) => n.match?.value), ['coast']);
      expect(
        historyPlaces(['food'], [food], {
          ...answers,
          'q08_items': ['none'],
        }).places.map((p) => p.id),
        ['food'],
      );
      final legacy = historyPlaces(['sea', 'food'], [sea, food], null);
      expect(
        [
          legacy.places.length,
          legacy.notes.length,
          legacy.omittedCount,
          legacy.missingCount,
        ],
        [2, 0, 0, 0],
      );
    });
  });
}
