/// src/shared/agent-place-reasons.ts — survey-match notes shown under AI
/// place candidates, computed from the member's own answers (Q07 themes, F09
/// experiences) and catalogue facts. They are NOT the model's reasons and
/// never certify opening hours, weather, access, facilities or cost.
///
/// Also client/features/home/agent-history-places.ts historyPlaces.
library;

import '../../../models/course_place.dart';
import 'theme_assignment.dart';
import 'trip_questionnaire.dart';

const placeSurveyNoteVersion = 'survey-match-v1';

/// Same cut as the analysis catalogue v2 theme list.
const themeMatchMin = 0.5;
const experienceIds = ['food', 'cafe', 'olle', 'halla', 'leisure'];

/// Official-list designations only (bf/bfj are fuzzy accessibility matches).
const factBadges = [CourseBadge.k100, CourseBadge.unesco, CourseBadge.drama];

/// A Q07 theme or an F09 experience the place fits.
class SurveyMatch {
  const SurveyMatch.theme({
    required this.value,
    required int this.rank,
    required this.label,
    required double this.weight,
  }) : questionId = 'Q07',
       field = 'q07_themes';
  const SurveyMatch.experience({required this.value, required this.label})
    : questionId = 'F09',
      field = 'f09_options',
      rank = null,
      weight = null;

  final String questionId;
  final String field;
  final String value;
  final int? rank;
  final String label;
  final double? weight;

  @override
  bool operator ==(Object other) =>
      other is SurveyMatch &&
      other.questionId == questionId &&
      other.field == field &&
      other.value == value &&
      other.rank == rank &&
      other.label == label &&
      other.weight == weight;
  @override
  int get hashCode => Object.hash(questionId, value, rank, label, weight);
  @override
  String toString() => 'SurveyMatch($questionId:$value)';
}

class PlaceSurveyNote {
  const PlaceSurveyNote({
    required this.placeId,
    required this.match,
    required this.badges,
    required this.popRank,
    required this.zone,
  });
  final String placeId;

  /// Highest-priority answer this place fits, or null.
  final SurveyMatch? match;
  final List<CourseBadge> badges;
  final int? popRank;
  final String zone;
}

Map<String, String> _optionLabels(
  List<Question> questions,
  String questionId,
  String fieldId,
) {
  final options = questions
      .firstWhere((q) => q.id == questionId)
      .fields
      .firstWhere((f) => f.id == fieldId)
      .options;
  if (options == null || options.isEmpty) {
    throw StateError(
      'Questionnaire option labels are missing for $questionId.$fieldId.',
    );
  }
  return {for (final o in options) o.value: o.label};
}

final _themeLabels = _optionLabels(coreQuestions, 'Q07', 'q07_themes');
final _experienceLabels = _optionLabels(
  followupQuestions,
  'F09',
  'f09_options',
);

final _hallaName = RegExp('한라산');
final Map<String, bool Function(CoursePlace)> _experienceFits = {
  'food': (p) => p.cat == CourseCat.food,
  'cafe': (p) => p.cat == CourseCat.cafe,
  'leisure': (p) => p.cat == CourseCat.leisure,
  'olle': (p) => p.cat == CourseCat.hike && p.kind == '올레',
  'halla': (p) => _hallaName.hasMatch(p.nameKo ?? p.name),
};

List<PlaceSurveyNote> placeSurveyNotes(
  List<CoursePlace> places,
  QuestionnaireAnswers answers,
) {
  final ranked = toThemeAnswers(answers).rankedThemes;
  final active = getActiveAnswers(answers);
  final experiences = values(
    active,
    'f09_options',
  ).where(experienceIds.contains).toList();
  return [
    for (final place in places)
      () {
        final weights = placeThemeWeights(place);
        SurveyMatch? match;
        for (final (index, theme) in ranked.indexed) {
          final weight = weights[theme] ?? 0;
          if (weight >= themeMatchMin) {
            match = SurveyMatch.theme(
              value: theme,
              rank: index + 1,
              label: _themeLabels[theme]!,
              weight: weight,
            );
            break;
          }
        }
        if (match == null) {
          for (final e in experiences) {
            if (_experienceFits[e]!(place)) {
              match = SurveyMatch.experience(
                value: e,
                label: _experienceLabels[e]!,
              );
              break;
            }
          }
        }
        final rank = place.popRank;
        return PlaceSurveyNote(
          placeId: place.id,
          match: match,
          badges: [
            for (final b in factBadges)
              if (place.badges.contains(b)) b,
          ],
          popRank: rank != null && rank > 0 ? rank : null,
          zone: place.zone,
        );
      }(),
  ];
}

/// Korean 와/과 for a label: 과 after a final consonant, else 와.
String withParticle(String label) {
  if (label.isEmpty) return '와';
  final last = label.codeUnitAt(label.length - 1);
  return last >= 0xAC00 && last <= 0xD7A3 && (last - 0xAC00) % 28 != 0
      ? '과'
      : '와';
}

class HistoryPlaces {
  const HistoryPlaces({
    required this.places,
    required this.notes,
    required this.missingCount,
    required this.omittedCount,
  });
  final List<CoursePlace> places;
  final List<PlaceSurveyNote> notes;
  final int missingCount;
  final int omittedCount;
}

/// Resolve a stored result against today's catalogue with the answers it was
/// requested with. An id that left the catalogue is counted, not rejected.
HistoryPlaces historyPlaces(
  List<String> placeIds,
  List<CoursePlace> catalog,
  QuestionnaireAnswers? answers,
) {
  final indexed = {for (final p in catalog) p.id: p};
  final found = [
    for (final id in placeIds)
      if (indexed[id] != null) indexed[id]!,
  ];
  final active = answers != null
      ? getActiveAnswers(answers)
      : const <String, Object>{};
  final excludes = values(
    active,
    'f05_options',
  ).contains('exclude_restaurants');
  final places = excludes
      ? found.where((p) => p.cat != CourseCat.food).toList()
      : found;
  return HistoryPlaces(
    places: places,
    notes: answers != null ? placeSurveyNotes(places, answers) : const [],
    missingCount: placeIds.length - found.length,
    omittedCount: found.length - places.length,
  );
}
