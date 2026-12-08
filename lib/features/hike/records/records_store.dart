/// 한라산 탐방 기록 (client/features/hike/records.ts) — visithalla links and
/// the member's reservation / official certificate records
/// (`/api/member/hike-records`).
///
/// The store is shared by the planner's 산행 카드, 내 여행 (WP9, through
/// HikeRecordsSectionEntry) and later the challenge screens:
/// - one list per member; an account change (sign-out, other member) clears
///   it at once, even when no screen shows it;
/// - a generation counter drops list answers that belong to an earlier
///   sign-in, also when the same member signs in again;
/// - screens call [HikeRecordsStore.revisit] when they come back (resume,
///   network back): a failed list, another member's list or one older than
///   2 minutes is fetched again.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:http/http.dart' as http;

import '../../../auth/auth_controller.dart';
import '../../../auth/auth_providers.dart';
import '../../../auth/member_headers.dart';
import '../../../core/api/api_client.dart';
import '../../../core/kst.dart';
import '../../../data/providers.dart';
import '../../../models/json.dart';

const visithalla = 'https://visithalla.jeju.go.kr';

/// 정상(백록담) 예약이 필요한 탐방로 — 선착순 예약 코스 번호 · 기록 id 꼬리.
const resvTrails = <String, ({int seq, String code})>{
  '성판악': (seq: 242, code: 'sp'),
  '관음사': (seq: 244, code: 'gs'),
};

bool isResvTrail(String? trail) =>
    trail != null && resvTrails.containsKey(trail);

/// 선착순 예약 (로그인 안 했으면 탐방예약시스템 로그인을 거쳐 돌아온다).
String reserveUrl(String trail) =>
    '$visithalla/reservation/firstComeStep.do?courseSeq=${resvTrails[trail]?.seq ?? 242}';

/// 예약조회·취소 — 입산 QR 과 「등정인증서」 다운로드.
const qrUrl = '$visithalla/mypage/reservationList.do';

/// 등정인증 신청.
const certUrl = '$visithalla/certi/regist.do';
const statusUrl = '$visithalla/reservation/status.do';

/// 등정인증서 신청·다운로드 안내 공지 (2026-11-02).
const certNoticeUrl = '$visithalla/board/boardView.do?bbsId=notice&seq=1302';

String recordId(String date, String trail) =>
    '$date-${resvTrails[trail]?.code ?? 'sp'}';

/// The clock the records panel uses for 「오늘」 (tests replace it).
DateTime Function() hikeClock = DateTime.now;

/// 한국 시간 오늘 (기기 시간대와 관계없이).
String hikeToday() => Kst.today(hikeClock());

/// Largest certificate file (the server answers 413 above it too).
const certMaxBytes = 4 * 1024 * 1024;
const certTooLarge = '4MB 이하 파일만 올릴 수 있어요.';

/// After this long a revisit fetches the list again.
const recordsStaleAfter = Duration(minutes: 2);

class HikeRecord {
  const HikeRecord(this.raw);
  final JsonMap raw;
  String get id => asString(raw['id']);
  String get hikeDate => asString(raw['hikeDate']);
  String get trail => asString(raw['trail']);
  String get reservationNo => asString(raw['reservationNo']);
  int? get party => asIntOrNull(raw['party']);
  String get certNo => asString(raw['certNo']);
  String? get certDate => asStringOrNull(raw['certDate']);
  String? get certMime => asText(raw['certMime']);
  int? get certSize => asIntOrNull(raw['certSize']);
  String? get certAddedAt => asStringOrNull(raw['certAddedAt']);
  String get updatedAt => asString(raw['updatedAt']);
  bool get hasCert => certMime != null;

  static HikeRecord? fromJson(Object? v) =>
      v is Map ? HikeRecord(asMap(v)) : null;
}

