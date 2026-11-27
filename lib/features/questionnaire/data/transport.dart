/// Raw HTTP for the questionnaire's member and AI calls.
///
/// The foundation ApiClient returns only the envelope's `data` and drops the
/// response status (202 vs 200) and headers (Retry-After), which the AI job
/// flow needs, so this slot keeps a small transport of its own that resolves
/// paths against the same API base.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../auth/auth_controller.dart';
import '../../../auth/auth_providers.dart';
import '../../../auth/member_headers.dart' as auth_headers;
import '../../../core/api/api_client.dart';
import '../../../data/providers.dart';

class RawResponse {
  RawResponse(this.status, this.bytes, {Map<String, String>? headers})
    : headers = {
        for (final e in (headers ?? const <String, String>{}).entries)
          e.key.toLowerCase(): e.value,
      };

  /// JSON body helper for tests.
  factory RawResponse.json(
    int status,
    Object? body, {
    Map<String, String>? headers,
  }) => RawResponse(
    status,
    Uint8List.fromList(utf8.encode(jsonEncode(body))),
    headers: {'content-type': 'application/json', ...?headers},
  );

  final int status;
  final Uint8List bytes;
  final Map<String, String> headers;
  bool get ok => status >= 200 && status < 300;
  String? header(String name) => headers[name.toLowerCase()];
}

enum TransportFailure { timeout, cancelled, network }

class TransportException implements Exception {
  const TransportException(this.failure);
  final TransportFailure failure;
  @override
  String toString() => 'TransportException(${failure.name})';
}

abstract class RawTransport {
  Future<RawResponse> send(
    String method,
    String path, {
    Map<String, String> headers = const {},
    Object? body,
    Duration timeout = const Duration(seconds: 15),
    CancelToken? cancel,
  });
}

/// `package:http` implementation. Native requests carry no Origin header;
/// the app never spoofs the web origin.
class HttpRawTransport implements RawTransport {
  HttpRawTransport(this._client, this._resolve);
  final http.Client _client;
  final Uri Function(String path) _resolve;

  @override
  Future<RawResponse> send(
    String method,
    String path, {
    Map<String, String> headers = const {},
    Object? body,
    Duration timeout = const Duration(seconds: 15),
    CancelToken? cancel,
  }) async {
    if (cancel?.isCancelled ?? false) {
      throw const TransportException(TransportFailure.cancelled);
    }
    final abort = Completer<void>();
    var timedOut = false;
    final timer = Timer(timeout, () {
      timedOut = true;
      if (!abort.isCompleted) abort.complete();
    });
    cancel?.whenCancelled.then((_) {
      if (!abort.isCompleted) abort.complete();
    });
    final req = http.AbortableRequest(
      method,
      _resolve(path),
      abortTrigger: abort.future,
    );
    req.headers.addAll({
      'Accept': 'application/json',
      'Cache-Control': 'no-store',
      ...headers,
    });
    if (body != null) {
      req.headers.putIfAbsent('Content-Type', () => 'application/json');
      req.bodyBytes = utf8.encode(jsonEncode(body));
    }
    try {
      final sent = _client.send(req).then(http.Response.fromStream);
      final res = await Future.any<http.Response>([
        sent,
        abort.future.then<http.Response>(
          (_) => throw TransportException(
            timedOut ? TransportFailure.timeout : TransportFailure.cancelled,
          ),
        ),
      ]);
      return RawResponse(res.statusCode, res.bodyBytes, headers: res.headers);
    } on TransportException {
      rethrow;
    } on http.RequestAbortedException {
      throw TransportException(
        timedOut ? TransportFailure.timeout : TransportFailure.cancelled,
      );
    } catch (_) {
      throw const TransportException(TransportFailure.network);
    } finally {
      timer.cancel();
      if (!abort.isCompleted) abort.complete();
    }
  }
}

final questionnaireTransportProvider = Provider<RawTransport>((ref) {
  final api = ref.watch(apiClientProvider);
  final client = http.Client();
  ref.onDispose(client.close);
  return HttpRawTransport(client, api.uri);
});

/// The signed-in member as the questionnaire sees it (auth.ts authState +
/// memberHeaders + subscribeAuth). Tests provide a fake.
abstract class MemberAccess implements Listenable {
  String? get owner;
  bool get loading;

  /// JSON + Bearer headers for [owner]; throws when the session belongs to
  /// someone else or is gone.
  Future<Map<String, String>> headers(String owner);
}

