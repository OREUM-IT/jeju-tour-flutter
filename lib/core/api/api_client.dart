import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'api_exception.dart';
import 'cookie_jar.dart';

export 'api_config.dart';
export 'api_exception.dart';
export 'cookie_jar.dart';

/// Returns the current Supabase access token, or null when signed out.
/// Filled in by the auth foundation (F5).
typedef BearerProvider = Future<String?> Function();

/// Cancels one or more in-flight requests (the web's AbortController).
class CancelToken {
  final _completer = Completer<void>();
  bool get isCancelled => _completer.isCompleted;
  Future<void> get whenCancelled => _completer.future;
  void cancel() {
    if (!_completer.isCompleted) _completer.complete();
  }
}

/// How the Bearer token is attached.
enum ApiAuth {
  /// Web behaviour: attach when signed in, except public GET reads.
  auto,

  /// Never attach.
  none,

  /// Always attach; throws '로그인 후 이용해 주세요.' when signed out.
  required,
}

/// A raw (non-envelope) response.
class ApiBytes {
  ApiBytes(this.bytes, {required this.status, required this.headers});
  final Uint8List bytes;
  final int status;
  final Map<String, String> headers;
  String? get contentType => headers['content-type'];

  /// File name from `Content-Disposition`, if any.
  String? get fileName {
    final cd = headers['content-disposition'];
    if (cd == null) return null;
    final star = RegExp(
      r"filename\*=UTF-8''([^;]+)",
      caseSensitive: false,
    ).firstMatch(cd);
    if (star != null) return Uri.decodeComponent(star.group(1)!.trim());
    final plain = RegExp(
      r'filename="?([^";]+)"?',
      caseSensitive: false,
    ).firstMatch(cd);
    return plain?.group(1)?.trim();
  }
}

/// Client for `https://www.oreumit.com/api/*`.
///
/// Every JSON response is the envelope `{success, data | message, code?,
/// field?}` (src/shared/types.ts ApiResponse). Failures throw [ApiException]
/// with `message ?? code ?? '요청 실패'`.
class ApiClient {
  ApiClient({
    http.Client? client,
    Uri? baseUri,
    this.bearer,
    CommunityCookieJar? cookies,
    RecordOwnerCookieJar? recordOwner,
    this.defaultTimeout = ApiConfig.defaultTimeout,
  }) : _client = client ?? http.Client(),
       baseUri = baseUri ?? ApiConfig.baseUri(),
       cookies = cookies ?? (kIsWeb ? null : CommunityCookieJar()),
       recordOwner = recordOwner ?? (kIsWeb ? null : RecordOwnerCookieJar());

  final http.Client _client;
  final Uri baseUri;
  final Duration defaultTimeout;

  /// Native community cookie jar (null on web: the browser keeps the cookie).
  final CommunityCookieJar? cookies;

  /// Native record-owner cookie jar (null on web: the browser keeps the
  /// server's cookie). Its token is made on the device and sent on every
  /// call to [baseUri], from the first one; a `Set-Cookie` in a response is
  /// still read, for a server that sends one.
  final RecordOwnerCookieJar? recordOwner;

  /// Set by F5 once Supabase is initialised.
  BearerProvider? bearer;

  static const fallbackMessage = '요청 실패';
  static const signInMessage = '로그인 후 이용해 주세요.';
  static const networkMessage = '서버에 연결할 수 없습니다. 인터넷 연결을 확인해 주세요.';
  static const timeoutMessage = '응답이 늦어지고 있어요. 잠시 후 다시 시도해 주세요.';
  static const cancelledMessage = '요청을 취소했습니다.';

  /// Resolves `path` (with or without a leading slash) against [baseUri] and
  /// appends [query]. Null query values are dropped; lists repeat the key.
  Uri uri(String path, [Map<String, Object?>? query]) {
    final rel = path.replaceFirst(RegExp(r'^/+'), '');
    final resolved = baseUri.resolve(rel);
    if (query == null || query.isEmpty) return resolved;
    final params = <String, List<String>>{};
    resolved.queryParametersAll.forEach((k, v) => params[k] = [...v]);
    query.forEach((k, v) {
      if (v == null) return;
      final values = v is Iterable ? v.map((e) => '$e') : ['$v'];
      params[k] = [...?params[k], ...values];
    });
    return resolved.replace(queryParameters: params);
  }