/// 서버가 PDF 에서 읽어 본 참고값.
class CertHints {
  const CertHints({this.certNo, this.dates = const [], this.dateMatched});
  factory CertHints.fromJson(Object? v) {
    final m = asMap(v);
    return CertHints(
      certNo: asText(m['certNo']),
      dates: asStrings(m['dates']),
      dateMatched: asBoolOrNull(m['dateMatched']),
    );
  }
  final String? certNo;
  final List<String> dates;
  final bool? dateMatched;
}

/// 서버 오류 — [code] is the server's reason (cert_exists · cert_quota …).
class HikeApiError implements Exception {
  const HikeApiError(this.message, {this.code = '', this.status = 0});
  final String message;
  final String code;
  final int status;
  @override
  String toString() => message;
}

/// What a screen sees (useHikeRecords): only the signed-in member's list.
class HikeRecordsView {
  const HikeRecordsView({
    required this.records,
    required this.loading,
    required this.error,
    required this.signedIn,
    required this.ready,
  });
  final List<HikeRecord> records;
  final bool loading;
  final String error;
  final bool signedIn;

  /// This member's list has been received (absence of a record is real).
  final bool ready;
}

class HikeRecordsStore extends ChangeNotifier {
  /// [client] (tests) sends through its own [ApiClient] on the same base;
  /// otherwise the app's client is used.
  HikeRecordsStore(
    ApiClient api,
    this._auth, {
    http.Client? client,
    DateTime Function()? clock,
  }) : _api = client == null
           ? api
           : ApiClient(
               client: client,
               baseUri: api.baseUri,
               cookies: api.cookies,
               recordOwner: api.recordOwner,
               defaultTimeout: api.defaultTimeout,
             ),
       _ownsClient = client != null,
       _now = clock ?? DateTime.now {
    _offAuth = _auth.onUserChanged((_, _) {
      if (_me != owner) _reset();
    });
  }

  final ApiClient _api;
  final AuthController _auth;
  final bool _ownsClient;
  final DateTime Function() _now;
  late final VoidCallback _offAuth;

  // ── state ────────────────────────────────────────────────────────────
  String? owner;
  String? loadedFor;
  DateTime? loadedAt;
  List<HikeRecord> records = const [];
  bool loading = false;
  String error = '';

  int _generation = 0;
  int _requests = 0;
  ({String owner, int seq, Future<void> p})? _inflight;

  String? get _me => _auth.userId;

  void _set(void Function() patch) {
    patch();
    notifyListeners();
  }

  void _reset() {
    _generation += 1;
    _inflight = null;
    _set(() {
      owner = null;
      loadedFor = null;
      loadedAt = null;
      records = const [];
      loading = false;
      error = '';
    });
  }

  /// The view for [userId] (the screen's current member).
  HikeRecordsView view([String? userId]) {
    final id = userId ?? _me;
    final mine = id != null && owner == id;
    return HikeRecordsView(
      records: mine ? records : const [],
      loading: id != null && (loading || !mine),
      error: mine ? error : '',
      signedIn: id != null,
      ready: mine && loadedFor == id,
    );
  }

  /// First visit: fetch the member's list unless it is loaded or loading.
  void ensureLoaded() {
    final id = _me;
    if (id == null) return;
    if (loadedFor != id && !loading) unawaited(reload());
  }

  /// Back on the screen (resume, focus, online): fetch again after a
  /// failure, for another member, or when the list is older than 2 minutes.
  void revisit() {
    final id = _me;
    if (id == null || loading) return;
    final at = loadedAt;
    if (error.isNotEmpty ||
        loadedFor != id ||
        at == null ||
        _now().difference(at) > recordsStaleAfter) {
      unawaited(reload());
    }
  }

  // ── transport ────────────────────────────────────────────────────────

