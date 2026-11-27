/// Picks the official certificate file (PDF · JPG · PNG · WEBP).
library;

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// A picked file: its size (known before reading) and its bytes.
typedef CertFile = ({int size, Future<Uint8List> Function() read});

/// Replaced in tests.
Future<CertFile?> Function() pickCertificateFile = _pick;

Future<CertFile?> _pick() async {
  final f = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
  );
  if (f == null) return null;
  final size = f.lengthSync() ?? await f.length() ?? 0;
  return (size: size, read: f.readAsBytes);
}
