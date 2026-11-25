import 'msg.dart';

final _hangul = RegExp('[가-힣]');
final _lowSurrogate = RegExp(r'^[\uDC00-\uDFFF]$');
final _number = RegExp(r'\d+(?:[.,:]\d+)*');
final _leading = RegExp(r'^\s*');
final _trailing = RegExp(r'\s*$');

/// Translates free text from public APIs at display time
/// (client/i18n/public-text.ts translatePublicText).
///
/// - Text without Hangul is returned unchanged.
/// - Longer text is cut into parts of at most 120 UTF-16 units at a space
///   (only when the space is past 60), never inside a surrogate pair — the
///   engine accepts at most 500 characters.
/// - Each number run becomes `{v0}`, `{v1}` … so dates, prices and
///   measurements stay exact (the prefix grows `v_`, `v__` … if the text
///   already contains `{v`).
/// - Leading/trailing whitespace of each part is kept.
///
/// Never use this for member names, editable drafts or private fields.
String translatePublicText(Translate t, String text) {
  if (!_hangul.hasMatch(text)) return text;
  final parts = <String>[];
  var rest = text;
  while (rest.length > 120) {
    final boundary = rest.lastIndexOf(' ', 120);
    var end = boundary > 60 ? boundary + 1 : 120;
    if (_lowSurrogate.hasMatch(rest[end])) end--;
    parts.add(rest.substring(0, end));
    rest = rest.substring(end);
  }
  parts.add(rest);
  return parts.map((part) {
    if (!_hangul.hasMatch(part)) return part;
    final vars = <String, Object?>{};
    var prefix = 'v';
    while (part.contains('{$prefix')) {
      prefix += '_';
    }
    final key = part.replaceAllMapped(_number, (m) {
      final name = '$prefix${vars.length}';
      vars[name] = m[0];
      return '{$name}';
    });
    final leading = _leading.firstMatch(key)?[0] ?? '';
    final trailing = _trailing.firstMatch(key)?[0] ?? '';
    return '$leading${t(key.trim(), vars)}$trailing';
  }).join();
}

/// The translated name of a public proper noun (bus stop, address …);
/// '' on Korean screens or while no translation exists.
String translationOf(Translate t, String text) {
  if (text.isEmpty || !_hangul.hasMatch(text)) return '';
  final tr = translatePublicText(t, text).trim();
  return tr.isNotEmpty && tr != text.trim() ? tr : '';
}

/// Keeps the original and adds the translation in brackets —
/// 성산일출봉입구[서] (Seongsan Ilchulbong Entrance [W]).
String withTranslation(Translate t, String text) {
  final tr = translationOf(t, text);
  return tr.isNotEmpty ? '$text ($tr)' : text;
}