  /// The raw answer (any status) through [ApiClient.requestRaw]: the
  /// envelope carries `hints` next to `data`, and errors keep `code`.
  Future<ApiBytes> _send(
    String method,
    String path, {
    Map<String, String> headers = const {},
    Object? json,
    Uint8List? bytes,
  }) async {
    final h = {...await memberHeaders(_auth), ...headers};
    try {
      return await _api.requestRaw(
        method,
        '/member/hike-records$path',
        headers: h,
        body: json,
        bytes: bytes,
        auth: ApiAuth.none,
      );
    } on ApiException catch (e) {
      throw HikeApiError(switch (e.failure) {
        ApiFailure.timeout => ApiClient.timeoutMessage,
        ApiFailure.network => ApiClient.networkMessage,
        _ => e.message,
      });
    }
  }

  /// reply(): `{success, data, hints}` or a [HikeApiError].
  static ({Object? data, CertHints? hints}) _reply(ApiBytes res) {
    Object? j;
    try {
      j = jsonDecode(utf8.decode(res.bytes, allowMalformed: true));
    } catch (_) {
      j = {'success': false, 'message': 'HTTP ${res.status}'};
    }
    final m = asMap(j);
    final ok = res.status >= 200 && res.status < 300;
    if (!ok || m['success'] != true) {
      throw HikeApiError(
        asText(m['message']) ?? '요청을 처리하지 못했습니다.',
        code: m['code'] == null ? '' : '${m['code']}',
        status: res.status,
      );
    }
    return (
      data: m['data'],
      hints: m['hints'] is Map ? CertHints.fromJson(m['hints']) : null,
    );
  }

  Future<Object?> _call(String method, String path, {Object? json}) async =>
      _reply(await _send(method, path, json: json)).data;

  /// 다른 곳에서 올린 인증서와 부딪혔으면 목록을 새로 받는다.
  Never _refreshOnConflict(Object e, StackTrace st) {
    if (e is HikeApiError && e.code == 'cert_exists') unawaited(reload());
    Error.throwWithStackTrace(e, st);
  }

  void _upsertLocal(String? who, HikeRecord? r) {
    if (r == null || who == null || who != _me || who != owner) return;
    final rest = records.where((x) => x.id != r.id);
    final next = [r, ...rest]
      ..sort((a, b) {
        final d = b.hikeDate.compareTo(a.hikeDate);
        return d != 0 ? d : a.id.compareTo(b.id);
      });
    _set(() => records = List.unmodifiable(next));
  }

  // ── list ─────────────────────────────────────────────────────────────

  Future<void> reload() {
    final who = _me;
    if (who == null) {
      _reset();
      return Future.value();
    }
    final running = _inflight;
    if (running != null && running.owner == who && owner == who) {
      return running.p;
    }
    if (who == owner) {
      _set(() => loading = true);
    } else {
      _set(() {
        owner = who;
        loadedFor = null;
        loadedAt = null;
        records = const [];
        error = '';
        loading = true;
      });
    }
    final gen = _generation, seq = ++_requests;
    bool mine() => gen == _generation && _me == who && owner == who;
    final p = () async {
      try {
        final data = await _call('GET', '/');
        final list = asList(
          data,
        ).map(HikeRecord.fromJson).whereType<HikeRecord>().toList();
        if (mine()) {
          _set(() {
            records = List.unmodifiable(list);
            loadedFor = who;
            loadedAt = _now();
            loading = false;
            error = '';
          });
        }
      } catch (e) {
        if (mine()) {
          _set(() {
            loading = false;
            error = e is HikeApiError
                ? e.message
                : e is ApiException
                ? e.message
                : '$e';
            if (loadedFor != who) loadedFor = null;
          });
        }
      } finally {
        if (_inflight?.seq == seq) _inflight = null;
      }
    }();
    _inflight = (owner: who, seq: seq, p: p);
    return p;
  }

  // ── writes ───────────────────────────────────────────────────────────

