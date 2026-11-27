/// Opens a downloaded certificate file: a temporary file + the system viewer
/// on devices, a data URL in a new tab on the web (records.ts openCertificate
/// opens a blob URL).
library;

import 'dart:typed_data';

import 'cert_opener_stub.dart'
    if (dart.library.io) 'cert_opener_io.dart'
    as impl;

/// Replaced in tests.
Future<void> Function(Uint8List bytes, String mime, String name)
openCertificateFile = impl.openCertificateFile;
