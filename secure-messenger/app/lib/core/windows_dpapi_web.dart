// windows_dpapi_web.dart — siehe windows_dpapi.dart. Im Browser gibt es das nicht.
import 'dart:typed_data';

Uint8List dpapiZu(Uint8List klar) => throw UnsupportedError('nur unter Windows');
Uint8List dpapiAuf(Uint8List geheim) => throw UnsupportedError('nur unter Windows');
