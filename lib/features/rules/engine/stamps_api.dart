/// 에코 스탬프 — the member's account store (client/features/rules/
/// eco-stamps-account.ts): /api/member/eco-stamps → Supabase app_eco_stamps
/// (server only; never queried with supabase-dart).
library;

import '../../../core/api/api_client.dart';
import 'eco_stamps.dart';
import 'json.dart';

/// Builds member headers for the expected owner (lib/auth memberHeaders);
/// throws '로그인 후 이용해 주세요.' when the session is gone or changed.
typedef MemberHeaders = Future<Map<String, String>> Function(String owner);

class StampsApi {
  StampsApi(this._api, this._headers);
  final ApiClient _api;
  final MemberHeaders _headers;

  static const base = '/member/eco-stamps';

  Future<dynamic> _call(
    String method,
    String path,
    String owner, [
    Object? body,
  ]) async {
    final headers = await _headers(owner);
    return _api.request(
      method,
      '$base$path',
      body: body,
      headers: headers,
      auth: ApiAuth.none,
    );
  }

  /// 계정의 스탬프 전부.
  Future<StampBook> fetch(String owner) async =>
      sanitizeBook(jm(await _call('GET', '/', owner))?['stamps']);

  /// 찍기 — 서버가 남긴 날(이미 찍은 키면 처음 찍은 날).
  Future<String?> put(String owner, String key, String date) async => js(
    jm(
      await _call('PUT', '/${Uri.encodeComponent(key)}', owner, {'date': date}),
    )?['date'],
  );

  Future<void> delete(String owner, String key) =>
      _call('DELETE', '/${Uri.encodeComponent(key)}', owner);

  Future<void> clear(String owner) => _call('DELETE', '/', owner);

  /// 이 기기의 스탬프를 계정으로 — 계정의 스탬프 전부와 더한 수.
  Future<({StampBook stamps, int added, int limited})> import(
    String owner,
    StampBook stamps,
  ) async {
    final r = jm(await _call('POST', '/import', owner, {'stamps': stamps}));
    return (
      stamps: sanitizeBook(r?['stamps']),
      added: (jn(r?['added']) ?? 0).toInt(),
      limited: (jn(r?['limited']) ?? 0).toInt(),
    );
  }
}

/// 서버 · 로그인 오류를 화면 언어 문장으로 — the server's Korean message is
/// never shown raw.
({String key, Map<String, Object?>? vars}) stampErrorKey(Object e) {
  if (e is ApiException) {
    if (e.code == 'stamp_quota') {
      return (key: '스탬프는 {n}개까지 모을 수 있어요.', vars: {'n': stampLimit});
    }
    if (e.status == 401 || e.message == ApiClient.signInMessage) {
      return (key: '로그인이 끝났어요. 다시 로그인해 주세요.', vars: null);
    }
  }
  return (key: '스탬프를 계정에 저장하지 못했어요. 잠시 후 다시 시도해 주세요.', vars: null);
}
