/// Member-call helpers for the WP9 screens.
library;

import '../../core/api/api_client.dart';

export '../../auth/member_headers.dart' show memberAuthHeaders;

/// errMsg(e) — the Korean message key of a failure.
String errorKey(Object e) => e is ApiException
    ? e.message
    : e is StateError
    ? e.message
    : '요청을 완료하지 못했습니다. 다시 시도해 주세요.';
