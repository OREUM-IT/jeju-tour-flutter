/// src/shared/theme-assignment.ts — manual preference prototypes P01–P08,
/// not learned clusters, diagnosis or probabilities. Missing answers stay
/// missing. These scores never certify route feasibility.
library;

import 'dart:math' as math;

import '../../../models/course_place.dart';

const themeAssignmentVersion = 'persona-design-v1';

class ThemeOption {
  const ThemeOption(this.id, this.label, this.category);
  final String id;
  final String label;
  final CourseCat category;
}

const themeOptions = [
  ThemeOption('coast', '해안', CourseCat.sea),
  ThemeOption('nature', '숲·자연', CourseCat.heal),
  ThemeOption('local_food', '로컬 음식', CourseCat.food),
  ThemeOption('cafe', '카페', CourseCat.cafe),
  ThemeOption('culture', '역사·문화', CourseCat.herit),
  ThemeOption('art', '예술', CourseCat.art),
  ThemeOption('outdoor', '야외 활동', CourseCat.leisure),
  ThemeOption('learning', '체험·배움', CourseCat.activity),
  // No single app category represents neighborhoods; this opens broader
  // cultural exploration.
  ThemeOption('neighborhood', '동네 산책', CourseCat.herit),
];

final themeIds = [for (final o in themeOptions) o.id];

enum ScalarKey { pace, crowdAvoidance, novelty, indoorPreference }

class ThemeAnswers {
  const ThemeAnswers({
    this.rankedThemes = const [],
    this.pace,
    this.crowdAvoidance,
    this.novelty,
    this.indoorPreference,
  });
  final List<String> rankedThemes;
  final double? pace;
  final double? crowdAvoidance;
  final double? novelty;
  final double? indoorPreference;

  double? operator [](ScalarKey k) => switch (k) {
    ScalarKey.pace => pace,
    ScalarKey.crowdAvoidance => crowdAvoidance,
    ScalarKey.novelty => novelty,
    ScalarKey.indoorPreference => indoorPreference,
  };

  ThemeAnswers copyWith({List<String>? rankedThemes}) => ThemeAnswers(
    rankedThemes: rankedThemes ?? this.rankedThemes,
    pace: pace,
    crowdAvoidance: crowdAvoidance,
    novelty: novelty,
    indoorPreference: indoorPreference,
  );

  @override
  bool operator ==(Object other) =>
      other is ThemeAnswers &&
      other.rankedThemes.join(',') == rankedThemes.join(',') &&
      other.pace == pace &&
      other.crowdAvoidance == crowdAvoidance &&
      other.novelty == novelty &&
      other.indoorPreference == indoorPreference;
  @override
  int get hashCode => Object.hash(
    rankedThemes.join(','),
    pace,
    crowdAvoidance,
    novelty,
    indoorPreference,
  );
}

const _weights = {
  'themes': 0.6,
  ScalarKey.pace: 0.15,
  ScalarKey.crowdAvoidance: 0.1,
  ScalarKey.novelty: 0.1,
  ScalarKey.indoorPreference: 0.05,
};
double _w(Object k) => _weights[k]!;

class _Prototype {
  const _Prototype(
    this.id,
    this.label,
    this.description,
    this.themes,
    this.pace,
    this.crowdAvoidance,
    this.novelty,
    this.indoorPreference,
  );
  final String id;
  final String label;
  final String description;
  final List<double> themes;
  final double pace;
  final double crowdAvoidance;
  final double novelty;
  final double indoorPreference;
  double operator [](ScalarKey k) => switch (k) {
    ScalarKey.pace => pace,
    ScalarKey.crowdAvoidance => crowdAvoidance,
    ScalarKey.novelty => novelty,
    ScalarKey.indoorPreference => indoorPreference,
  };
}

const _prototypes = [
  _Prototype(
    'P01',
    '해안 감상·휴식형',
    '바다 풍경과 느린 휴식, 카페·짧은 산책이 어울려요.',
    [.50, .12, .02, .16, .02, .02, .02, .02, .12],
    .15,
    .75,
    .35,
    .20,
  ),
  _Prototype(
    'P02',
    '숲·산책 회복형',
    '숲과 자연을 감상하고 조용한 산책을 즐기는 여행이 어울려요.',
    [.06, .56, .02, .08, .04, .02, .04, .02, .16],
    .25,
    .90,
    .40,
    .10,
  ),
  _Prototype(
    'P03',
    '로컬 미식·카페형',
    '제주의 음식과 카페에서 새로운 맛을 찾아보세요.',
    [.03, .02, .50, .30, .04, .02, .01, .03, .05],
    .45,
    .30,
    .70,
    .60,
  ),
  _Prototype(
    'P04',
    '문화·예술 몰입형',
    '전시와 역사, 제주의 생활문화를 천천히 살펴보세요.',
    [.02, .02, .08, .08, .35, .35, .01, .05, .04],
    .30,
    .65,
    .65,
    .85,
  ),
  _Prototype(
    'P05',
    '활동·도전형',
    '새로운 야외 활동과 직접 해보는 경험에 관심이 많아요.',
    [.12, .13, .03, .02, .02, .01, .55, .08, .04],
    .95,
    .30,
    .90,
    .05,
  ),
  _Prototype(
    'P06',
    '체험·학습 참여형',
    '직접 참여하는 체험과 제주의 문화를 배우는 여행이 어울려요.',
    [.03, .07, .08, .05, .13, .08, .14, .37, .05],
    .65,
    .40,
    .75,
    .45,
  ),
  _Prototype(
    'P07',
    '조용한 동네 탐색형',
    '동네의 문화와 먹거리, 산책을 함께 즐겨보세요.',
    [.10, .15, .12, .12, .15, .06, .05, .05, .20],
    .40,
    .85,
    .95,
    .25,
  ),
  _Prototype(
    'P08',
    '실내 여유 감상형',
    '카페와 전시를 감상하며 충분히 쉬어가는 여행이 어울려요.',
    [.04, .05, .10, .30, .10, .30, .01, .07, .03],
    .10,
    .65,
    .40,
    .95,
  ),
];

