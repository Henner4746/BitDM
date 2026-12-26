// sicherung_lesen.dart — eine Sicherung lesen, ohne sie ganz im Speicher zu haben.
//
// Der Klartext ist ein JSON (sicherung.dart). Gross sind darin nur die
// mitgesicherten Dateien, als base64 unter `dateien[…].daten`. [DateienSieb] holt
// genau diese Werte aus dem Strom und gibt sie sofort weiter; uebrig bleibt
// dasselbe JSON mit leeren Texten an ihrer Stelle, und das liest jsonDecode.
//
// NUR FUER UNSER EIGENES JSON: Schluessel ohne Escapes. Was anders aussieht,
// bleibt einfach im Rest stehen und wird gelesen wie frueher.

import 'dart:convert';
import 'dart:typed_data';

class DateienSieb {
  /// [nimm] bekommt den Inhalt der Datei Nummer n (Stelle in `dateien`) in
  /// Stuecken, oder null, wenn er kein base64 ist.
  DateienSieb(this.nimm);

  final Future<void> Function(int nummer, List<int>? stueck) nimm;

  final _rest = BytesBuilder();
  final _name = BytesBuilder();
  var _tiefe = 0;
  var _imText = false;
  var _escape = false;
  var _istWert = false;
  var _oben = '';
  var _unten = '';
  var _nummer = -1;

  /// Solange der Inhalt einer Datei kommt.
  _Datei? _datei;

  static const _anf = 0x22, _schraeg = 0x5C;

  /// Alles ausser den Dateien, wenn der Strom zu Ende ist.
  Uint8List rest() => _rest.takeBytes();

  bool get _inDatei => _tiefe == 3 && _oben == 'dateien';

  Future<void> gib(Uint8List b) async {
    var ab = 0;
    void behalte(int bis) {
      if (bis > ab) _rest.add(Uint8List.sublistView(b, ab, bis));
      ab = bis;
    }

    for (var i = 0; i < b.length; i++) {
      if (_datei case final d?) {
        final ende = b.indexOf(_anf, i);
        final bis = ende < 0 ? b.length : ende;
        await _gibWeiter(d, Uint8List.sublistView(b, i, bis), zuletzt: ende >= 0);
        if (ende < 0) return;
        _datei = null;
        _istWert = false;
        // Ab dem Anfuehrungszeichen wieder in den Rest: dort steht dann "".
        ab = ende;
        i = ende;
        continue;
      }
      final c = b[i];
      if (_imText) {
        if (_escape) {
          _escape = false;
        } else if (c == _schraeg) {
          _escape = true;
        } else if (c == _anf) {
          _imText = false;
          if (!_istWert && _tiefe == 1) _oben = latin1.decode(_name.takeBytes());
          if (!_istWert && _inDatei) _unten = latin1.decode(_name.takeBytes());
          _name.clear();
        } else if (!_istWert && (_tiefe == 1 || _inDatei)) {
          _name.addByte(c);
        }
        continue;
      }
      switch (c) {
        case _anf:
          if (_istWert && _inDatei && _unten == 'daten') {
            behalte(i + 1);
            _datei = _Datei(_nummer);
          } else {
            _imText = true;
          }
        case 0x7B: // {
          if (_tiefe == 2 && _oben == 'dateien') {
            _nummer++;
            _unten = '';
          }
          _tiefe++;
          _istWert = false;
        case 0x5B: // [
          _tiefe++;
          _istWert = false;
        case 0x7D || 0x5D: // } ]
          _tiefe--;
        case 0x3A: // :
          _istWert = true;
        case 0x2C: // ,
          _istWert = false;
      }
    }
    behalte(b.length);
  }

  Future<void> _gibWeiter(_Datei d, Uint8List stueck, {required bool zuletzt}) async {
    if (d.kaputt) return;
    try {
      d.wandler.addSlice(ascii.decode(stueck), 0, stueck.length, zuletzt);
    } on FormatException {
      d.kaputt = true;
      await nimm(d.nummer, null);
      return;
    }
    final klar = d.puffer.takeBytes();
    if (klar.isNotEmpty || zuletzt) await nimm(d.nummer, klar);
  }
}

class _Datei {
  _Datei(this.nummer);
  final int nummer;
  final puffer = BytesBuilder();
  var kaputt = false;
  late final StringConversionSink wandler =
      base64.decoder.startChunkedConversion(_InPuffer(puffer));
}

class _InPuffer extends ByteConversionSink {
  _InPuffer(this._puffer);
  final BytesBuilder _puffer;
  @override
  void add(List<int> stueck) => _puffer.add(stueck);
  @override
  void close() {}
}