  Future<dynamic> get(
    String path, {
    Map<String, Object?>? query,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancel,
    ApiAuth auth = ApiAuth.auto,
    bool parseInBackground = false,
  }) => request(
    'GET',
    path,
    query: query,
    headers: headers,
    timeout: timeout,
    cancel: cancel,
    auth: auth,
    parseInBackground: parseInBackground,
  );

  Future<dynamic> post(
    String path,
    Object? body, {
    Map<String, Object?>? query,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancel,
    ApiAuth auth = ApiAuth.auto,
  }) => request(
    'POST',
    path,
    body: body,
    query: query,
    headers: headers,
    timeout: timeout,
    cancel: cancel,
    auth: auth,
  );

  Future<dynamic> put(
    String path,
    Object? body, {
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancel,
    ApiAuth auth = ApiAuth.auto,
  }) => request(
    'PUT',
    path,
    body: body,
    headers: headers,
    timeout: timeout,
    cancel: cancel,
    auth: auth,
  );

  Future<dynamic> patch(
    String path,
    Object? body, {
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancel,
    ApiAuth auth = ApiAuth.auto,
  }) => request(
    'PATCH',
    path,
    body: body,
    headers: headers,
    timeout: timeout,
    cancel: cancel,
    auth: auth,
  );

  /// DELETE, optionally with a JSON body.
  Future<dynamic> delete(
    String path, {
    Object? body,
    Map<String, Object?>? query,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancel,
    ApiAuth auth = ApiAuth.auto,
  }) => request(
    'DELETE',
    path,
    body: body,
    query: query,
    headers: headers,
    timeout: timeout,
    cancel: cancel,
    auth: auth,
  );

  /// JSON request returning the envelope's `data`.
  Future<dynamic> request(
    String method,
    String path, {
    Object? body,
    Map<String, Object?>? query,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancel,
    ApiAuth auth = ApiAuth.auto,
    bool parseInBackground = false,
  }) async {
    final h = <String, String>{'Accept': 'application/json', ...?headers};
    Uint8List? bytes;
    if (body != null) {
      h.putIfAbsent('Content-Type', () => 'application/json; charset=utf-8');
      bytes = utf8.encode(body is String ? body : jsonEncode(body));
    }
    final response = await _send(
      method,
      path,
      query: query,
      headers: h,
      bytes: bytes,
      timeout: timeout,
      cancel: cancel,
      auth: auth,
    );
    if (parseInBackground) {
      final decoded = await compute(_decodeJson, response.bodyBytes);
      return envelopeData(response.statusCode, decoded);
    }
    return parseEnvelope(response.statusCode, response.bodyBytes);
  }

  /// Uploads raw bytes (photos, GPX) and returns the envelope's `data`.
  Future<dynamic> sendBytes(
    String method,
    String path,
    Uint8List bytes, {
    required String contentType,
    Map<String, Object?>? query,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancel,
    ApiAuth auth = ApiAuth.auto,
  }) async {
    final response = await _send(
      method,
      path,
      query: query,
      headers: {
        'Accept': 'application/json',
        'Content-Type': contentType,
        ...?headers,
      },
      bytes: bytes,
      timeout: timeout,
      cancel: cancel,
      auth: auth,
    );
    return parseEnvelope(response.statusCode, response.bodyBytes);
  }

