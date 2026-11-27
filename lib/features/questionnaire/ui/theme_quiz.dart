import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/intents.dart';
import '../../../core/api/api_client.dart' show CancelToken;
import '../../../core/cache/memo_store.dart';
import '../../../data/providers.dart';
import '../../../i18n/locale_controller.dart';
import '../../../i18n/msg.dart';
import '../../../models/categories.dart';
import '../../../models/course_draft.dart';
import '../../../models/course_place.dart';
import '../../../stores/catalogue_merge.dart';
import '../../../theme/tokens.dart';
import '../../../theme/typography.dart';
import '../../../ui/agent_flight_loading.dart';
import '../../../ui/buttons.dart';
import '../../../ui/containers.dart';
import '../data/agent_recommendation.dart';
import '../data/questionnaire_storage.dart';
import '../data/transport.dart';
import '../logic/agent_place_reasons.dart';
import '../logic/theme_assignment.dart';
import '../logic/trip_questionnaire.dart';
import 'agent_history_panel.dart';
import 'agent_result_summary.dart';
import 'parts.dart';
import 'persona_radar.dart';
import 'questionnaire_fields.dart';
import 'saved_controls.dart';

const _prefs = 'preferences';
const _review = 'review';
const _result = 'result';
final _coreIds = {for (final q in coreQuestions) q.id};
final _prefIds = {for (final q in preferenceQuestions) q.id};
const _receipts = {
  'saved': '이 결과를 내 계정의 AI 추천 기록에 저장했어요. 위의 내 AI 추천 기록에서 다시 볼 수 있어요.',
  'failed': '이 결과는 계정 기록에 저장하지 못했어요. 창을 닫으면 다시 볼 수 없으니 필요하면 지금 확인해 주세요.',
  'unconfirmed': '계정 기록 저장 여부를 확인하지 못했어요. 위의 내 AI 추천 기록을 다시 불러와 확인해 주세요.',
};

/// The AI client for the quiz (tests override it with an immediate pause).
final agentClientProvider = Provider<AgentClient>(
  (ref) => AgentClient(
    ref.read(questionnaireMemberProvider),
    ref.read(questionnaireTransportProvider),
  ),
);

/// The course places the quiz ranks (tests override it).
final questionnairePlacesProvider = Provider<MemoStore<CoursePlaces>>(
  (ref) => ref.watch(placesRepositoryProvider).store,
);

/// ThemeQuiz canAddAgent — 'AI 후보 코스에 담기' only when the result is a
/// plain recommendation of known places with no exclusion, the catalogue is
/// loaded, no hard condition is pending, nothing is unsupported or flagged
/// for confirmation, and every supported requirement has a 'pass' claim for
/// every place.
bool canAddAgent({
  required AgentAnswer response,
  required AgentMetadata metadata,
  required List<CoursePlace> places,
  required int omittedCount,
  required bool placesReady,
  required int pendingCount,
}) =>
    response.action == 'recommend' &&
    places.isNotEmpty &&
    omittedCount == 0 &&
    placesReady &&
    pendingCount == 0 &&
    metadata.unsupportedConditions.isEmpty &&
    !response.confirmationNotice &&
    response.requirementClaims.every((c) => c.verdict == 'pass') &&
    places.every(
      (p) => metadata.supportedRequirements.every(
        (req) => response.requirementClaims.any(
          (c) =>
              c.placeId == p.id &&
              c.requirement == req.type &&
              c.verdict == 'pass',
        ),
      ),
    );

enum _Availability { loading, enabled, unavailable }

class _AgentResult {
  const _AgentResult(this.owner, this.data, this.places, this.omittedCount);
  final String owner;
  final AgentRecommendation data;
  final List<CoursePlace> places;
  final int omittedCount;
}

class _Flight {
  _Flight(this.owner, this.operationId);
  final String owner;
  final String operationId;
  final cancel = CancelToken();
}

/// The current course draft as a patch target (store.patch merge).
CourseDraft applyTripPatch(CourseDraft d, QuestionnaireTripPatch p) =>
    d.copyWith(
      startDate: p.startDate ?? d.startDate,
      endDate: p.endDate ?? d.endDate,
      local: p.local == null ? null : LocalMode.values.byName(p.local!),
    );

/// ThemeQuiz.tsx — 나의 제주 여행 테마. Document-based questionnaire with
/// explicit guest-device or member-account saving, local theme result,
/// persona radar, local candidates and AI place candidates.
///
/// Answers live in this widget: closing the modal disposes it, which resets
/// them and aborts any AI request.
class ThemeQuiz extends ConsumerStatefulWidget {
  const ThemeQuiz({super.key, this.onClose, this.isWeb, this.clock});

  /// Closes the surrounding modal (default: pop the route).
  final VoidCallback? onClose;

  /// Test hook for the native Origin gate (defaults to kIsWeb).
  final bool? isWeb;

  /// Test hook for the Retry-After countdown.
  final DateTime Function()? clock;

  @override
  ConsumerState<ThemeQuiz> createState() => _ThemeQuizState();
}

class _ThemeQuizState extends ConsumerState<ThemeQuiz> {
  QuestionnaireAnswers _answers = createAnswers();
  String _current = 'Q01';
  bool _editing = false;
  bool _reviewed = false;
  List<QText> _errors = const [];
  Set<String> _excluded = {};
  final _heading = GlobalKey();

  _Availability _availability = _Availability.loading;
  CancelToken? _availabilityCheck;
  bool _agentBusy = false;
  AgentProgress? _agentProgress;
  ({DateTime until, bool ready})? _agentWait;
  String? _agentError;
  _AgentResult? _agentResult;
  _Flight? _flight;

