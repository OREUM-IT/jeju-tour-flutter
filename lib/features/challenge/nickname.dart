/// 챌린지 기록에 남는 이름 (src/shared/nickname.ts) and the shared nickname
/// key `peak-nick` (challenge/peaks.ts loadNick/saveNick) used by 0 to 1947
/// 챌린지, 한라산 인증 and 제주환상자전거길.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/prefs.dart';

/// 기록에 남는 이름의 최대 길이 (UTF-16 code units — the server's rule).
const challengeNickMax = 20;

bool _isHigh(int c) => c >= 0xd800 && c <= 0xdbff;
bool _isLow(int c) => c >= 0xdc00 && c <= 0xdfff;

/// Drops unpaired surrogates (half an emoji).
String _wellFormed(String s) {
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (_isHigh(c)) {
      if (i + 1 < s.length && _isLow(s.codeUnitAt(i + 1))) {
        out.write(s.substring(i, i + 2));
        i++;
      }
      continue;
    }
    if (_isLow(c)) continue;
    out.writeCharCode(c);
  }
  return out.toString();
}

/// JavaScript `String.prototype.trim` whitespace (ECMAScript WhiteSpace +
/// LineTerminator), not Dart's (which differs on U+0085 / U+180E …).
bool _jsSpace(int c) =>
    c == 0x09 ||
    c == 0x0a ||
    c == 0x0b ||
    c == 0x0c ||
    c == 0x0d ||
    c == 0x20 ||
    c == 0xa0 ||
    c == 0x1680 ||
    (c >= 0x2000 && c <= 0x200a) ||
    c == 0x2028 ||
    c == 0x2029 ||
    c == 0x202f ||
    c == 0x205f ||
    c == 0x3000 ||
    c == 0xfeff;

String _jsTrim(String s) {
  var a = 0, b = s.length;
  while (a < b && _jsSpace(s.codeUnitAt(a))) {
    a++;
  }
  while (b > a && _jsSpace(s.codeUnitAt(b - 1))) {
    b--;
  }
  return s.substring(a, b);
}

/// challengeNick — trim, keep [challengeNickMax] UTF-16 units, and drop an
/// emoji that straddles the 20th unit instead of splitting it.
String challengeNick(Object? v) {
  final raw = v == null || v == false || v == '' || v == 0 ? '' : '$v';
  var s = _jsTrim(_wellFormed(raw));
  if (s.length > challengeNickMax) s = s.substring(0, challengeNickMax);
  if (s.isNotEmpty && _isHigh(s.codeUnitAt(s.length - 1))) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

/// `<input maxLength={20}>` — limits UTF-16 units like the browser (Flutter's
/// maxLength counts grapheme clusters) without splitting a surrogate pair.
class Utf16LengthFormatter extends TextInputFormatter {
  const Utf16LengthFormatter([this.max = challengeNickMax]);
  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.length <= max) return newValue;
    var cut = text.substring(0, max);
    if (_isHigh(cut.codeUnitAt(cut.length - 1))) {
      cut = cut.substring(0, cut.length - 1);
    }
    final off = newValue.selection.baseOffset.clamp(0, cut.length);
    return TextEditingValue(
      text: cut,
      selection: TextSelection.collapsed(offset: off),
    );
  }
}

/// The nickname typed on 챌린지 / 자전거길 screens, kept in `peak-nick`.
/// The pre-port Flutter key `oreum.flutter.nickname` (30 chars, untrimmed) is
/// migrated once.
class PeakNickStore extends ChangeNotifier {
  PeakNickStore(this._prefs) {
    _value = _load();
  }

  static const key = 'peak-nick';
  static const legacyKey = 'oreum.flutter.nickname';

  final SharedPreferences _prefs;
  late String _value;

  /// The stored text as typed (screens show [challengeNick] of it).
  String get value => _value;

  String _load() {
    try {
      final v = _prefs.getString(key);
      if (v != null) return v;
      final old = _prefs.getString(legacyKey);
      if (old != null && old.isNotEmpty) {
        final migrated = challengeNick(old);
        _prefs.setString(key, migrated);
        _prefs.remove(legacyKey);
        return migrated;
      }
    } catch (_) {
      // Storage unavailable — keep it in memory only.
    }
    return '';
  }

  void set(String v) {
    if (v == _value) return;
    _value = v;
    try {
      _prefs.setString(key, v);
    } catch (_) {
      // 저장 불가
    }
    notifyListeners();
  }
}

final peakNickProvider = ChangeNotifierProvider<PeakNickStore>(
  (ref) => PeakNickStore(ref.watch(sharedPreferencesProvider)),
);