  /// Downloads raw bytes (PDF certificates, ticket files, images). A non-2xx
  /// response is parsed as an envelope so the server message is kept.
  Future<ApiBytes> getBytes(
    String path, {
    Map<String, Object?>? query,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancel,
    ApiAuth auth = ApiAuth.auto,
    String method = 'GET',
    Object? body,
  }) async {
    final h = <String, String>{...?headers};
    Uint8List? bytes;
    if (body != null) {
      h.putIfAbsent('Content-Type', () => 'application/json; charset=utf-8');
      bytes = utf8.encode(jsonEncode(body));
    }
    final response = await _send(
      method,
      path,
      query: query,
      headers: h,
      bytes: bytes,
      timeout: timeout,
      cancel: cancel,
      auth: auth,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      parseEnvelope(response.statusCode, response.bodyBytes);
      throw ApiException(
        'HTTP ${response.statusCode}',
        status: response.statusCode,
      );
    }
    return ApiBytes(
      response.bodyBytes,
      status: response.statusCode,
      headers: response.headers,
    );
  }

  /// Any status, unparsed: the status code (202 vs 200), the headers
  /// (lower-case names; Retry-After) and the body bytes, for callers that
  /// read the envelope themselves (the AI job flow, the hike-records store
  /// with its `hints`). [body] is sent as JSON, [bytes] as is with
  /// [contentType]. Only transport failures throw: [ApiException] with
  /// [ApiFailure.timeout], [ApiFailure.cancelled] or [ApiFailure.network].
  Future<ApiBytes> requestRaw(
    String method,
    String path, {
    Object? body,
    Uint8List? bytes,
    String? contentType,
    Map<String, Object?>? query,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancel,
    ApiAuth auth = ApiAuth.auto,
  }) async {
    final h = <String, String>{'Accept': 'application/json', ...?headers};
    var payload = bytes;
    if (payload != null) {
      if (contentType != null) h['Content-Type'] = contentType;
    } else if (body != null) {
      h.putIfAbsent('Content-Type', () => 'application/json; charset=utf-8');
      payload = utf8.encode(body is String ? body : jsonEncode(body));
    }
    final response = await _send(
      method,
      path,
      query: query,
      headers: h,
      bytes: payload,
      timeout: timeout,
      cancel: cancel,
      auth: auth,
    );
    return ApiBytes(
      response.bodyBytes,
      status: response.statusCode,
      headers: {
        for (final e in response.headers.entries) e.key.toLowerCase(): e.value,
      },
    );
  }

  /// Like [request], but returns the whole envelope for routes that put
  /// fields next to `data` (POST /member/profile/naver → `updated`). Errors
  /// follow the same envelope rules.
  Future<Map<String, dynamic>> requestEnvelope(
    String method,
    String path, {
    Object? body,
    Map<String, String>? headers,
    Duration? timeout,
    CancelToken? cancel,
    ApiAuth auth = ApiAuth.auto,
  }) async {
    final h = <String, String>{'Accept': 'application/json', ...?headers};
    Uint8List? bytes;
    if (body != null) {
      h.putIfAbsent('Content-Type', () => 'application/json; charset=utf-8');
      bytes = utf8.encode(body is String ? body : jsonEncode(body));
    }
    final response = await _send(
      method,
      path,
      headers: h,
      bytes: bytes,
      timeout: timeout,
      cancel: cancel,
      auth: auth,
    );
    final decoded = _decodeJson(response.bodyBytes);
    envelopeData(response.statusCode, decoded);
    return Map<String, dynamic>.from(decoded as Map);
  }

  /// `{success:true,data}` → data; anything else → [ApiException].
  static dynamic parseEnvelope(int status, List<int> bodyBytes) =>
      envelopeData(status, _decodeJson(bodyBytes));