  late final MemberAccess _member = ref.read(questionnaireMemberProvider);
  String? _owner;
  bool _authLoading = false;
  bool _ownerKnown = false;

  late final MemoStore<CoursePlaces> _placesStore = ref.read(
    questionnairePlacesProvider,
  );

  @override
  void initState() {
    super.initState();
    _owner = _member.owner;
    _authLoading = _member.loading;
    _ownerKnown = !_authLoading;
    _member.addListener(_onAuth);
    _placesStore.addListener(_onPlaces);
    _placesStore.load();
    _checkAvailability();
  }

  @override
  void dispose() {
    _member.removeListener(_onAuth);
    _placesStore.removeListener(_onPlaces);
    _availabilityCheck?.cancel();
    _flight?.cancel.cancel();
    _flight = null;
    super.dispose();
  }

  DateTime _now() => (widget.clock ?? DateTime.now)();

  void _onPlaces() {
    if (mounted) setState(() {});
  }

  void _onAuth() {
    if (!mounted) return;
    final owner = _member.owner, loading = _member.loading;
    final changed = owner != _owner;
    setState(() {
      if (changed) {
        // An account switch aborts in-flight jobs and clears results.
        _flight?.cancel.cancel();
        _flight = null;
        _agentResult = null;
        _agentError = null;
        _agentBusy = false;
        _agentProgress = null;
        _agentWait = null;
      }
      _owner = owner;
      _authLoading = loading;
    });
    if (loading) return;
    if (_ownerKnown && changed) {
      _reset();
      ref.read(questionnaireSessionProvider).clear();
    }
    _ownerKnown = true;
  }

  void _checkAvailability() {
    _availabilityCheck?.cancel();
    final cancel = _availabilityCheck = CancelToken();
    setState(() => _availability = _Availability.loading);
    ref.read(agentClientProvider).available(cancel, web: widget.isWeb).then((
      enabled,
    ) {
      if (!mounted || cancel.isCancelled) return;
      setState(
        () => _availability = enabled
            ? _Availability.enabled
            : _Availability.unavailable,
      );
    });
  }

  // ── places ──────────────────────────────────────────────────────────

  List<CoursePlace> get _places {
    final data = _placesStore.value.data;
    if (data == null) return const [];
    final imported = ref.read(hubPlacesStoreProvider).value;
    return withImportedPlaces(data.places, data.byCat, imported).places;
  }

  bool get _placesLoading {
    final s = _placesStore.value;
    return s.data == null && (s.loading || s.error == null);
  }

  Object? get _placesError {
    final s = _placesStore.value;
    return s.data == null ? s.error : null;
  }

  void _reloadPlaces() => _placesStore.load(force: true);

  // ── state helpers ───────────────────────────────────────────────────

  void _invalidateAgent() {
    _flight?.cancel.cancel();
    _flight = null;
    _agentBusy = false;
    _agentProgress = null;
    _agentResult = null;
    _agentError = null;
  }

  void _reset() {
    setState(() {
      _invalidateAgent();
      _answers = createAnswers();
      _excluded = {};
      _current = 'Q01';
      _editing = false;
      _reviewed = false;
      _errors = const [];
    });
  }

  void _close() {
    _reset();
    (widget.onClose ?? () => Navigator.of(context).maybePop())();
  }

