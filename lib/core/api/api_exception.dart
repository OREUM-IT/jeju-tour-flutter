/// Why a request failed — lets screens choose copy without parsing messages.
enum ApiFailure {
  /// The server answered with `success:false` or a non-2xx status.
  server,

  /// The response was not the JSON envelope (HTML proxy page, empty body …).
  format,

  /// No connection / DNS / TLS failure.
  network,

  /// The per-request timeout elapsed.
  timeout,

  /// [CancelToken.cancel] was called.
  cancelled,

  /// A member call was made without the expected session.
  unauthenticated,
}

/// Error thrown by [ApiClient]. `message` is Korean (an i18n key on the web,
/// e.g. '요청 실패'); screens translate it with t().
class ApiException implements Exception {
  ApiException(
    this.message, {
    this.status,
    this.code,
    this.field,
    this.data,
    this.failure = ApiFailure.server,
  });

  final String message;

  /// HTTP status, when a response arrived.
  final int? status;

  /// Machine-readable `code` from the envelope (e.g. 'nickname_taken').
  final String? code;

  /// Offending input `field` from the envelope, when the server names one.
  final String? field;

  /// The envelope's `data` (validation evidence etc.).
  final Object? data;
  final ApiFailure failure;

  bool get isTimeout => failure == ApiFailure.timeout;
  bool get isCancelled => failure == ApiFailure.cancelled;
  bool get isNetwork => failure == ApiFailure.network;
  bool get isNotFound => status == 404;

  @override
  String toString() => message;
}