class AuthMemberAccess implements MemberAccess {
  AuthMemberAccess(this._auth);
  final AuthController _auth;
  @override
  String? get owner => _auth.state.userId;
  @override
  bool get loading => _auth.state.loading;
  @override
  Future<Map<String, String>> headers(String owner) =>
      auth_headers.memberHeaders(_auth, owner);
  @override
  void addListener(VoidCallback listener) => _auth.addListener(listener);
  @override
  void removeListener(VoidCallback listener) => _auth.removeListener(listener);
}

final questionnaireMemberProvider = Provider<MemberAccess>(
  (ref) => AuthMemberAccess(ref.read(authControllerProvider)),
);

/// Thrown when an operation became obsolete (account switch, cancel,
/// closing) — callers ignore it silently.
class ObsoleteOperation implements Exception {
  const ObsoleteOperation();
  @override
  String toString() => 'ObsoleteOperation';
}

/// UTF-8 (fatal) + JSON decode, null when [bytes] exceed [maxBytes] or the
/// body is not JSON.
Object? decodeBoundedJson(Uint8List bytes, int maxBytes) {
  if (bytes.length > maxBytes) throw const FormatException('too large');
  return jsonDecode(const Utf8Decoder().convert(bytes));
}

/// A failure code (LOGIN_REQUIRED, QUESTIONNAIRE_CONFLICT …); the calling
/// module turns it into its own error with the web's message.
class CodedError implements Exception {
  const CodedError(this.code);
  final String code;
  @override
  String toString() => code;
}

/// One member request with the web's owner guard: the operation is aborted
/// when the account changes (A → B → A cannot revive it) and bounded by
/// [timeout]. Failures throw [CodedError] ([statusCode] maps a non-2xx
/// status; [unconfirmed] covers timeouts and lost connections;
/// [invalidResponse] a body that is not a success envelope) or
/// [ObsoleteOperation].
Future<({int status, Object? body})> memberRequest({
  required MemberAccess member,
  required RawTransport transport,
  required String owner,
  required String method,
  required String path,
  Object? body,
  CancelToken? parent,
  required int maxBytes,
  required String Function(int status) statusCode,
  required String unconfirmed,
  required String invalidResponse,
  bool Function(int status)? passThrough,
  Duration timeout = const Duration(seconds: 15),
}) async {
  final cancel = CancelToken();
  var aborted = false;
  void abort() {
    aborted = true;
    cancel.cancel();
  }

  if (parent?.isCancelled ?? false) abort();
  parent?.whenCancelled.then((_) => abort());
  void onAuth() {
    if (member.loading || member.owner != owner) abort();
  }

  member.addListener(onAuth);
  void assertOwner() {
    if (aborted) throw const ObsoleteOperation();
    if (owner.isEmpty || member.loading || member.owner != owner) {
      throw const CodedError('LOGIN_REQUIRED');
    }
  }

  var timedOut = false;
  final timer = Timer(timeout, () {
    timedOut = true;
    cancel.cancel();
  });
  try {
    assertOwner();
    Map<String, String> headers;
    try {
      headers = await Future.any([
        member.headers(owner),
        cancel.whenCancelled.then<Map<String, String>>(
          (_) => throw const ObsoleteOperation(),
        ),
      ]);
    } catch (_) {
      if (aborted || timedOut) rethrow;
      throw const CodedError('LOGIN_REQUIRED');
    }
    assertOwner();
    final res = await transport.send(
      method,
      path,
      headers: headers,
      body: body,
      timeout: timeout,
      cancel: cancel,
    );
    assertOwner();
    if (passThrough?.call(res.status) ?? false) {
      return (status: res.status, body: null);
    }
    if (!res.ok) throw CodedError(statusCode(res.status));
    Object? value;
    try {
      value = decodeBoundedJson(res.bytes, maxBytes);
    } catch (_) {
      throw CodedError(invalidResponse);
    }
    assertOwner();
    if (value is! Map ||
        value['success'] != true ||
        !value.containsKey('data')) {
      throw CodedError(invalidResponse);
    }
    return (status: res.status, body: value['data']);
  } catch (error) {
    if (timedOut) throw CodedError(unconfirmed);
    if (aborted) throw const ObsoleteOperation();
    if (error is CodedError) rethrow;
    throw CodedError(unconfirmed);
  } finally {
    timer.cancel();
    member.removeListener(onAuth);
  }
}
