import 'dart:typed_data';

import 'package:url_launcher/url_launcher.dart';

Future<void> openCertificateFile(
  Uint8List bytes,
  String mime,
  String name,
) async {
  final ok = await launchUrl(
    Uri.dataFromBytes(bytes, mimeType: mime),
    webOnlyWindowName: '_blank',
  );
  if (!ok) throw Exception('인증서 파일을 열지 못했습니다.');
}
