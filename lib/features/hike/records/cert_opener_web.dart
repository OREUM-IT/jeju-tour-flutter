import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'cert_opener.dart';
import 'records_store.dart';

/// `window.open('', '_blank')` — must run inside the tap's user activation.
CertViewer openCertificateViewer() {
  JSObject? win;
  try {
    win = globalContext.callMethod<JSObject?>(
      'open'.toJS,
      ''.toJS,
      '_blank'.toJS,
    );
  } catch (_) {
    win = null;
  }
  return _TabViewer(win);
}

class _TabViewer implements CertViewer {
  _TabViewer(this._win);
  final JSObject? _win;

  @override
  Future<void> show(Uint8List bytes, String mime, String name) async {
    try {
      final blob = (globalContext['Blob']! as JSFunction)
          .callAsConstructor<JSObject>(
            <JSAny>[bytes.toJS].toJS,
            {'type': mime}.jsify(),
          );
      final urlApi = globalContext['URL']! as JSObject;
      final url = urlApi.callMethod<JSString>('createObjectURL'.toJS, blob);
      final win = _win;
      if (win != null) {
        (win['location']! as JSObject)['href'] = url;
      } else {
        (globalContext['location']! as JSObject).callMethod('assign'.toJS, url);
      }
      Timer(const Duration(seconds: 60), () {
        try {
          urlApi.callMethod('revokeObjectURL'.toJS, url);
        } catch (_) {}
      });
    } catch (_) {
      close();
      throw const HikeApiError('인증서 파일을 열지 못했습니다.');
    }
  }

  @override
  void close() {
    try {
      _win?.callMethod('close'.toJS);
    } catch (_) {}
  }
}