class ThemeMatch {
  const ThemeMatch({
    required this.id,
    required this.label,
    required this.description,
    required this.score,
    required this.contributions,
  });
  final String id;
  final String label;
  final String description;
  final double score;

  /// 'themes' or a [ScalarKey] name → contribution (insertion order).
  final Map<String, double> contributions;
}

enum AssignmentStatus { insufficient, exploratory, mixed, matched }

class ThemeAssignment {
  ThemeAssignment({
    required this.coverage,
    required this.selectedThemes,
    required this.primaryCategory,
    required this.secondaryCategory,
  });
  final String version = themeAssignmentVersion;
  AssignmentStatus status = AssignmentStatus.insufficient;
  final double coverage;
  double? margin;
  List<ThemeMatch> ranked = const [];
  final List<ThemeOption> selectedThemes;
  final CourseCat? primaryCategory;
  final CourseCat? secondaryCategory;
}

void _validate(ThemeAnswers answers) {
  final r = answers.rankedThemes;
  if (r.length > 3 ||
      r.toSet().length != r.length ||
      r.any((id) => !themeIds.contains(id))) {
    throw ArgumentError('Select up to three distinct known themes.');
  }
  for (final k in ScalarKey.values) {
    final v = answers[k];
    if (v != null && (!v.isFinite || v < 0 || v > 1)) {
      throw ArgumentError(
        '${k.name} must be null or a finite number in [0,1].',
      );
    }
  }
}

/// Q07 rank weights 3/2/1; unselected themes are no evidence, not dislikes.
List<double> _themeVector(ThemeAnswers answers) {
  final vector = [
    for (final t in themeOptions)
      () {
        final rank = answers.rankedThemes.indexOf(t.id);
        return rank < 0 ? 0.0 : (3 - rank).toDouble();
      }(),
  ];
  final sum = vector.fold<double>(0, (a, b) => a + b);
  return sum != 0 ? [for (final v in vector) v / sum] : vector;
}

double _cosine(List<double> a, List<double> b) {
  final normA = math.sqrt(a.fold<double>(0, (s, v) => s + v * v));
  final normB = math.sqrt(b.fold<double>(0, (s, v) => s + v * v));
  if (normA == 0 || normB == 0) return 0;
  var sum = 0.0;
  for (var i = 0; i < a.length; i++) {
    sum = sum + a[i] / normA * b[i] / normB;
  }
  return math.max(0, math.min(1, sum));
}

ThemeAssignment assignTheme(ThemeAnswers answers) {
  _validate(answers);
  final themes = _themeVector(answers);
  final hasThemes = answers.rankedThemes.isNotEmpty;
  final observed = ScalarKey.values.where((k) => answers[k] != null).toList();
  var coverage = hasThemes ? _w('themes') : 0.0;
  for (final k in observed) {
    coverage = coverage + _w(k);
  }
  final selected = [
    for (final id in answers.rankedThemes)
      themeOptions.firstWhere((t) => t.id == id),
  ];
  final categories = <CourseCat>{for (final t in selected) t.category}.toList();
  final result = ThemeAssignment(
    coverage: coverage,
    selectedThemes: selected,
    primaryCategory: categories.isNotEmpty ? categories[0] : null,
    secondaryCategory: categories.length > 1 ? categories[1] : null,
  );
  if (coverage == 0) return result;
  final rows = <ThemeMatch>[];
  for (final p in _prototypes) {
    final contributions = <String, double>{};
    if (hasThemes) {
      contributions['themes'] =
          _w('themes') * (1 - _cosine(themes, p.themes)) / coverage;
    }
    for (final k in observed) {
      contributions[k.name] = _w(k) * (answers[k]! - p[k]).abs() / coverage;
    }
    var total = 0.0;
    for (final v in contributions.values) {
      total = total + v;
    }
    rows.add(
      ThemeMatch(
        id: p.id,
        label: p.label,
        description: p.description,
        score: 100 * (1 - total),
        contributions: contributions,
      ),
    );
  }
  rows.sort((a, b) {
    final d = b.score.compareTo(a.score);
    return d != 0 ? d : a.id.compareTo(b.id);
  });
  result.ranked = rows;
  result.margin = rows[0].score - rows[1].score;
  if (!hasThemes || coverage + 1e-10 < 0.7) {
    result.status = AssignmentStatus.insufficient;
  } else if (rows[0].score < 65) {
    result.status = AssignmentStatus.exploratory;
  } else if (result.margin! < 5) {
    result.status = AssignmentStatus.mixed;
  } else {
    result.status = AssignmentStatus.matched;
  }
  return result;
}

