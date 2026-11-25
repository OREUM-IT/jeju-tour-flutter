import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/course_draft.dart';
import 'hub_places_store.dart';

export '../models/course_draft.dart';

/// 담은 코스 (prefs 'oreum-course-draft') — client/features/course/store.ts
/// useCourseDraft. Every screen listens to the same instance.
///
/// Writes are best-effort like the web (a failed write keeps the value in
/// memory for this run).
class CourseDraftStore extends ChangeNotifier
    implements ValueListenable<CourseDraft> {
  CourseDraftStore(this._prefs, {this.hubPlaces}) {
    _value = _read();
  }

  static const key = 'oreum-course-draft';
  final SharedPreferences _prefs;

  /// Needed by [load] to restore a plan's Hub places.
  final HubPlacesStore? hubPlaces;
  late CourseDraft _value;

  @override
  CourseDraft get value => _value;
  CourseDraft get draft => _value;

  CourseDraft _read() {
    try {
      final s = _prefs.getString(key);
      return CourseDraft.parse(s == null ? null : jsonDecode(s));
    } catch (_) {
      return CourseDraft.empty;
    }
  }

  /// Replaces the draft and persists it.
  void write(CourseDraft next) {
    _value = next;
    _prefs.setString(key, jsonEncode(next.toJson())).catchError((_) => false);
    notifyListeners();
  }

  /// `patch(p)` — [fn] returns the next draft (return the same instance for
  /// a no-op).
  void patch(CourseDraft Function(CourseDraft d) fn) {
    final next = fn(_value);
    if (identical(next, _value)) return;
    write(next);
  }

  bool has(String id) => _value.placeIds.contains(id);

  void add(String id) => patch(
    (d) =>
        d.placeIds.contains(id) ? d : d.copyWith(placeIds: [...d.placeIds, id]),
  );

  void remove(String id) => patch((d) {
    final ov = {...d.stayOv}..remove(id);
    return d.copyWith(
      placeIds: d.placeIds.where((x) => x != id).toList(),
      stayOv: ov,
    );
  });

  /// Returns true when the place is now in the course.
  bool toggle(String id) {
    final on = has(id);
    if (on) {
      remove(id);
    } else {
      add(id);
    }
    return !on;
  }

  /// New course order — resets stay overrides and the shown plan.
  void replace(List<String> ids) => patch(
    (d) =>
        d.copyWith(placeIds: {...ids}.toList(), stayOv: const {}, planId: null),
  );

  void clear() => patch(
    (d) => d.copyWith(placeIds: const [], stayOv: const {}, planId: null),
  );

  void move(int from, int to) => patch((d) {
    final n = d.placeIds.length;
    if (from < 0 || from >= n || to < 0 || to >= n) return d;
    final ids = [...d.placeIds];
    final x = ids.removeAt(from);
    ids.insert(to, x);
    return d.copyWith(placeIds: ids);
  });

  /// Inserts [id] after [afterId] (or at the end when not found / null).
  void insertAfter(String id, String? afterId) => patch((d) {
    if (d.placeIds.contains(id)) return d;
    final ids = [...d.placeIds];
    final i = afterId == null ? -1 : ids.indexOf(afterId);
    ids.insert(i < 0 ? ids.length : i + 1, id);
    return d.copyWith(placeIds: ids);
  });

  /// Stay override; null or the recommended value clears it.
  void setStay(String id, num recommended, num? v) => patch((d) {
    final ov = {...d.stayOv};
    if (v == null || v == recommended) {
      ov.remove(id);
    } else {
      ov[id] = v;
    }
    return d.copyWith(stayOv: ov);
  });

  /// Opens a saved plan: restores its Hub places (Google ones stay pending
  /// until re-resolved), then shows its draft.
  Future<void> load(SavedPlan plan) async {
    final places = plan.places ?? const [];
    if (places.isNotEmpty) await hubPlaces?.mergeRestored(places);
    write(plan.draft.copyWith(name: plan.name, planId: plan.id));
  }

  /// App.tsx loadCourse — union with the current course (new ids appended);
  /// [extra] is applied first. planId is kept only when nothing was added.
  void loadCourse(
    List<String> ids, [
    CourseDraft Function(CourseDraft d)? extra,
  ]) => patch((current) {
    final placeIds = {...current.placeIds, ...ids}.toList();
    final base = extra == null ? current : extra(current);
    return base.copyWith(
      placeIds: placeIds,
      planId: placeIds.length == current.placeIds.length
          ? current.planId
          : null,
    );
  });

  /// App.tsx applyCustomTheme — union + keep the current name when set.
  void applyTheme(List<String> ids, String themeName) => patch((current) {
    final placeIds = {...current.placeIds, ...ids}.toList();
    return current.copyWith(
      placeIds: placeIds,
      name: current.name.isNotEmpty ? current.name : themeName,
      planId: placeIds.length == current.placeIds.length
          ? current.planId
          : null,
    );
  });

  /// Called by the auth reset bus when the signed-in account changes away
  /// from a previous member (store.ts subscribeAuth).
  void resetForAccountChange() => write(CourseDraft.empty);
}
