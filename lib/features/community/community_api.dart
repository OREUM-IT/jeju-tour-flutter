/// /api/community calls (client/features/community/api.ts).
///
/// Guest ownership is a server-issued HttpOnly cookie
/// (`oreum_community_guest_v1`): the browser keeps it on Flutter web, and on
/// devices the shared [ApiClient]'s CommunityCookieJar stores it in secure
/// storage and sends it on every community request (reads included —
/// isOwner/liked depend on it). Every write first calls POST
/// /community/session. A signed-in member's Bearer is sent explicitly, and a
/// request whose account changed meanwhile is dropped.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_providers.dart';
import '../../core/api/api_client.dart';
import '../../core/kst.dart';
import '../../data/providers.dart';
import '../../i18n/i18n.dart';
import 'community_model.dart';

const accountChangedMessage = '로그인 상태가 변경되었습니다. 화면을 다시 열어 주세요.';
const communityFallback = '커뮤니티에 연결하지 못했습니다. 다시 시도해 주세요.';

/// The 409 for a member without a nickname (shown with a 내 계정 button).
const noNicknameMessage = '내 계정에서 회원명을 설정한 뒤 작성해 주세요.';

class CommunityException implements Exception {
  const CommunityException(this.message, {this.status});
  final String message;
  final int? status;
  @override
  String toString() => message;
}

/// boardError(e).
String boardError(Object e) => e is CommunityException
    ? e.message
    : e is ApiException
    ? e.message
    : '요청을 완료하지 못했습니다.';

class CommunityApi {
  CommunityApi(this.api, this.auth);
  final ApiClient api;
  final AuthController auth;

  /// communityRequest — [expected] is the member id captured when the work
  /// started (null = guest).
  Future<dynamic> request(
    String method,
    String path, {
    Object? body,
    Map<String, Object?>? query,
    String? expected,
    bool useExpected = false,
    CancelToken? cancel,
  }) async {
    final owner = useExpected ? expected : auth.userId;
    final token = await auth.accessToken();
    if (owner != auth.userId || (owner != null && token == null)) {
      throw const CommunityException(accountChangedMessage);
    }
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (owner != null && token != null) 'Authorization': 'Bearer $token',
    };
    dynamic data;
    try {
      data = await api.request(
        method,
        '/community$path',
        body: body,
        query: query,
        headers: headers,
        cancel: cancel,
        auth: ApiAuth.none,
      );
    } on ApiException catch (e) {
      if (owner != auth.userId) {
        throw const CommunityException(accountChangedMessage);
      }
      final server =
          e.failure == ApiFailure.server &&
          e.message != ApiClient.fallbackMessage;
      throw CommunityException(
        server ? e.message : communityFallback,
        status: e.status,
      );
    }
    if (owner != auth.userId) {
      throw const CommunityException(accountChangedMessage);
    }
    return data;
  }

  /// communityWrite — session first, then the JSON write.
  Future<dynamic> write(
    String path,
    Object body, [
    String method = 'POST',
  ]) async {
    final expected = auth.userId;
    await request(
      'POST',
      '/session',
      body: const <String, Object?>{},
      expected: expected,
      useExpected: true,
    );
    return request(
      method,
      path,
      body: body,
      expected: expected,
      useExpected: true,
    );
  }

  Future<CommunityList> list({
    String category = '',
    String region = '',
    String q = '',
    String sort = 'recent',
    int page = 1,
    CancelToken? cancel,
  }) async => CommunityList.fromJson(
    await request(
      'GET',
      '/posts',
      query: {
        'category': category,
        'region': region,
        'q': q,
        'sort': sort,
        'page': '$page',
      },
      cancel: cancel,
    ),
  );

  Future<CommunityDetail> detail(String id, {int? page}) async =>
      CommunityDetail.fromJson(
        await request(
          'GET',
          '/posts/$id',
          query: page == null ? null : {'page': '$page'},
        ),
      );
}

final communityApiProvider = Provider<CommunityApi>(
  (ref) => CommunityApi(
    ref.watch(apiClientProvider),
    ref.read(authControllerProvider),
  ),
);

/// A counter the post page bumps after a like, comment, edit or delete and
/// when the viewer goes back (CommunityDetail onChanged / the web list effect
/// that re-runs when `selected` clears). The board stays mounted under the
/// nested /community/:postId route, so it listens to this and refetches.
class CommunityChanges extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final communityChangesProvider = NotifierProvider<CommunityChanges, int>(
  CommunityChanges.new,
);

/// requestId idempotency: one UUID per content; a retry of the same content
/// reuses it so the server returns the first result instead of a duplicate.
class RequestAttempt {
  RequestAttempt({String Function()? newId})
    : _newId = newId ?? (() => const Uuid().v4()) {
    _id = _newId();
  }
  final String Function() _newId;
  String _signature = '';
  late String _id;

  /// The id to send for [signature] (a new one when the content changed).
  String idFor(String signature) {
    if (signature != _signature) {
      _signature = signature;
      _id = _newId();
    }
    return _id;
  }

  /// After success: the next content gets a new id.
  void reset() {
    _signature = '';
    _id = _newId();
  }
}

/// authorName — the member name, or 익명 / 익명 {n}.
String authorName(CommunityAuthor a, Translate t) => a.member
    ? a.name
    : a.number == null
    ? t('익명')
    : t('익명 {n}', {'n': a.number});

const _months = {
  AppLocale.en: [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ],
  AppLocale.id: [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ],
  AppLocale.ms: [
    'Januari',
    'Februari',
    'Mac',
    'April',
    'Mei',
    'Jun',
    'Julai',
    'Ogos',
    'September',
    'Oktober',
    'November',
    'Disember',
  ],
  AppLocale.th: [
    'มกราคม',
    'กุมภาพันธ์',
    'มีนาคม',
    'เมษายน',
    'พฤษภาคม',
    'มิถุนายน',
    'กรกฎาคม',
    'สิงหาคม',
    'กันยายน',
    'ตุลาคม',
    'พฤศจิกายน',
    'ธันวาคม',
  ],
  AppLocale.ru: [
    'января',
    'февраля',
    'марта',
    'апреля',
    'мая',
    'июня',
    'июля',
    'августа',
    'сентября',
    'октября',
    'ноября',
    'декабря',
  ],
  AppLocale.es: [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ],
};

/// displayDate — month name + day in Jeju time
/// (toLocaleDateString(LOCALE_TAG, {month:'long', day:'numeric'})).
String displayDate(String iso, AppLocale locale) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final w = d.toUtc().add(Kst.offset);
  final m = w.month, day = w.day;
  return switch (locale) {
    AppLocale.ko => '$m월 $day일',
    AppLocale.ja ||
    AppLocale.zh ||
    AppLocale.zhTW ||
    AppLocale.yue => '$m月$day日',
    AppLocale.en => '${_months[AppLocale.en]![m - 1]} $day',
    AppLocale.es => '$day de ${_months[AppLocale.es]![m - 1]}',
    AppLocale.vi => '$day tháng $m',
    _ => '$day ${_months[locale]![m - 1]}',
  };
}
