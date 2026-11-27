import 'dart:io';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

Future<void> openCertificateFile(
  Uint8List bytes,
  String mime,
  String name,
) async {
  final dir = await getTemporaryDirectory();
  final ext = switch (mime) {
    'application/pdf' => 'pdf',
    'image/jpeg' => 'jpg',
    'image/png' => 'png',
    'image/webp' => 'webp',
    _ => 'bin',
  };
  final file = File('${dir.path}/$name.$ext');
  await file.writeAsBytes(bytes, flush: true);
  final r = await OpenFilex.open(file.path, type: mime);
  if (r.type != ResultType.done) throw Exception('인증서 파일을 열지 못했습니다.');
}
