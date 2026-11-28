/// /api/tickets calls (TicketWallet.tsx / TicketEditor.tsx). Every write sends
/// the ticket's current revision; a new ticket uses a client UUID v4 with
/// revision 0.
library;

import 'dart:convert';
import 'dart:typed_data';

import '../../auth/auth_controller.dart';
import '../../core/api/api_client.dart';
import '../../models/transport.dart';
import '../account/member_call.dart';
import 'ticket_model.dart';

/// Keeps the existing file (the PUT body has no `file`).
const keepFile = Object();

class TicketsApi {
  TicketsApi(this.api, this.auth);
  final ApiClient api;
  final AuthController auth;

  Future<Map<String, String>> _h() => memberAuthHeaders(auth);

  Future<List<TravelTicket>> list() async =>
      TravelTicket.listFrom(await api.get('/tickets', headers: await _h()));

  /// PUT /api/tickets/:id — [file]: [keepFile], null (remove) or a new
  /// attachment.
  Future<TravelTicket> save(
    String id,
    TicketInput input, {
    required int revision,
    Object? file = keepFile,
  }) async {
    final body = {
      ...input.toJson(),
      'revision': revision,
      if (!identical(file, keepFile))
        'file': file is TicketAttachment ? file.toJson() : null,
    };
    return TravelTicket.fromJson(
      await api.put('/tickets/$id', body, headers: await _h()),
    );
  }

  /// 휴지통으로 이동 / 복원.
  Future<void> archive(TravelTicket t, bool deleted) async => api.patch(
    '/tickets/${t.id}/archive',
    {'revision': t.revision, 'deleted': deleted},
    headers: await _h(),
  );

  /// 영구 삭제 — the server accepts it only for a trashed ticket.
  Future<void> purge(TravelTicket t) async => api.delete(
    '/tickets/${t.id}',
    body: {'revision': t.revision},
    headers: await _h(),
  );

  /// GET /api/tickets/:id/file — raw bytes.
  Future<ApiBytes> file(String id) async =>
      api.getBytes('/tickets/$id/file', headers: await _h());

  /// The flight lookup (public; the data.go.kr key stays on the server).
  Future<TransportResult<FlightInfo>> flights(
    FlightLookupKind kind,
    String date, {
    required String direction,
    required String airport,
    String? no,
  }) async {
    final p = flightLookupPath(
      kind,
      date,
      direction: direction,
      airport: airport,
      no: no,
    );
    return TransportResult.flights(await api.get(p.path, query: p.query));
  }
}

/// The real type of the bytes — the server sniffs the same magic numbers and
/// rejects a mime that does not match.
String? sniffTicketMime(Uint8List b) {
  bool at(int o, List<int> sig) {
    if (b.length < o + sig.length) return false;
    for (var i = 0; i < sig.length; i++) {
      if (b[o + i] != sig[i]) return false;
    }
    return true;
  }

  if (at(0, const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (at(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    return 'image/png';
  }
  if (at(0, const [0x52, 0x49, 0x46, 0x46]) &&
      at(8, const [0x57, 0x45, 0x42, 0x50])) {
    return 'image/webp';
  }
  if (at(0, const [0x25, 0x50, 0x44, 0x46])) return 'application/pdf';
  return null;
}

/// readFile — ≤ 2 MiB JPG/PNG/WebP/PDF as standard base64 (no data: prefix).
TicketAttachment readTicketFile(String name, Uint8List bytes) {
  final mime = sniffTicketMime(bytes);
  if (bytes.length > maxTicketFile || mime == null) {
    throw const TicketError('JPG·PNG·WebP 또는 PDF 파일을 2MB 이하로 선택해 주세요.');
  }
  final n = name.length > 180 ? name.substring(name.length - 180) : name;
  return TicketAttachment(n, mime, base64Encode(bytes));
}