  /// 예약 기록 저장 — create:true (「예약 완료로 표시」) keeps a stored
  /// reservation number / party instead of clearing them.
  Future<void> save(
    String date,
    String trail,
    String reservationNo,
    int? party, {
    bool create = false,
  }) async {
    final who = _me;
    final data = await _call(
      'PUT',
      '/${recordId(date, trail)}',
      json: {
        'hikeDate': date,
        'trail': trail,
        'reservationNo': reservationNo.trim(),
        'party': party,
        'create': create,
      },
    );
    _upsertLocal(who, HikeRecord.fromJson(data));
  }

  /// 기록 삭제 — [hasCert]: what the screen knows. Deleting a record the
  /// screen thinks has no certificate sends `?cert=none`; the server refuses
  /// (409 cert_exists) when one was uploaded elsewhere and the list reloads.
  Future<void> delete(String id, {required bool hasCert}) async {
    final who = _me;
    try {
      await _call('DELETE', '/$id${hasCert ? '' : '?cert=none'}');
    } catch (e, st) {
      _refreshOnConflict(e, st);
    }
    if (who != null && who == owner) {
      _set(() => records = List.unmodifiable(records.where((r) => r.id != id)));
    }
  }

  /// 공식 등정인증서 파일 올리기 (raw bytes, X-Cert-No, X-Cert-Replace).
  Future<({HikeRecord record, CertHints hints})> upload(
    String id,
    Uint8List bytes,
    String certNo, {
    bool replace = false,
  }) async {
    if (bytes.length > certMaxBytes) throw const HikeApiError(certTooLarge);
    final who = _me;
    final no = certNo.trim();
    try {
      final r = _reply(
        await _send(
          'POST',
          '/$id/certificate',
          bytes: bytes,
          headers: {
            'Content-Type': 'application/octet-stream',
            if (no.isNotEmpty) 'X-Cert-No': no,
            if (replace) 'X-Cert-Replace': '1',
          },
        ),
      );
      final rec = HikeRecord.fromJson(r.data);
      if (rec == null) throw const HikeApiError('요청을 처리하지 못했습니다.');
      _upsertLocal(who, rec);
      return (record: rec, hints: r.hints ?? const CertHints());
    } catch (e, st) {
      _refreshOnConflict(e, st);
    }
  }

  /// 올린 인증서의 번호만 고치기 (빈 값이면 지움).
  Future<HikeRecord> setCertificateNo(String id, String certNo) async {
    final who = _me;
    final rec = HikeRecord.fromJson(
      await _call('PATCH', '/$id/certificate', json: {'certNo': certNo.trim()}),
    );
    if (rec == null) throw const HikeApiError('요청을 처리하지 못했습니다.');
    _upsertLocal(who, rec);
    return rec;
  }

  Future<void> removeCertificate(String id) async {
    final who = _me;
    _upsertLocal(
      who,
      HikeRecord.fromJson(await _call('DELETE', '/$id/certificate')),
    );
  }

  /// 본인 인증서 파일 (bytes + type) — opened through a temporary file.
  Future<({Uint8List bytes, String mime})> fetchCertificate(String id) async {
    final res = await _send('GET', '/$id/certificate');
    if (res.status < 200 || res.status >= 300) {
      throw const HikeApiError('인증서 파일을 열지 못했습니다.');
    }
    return (
      bytes: res.bytes,
      mime: (res.headers['content-type'] ?? 'application/octet-stream')
          .split(';')
          .first
          .trim(),
    );
  }

  @override
  void dispose() {
    _offAuth();
    if (_ownsClient) _api.close();
    super.dispose();
  }
}

/// A separate HTTP client for the records store (tests override it); null
/// uses the app's [ApiClient].
final hikeRecordsHttpProvider = Provider<http.Client?>((ref) => null);

/// 내 탐방 기록 — one store per app.
final hikeRecordsProvider = ChangeNotifierProvider<HikeRecordsStore>(
  (ref) => HikeRecordsStore(
    ref.watch(apiClientProvider),
    ref.read(authControllerProvider),
    client: ref.watch(hikeRecordsHttpProvider),
  ),
);
