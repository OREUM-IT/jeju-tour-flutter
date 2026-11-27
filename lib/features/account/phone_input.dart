/// Phone field logic (client/features/auth/phone-input.ts) on
/// phone_numbers_parser instead of libphonenumber-js: the stored value is
/// always the international E.164 form; only the local-number field is
/// formatted with hyphens.
library;

import 'package:phone_numbers_parser/metadata.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// Every region the parser knows (getCountries()).
final List<String> phoneCountries = [for (final c in IsoCode.values) c.name]
  ..sort();

IsoCode? _iso(String country) {
  for (final c in IsoCode.values) {
    if (c.name == country) return c;
  }
  return null;
}

/// A picker value: an ISO region, a `+code` for non-geographic numbers
/// (+800 …), or '' (none chosen).
typedef PhoneCountry = String;

/// The local field text, the chosen country and the emitted value.
class PhoneDraft {
  const PhoneDraft({
    required this.country,
    required this.text,
    required this.value,
  });
  final PhoneCountry country;
  final String text;
  final String value;

  @override
  bool operator ==(Object other) =>
      other is PhoneDraft &&
      other.country == country &&
      other.text == text &&
      other.value == value;
  @override
  int get hashCode => Object.hash(country, text, value);
  @override
  String toString() => 'PhoneDraft($country, $text, $value)';
}

/// callingCode(country) — '82' for KR, '800' for '+800', '' for none.
String callingCode(PhoneCountry country) {
  if (country.startsWith('+')) return country.substring(1);
  final iso = _iso(country);
  if (iso == null) return '';
  return metadataByIsoCode[iso]?.countryCode ?? '';
}

String _hyphens(String s) =>
    s.replaceAll(RegExp(r'[^\d]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

PhoneCountry _countryFor(String code, String? detected, PhoneCountry pref) {
  if (pref.isNotEmpty && callingCode(pref) == code) return pref;
  if (detected != null) return detected;
  for (final c in phoneCountries) {
    if (callingCode(c) == code) return c;
  }
  return '+$code';
}

/// National format with the trunk prefix, like libphonenumber formatNational
/// ('010-1234-5678' for KR, '(415) 555-2671' for US).
String _national(PhoneNumber n) {
  final f = n.formatNsn();
  final prefix = metadataByIsoCode[n.isoCode]?.nationalPrefix;
  final mobileCn = n.isoCode == IsoCode.CN && n.nsn.startsWith('1');
  if (prefix == '0' && !mobileCn && !f.startsWith('0')) return '0$f';
  return f;
}

/// phoneFromValue — decodes a stored international value without changing it
/// (an unrecognised older value is kept as typed until edited).
PhoneDraft phoneFromValue(String value, [PhoneCountry preferred = 'KR']) {
  if (value.isEmpty) {
    return PhoneDraft(
      country: preferred.isEmpty ? 'KR' : preferred,
      text: '',
      value: value,
    );
  }
  try {
    final n = PhoneNumber.parse(value);
    return PhoneDraft(
      country: _countryFor(n.countryCode, n.isoCode.name, preferred),
      text: _hyphens(_national(n)),
      value: value,
    );
  } catch (_) {
    return PhoneDraft(country: '', text: value, value: value);
  }
}

/// editPhone — formats the local field while emitting the international
/// value. A leading '+' (or 00) switches the country from the number.
PhoneDraft editPhone(String text, PhoneCountry country) {
  final raw = text.trim().replaceFirst(RegExp(r'^00'), '+');
  if (raw.startsWith('+')) {
    try {
      final n = PhoneNumber.parse(raw);
      final c = _countryFor(n.countryCode, n.isoCode.name, country);
      return PhoneDraft(
        country: c,
        text: _hyphens(_national(n)),
        value: n.international,
      );
    } catch (_) {
      return PhoneDraft(country: '', text: raw, value: raw);
    }
  }
  final digits = _digits(raw);
  if (digits.isEmpty) return PhoneDraft(country: country, text: '', value: '');
  if (country.isEmpty) {
    return PhoneDraft(country: country, text: digits, value: digits);
  }
  final code = callingCode(country);
  final iso = country.startsWith('+') ? null : _iso(country);
  if (iso != null) {
    try {
      final n = PhoneNumber.parse(
        digits,
        callerCountry: iso,
        destinationCountry: iso,
      );
      return PhoneDraft(
        country: country,
        text: _formatted(n, digits),
        value: n.isValidLength()
            ? n.international
            : '+$code${_strip(iso, digits)}',
      );
    } catch (_) {
      // Fall through: keep the digits.
    }
  }
  return PhoneDraft(
    country: country,
    text: digits,
    value: '+$code${iso == null ? digits : _strip(iso, digits)}',
  );
}

/// Drops the national trunk prefix ('0' in KR) from local digits.
String _strip(IsoCode iso, String digits) {
  final p = metadataByIsoCode[iso]?.nationalPrefix;
  return p != null && p.isNotEmpty && digits.startsWith(p)
      ? digits.substring(p.length)
      : digits;
}

/// The hyphenated national text when its digits are the typed ones; the
/// typed digits otherwise (never adds or drops a digit while typing).
String _formatted(PhoneNumber n, String typed) {
  final f = _hyphens(_national(n));
  return _digits(f) == typed ? f : typed;
}

/// removePhoneSeparator — deleting an automatically inserted hyphen removes
/// the adjacent digit instead of re-inserting the hyphen forever.
({String text, int caret}) removePhoneSeparator(
  String previous,
  String next,
  int caret, {
  required bool backward,
  required bool forward,
}) {
  if (_digits(previous) != _digits(next) || next == previous) {
    return (text: next, caret: caret);
  }
  bool d(int i) => RegExp(r'\d').hasMatch(next[i]);
  if (backward) {
    for (var i = caret - 1; i >= 0; i--) {
      if (i < next.length && d(i)) {
        return (text: next.substring(0, i) + next.substring(i + 1), caret: i);
      }
    }
  } else if (forward) {
    for (var i = caret; i < next.length; i++) {
      if (d(i)) {
        return (
          text: next.substring(0, i) + next.substring(i + 1),
          caret: caret,
        );
      }
    }
  }
  return (text: next, caret: caret);
}

/// caretAfterDigits — the caret position after [count] digits of [text].
int caretAfterDigits(String text, int count) {
  if (count <= 0) return 0;
  var seen = 0;
  for (var i = 0; i < text.length; i++) {
    if (RegExp(r'\d').hasMatch(text[i]) && ++seen == count) return i + 1;
  }
  return text.length;
}
