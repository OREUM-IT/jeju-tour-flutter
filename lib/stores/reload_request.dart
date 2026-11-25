import '../models/json.dart';
import '../models/plan.dart';

/// One-shot hand-off from 저장한 상품 → 보기/다시 생성 to the planner
/// (client/lib/reload.ts). The planner form type belongs to its work package,
/// so the form is a plain map of PlanFormState fields.
abstract final class ReloadRequest {
  static JsonMap? _pending;
  static ({Plan plan, JsonMap form})? _loaded;

  static void set(JsonMap form) {
    _pending = form;
    _loaded = null;
  }

  static JsonMap? peek() => _pending;

  /// Takes the pending request and clears it.
  static JsonMap? take() {
    final r = _pending;
    _pending = null;
    return r;
  }

  static void setLoadedPlan(Plan plan, JsonMap form) {
    _loaded = (plan: plan, form: form);
    _pending = null;
  }

  static ({Plan plan, JsonMap form})? peekLoadedPlan() => _loaded;

  static ({Plan plan, JsonMap form})? takeLoadedPlan() {
    final r = _loaded;
    _loaded = null;
    return r;
  }

  /// App.tsx formFromSaved — the saved request as planner form values.
  static JsonMap formFromSaved(
    PlanRequestEcho request,
    int nights, {
    bool Function(String stage)? isStageId,
  }) => {
    ...request.raw,
    'nights': nights.toString(),
    'guests': asInt(request.raw['guests'], 2).toString(),
    'stages': request.stages.where(isStageId ?? (_) => true).toList(),
  };
}
