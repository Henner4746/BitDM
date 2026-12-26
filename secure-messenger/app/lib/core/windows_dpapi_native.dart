// windows_dpapi_native.dart — siehe windows_dpapi.dart. Drei Aufrufe in crypt32.dll und
// kernel32.dll, dieselben mit denselben Angaben wie flutter_secure_storage_windows 4.2.2: was das
// Paket geschrieben hat, geht hier auf, und umgekehrt.
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

final class _Blob extends Struct {
  @Uint32()
  external int laenge;
  external Pointer<Uint8> daten;
}

typedef _RufC = Int32 Function(Pointer<_Blob>, Pointer<Void>, Pointer<_Blob>, Pointer<Void>,
    Pointer<Void>, Uint32, Pointer<_Blob>);
typedef _Ruf = int Function(Pointer<_Blob>, Pointer<Void>, Pointer<_Blob>, Pointer<Void>,
    Pointer<Void>, int, Pointer<_Blob>);

/// CRYPTPROTECT_UI_FORBIDDEN: lieber ein Fehler als ein Fenster von Windows.
const _ohneFenster = 0x1;

final _crypt32 = DynamicLibrary.open('crypt32.dll');
final _localFree = DynamicLibrary.open('kernel32.dll')
    .lookupFunction<Pointer<Void> Function(Pointer<Void>), Pointer<Void> Function(Pointer<Void>)>(
        'LocalFree');

Uint8List _rufe(String name, Uint8List hinein) => using((platz) {
      final ruf = _crypt32.lookupFunction<_RufC, _Ruf>(name);
      // Nie null Bytes: dafuer gibt `calloc` keine gueltige Stelle her.
      final daten = platz<Uint8>(hinein.isEmpty ? 1 : hinein.length);
      final ein = platz<_Blob>(), aus = platz<_Blob>();
      daten.asTypedList(hinein.length).setAll(0, hinein);
      ein.ref
        ..laenge = hinein.length
        ..daten = daten;
      try {
        // OHNE DEN FEHLERCODE: bis er hier gelesen waere, hat Dart ihn womoeglich ueberschrieben.
        if (ruf(ein, nullptr, nullptr, nullptr, nullptr, _ohneFenster, aus) == 0 ||
            aus.ref.daten == nullptr) {
          throw DpapiFehler(name);
        }
        final fertig = aus.ref.daten.asTypedList(aus.ref.laenge);
        final kopie = Uint8List.fromList(fertig);
        // Eine der beiden Seiten ist immer der Klartext.
        fertig.fillRange(0, fertig.length, 0);
        _localFree(aus.ref.daten.cast());
        return kopie;
      } finally {
        daten.asTypedList(hinein.length).fillRange(0, hinein.length, 0);
      }
    }, calloc);

Uint8List dpapiZu(Uint8List klar) => _rufe('CryptProtectData', klar);
Uint8List dpapiAuf(Uint8List geheim) => _rufe('CryptUnprotectData', geheim);

/// Windows gab es nicht heraus: anderes Konto, beschaedigt, oder das Konto ist gerade nicht bereit.
class DpapiFehler implements Exception {
  const DpapiFehler(this.ruf);
  final String ruf;
  @override
  String toString() => 'DpapiFehler($ruf)';
}