typedef ThemeWeights = Map<String, double>;

const Map<CourseCat, ThemeWeights> _categoryWeights = {
  CourseCat.sea: {'coast': .8, 'nature': .2},
  CourseCat.heal: {'nature': .8, 'outdoor': .1, 'neighborhood': .1},
  CourseCat.hike: {'nature': .5, 'outdoor': .5},
  CourseCat.leisure: {'outdoor': .8, 'learning': .2},
  CourseCat.activity: {'learning': .7, 'outdoor': .3},
  CourseCat.herit: {'culture': .8, 'learning': .2},
  CourseCat.art: {'art': .8, 'culture': .2},
  CourseCat.food: {'local_food': .9, 'neighborhood': .1},
  CourseCat.cafe: {'cafe': 1},
  CourseCat.stay: {},
};

class _Override {
  const _Override(this.categories, this.kinds, this.name, this.weights);
  final List<CourseCat> categories;
  final List<String> kinds;
  final String? name;
  final ThemeWeights weights;
}

const _placeOverrides = [
  _Override(
    [CourseCat.food],
    ['재래시장', '농수축산물시장', '종합시장', 'marketplace'],
    r'시장$|오일장|야시장',
    {'local_food': .6, 'neighborhood': .4},
  ),
  _Override([CourseCat.herit, CourseCat.hike], ['하영올레'], r'거리$', {
    'neighborhood': .7,
    'culture': .3,
  }),
  _Override([CourseCat.hike], ['올레'], null, {
    'outdoor': .4,
    'nature': .3,
    'coast': .3,
  }),
  _Override([CourseCat.hike], ['자전거 인증센터'], null, {'outdoor': .7, 'coast': .3}),
  _Override([CourseCat.heal, CourseCat.hike], ['오름'], r'오름$', {
    'nature': .6,
    'outdoor': .4,
  }),
];

/// Design-hypothesis theme weights of one place (a matching override, else
/// its category). They are not facts.
ThemeWeights placeThemeWeights(CoursePlace place) {
  for (final rule in _placeOverrides) {
    if (!rule.categories.contains(place.cat)) continue;
    final kind = place.kind;
    if ((kind != null && rule.kinds.contains(kind)) ||
        (rule.name != null &&
            RegExp(rule.name!).hasMatch(place.nameKo ?? place.name))) {
      return rule.weights;
    }
  }
  return _categoryWeights[place.cat]!;
}

/// Theme-only discovery candidates. Scalar preferences are not place facts;
/// this does not certify opening, weather, access, prices, quietness or a
/// feasible route. Hiking routes need a separate explicit choice.
List<CoursePlace> rankThemePlaces(
  ThemeAnswers answers,
  List<CoursePlace> places, [
  int limit = 4,
]) {
  _validate(answers);
  if (limit < 0 || limit > 20) {
    throw RangeError('Candidate limit must be an integer in [0,20].');
  }
  if (answers.rankedThemes.isEmpty || limit == 0) return [];
  final themes = _themeVector(answers);
  final seen = <String>{};
  final scored = <(CoursePlace, double, int)>[];
  var index = 0;
  for (final place in places) {
    if (!place.auto ||
        place.cat == CourseCat.stay ||
        place.cat == CourseCat.hike ||
        !place.lat.isFinite ||
        !place.lon.isFinite ||
        seen.contains(place.id)) {
      continue;
    }
    seen.add(place.id);
    final w = placeThemeWeights(place);
    final score = _cosine(themes, [for (final t in themeOptions) w[t.id] ?? 0]);
    if (score > 0) scored.add((place, score, index++));
  }
  scored.sort((a, b) {
    final d = b.$2.compareTo(a.$2);
    if (d != 0) return d;
    final ra = a.$1.popRank, rb = b.$1.popRank;
    if (ra != null || rb != null) {
      if (ra == null) return 1;
      if (rb == null) return -1;
      if (ra != rb) return ra.compareTo(rb);
    }
    final i = a.$1.id.compareTo(b.$1.id);
    // JS sort is stable; ids are unique after de-duplication.
    return i != 0 ? i : a.$3.compareTo(b.$3);
  });
  return [for (final s in scored.take(limit)) s.$1];
}