  /// Envelope rules applied to an already decoded body (null = not JSON).
  static dynamic envelopeData(int status, Object? decoded) {
    if (decoded is! Map) {
      throw ApiException(
        'HTTP $status',
        status: status,
        failure: ApiFailure.format,
      );
    }
    final ok = status >= 200 && status < 300 && decoded['success'] == true;
    if (ok) return decoded['data'];
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    final message = text(decoded['message']);
    final code = text(decoded['code']);
    throw ApiException(
      message ?? code ?? fallbackMessage,
      status: status,
      code: code,
      field: text(decoded['field']),
      data: decoded['data'],
      failure: ApiFailure.server,
    );
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, Object?>? query,
    required Map<String, String> headers,
    Uint8List? bytes,
    Duration? timeout,
    CancelToken? cancel,
    ApiAuth auth = ApiAuth.auto,
  }) async {
    if (cancel?.isCancelled ?? false) {
      throw ApiException(cancelledMessage, failure: ApiFailure.cancelled);
    }
    final target = uri(path, query);
    final hasAuthHeader = headers.keys.any(
      (k) => k.toLowerCase() == 'authorization',
    );
    if (!hasAuthHeader && auth != ApiAuth.none) {
      final skip = auth == ApiAuth.auto && ApiConfig.isPublicRead(method, path);
      if (!skip) {
        final token = await bearer?.call();
        if (token != null && token.isNotEmpty) {
          headers['Authorization'] = 'Bearer $token';
        } else if (auth == ApiAuth.required) {
          throw ApiException(
            signInMessage,
            status: 401,
            failure: ApiFailure.unauthenticated,
          );
        }
      }
    }
    // Native only (both jars are null on web). Longest path first, as a
    // browser orders them: the community cookie on /community paths (once
    // the server has issued one), the device-made record-owner cookie on
    // every call to the API base.
    final community = ApiConfig.isCommunityPath(path) ? cookies : null;
    final owner = ApiConfig.isUnderBase(baseUri, target) ? recordOwner : null;
    final ownerSent = await owner?.token();
    _addCookies(headers, [
      ?await community?.cookieHeader(),
      if (ownerSent != null) '${owner!.name}=$ownerSent',
    ]);

    final abort = Completer<void>();
    var timedOut = false;
    final timer = Timer(timeout ?? defaultTimeout, () {
      timedOut = true;
      if (!abort.isCompleted) abort.complete();
    });
    cancel?.whenCancelled.then((_) {
      if (!abort.isCompleted) abort.complete();
    });
    final req = http.AbortableRequest(
      method.toUpperCase(),
      target,
      abortTrigger: abort.future,
    );
    req.headers.addAll(headers);
    if (bytes != null) req.bodyBytes = bytes;
    try {
      final sent = _client.send(req).then(http.Response.fromStream);
      final response = await Future.any<http.Response>([
        sent,
        abort.future.then<http.Response>((_) => throw const _Aborted()),
      ]);
      final setCookie = response.headers['set-cookie'];
      await community?.absorb(setCookie);
      await owner?.absorb(setCookie, sent: ownerSent);
      return response;
    } on _Aborted {
      throw _abortError(timedOut);
    } on http.RequestAbortedException {
      throw _abortError(timedOut);
    } on http.ClientException {
      throw ApiException(networkMessage, failure: ApiFailure.network);
    } finally {
      timer.cancel();
      if (!abort.isCompleted) abort.complete();
    }
  }

  /// Puts the jar cookies in the request's one `Cookie` header
  /// (`a=1; b=2`). A caller-supplied `Cookie` header stays in front, and a
  /// cookie it names itself is not added a second time.
  static void _addCookies(Map<String, String> headers, List<String> pairs) {
    if (pairs.isEmpty) return;
    final key = headers.keys.firstWhere(
      (k) => k.toLowerCase() == 'cookie',
      orElse: () => 'Cookie',
    );
    String nameOf(String pair) => pair.split('=').first.trim();
    final own = [
      for (final part in (headers[key] ?? '').split(';'))
        if (part.trim().isNotEmpty) part.trim(),
    ];
    final named = own.map(nameOf).toSet();
    headers[key] = [
      ...own,
      ...pairs.where((p) => !named.contains(nameOf(p))),
    ].join('; ');
  }

  ApiException _abortError(bool timedOut) => timedOut
      ? ApiException(timeoutMessage, failure: ApiFailure.timeout)
      : ApiException(cancelledMessage, failure: ApiFailure.cancelled);

  void close() => _client.close();
}

/// UTF-8 + JSON decode; null when the body is not JSON. Top-level so it can
/// run in a background isolate ([compute]) for large catalogues.
Object? _decodeJson(List<int> bodyBytes) {
  try {
    return jsonDecode(utf8.decode(bodyBytes, allowMalformed: true));
  } on FormatException {
    return null;
  }
}

class _Aborted implements Exception {
  const _Aborted();
}
