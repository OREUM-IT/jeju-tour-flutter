/// 티켓 보관함 model (src/shared/tickets.ts) and the flight helpers
/// (client/features/tickets/ticket-flight.ts). Pure Dart — tested against the
/// web rules.
library;

import '../../core/kst.dart';
import '../../models/json.dart';
import '../../models/transport.dart';

/// TICKET_KINDS — key → Korean label (i18n key). Order is the web's.
const ticketKinds = <String, String>{
  'flight': '항공',
  'ferry': '배편',
  'exhibition': '전시',
  'show': '공연·쇼',
  'activity': '관광·체험',
  'pass': '관광패스',
  'reservation': '탐방·사전예약',
  'other': '기타',
};

/// TICKET_STATUSES.
const ticketStatuses = <String, String>{
  'planned': '예매 예정',
  'booked': '예매 완료',
  'used': '사용 완료',
  'cancelled': '취소됨',
};

const maxTicketFile = 2 * 1024 * 1024;
const maxTickets = 200;
const ticketMimes = {
  'image/jpeg',
  'image/png',
  'image/webp',
  'application/pdf',
};
final ticketFlightNo = RegExp(r'^[A-Z0-9]{2,3}\d{1,4}[A-Z]?$');

/// The ticket's linked flight (TicketFlight).
class TicketFlight {
  const TicketFlight({
    required this.no,
    required this.direction,
    required this.airport,
  });
  final String no;

  /// 'in' 제주행 · 'out' 제주발.
  final String direction;

  /// The other airport (IATA, never CJU).
  final String airport;

  JsonMap toJson() => {'no': no, 'direction': direction, 'airport': airport};

