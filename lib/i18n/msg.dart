import 'package:flutter/foundation.dart';

/// A translate function: `t('담은 장소 · {n}', {'n': 3})`.
/// Values may be strings, numbers, [Msg] or `List<Msg>`.
typedef Translate = String Function(String key, [Map<String, Object?>? vars]);

/// A sentence built by rule code — the Korean text is the translation key and
/// the screen renders it with t() (client/features/rules/msg.ts). Variables
/// hold numbers, dates or other sentences only.
@immutable
class Msg {
  const Msg(this.key, [this.vars]);
  final String key;

  /// Values: String | num | Msg | `List<Msg>`.
  final Map<String, Object?>? vars;

  @override
  bool operator ==(Object other) =>
      other is Msg && other.key == key && mapEquals(other.vars, vars);

  @override
  int get hashCode => Object.hash(key, vars == null ? 0 : vars!.length);

  @override
  String toString() => 'Msg($key${vars == null ? '' : ', $vars'})';
}

/// msg(key, vars).
Msg msg(String key, [Map<String, Object?>? vars]) => Msg(key, vars);

/// Comma list — the comma differs per language, so it is the '{a}, {b}' key.
String joinList(Translate t, List<String> parts) => parts.fold(
  '',
  (acc, part) => acc.isNotEmpty ? t('{a}, {b}', {'a': acc, 'b': part}) : part,
);

/// formatMsg — nested sentences are translated first, lists joined.
String formatMsg(Translate t, Msg m) {
  final vars = <String, Object?>{};
  m.vars?.forEach((name, value) {
    vars[name] = value is List
        ? joinList(t, [
            for (final v in value) v is Msg ? formatMsg(t, v) : jsString(v),
          ])
        : value is Msg
        ? formatMsg(t, value)
        : value;
  });
  return t(m.key, vars);
}

/// Every translation key used by [m] (dictionary tests).
Set<String> msgKeys(Object? m, [Set<String>? out]) {
  final keys = out ?? <String>{};
  if (m == null) return keys;
  final list = m is List ? m : [m];
  for (final one in list) {
    if (one is! Msg) continue;
    keys.add(one.key);
    for (final v in (one.vars ?? const {}).values) {
      if (v is List || v is Msg) msgKeys(v, keys);
    }
  }
  if (m is List && m.length > 1) keys.add('{a}, {b}');
  return keys;
}

/// JavaScript `String(v)` for substituted values — whole doubles print
/// without '.0' (3.0 → '3'), null → 'null' like the web.
String jsString(Object? v) {
  if (v is double) {
    if (v.isNaN) return 'NaN';
    if (v.isInfinite) return v > 0 ? 'Infinity' : '-Infinity';
    if (v == v.truncateToDouble() && v.abs() < 1e21) {
      return v.toInt().toString();
    }
    return v.toString();
  }
  return '$v';
}
