import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/agent_place_reasons.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/questionnaire_draft.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/theme_assignment.dart';
import 'package:jeju_tour_flutter/features/questionnaire/logic/trip_questionnaire.dart';
import 'package:jeju_tour_flutter/models/course_place.dart';

/// Golden vectors produced by running the web's src/shared questionnaire,
/// theme-assignment, questionnaire-draft and agent-place-reasons modules in
/// Node 24 over fixed and seeded random answer sets
/// (fixtures/gen-q.mts.txt).
QuestionnaireAnswers _answers(Object? raw) => {
  for (final e in (raw as Map).entries)
    e.key as String: e.value is List
        ? [for (final v in e.value as List) v as String]
        : e.value as String,
};

QuestionnaireContext _ctx(int i) => switch (i) {
  0 => QuestionnaireContext.survey,
  1 => const QuestionnaireContext(
    stage: 'result',
    candidateCount: 4,
    hasPopularity: true,
    similarCandidates: true,
  ),
  _ => const QuestionnaireContext(stage: 'result', candidateCount: 0),
};

Map<String, Object?> _patch(QuestionnaireTripPatch p) => p.toJson();

Object? _qtext(QText m) => m.toJson();

void main() {
  final gold =
      jsonDecode(
            File(
              'test/features/questionnaire/fixtures/gold-questionnaire.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final cases = (gold['cases'] as List).cast<Map<String, dynamic>>();

  test('visible questions, active answers and validation match the web', () {
    expect(cases.length, greaterThan(150));
    for (final c in cases) {
      final a = _answers(c['answers']);
      final visible = c['visible'] as List;
      for (var i = 0; i < visible.length; i++) {
        expect(
          visibleQuestions(a, _ctx(i)).map((q) => q.id).toList(),
          visible[i],
          reason: '$i ${c['answers']}',
        );
      }
      expect(
        getActiveAnswers(a).keys.toList(),
        c['active'],
        reason: '${c['answers']}',
      );
      final issues = c['issues'] as Map<String, dynamic>;
      for (final q in [...visibleQuestions(a), reviewQuestion]) {
        expect(
          validateQuestion(q, a),
          issues[q.id],
          reason: '${q.id} ${c['answers']}',
        );
      }
    }
  });

  test('summary, required conditions, patches and warnings match the web', () {
    for (final c in cases) {
      final a = _answers(c['answers']);
      final s = [
        for (final g in summary(a))
          {
            'id': g.id,
            'items': [
              for (final i in g.items)
                [
                  i.label,
                  i.joiner,
                  [for (final p in i.parts) '${p.app ? 1 : 0}${p.text}'],
                ],
            ],
          },
      ];
      expect(s, c['summary'], reason: '${c['answers']}');
      expect(requiredConditions(a), c['required'], reason: '${c['answers']}');
      expect(
        requiredConditionTexts(a).map(_qtext).toList(),
        c['requiredTexts'],
        reason: '${c['answers']}',
      );
      expect(_patch(toTripPatch(a)), c['patch'], reason: '${c['answers']}');
      expect(
        _patch(toTripPatch(a, wide: 'own')),
        c['patchOwn'],
        reason: '${c['answers']}',
      );
      expect(tripPatchWarnings(a), c['warnings']);
      expect(tripPatchWarnings(a, wide: 'own'), c['warningsOwn']);
      final parsed = parseQuestionnaireAnswers(a);
      expect(parsed?.length, c['parsed'], reason: '${c['answers']}');
      expect([
        for (final cur in const [
          'Q01',
          'Q05',
          'F01',
          'F05',
          'F09',
          'F10',
          'PREF-C01',
          'preferences',
          'review',
          'result',
          'bogus',
          'F07',
        ])
          restoreQuestionnaireStep(cur, a),
      ], c['restore']);
    }
  });

  test('theme answers and assignTheme scores match the web', () {
    for (final c in cases) {
      final a = _answers(c['answers']);
      final t = toThemeAnswers(a);
      final g = c['theme'] as Map<String, dynamic>;
      expect(t.rankedThemes, g['rankedThemes']);
      expect(t.pace, (g['pace'] as num?)?.toDouble());
      expect(t.crowdAvoidance, (g['crowdAvoidance'] as num?)?.toDouble());
      expect(t.novelty, (g['novelty'] as num?)?.toDouble());
      expect(t.indoorPreference, (g['indoorPreference'] as num?)?.toDouble());
      final r = assignTheme(t);
      final ga = c['assignment'] as Map<String, dynamic>;
      expect(r.status.name, ga['status']);
      expect(r.coverage, closeTo((ga['coverage'] as num).toDouble(), 1e-12));
      if (ga['margin'] == null) {
        expect(r.margin, isNull);
      } else {
        expect(r.margin, closeTo((ga['margin'] as num).toDouble(), 1e-9));
      }
      final ranked = ga['ranked'] as List;
      expect(r.ranked.map((m) => m.id).toList(), [
        for (final x in ranked) (x as List)[0],
      ]);
      for (var i = 0; i < ranked.length; i++) {
        expect(
          r.ranked[i].score,
          closeTo(((ranked[i] as List)[1] as num).toDouble(), 1e-9),
        );
      }
      expect(r.primaryCategory?.name, ga['primary']);
      expect(r.secondaryCategory?.name, ga['secondary']);
    }
  });

  test('updateAnswer exclusivity sequences match the web', () {
    for (final u in (gold['updates'] as List).cast<Map<String, dynamic>>()) {
      QuestionnaireAnswers a = {};
      for (final s in (u['steps'] as List).cast<Map<String, dynamic>>()) {
        final v = s['v'];
        a = updateAnswer(
          a,
          u['field'] as String,
          v is List ? [for (final x in v) x as String] : v as String,
        );
        expect(a[u['field']], s['result'], reason: '$u');
      }
    }
  });

  test('place weights, candidate ranking and survey notes match the web', () {
    final places = [
      for (final p in gold['places'] as List)
        CoursePlace.tryParse({
          ...(p as Map<String, dynamic>),
          'lat': p['lat'] ?? double.nan,
        })!,
    ];
    final weights = gold['weights'] as List;
    for (var i = 0; i < places.length; i++) {
      expect(placeThemeWeights(places[i]), weights[i], reason: places[i].id);
    }
    for (final c in (gold['placeCases'] as List).cast<Map<String, dynamic>>()) {
      final a = _answers(c['answers']);
      expect(
        rankThemePlaces(toThemeAnswers(a), places, 6).map((p) => p.id).toList(),
        c['rank'],
        reason: '${c['answers']}',
      );
      final notes = placeSurveyNotes(places, a);
      final gn = (c['notes'] as List).cast<Map<String, dynamic>>();
      for (var i = 0; i < notes.length; i++) {
        final n = notes[i], g = gn[i];
        expect(n.placeId, g['placeId']);
        expect(n.badges.map((b) => b.name).toList(), g['badges']);
        expect(n.popRank, g['popRank']);
        expect(n.zone, g['zone']);
        final m = g['match'] as Map<String, dynamic>?;
        if (m == null) {
          expect(n.match, isNull, reason: '${n.placeId} ${c['answers']}');
        } else {
          expect(n.match?.questionId, m['questionId']);
          expect(n.match?.value, m['value']);
          expect(n.match?.label, m['label']);
          expect(n.match?.rank, m['rank']);
          expect(n.match?.weight, (m['weight'] as num?)?.toDouble());
        }
      }
    }
  });
}
