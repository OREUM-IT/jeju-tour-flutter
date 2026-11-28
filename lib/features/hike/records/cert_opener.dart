/// Opens a downloaded certificate file (records.ts openCertificate).
///
/// The viewer is prepared synchronously in the tap handler, before the fetch
/// is awaited: on the web this is `window.open('', '_blank')` (so popup
/// blockers allow it), then the tab is pointed at a Blob URL revoked after
/// 60 s, or closed if the fetch fails. On devices the bytes go to a temporary
/// file opened in the system viewer.
library;

import 'dart:typed_data';

import 'cert_opener_io.dart'
    if (dart.library.js_interop) 'cert_opener_web.dart'
    as impl;

/// A viewer opened before the certificate arrived.
abstract class CertViewer {
  /// Shows the file; throws HikeApiError('인증서 파일을 열지 못했습니다.').
  Future<void> show(Uint8List bytes, String mime, String name);

  /// The fetch failed — closes the prepared tab (web).
  void close();
}

/// Called synchronously in the tap handler. Replaced in tests.
CertViewer Function() openCertificateViewer = impl.openCertificateViewer;
