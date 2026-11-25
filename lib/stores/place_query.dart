import '../models/course_place.dart';
import '../models/hub.dart';

/// A light NFKC: full-width ASCII → ASCII, ideographic space → space and
/// conjoining Hangul jamo composed into syllables. Dart has no built-in
/// Unicode normalisation; these are the cases that occur in search input.
String nfkcLite(String s) {
  final out = StringBuffer();
  final runes = s.runes.toList();
  for (var i = 0; i < runes.length; i++) {
    var c = runes[i];
    if (c >= 0xFF01 && c <= 0xFF5E) {
      c -= 0xFEE0;
    } else if (c == 0x3000) {
      c = 0x20;
    }
    // L (1100–1112) + V (1161–1175) [+ T (11A8–11C2)] → syllable.
    if (c >= 0x1100 && c <= 0x1112 && i + 1 < runes.length) {
      final v = runes[i + 1];
      if (v >= 0x1161 && v <= 0x1175) {
        var syllable = 0xAC00 + ((c - 0x1100) * 21 + (v - 0x1161)) * 28;
        i++;
        if (i + 1 < runes.length) {
          final t = runes[i + 1];
          if (t >= 0x11A8 && t <= 0x11C2) {
            syllable += t - 0x11A7;
            i++;
          }
        }
        out.writeCharCode(syllable);
        continue;
      }
    }
    out.writeCharCode(c);
  }
  return out.toString();
}

final _strip = RegExp(r'[\s·.,()_-]');

String _norm(String s) => nfkcLite(s).toLowerCase().replaceAll(_strip, '');

/// course-catalogue.ts matchesPlaceQuery — every whitespace-separated term
/// appears in name/nameKo/kind/address/facts (normalised).
bool matchesPlaceQuery(Object place, String q) {
  final terms = q
      .trim()
      .split(RegExp(r'\s+'))
      .map(_norm)
      .where((t) => t.isNotEmpty)
      .toList();
  final String hay;
  if (place is CoursePlace) {
    hay = [
      place.name,
      place.nameKo ?? '',
      place.kind ?? '',
      place.hub?.address ?? '',
      ...?place.hub?.facts.map((f) => '${f.label} ${f.value}'),
    ].join(' ');
  } else if (place is HubRecord) {
    hay = [
      place.name,
      place.address,
      ...place.facts.map((f) => '${f.label} ${f.value}'),
    ].join(' ');
  } else {
    return false;
  }
  final h = _norm(hay);
  return terms.every(h.contains);
}

/// course-catalogue.ts matchesHubKind — does a base place belong to a Hub tab.
bool matchesHubKind(CoursePlace p, HubKind? kind) {
  if (kind == null) return true;
  if (p.hub?.kind == kind) return true;
  final k = p.kind ?? '';
  return switch (kind) {
    HubKind.lodging => p.cat == CourseCat.stay,
    HubKind.oreum =>
      (p.cat == CourseCat.heal || p.cat == CourseCat.hike) &&
          '$k${p.nameKo ?? p.name}'.contains('오름'),
    HubKind.camping => RegExp('캠핑|야영').hasMatch(k),
    HubKind.fuel => k.contains('주유소'),
    HubKind.charging => k.contains('충전소'),
  };
}

/// jeju.ts normName — NFC, drop spaces/()·.,-_ and lowercase.
String normName(String s) =>
    nfkcLite(s).replaceAll(RegExp(r'[\s()·.,\-_]'), '').toLowerCase();

/// jeju.ts matchStops — city-tour stop names → app places.
List<CoursePlace> matchStops(List<String> stops, List<CoursePlace> places) {
  final out = <CoursePlace>[];
  String ko(CoursePlace p) => normName(p.nameKo ?? p.name);
  for (final s in stops) {
    final n = normName(s);
    CoursePlace? hit;
    for (final p in places) {
      if (ko(p) == n) {
        hit = p;
        break;
      }
    }
    if (hit == null) {
      for (final p in places) {
        final k = ko(p);
        if (p.cat != CourseCat.stay &&
            (k.contains(n) || n.contains(k)) &&
            k.length >= 3) {
          hit = p;
          break;
        }
      }
    }
    if (hit != null && !out.contains(hit)) out.add(hit);
  }
  return out;
}
