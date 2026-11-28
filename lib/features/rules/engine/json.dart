/// Loose JSON readers for the regulation data (cards are free-form: every
/// block is optional and shapes differ per card, like the web's optional
/// chaining `card.validity?.valid_until ?? null`).
library;

typedef Json = Map<String, dynamic>;

/// `v` as a map, or null.
Json? jm(Object? v) => v is Map ? v.cast<String, dynamic>() : null;

/// `v` as a list (empty when missing).
List<dynamic> jl(Object? v) => v is List ? v : const [];

/// `v` as a list of maps (non-maps skipped).
List<Json> jml(Object? v) => [
  for (final e in jl(v))
    if (e is Map) e.cast<String, dynamic>(),
];

/// `v` as a string, or null (only real strings).
String? js(Object? v) => v is String ? v : null;

/// `v` as a number, or null.
num? jn(Object? v) => v is num ? v : null;

/// `v` as a bool, or null.
bool? jb(Object? v) => v is bool ? v : null;

/// A list of strings (non-strings skipped).
List<String> jsl(Object? v) => [
  for (final e in jl(v))
    if (e is String) e,
];

/// JavaScript `a.localeCompare(b)` for the ISO dates / ids compared here.
int jsCompare(String a, String b) => a.compareTo(b);

/// `n.toLocaleString('en-US')` for integers and simple decimals.
String enNumber(num n) {
  if (n is int || n == n.truncateToDouble()) {
    final neg = n < 0;
    final s = n.abs().round().toString();
    final b = StringBuffer(neg ? '-' : '');
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return '$b';
  }
  final whole = n.truncate();
  final frac = (n - whole).abs().toStringAsFixed(3).substring(1);
  var f = frac;
  while (f.endsWith('0')) {
    f = f.substring(0, f.length - 1);
  }
  if (f == '.') f = '';
  return '${enNumber(whole)}$f';
}