  static TicketFlight? fromJson(Object? raw) {
    final m = asMapOrNull(raw);
    if (m == null) return null;
    return TicketFlight(
      no: asString(m['no']),
      direction: asString(m['direction']),
      airport: asString(m['airport']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TicketFlight &&
      other.no == no &&
      other.direction == direction &&
      other.airport == airport;
  @override
  int get hashCode => Object.hash(no, direction, airport);
}

const _keep = Object();

/// TicketInput.
class TicketInput {
  const TicketInput({
    this.kind = 'flight',
    this.title = '',
    this.status = 'booked',
    this.date = '',
    this.time = '',
    this.endDate = '',
    this.provider = '',
    this.reference = '',
    this.seat = '',
    this.people = 1,
    this.location = '',
    this.note = '',
    this.url = '',
    this.tripKind,
    this.tripId,
    this.flight,
  });

  /// EMPTY_TICKET.
  static const empty = TicketInput();

  final String kind;
  final String title;
  final String status;
  final String date;
  final String time;
  final String endDate;
  final String provider;
  final String reference;
  final String seat;
  final int people;
  final String location;
  final String note;
  final String url;

  /// 'course' | 'hike' | null.
  final String? tripKind;
  final String? tripId;
  final TicketFlight? flight;

  TicketInput copyWith({
    String? kind,
    String? title,
    String? status,
    String? date,
    String? time,
    String? endDate,
    String? provider,
    String? reference,
    String? seat,
    int? people,
    String? location,
    String? note,
    String? url,
    Object? tripKind = _keep,
    Object? tripId = _keep,
    Object? flight = _keep,
  }) => TicketInput(
    kind: kind ?? this.kind,
    title: title ?? this.title,
    status: status ?? this.status,
    date: date ?? this.date,
    time: time ?? this.time,
    endDate: endDate ?? this.endDate,
    provider: provider ?? this.provider,
    reference: reference ?? this.reference,
    seat: seat ?? this.seat,
    people: people ?? this.people,
    location: location ?? this.location,
    note: note ?? this.note,
    url: url ?? this.url,
    tripKind: identical(tripKind, _keep) ? this.tripKind : tripKind as String?,
    tripId: identical(tripId, _keep) ? this.tripId : tripId as String?,
    flight: identical(flight, _keep) ? this.flight : flight as TicketFlight?,
  );

  JsonMap toJson() => {
    'kind': kind,
    'title': title,
    'status': status,
    'date': date,
    'time': time,
    'endDate': endDate,
    'provider': provider,
    'reference': reference,
    'seat': seat,
    'people': people,
    'location': location,
    'note': note,
    'url': url,
    'tripKind': tripKind,
    'tripId': tripId,
    if (flight != null) 'flight': flight!.toJson(),
  };

  static TicketInput fromJson(Object? raw) {
    final m = asMap(raw);
    return TicketInput(
      kind: asString(m['kind'], 'other'),
      title: asString(m['title']),
      status: asString(m['status'], 'booked'),
      date: asString(m['date']),
      time: asString(m['time']),
      endDate: asString(m['endDate']),
      provider: asString(m['provider']),
      reference: asString(m['reference']),
      seat: asString(m['seat']),
      people: asInt(m['people'], 1),
      location: asString(m['location']),
      note: asString(m['note']),
      url: asString(m['url']),
      tripKind: asStringOrNull(m['tripKind']),
      tripId: asStringOrNull(m['tripId']),
      flight: TicketFlight.fromJson(m['flight']),
    );
  }
}

/// The stored attachment (name, mime, size).
class TicketFileInfo {
  const TicketFileInfo(this.name, this.mime, this.size);
  final String name;
  final String mime;
  final int size;
  bool get isImage => mime.startsWith('image/');
}

/// TravelTicket — a saved ticket.
class TravelTicket {
  const TravelTicket({
    required this.id,
    required this.input,
    this.revision = 0,
    this.tripName = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.deleted = false,
    this.file,
  });
  final String id;
  final TicketInput input;
  final int revision;
  final String tripName;
  final String createdAt;
  final String updatedAt;
  final bool deleted;
  final TicketFileInfo? file;

  String get title => input.title;
  String get kind => input.kind;
  String get status => input.status;
  String get date => input.date;
  String get time => input.time;

  static TravelTicket fromJson(Object? raw) {
    final m = asMap(raw);
    final f = asMapOrNull(m['file']);
    return TravelTicket(
      id: asString(m['id']),
      input: TicketInput.fromJson(m),
      revision: asInt(m['revision']),
      tripName: asString(m['tripName']),
      createdAt: asString(m['createdAt']),
      updatedAt: asString(m['updatedAt']),
      deleted: asBool(m['deleted']),
      file: f == null
          ? null
          : TicketFileInfo(
              asString(f['name']),
              asString(f['mime']),
              asInt(f['size']),
            ),
    );
  }

  static List<TravelTicket> listFrom(Object? raw) => [
    for (final t in asList(raw)) TravelTicket.fromJson(t),
  ];
}

/// A file picked for upload ({name, mime, base64} — standard base64, no
/// data: prefix).
class TicketAttachment {
  const TicketAttachment(this.name, this.mime, this.base64);
  final String name;
  final String mime;
  final String base64;
  JsonMap toJson() => {'name': name, 'mime': mime, 'base64': base64};
}

/// A ticket validation failure (the server's / parseTicket's message key).
class TicketError implements Exception {
  const TicketError(this.message);
  final String message;
  @override
  String toString() => message;
}

final _ctrl = RegExp(r'[\u0000-\u0008\u000b\u000c\u000e-\u001f]');

/// ticketUrl — '' or a normalised http(s) URL without credentials.
String ticketUrl(String value) {
  final v = value.trim();
  if (v.isEmpty) return '';
  final u = Uri.tryParse(v);
  if (u == null ||
      !(u.scheme == 'https' || u.scheme == 'http') ||
      u.host.isEmpty ||
      u.userInfo.isNotEmpty) {
    throw const TicketError('예매 링크는 http 또는 https 주소를 입력해 주세요.');
  }
  return u.path.isEmpty ? u.replace(path: '/').toString() : u.toString();
}

/// parseTicketFlight — dropped unless the ticket is a flight.
TicketFlight? parseTicketFlight(TicketFlight? raw, String kind) {
  if (raw == null || kind != 'flight') return null;
  final no = raw.no.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  if (!ticketFlightNo.hasMatch(no) ||
      !(raw.direction == 'in' || raw.direction == 'out') ||
      !RegExp(r'^[A-Z]{3}$').hasMatch(raw.airport) ||
      raw.airport == 'CJU') {
    throw const TicketError('연결한 항공편 정보를 확인해 주세요.');
  }
  return TicketFlight(no: no, direction: raw.direction, airport: raw.airport);
}

/// parseTicket — whitelists and trims fields; throws [TicketError].
TicketInput parseTicket(TicketInput r) {
  String str(String v, int max) {
    if (v.length > max || _ctrl.hasMatch(v)) {
      throw const TicketError('입력 내용이 너무 길거나 올바르지 않습니다.');
    }
    return v.trim();
  }

  if (!ticketKinds.containsKey(r.kind) ||
      !ticketStatuses.containsKey(r.status)) {
    throw const TicketError('티켓 종류와 상태를 선택해 주세요.');
  }
  final title = str(r.title, 100),
      date = str(r.date, 10),
      time = str(r.time, 5),
      endDate = str(r.endDate, 10);
  if (title.isEmpty) throw const TicketError('티켓 이름을 입력해 주세요.');
  if ((date.isNotEmpty && !transportDate(date)) ||
      (endDate.isNotEmpty && !transportDate(endDate)) ||
      (time.isNotEmpty && !transportTime(time))) {
    throw const TicketError('이용 날짜와 시각을 확인해 주세요.');
  }
  if ((time.isNotEmpty || endDate.isNotEmpty) && date.isEmpty) {
    throw const TicketError('이용일을 먼저 선택해 주세요.');
  }
  if (endDate.isNotEmpty && endDate.compareTo(date) < 0) {
    throw const TicketError('유효 종료일은 이용일 이후로 선택해 주세요.');
  }
  if (r.people < 1 || r.people > 99) {
    throw const TicketError('인원은 1~99명으로 입력해 주세요.');
  }
  final tripKind = r.tripKind;
  final tripId = r.tripId == null ? null : str(r.tripId!, 80);
  final id = tripId == null || tripId.isEmpty ? null : tripId;
  if ((tripKind != null && tripKind != 'course' && tripKind != 'hike') ||
      (tripKind != null) != (id != null)) {
    throw const TicketError('연결할 여행을 확인해 주세요.');
  }
  return TicketInput(
    kind: r.kind,
    title: title,
    status: r.status,
    date: date,
    time: time,
    endDate: endDate,
    provider: str(r.provider, 100),
    reference: str(r.reference, 120),
    seat: str(r.seat, 100),
    people: r.people,
    location: str(r.location, 200),
    note: str(r.note, 2000),
    url: ticketUrl(str(r.url, 2000)),
    tripKind: tripKind,
    tripId: id,
    flight: parseTicketFlight(r.flight, r.kind),
  );
}

/// ticketTiming — Jeju (KST) dates.
enum TicketTiming { today, upcoming, past, undated }

TicketTiming ticketTiming(TicketInput t, String today) {
  if (t.date.isEmpty) return TicketTiming.undated;
  final last = t.endDate.isNotEmpty ? t.endDate : t.date;
  if (last.compareTo(today) < 0) return TicketTiming.past;
  return t.date.compareTo(today) <= 0
      ? TicketTiming.today
      : TicketTiming.upcoming;
}

/// The ticket counts as finished (지난 티켓): past, used or cancelled.
bool ticketDone(TicketInput t, String today) =>
    ticketTiming(t, today) == TicketTiming.past ||
    t.status == 'used' ||
    t.status == 'cancelled';

/// A trip a ticket can be linked to (TicketTrip).
class TicketTrip {
  const TicketTrip({
    required this.value,
    required this.kind,
    required this.id,
    required this.name,
    this.date = '',
    this.places = const [],
  });
  final String value;
  final String kind;
  final String id;
  final String name;
  final String date;
  final List<String> places;
}

/// The wallet's filter (TicketWallet show): trip / scope / kind / query,
/// sorted by date (undated last), time, title.
List<TravelTicket> filterTickets(
  List<TravelTicket> tickets, {
  required String today,
  String trip = 'all',
  String scope = 'upcoming',
  String kind = 'all',
  String query = '',
}) {
  final q = query.toLowerCase();
  final out = tickets.where((p) {
    if (p.deleted != (scope == 'trash')) return false;
    final i = p.input;
    if (trip == 'none' && i.tripId != null) return false;
    if (trip != 'all' &&
        trip != 'none' &&
        '${i.tripKind}:${i.tripId}' != trip) {
      return false;
    }
    if (kind != 'all' && i.kind != kind) return false;
    final past = ticketDone(i, today);
    if ((scope == 'upcoming' && past) || (scope == 'past' && !past)) {
      return false;
    }
    return '${i.title} ${i.provider} ${i.location} ${i.reference}'
        .toLowerCase()
        .contains(q);
  }).toList();
  out.sort((a, b) {
    final d = (a.date.isEmpty ? '9999' : a.date).compareTo(
      b.date.isEmpty ? '9999' : b.date,
    );
    if (d != 0) return d;
    final t = a.time.compareTo(b.time);
    if (t != 0) return t;
    return a.title.compareTo(b.title);
  });
  return out;
}

// ── ticket-flight.ts ───────────────────────────────────────────────────────

/// 'live' (D−3~D+6) · 'plan' (≤ 1 year) · 'none'.
enum FlightLookupKind { live, plan, none }

FlightLookupKind flightLookupKind(String date, String today) {
  if (date.isEmpty) return FlightLookupKind.none;
  if (!Kst.isIsoDate(date) || !Kst.isIsoDate(today)) {
    return FlightLookupKind.none;
  }
  final days = Kst.daysBetween(today, date);
  if (days >= -3 && days <= 6) return FlightLookupKind.live;
  return days > 6 && days <= 365
      ? FlightLookupKind.plan
      : FlightLookupKind.none;
}

/// flightLookupPath — `/course/transport/flights|schedule` + query.
({String path, Map<String, String> query}) flightLookupPath(
  FlightLookupKind kind,
  String date, {
  required String direction,
  required String airport,
  String? no,
}) => (
  path: kind == FlightLookupKind.live
      ? '/course/transport/flights'
      : '/course/transport/schedule',
  query: {
    'date': date,
    'direction': direction,
    'airport': airport,
    if (no != null && no.isNotEmpty) 'flight': no,
  },
);

/// ok · changed · blocked · planned · missing · unavailable.
enum FlightTone { ok, changed, blocked, planned, missing, unavailable }

({FlightTone tone, FlightInfo? item}) flightStatusView(
  TransportResult<FlightInfo> result,
  FlightLookupKind kind,
  String no,
) {
  if (result.status == TransportStatus.unavailable ||
      result.status == TransportStatus.unsupported) {
    return (tone: FlightTone.unavailable, item: null);
  }
  FlightInfo? item;
  for (final x in result.items) {
    if (x.flight == no) {
      item = x;
      break;
    }
  }
  if (item == null) return (tone: FlightTone.missing, item: null);
  if (kind == FlightLookupKind.plan) {
    return (tone: FlightTone.planned, item: item);
  }
  if (item.blocked) return (tone: FlightTone.blocked, item: item);
  final est = item.estimated;
  if (est != null && est.isNotEmpty && est != item.scheduled) {
    return (tone: FlightTone.changed, item: item);
  }
  return (tone: FlightTone.ok, item: item);
}

/// flightNumberOf — 'KE 1201' → 'KE1201'; '' when not a flight number.
String flightNumberOf(String text) {
  final s = text.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  return ticketFlightNo.hasMatch(s) ? s : '';
}

/// ticketFillFromFlight — the link plus only the empty fields.
TicketInput ticketFillFromFlight(
  TicketInput value,
  FlightInfo x,
  String route,
  String airport,
) => value.copyWith(
  flight: TicketFlight(
    no: x.flight,
    direction: x.direction?.wire ?? 'in',
    airport: airport,
  ),
  title: value.title.trim().isEmpty ? '$route ${x.flight}' : null,
  location: value.location.trim().isEmpty ? route : null,
  seat: value.seat.trim().isEmpty ? x.flight : null,
  time: x.direction == TransportDirection.outbound && value.time.isEmpty
      ? x.scheduled
      : null,
);