  void _focusHeading() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _heading.currentContext;
      if (c != null && c.mounted) {
        Scrollable.ensureVisible(
          c,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
      }
    });
  }

  void _go(String step) {
    _current = step;
    _focusHeading();
  }

  void _restoreAnswers(QuestionnaireDraft saved) {
    if (_authLoading || _member.owner != _owner) return;
    ref.read(questionnaireSessionProvider).clear();
    setState(() {
      _invalidateAgent();
      _answers = saved.answers;
      _go(saved.current);
      _reviewed = false;
      _editing = false;
      _excluded = {};
      _errors = const [];
    });
  }

  // ── derived ─────────────────────────────────────────────────────────

  List<Question> get _questions => visibleQuestions(_answers);
  List<String> get _steps => [
    ...coreQuestions.map((q) => q.id),
    _prefs,
    ..._questions
        .where((q) => !_coreIds.contains(q.id) && !_prefIds.contains(q.id))
        .map((q) => q.id),
  ];

  QuestionnaireContext _resultContext(List<CoursePlace> base) =>
      QuestionnaireContext(
        stage: 'result',
        candidateCount: !_placesLoading && _placesError == null
            ? base.length
            : null,
        hasPopularity: base.length > 1 && base.every((p) => p.popRank != null),
        similarCandidates:
            base.length > 1 &&
            base.every((p) => p.cat == base[0].cat) &&
            const [
              CourseCat.sea,
              CourseCat.cafe,
              CourseCat.art,
              CourseCat.leisure,
              CourseCat.activity,
            ].contains(base[0].cat),
      );

  bool get _excludesRestaurants => values(
    getActiveAnswers(_answers),
    'f05_options',
  ).contains('exclude_restaurants');

  List<CoursePlace> _baseCandidates(ThemeAnswers theme) => rankThemePlaces(
    theme,
    _excludesRestaurants
        ? _places.where((p) => p.cat != CourseCat.food).toList()
        : _places,
    4,
  );

  List<CoursePlace> _candidates(
    List<CoursePlace> base,
    QuestionnaireContext ctx,
  ) {
    if (ctx.hasPopularity != true || ctx.similarCandidates != true) return base;
    final pop = _answers['f07_popularity'];
    if (pop == 'mixed') {
      final by = [...base]..sort((a, b) => a.popRank!.compareTo(b.popRank!));
      final mixed = <CoursePlace>[];
      while (by.isNotEmpty) {
        mixed.add(by.removeAt(0));
        if (by.isNotEmpty) mixed.add(by.removeLast());
      }
      return mixed;
    }
    if (pop != 'known' && pop != 'less_known') return base;
    final dir = pop == 'less_known' ? -1 : 1;
    return [...base]..sort((a, b) => dir * a.popRank!.compareTo(b.popRank!));
  }

  void _saveAnswers(QuestionnaireContext ctx) => ref
      .read(questionnaireSessionProvider)
      .remember(
        Map<String, dynamic>.from(getActiveAnswers(_answers, ctx)),
        Map<String, dynamic>.from(ctx.toJson()),
      );

  // ── actions ─────────────────────────────────────────────────────────

  void _change(String field, Object value, QuestionnaireContext ctx) {
    setState(() {
      _invalidateAgent();
      final next = updateAnswer(_answers, field, value);
      _answers = next;
      _reviewed = false;
      _errors = const [];
      if (_current == _result) {
        ref
            .read(questionnaireSessionProvider)
            .remember(
              Map<String, dynamic>.from(getActiveAnswers(next, ctx)),
              Map<String, dynamic>.from(ctx.toJson()),
            );
      }
    });
  }

  void _edit(String id) => setState(() {
    _invalidateAgent();
    _go(_prefIds.contains(id) ? _prefs : id);
    _editing = true;
    _reviewed = false;
    _errors = const [];
  });

  void _advance() {
    final steps = _steps, step = steps.indexOf(_current);
    final question = _questions.where((q) => q.id == _current).firstOrNull;
    final current = _current == _prefs
        ? preferenceQuestions
        : question != null
        ? [question]
        : const <Question>[];
    final issues = [for (final q in current) ...questionIssues(q, _answers)];
    setState(() {
      if (issues.isNotEmpty) {
        _errors = issues;
        return;
      }
      _errors = const [];
      _go(
        _editing
            ? _review
            : step + 1 < steps.length
            ? steps[step + 1]
            : _review,
      );
      _editing = false;
    });
  }

  void _skipPreferences() {
    final steps = _steps, step = steps.indexOf(_current);
    setState(() {
      final next = {..._answers};
      for (final q in preferenceQuestions) {
        for (final f in q.fields) {
          next.remove(f.id);
        }
      }
      _answers = next;
      _go(
        _editing
            ? _review
            : step + 1 < steps.length
            ? steps[step + 1]
            : _review,
      );
      _editing = false;
      _reviewed = false;
      _errors = const [];
    });
  }

  void _back() {
    final steps = _steps, step = steps.indexOf(_current);
    setState(() {
      _errors = const [];
      _go(_editing ? _review : steps[step - 1 < 0 ? 0 : step - 1]);
      _editing = false;
    });
  }

  void _confirm(QuestionnaireContext ctx, List<QText> allErrors) {
    if (allErrors.isNotEmpty || !_reviewed) return;
    _saveAnswers(ctx);
    setState(() {
      _excluded = {};
      _errors = const [];
      _go(_result);
    });
  }

  void _openPlaces(CourseCat? category, QuestionnaireContext ctx) {
    final intents = ref.read(appIntentsProvider);
    _saveAnswers(ctx);
    _close();
    if (category == null) {
      intents.openPlaces(allCats: true);
    } else {
      intents.openPlaces(cat: category);
    }
  }

  void _loadCourse(List<String> ids, QuestionnaireContext ctx) {
    final intents = ref.read(appIntentsProvider);
    final wide = ref.read(courseDraftProvider).draft.wide.name;
    final patch = toTripPatch(_answers, wide: wide);
    _saveAnswers(ctx);
    _close();
    intents.loadCourse(ids, (d) => applyTripPatch(d, patch));
  }

  Future<void> _submitAgent(QuestionnaireContext ctx) async {
    final owner = _owner;
    final wait = _agentWait;
    final places = _places;
    if (_flight != null ||
        (wait != null && _now().isBefore(wait.until)) ||
        owner == null ||
        _authLoading ||
        _availability != _Availability.enabled ||
        _placesLoading ||
        _placesError != null ||
        places.isEmpty) {
      return;
    }
    final flight = _Flight(owner, const Uuid().v4());
    _flight = flight;
    setState(() {
      _agentBusy = true;
      _agentProgress = null;
      _agentResult = null;
      _agentError = null;
      _agentWait = null;
    });
    final limit = Timer(AgentClient.clientWindow, flight.cancel.cancel);
    final excludes = _excludesRestaurants;
    bool current() =>
        mounted && identical(_flight, flight) && _member.owner == owner;
    try {
      final data = await ref
          .read(agentClientProvider)
          .request(
            answers: getActiveAnswers(_answers, ctx),
            operationId: flight.operationId,
            userId: owner,
            cancel: flight.cancel,
            onProgress: (p) {
              if (current()) setState(() => _agentProgress = p);
            },
          );
      // Resolve every id before the restaurant exclusion; unknown ids
      // still reject the whole response.
      final resolved = resolveAgentPlaces(data, places);
      final shown = excludes
          ? resolved.where((p) => p.cat != CourseCat.food).toList()
          : resolved;
      final omitted = resolved.length - shown.length;
      if (current()) {
        setState(() {
          if (omitted > 0 && shown.isEmpty) {
            _agentError =
                '음식점을 제외하고 표시할 후보가 없어요. 음식점 제외 조건은 유지했어요. 다른 관심 테마를 골라 다시 요청할 수 있어요.';
          } else {
            _agentResult = _AgentResult(owner, data, shown, omitted);
          }
        });
      }
    } catch (e) {
      if (current()) {
        setState(() {
          if (e is AgentRequestError && e.code == 'AGENT_BUSY') {
            _agentWait = (
              until: _now().add(Duration(seconds: e.retryAfterSeconds ?? 15)),
              ready: false,
            );
          } else {
            _agentError = e is AgentRequestError
                ? e.message
                : 'AI 결과를 확인하지 못했어요. 자동으로 다시 요청하지 않았어요.';
            if (e is AgentRequestError && e.code == 'AGENT_UNAVAILABLE') {
              _availability = _Availability.unavailable;
            }
          }
        });
      }
    } finally {
      limit.cancel();
      if (identical(_flight, flight)) {
        _flight = null;
        if (mounted) {
          setState(() {
            _agentBusy = false;
            _agentProgress = null;
          });
        }
      }
    }
  }

  bool _canAddAgent(_AgentResult? r, List<QText> pending) =>
      r != null &&
      canAddAgent(
        response: r.data.response,
        metadata: r.data.metadata,
        places: r.places,
        omittedCount: r.omittedCount,
        placesReady: !_placesLoading && _placesError == null,
        pendingCount: pending.length,
      );

  // ── build ───────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final t = context.t;
    final tr = context.translator.call;
    ref.watch(hubPlacesStoreProvider);
    final draft = ref.watch(courseDraftProvider).draft;
    final owner = _owner;
    final questions = _questions;
    final steps = _steps;
    final step = steps.indexOf(_current);
    final question = questions.where((q) => q.id == _current).firstOrNull;
    final isQuestion = step >= 0;
    final theme = toThemeAnswers(_answers);
    final result = assignTheme(theme);
    final places = _places;
    final excludes = _excludesRestaurants;
    final permitted = result.selectedThemes
        .where((s) => !excludes || s.category != CourseCat.food)
        .firstOrNull
        ?.category;
    final base = _baseCandidates(theme);
    final ctx = _resultContext(base);
    final pending = requiredConditionTexts(_answers);
    final warnings = tripPatchWarnings(_answers, wide: draft.wide.name);
    final allErrors = [
      for (final q in questions) ...questionIssues(q, _answers),
    ];
    final displayed = result.status == AssignmentStatus.matched
        ? result.ranked.take(1).toList()
        : result.status == AssignmentStatus.mixed
        ? result.ranked.take(2).toList()
        : const <ThemeMatch>[];
    final themeSummary = theme.rankedThemes
        .map((id) => t(themeOptions.firstWhere((o) => o.id == id).label))
        .join(' → ');
    final candidates = _candidates(base, ctx);
    final selected = candidates
        .where((p) => !_excluded.contains(p.id))
        .toList();
    final responseSummary = summary(
      _answers,
      _current == _result ? ctx : QuestionnaireContext.survey,
    );
    final resultQs = visibleQuestions(
      _answers,
      ctx,
    ).where((q) => q.id == 'F07' || q.id == 'F08').toList();
    final visibleAgent = _agentResult?.owner == owner ? _agentResult : null;
    final agentNotes = visibleAgent == null
        ? const <PlaceSurveyNote>[]
        : placeSurveyNotes(visibleAgent.places, _answers);
    final canAdd = _canAddAgent(visibleAgent, pending);
    void change(String f, Object v) => _change(f, v, ctx);

    final title = _current == _review
        ? '추천 전 내 응답 확인'
        : _current == _result
        ? '이번 여행에 어울리는 테마'
        : _current == _prefs
        ? '조금 더 알려주셔도 좋아요'
        : question?.title ?? '여행 조건 확인';

    final children = <Widget>[
      SavedQuestionnaireControls(
        owner: owner,
        authLoading: _authLoading,
        answers: _answers,
        current: _current,
        busy: _agentBusy,
        onRestore: _restoreAnswers,
      ),
      if (owner != null && !_authLoading)
        AgentHistoryPanel(
          key: ValueKey('history-$owner'),
          owner: owner,
          collapsible: true,
          places: places,
          placesLoading: _placesLoading,
          placesError: _placesError,
          refreshKey: visibleAgent?.data.history?.status == 'saved'
              ? visibleAgent!.data.history!.id
              : null,
          restoreDisabled: _agentBusy,
          onRestore: (saved) {
            if (_agentBusy || _authLoading || _member.owner != owner) {
              return false;
            }
            _restoreAnswers(
              QuestionnaireDraft(
                answers: saved,
                current: _review,
                savedAt: DateTime.now().millisecondsSinceEpoch,
              ),
            );
            return true;
          },
        ),
      if (isQuestion) ...[
        Text(
          '${_current == _prefs
              ? t('선택 선호 3문항')
              : _coreIds.contains(_current)
              ? t('핵심 질문 {a} / {b}', {'a': step + 1, 'b': coreQuestions.length})
              : t('해당하는 추가 질문')} ${question != null ? '· ${question.id}' : ''}',
          style: UiText.meta(k),
        ),
        const SizedBox(height: 8),
        Semantics(
          label: t('여행 설문 진행'),
          value: '${step + 1} / ${steps.length}',
          child: ProgressBar((step + 1) / steps.length),
        ),
      ],
      Padding(
        key: _heading,
        padding: const EdgeInsets.only(top: 20),
        child: Semantics(
          header: true,
          child: Text(
            t(title),
            key: const ValueKey('theme-question-title'),
            style: OreumType.headline
                .weight(FontWeight.w700)
                .copyWith(color: k.fg, letterSpacing: -0.025 * 19),
          ),
        ),
      ),
      if (_current == 'Q01')
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: k.fillWeak,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t(
                  '핵심 10문항 뒤에 선택 선호 3문항과 해당하는 추가 질문만 보여드려요. 모르는 항목은 아직 모름으로 답해도 괜찮아요.',
                ),
                style: QText2.caption(k),
              ),
              const SizedBox(height: 8),
              Text(
                t(
                  owner != null
                      ? '계정에 저장을 누르면 다른 기기에서도 설문을 불러올 수 있어요. AI 후보 확인을 요청하면 입력한 여행 조건을 전송해요. 이름·연락처·생년월일은 필요하지 않아요.'
                      : '이 기기에 저장을 누르면 새로고침 후에도 답변을 불러올 수 있어요. AI 후보 확인을 요청하면 입력한 여행 조건을 전송해요. 이름·연락처·생년월일은 필요하지 않아요.',
                ),
                style: QText2.caption(k),
              ),
            ],
          ),
        ),
      if (isQuestion) ..._questionStep(k, t, tr, question, step, steps, change),
      if (_current == _review)
        ..._reviewStep(
          k,
          t,
          tr,
          questions,
          responseSummary,
          allErrors,
          ctx,
          change,
        ),
      if (_current == _result)
        ..._resultStep(
          k: k,
          t: t,
          tr: tr,
          result: result,
          displayed: displayed,
          themeSummary: themeSummary,
          pending: pending,
          warnings: warnings,
          owner: owner,
          places: places,
          visibleAgent: visibleAgent,
          agentNotes: agentNotes,
          canAdd: canAdd,
          responseSummary: responseSummary,
          candidates: candidates,
          selected: selected,
          permitted: permitted,
          excludes: excludes,
          resultQs: resultQs,
          ctx: ctx,
          change: change,
        ),
    ];
    return Column(
      key: const ValueKey('theme-quiz'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  Widget _errorBox(
    OreumTokens k,
    Translate tr,
    List<QText> errors, {
    String? title,
  }) => Semantics(
    liveRegion: true,
    container: true,
    child: Container(
      key: const ValueKey('question-errors'),
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: k.dangerWeak,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(
              title,
              style: QText2.label(k, w: FontWeight.w600, c: k.danger),
            ),
            const SizedBox(height: 8),
          ],
          Bullets(
            [for (final e in errors) translateQText(tr, e)],
            style: QText2.label(k, c: k.danger),
            gap: 4,
          ),
        ],
      ),
    ),
  );

  List<Widget> _questionStep(
    OreumTokens k,
    String Function(String, [Map<String, Object?>?]) t,
    Translate tr,
    Question? question,
    int step,
    List<String> steps,
    void Function(String, Object) change,
  ) => [
    const SizedBox(height: 16),
    if (_current == _prefs) ...[
      Text(
        t('아래 세 문항은 선택 사항이에요. 선호 없음과 아직 모름을 구분해서 고를 수 있어요.'),
        style: QText2.label(k, c: k.fgMuted),
      ),
      const SizedBox(height: 20),
      OreumButton(
        block: true,
        variant: ButtonVariant.secondary,
        onPressed: _skipPreferences,
        child: Text(t('선택 문항 건너뛰기')),
      ),
      for (final q in preferenceQuestions)
        Container(
          margin: const EdgeInsets.only(top: 20),
          padding: const EdgeInsets.only(top: 20),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: k.line)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t(q.title), style: QText2.body(k, w: FontWeight.w600)),
              const SizedBox(height: 12),
              QuestionnaireFields(
                question: q,
                answers: _answers,
                onChange: change,
              ),
            ],
          ),
        ),
    ] else if (question != null) ...[
      if (question.description != null) ...[
        Text(t(question.description!), style: QText2.label(k, c: k.fgMuted)),
        const SizedBox(height: 20),
      ],
      QuestionnaireFields(
        question: question,
        answers: _answers,
        onChange: change,
      ),
    ],
    if (_errors.isNotEmpty) _errorBox(k, tr, _errors),
    const SizedBox(height: 24),
    Row(
      children: [
        OreumButton(
          variant: ButtonVariant.ghost,
          onPressed: step == 0 && !_editing ? null : _back,
          child: Text(t('이전')),
        ),
        const Spacer(),
        Flexible(
          flex: 4,
          child: OreumButton(
            key: const ValueKey('quiz-next'),
            size: ButtonSize.lg,
            onPressed: _advance,
            trailingIcon: 'chevron-right',
            child: Text(
              t(
                _editing
                    ? '수정 완료'
                    : step == steps.length - 1
                    ? '응답 확인하기'
                    : '다음',
              ),
            ),
          ),
        ),
      ],
    ),
  ];

  List<Widget> _reviewStep(
    OreumTokens k,
    String Function(String, [Map<String, Object?>?]) t,
    Translate tr,
    List<Question> questions,
    List<QuestionSummary> responseSummary,
    List<QText> allErrors,
    QuestionnaireContext ctx,
    void Function(String, Object) change,
  ) => [
    const SizedBox(height: 8),
    Text(
      t('이번 여행의 조건과 취향을 확인해 주세요. 필요한 항목만 수정할 수 있어요.'),
      style: QText2.label(k, c: k.fgMuted),
    ),
    for (final q in questions)
      () {
        final g =
            responseSummary.where((s) => s.id == q.id).firstOrNull ??
            QuestionSummary(q.id, q.title, const []);
        return Container(
          key: ValueKey('review-${g.id}'),
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(16),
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
                  Expanded(
                    child: Text(
                      '${g.id} · ${t(g.title)}',
                      style: QText2.label(k, w: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OreumButton(
                    size: ButtonSize.sm,
                    variant: ButtonVariant.ghost,
                    semanticLabel: t('{id} 응답 수정', {'id': g.id}),
                    onPressed: () => _edit(g.id),
                    child: Text(t('수정')),
                  ),
                ],
              ),
              if (g.items.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    t('아직 답하지 않았어요.'),
                    style: QText2.caption(k, c: k.fgSubtle),
                  ),
                )
              else
                for (final item in g.items) _summaryItem(k, t, tr, item),
            ],
          ),
        );
      }(),
    const SizedBox(height: 20),
    QuestionnaireFields(
      question: reviewQuestion,
      answers: _answers,
      onChange: change,
    ),
    if (allErrors.isNotEmpty)
      _errorBox(k, tr, allErrors, title: t('확인이 필요한 응답이 있어요.')),
    const SizedBox(height: 20),
    CheckLine(
      key: const ValueKey('quiz-reviewed'),
      value: _reviewed,
      background: k.fill,
      onChanged: (v) => setState(() => _reviewed = v),
      child: Text(
        t('위 응답을 검토했습니다.'),
        style: QText2.label(k, w: FontWeight.w600),
      ),
    ),
    const SizedBox(height: 8),
    Text(
      t('응답 확인용 체크이며 개인정보 수집·이용 동의가 아닙니다.'),
      style: QText2.caption(k, c: k.fgSubtle),
    ),
    const SizedBox(height: 20),
    OreumButton(
      key: const ValueKey('quiz-confirm'),
      size: ButtonSize.lg,
      block: true,
      onPressed: !_reviewed || allErrors.isNotEmpty
          ? null
          : () => _confirm(ctx, allErrors),
      child: Text(t('내 테마 확인하기')),
    ),
  ];

  Widget _summaryItem(
    OreumTokens k,
    String Function(String, [Map<String, Object?>?]) t,
    Translate tr,
    SummaryItem item, {
    bool compact = false,
  }) => Padding(
    padding: EdgeInsets.only(top: compact ? 12 : 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t(item.label), style: QText2.caption(k, c: k.fgSubtle)),
        const SizedBox(height: 2),
        // Free text never enters the translation engine.
        Text(summaryValue(tr, item), style: QText2.label(k)),
      ],
    ),
  );

  List<Widget> _resultStep({
    required OreumTokens k,
    required String Function(String, [Map<String, Object?>?]) t,
    required Translate tr,
    required ThemeAssignment result,
    required List<ThemeMatch> displayed,
    required String themeSummary,
    required List<QText> pending,
    required List<String> warnings,
    required String? owner,
    required List<CoursePlace> places,
    required _AgentResult? visibleAgent,
    required List<PlaceSurveyNote> agentNotes,
    required bool canAdd,
    required List<QuestionSummary> responseSummary,
    required List<CoursePlace> candidates,
    required List<CoursePlace> selected,
    required CourseCat? permitted,
    required bool excludes,
    required List<Question> resultQs,
    required QuestionnaireContext ctx,
    required void Function(String, Object) change,
  }) {
    final placesLoading = _placesLoading, placesError = _placesError;
    final wait = _agentWait;
    final agentDisabled =
        _agentBusy ||
        (wait != null && !wait.ready) ||
        _authLoading ||
        owner == null ||
        _availability != _Availability.enabled ||
        placesLoading ||
        placesError != null ||
        places.isEmpty;
    return [
      const SizedBox(height: 8),
      Text(
        t('아래 여행 테마는 설문 답변으로 계산한 로컬 결과예요.'),
        style: QText2.caption(k, c: k.fgSubtle),
      ),
      if (displayed.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          t(
            result.status == AssignmentStatus.mixed
                ? '두 가지 여행 취향이 비슷하게 어울려요.'
                : '선택한 답변에서 이런 여행 취향을 찾았어요.',
          ),
          style: QText2.label(k, c: k.fgMuted),
        ),
        for (final m in displayed)
          Container(
            key: ValueKey('theme-match-${m.id}'),
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: k.primaryWeak,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Kicker(t('추천 여행 테마')),
                const SizedBox(height: 8),
                Text(
                  t(m.label),
                  style: OreumType.headline
                      .weight(FontWeight.w700)
                      .copyWith(color: k.primaryStrong),
                ),
                const SizedBox(height: 8),
                Text(t(m.description), style: QText2.label(k)),
              ],
            ),
          ),
      ] else
        Container(
          margin: const EdgeInsets.only(top: 16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: k.fill,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t(
                  result.status == AssignmentStatus.insufficient
                      ? '테마를 정하기에는 답변이 조금 더 필요해요.'
                      : '한 가지 유형보다 선택한 관심사로 여행을 찾아볼게요.',
                ),
                style: QText2.body(k, w: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                t('응답을 더 골라 보거나, 관심 테마의 장소부터 둘러보세요.'),
                style: QText2.label(k, c: k.fgMuted),
              ),
            ],
          ),
        ),
      PersonaRadar(assignment: result),
      if (themeSummary.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text.rich(
            TextSpan(
              text: '${t('내가 고른 관심사')}: ',
              style: QText2.label(k, c: k.fgMuted),
              children: [
                TextSpan(
                  text: themeSummary,
                  style: QText2.label(k, w: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      if (pending.isNotEmpty)
        Container(
          key: const ValueKey('theme-required'),
          margin: const EdgeInsets.only(top: 20),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: k.warning),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('필수 조건 확인 필요'),
                style: QText2.body(k, w: FontWeight.w700, c: k.warning),
              ),
              const SizedBox(height: 8),
              Text(
                t(
                  '아래 조건은 장소별 확인이 필요해요. 확인 전에는 후보를 조건에 맞는 코스로 자동 추가하지 않아요. 조건을 유지한 채 장소를 직접 살펴볼 수 있어요.',
                ),
                style: QText2.label(k, c: k.fgMuted),
              ),
              const SizedBox(height: 12),
              Bullets([
                for (final p in pending) translateQText(tr, p),
              ], style: QText2.label(k)),
            ],
          ),
        ),
      if (warnings.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Bullets([
            for (final w in warnings) t(w),
          ], style: QText2.caption(k)),
        ),
      // AI 장소 후보 확인
      Container(
        key: const ValueKey('agent-section'),
        margin: const EdgeInsets.only(top: 24),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: k.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t('AI 장소 후보 확인'), style: QText2.body(k, w: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(
              t('입력한 여행 조건을 AI에 전송해 후보를 확인합니다. 확인이 필요한 조건은 그대로 안내해요.'),
              style: QText2.caption(k),
            ),
            if (owner != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  t(
                    '받은 AI 결과와 요청에 쓴 설문 답변은 내 계정의 AI 추천 기록에 자동으로 저장돼요. 최근 20개까지 보관하고 하나씩 삭제할 수 있어요.',
                  ),
                  style: QText2.caption(k),
                ),
              ),
            if (_availability == _Availability.unavailable)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('지금은 AI 후보 확인을 이용할 수 없어요. 로컬 테마와 장소 후보는 계속 볼 수 있어요.'),
                      style: QText2.label(k, c: k.fgMuted),
                    ),
                    const SizedBox(height: 8),
                    OreumButton(
                      size: ButtonSize.sm,
                      variant: ButtonVariant.secondary,
                      onPressed: _agentBusy ? null : _checkAvailability,
                      child: Text(t('연결 다시 확인')),
                    ),
                  ],
                ),
              ),
            if (owner == null && !_authLoading)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  t('AI 후보 요청은 로그인 후 이용할 수 있어요.'),
                  style: QText2.label(k, c: k.fgMuted),
                ),
              ),
            if (placesLoading)
              StatusText(
                t('장소 목록을 불러온 뒤 AI 후보를 요청할 수 있어요.'),
                top: 12,
                style: QText2.label(k, c: k.fgMuted),
              ),
            if (!placesLoading && (placesError != null || places.isEmpty))
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('장소 목록을 확인하지 못해 AI 후보 요청을 잠시 멈췄어요.'),
                      style: QText2.label(k, c: k.fgMuted),
                    ),
                    const SizedBox(height: 8),
                    OreumButton(
                      size: ButtonSize.sm,
                      variant: ButtonVariant.secondary,
                      onPressed: _reloadPlaces,
                      child: Text(t('장소 목록 다시 확인')),
                    ),
                  ],
                ),
              ),
            if (_agentBusy)
              AgentFlightLoading(
                mode: _agentProgress?.status == 'queued'
                    ? AgentWaitMode.queued
                    : AgentWaitMode.pending,
                queuePosition: _agentProgress?.position,
              ),
            if (wait != null)
              AgentFlightLoading(
                key: const ValueKey('agent-wait'),
                mode: AgentWaitMode.waiting,
                waitUntil: wait.until,
                clock: widget.clock,
                onWaitComplete: () {
                  if (!mounted) return;
                  setState(() {
                    final w = _agentWait;
                    if (w != null) _agentWait = (until: w.until, ready: true);
                  });
                },
              ),
            const SizedBox(height: 16),
            OreumButton(
              key: const ValueKey('agent-submit'),
              block: true,
              onPressed: agentDisabled
                  ? null
                  : () => unawaited(_submitAgent(ctx)),
              child: Text(
                t(
                  _agentBusy
                      ? _agentProgress?.status == 'queued'
                            ? '내 요청 순서를 기다리는 중…'
                            : 'AI 후보 확인 중…'
                      : wait != null
                      ? wait.ready
                            ? 'AI 후보 다시 요청하기'
                            : '잠시 출발 대기 중…'
                      : 'AI 장소 후보 확인하기',
                ),
              ),
            ),
            if (_availability == _Availability.loading || _authLoading)
              StatusText(t('이용 가능 여부를 확인하고 있어요.')),
            if (_agentError != null)
              StatusText(
                t(_agentError!),
                failed: true,
                top: 12,
                style: QText2.label(k, c: k.danger),
              ),
            if (visibleAgent != null)
              Padding(
                key: const ValueKey('agent-result'),
                padding: const EdgeInsets.only(top: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AgentResultSummary(
                      response: visibleAgent.data.response,
                      metadata: visibleAgent.data.metadata,
                      places: visibleAgent.places,
                      notes: agentNotes,
                      omittedCount: visibleAgent.omittedCount,
                    ),
                    if (visibleAgent.data.history != null)
                      StatusText(
                        t(_receipts[visibleAgent.data.history!.status]!),
                        top: 12,
                        style: QText2.caption(
                          k,
                          c: visibleAgent.data.history!.status == 'saved'
                              ? k.fgMuted
                              : k.warning,
                        ),
                      ),
                    if (visibleAgent.places.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      OreumButton(
                        key: const ValueKey('agent-add'),
                        block: true,
                        variant: ButtonVariant.secondary,
                        onPressed: !canAdd
                            ? null
                            : () => _loadCourse([
                                for (final p in visibleAgent.places) p.id,
                              ], ctx),
                        child: Text(t('AI 후보 코스에 담기')),
                      ),
                      if (!canAdd)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            t(
                              '필수 조건과 미검증 조건을 확인하기 전에는 AI 후보를 코스로 자동 추가하지 않아요.',
                            ),
                            style: QText2.caption(k),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      Disclosure(
        summary: t('내 여행 응답 다시 보기'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final g in responseSummary)
              for (final item in g.items)
                _summaryItem(k, t, tr, item, compact: true),
          ],
        ),
      ),
      if (result.primaryCategory != null) ...[
        const SizedBox(height: 24),
        Text(t('취향에 맞는 장소 후보'), style: QText2.body(k, w: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(
          t('로컬 테마로 찾은 탐색 후보예요. 영업시간·비용·이동·시설 조건을 모두 확인한 일정은 아니에요.'),
          style: QText2.caption(k),
        ),
        if (placesLoading)
          StatusText(
            t('장소를 불러오는 중…'),
            top: 16,
            style: QText2.label(k, c: k.fgMuted),
          )
        else if (placesError != null)
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: k.fill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('장소 목록을 불러오지 못했어요. 테마 결과는 그대로 볼 수 있어요.'),
                  style: QText2.label(k),
                ),
                const SizedBox(height: 12),
                OreumButton(
                  size: ButtonSize.sm,
                  variant: ButtonVariant.secondary,
                  onPressed: _reloadPlaces,
                  child: Text(t('장소 다시 불러오기')),
                ),
              ],
            ),
          )
        else if (candidates.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ListCard(
              children: [
                for (final p in candidates)
                  CheckLine(
                    key: ValueKey('candidate-${p.id}'),
                    value: !_excluded.contains(p.id),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    onChanged: (_) => setState(() {
                      final next = {..._excluded};
                      if (!next.remove(p.id)) next.add(p.id);
                      _excluded = next;
                    }),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t(p.name),
                          style: QText2.label(k, w: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          t(catOf[p.cat]!.label),
                          style: QText2.caption(k, c: k.fgSubtle),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              t('지금 추천할 수 있는 장소가 없어요. 테마 장소 목록에서 직접 찾아보세요.'),
              style: QText2.label(k, c: k.fgMuted),
            ),
          ),
        const SizedBox(height: 16),
        OreumButton(
          key: const ValueKey('quiz-load-selected'),
          size: ButtonSize.lg,
          block: true,
          icon: 'plus',
          onPressed:
              placesLoading ||
                  placesError != null ||
                  selected.isEmpty ||
                  pending.isNotEmpty
              ? null
              : () => _loadCourse([for (final p in selected) p.id], ctx),
          child: Text(t('선택한 장소 코스에 담기')),
        ),
        const SizedBox(height: 8),
        if (permitted != null)
          OreumButton(
            size: ButtonSize.lg,
            block: true,
            variant: ButtonVariant.secondary,
            onPressed: () => _openPlaces(permitted, ctx),
            child: Text(
              t(pending.isNotEmpty ? '조건을 확인하며 장소 둘러보기' : '테마 장소 보기'),
            ),
          )
        else
          OreumButton(
            size: ButtonSize.lg,
            block: true,
            variant: ButtonVariant.secondary,
            onPressed: () => _edit('Q07'),
            child: Text(t('관심 테마 다시 고르기')),
          ),
        const SizedBox(height: 8),
        Text(
          t(
            owner != null
                ? '코스와 설문은 별도로 저장해요. 설문 답변을 다시 사용하려면 위의 계정에 저장을 눌러 주세요.'
                : '코스와 설문은 별도로 저장해요. 설문 답변을 다시 사용하려면 위의 이 기기에 저장을 눌러 주세요.',
          ),
          style: QText2.caption(k, c: k.fgSubtle),
        ),
      ],
      if (result.primaryCategory == null) ...[
        const SizedBox(height: 20),
        excludes
            ? OreumButton(
                size: ButtonSize.lg,
                block: true,
                variant: ButtonVariant.secondary,
                onPressed: () => _edit('Q07'),
                child: Text(t('관심 테마 다시 고르기')),
              )
            : OreumButton(
                size: ButtonSize.lg,
                block: true,
                variant: ButtonVariant.secondary,
                onPressed: () => _openPlaces(null, ctx),
                child: Text(
                  t(pending.isNotEmpty ? '조건을 확인하며 전체 장소 둘러보기' : '전체 장소 둘러보기'),
                ),
              ),
      ],
      for (final q in resultQs)
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Disclosure(
            key: ValueKey('result-question-${q.id}'),
            summary: '${q.id} · ${t(q.title)}',
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t(q.description ?? ''), style: QText2.caption(k)),
                  const SizedBox(height: 12),
                  QuestionnaireFields(
                    question: q,
                    answers: _answers,
                    onChange: change,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    t(
                      q.id == 'F08'
                          ? '변경할 내용은 응답 수정에서 직접 확인해 주세요. 기존 필수 조건은 자동으로 바뀌지 않아요.'
                          : '자료상 인기도에 따라 현재 후보의 순서만 조정해요. 장소 인지도는 나에게 새로운 경험인지와 별개예요.',
                    ),
                    style: QText2.caption(k),
                  ),
                ],
              ),
            ),
          ),
        ),
      const SizedBox(height: 20),
      Row(
        children: [
          Expanded(
            child: OreumButton(
              variant: ButtonVariant.outline,
              block: true,
              onPressed: _agentBusy
                  ? null
                  : () => setState(() {
                      _invalidateAgent();
                      _go(_review);
                      _reviewed = false;
                    }),
              child: Text(t('응답 수정하기')),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OreumButton(
              variant: ButtonVariant.ghost,
              block: true,
              onPressed: _agentBusy
                  ? null
                  : () {
                      ref.read(questionnaireSessionProvider).clear();
                      _reset();
                    },
              child: Text(t('처음부터 다시')),
            ),
          ),
        ],
      ),
    ];
  }
}
