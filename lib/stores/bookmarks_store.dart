import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 관심 장소 (prefs 'oreum-course-marks') — store.ts useBookmarks.
class BookmarksStore extends ChangeNotifier
    implements ValueListenable<List<String>> {
  BookmarksStore(this._prefs) {
    try {
      final s = _prefs.getString(key);
      final raw = s == null ? null : jsonDecode(s);
      _marks = raw is List ? raw.whereType<String>().toList() : [];
    } catch (_) {
      _marks = [];
    }
  }

  static const key = 'oreum-course-marks';
  final SharedPreferences _prefs;
  late List<String> _marks;

  @override
  List<String> get value => List.unmodifiable(_marks);
  bool has(String id) => _marks.contains(id);

  void toggle(String id) {
    _marks = _marks.contains(id)
        ? _marks.where((x) => x != id).toList()
        : [..._marks, id];
    _prefs.setString(key, jsonEncode(_marks)).catchError((_) => false);
    notifyListeners();
  }
}
