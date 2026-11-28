import 'dart:io';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'cert_opener.dart';
import 'records_store.dart';

CertViewer openCertificateViewer() => _FileViewer();

class _FileViewer implements CertViewer {
  @override
  Future<void> show(Uint8List bytes, String mime, String name) async {
    final ext = switch (mime) {
      'application/pdf' => 'pdf',
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => 'bin',
    };
    OpenResult r;
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$name.$ext');
      await file.writeAsBytes(bytes, flush: true);
      r = await OpenFilex.open(file.path, type: mime);
    } catch (_) {
      throw const HikeApiError('인증서 파일을 열지 못했습니다.');
    }
    if (r.type != ResultType.done) {
      throw const HikeApiError('인증서 파일을 열지 못했습니다.');
    }
  }

  @override
  void close() {}
}
