// pruef_qr_test.dart — passt der Pruef-QR der Gegenseite, und NUR der?
//
// Der Abgleich per QR ersetzt das Vorlesen der 60 Ziffern. Er darf also
// nichts durchlassen, was beim Vorlesen auffiele: einen fremden Code, das
// eigene Spiegelbild, einen verstuemmelten Text. Und er muss den echten Code
// der Gegenseite auch dann annehmen, wenn er durch Kamera und Leser ging —
// die Schluessel stehen als Base64 darin, mit '+', '/' und '='.

import 'dart:convert';
import 'dart:typed_data';

import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/qr_bild.dart';
import 'package:bitdm/core/qr_leser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Zwei Schluessel, wie der echte Kern sie einsetzt: 32 Bytes, Base64.
final _alice = base64.encode(List<int>.generate(32, (i) => (i * 37 + 251) % 256));
final _bob = base64.encode(List<int>.generate(32, (i) => (i * 91 + 7) % 256));
final _mallory = base64.encode(List<int>.generate(32, (i) => (i * 13 + 99) % 256));

SafetyNumber _nummer(String eigen, String fremd) => SafetyNumber(
    contactId: 'egal',
    digits: '0' * 60,
    qrPayload: SafetyNumber.pruefQr(eigen, fremd));

/// Malt die Matrix als Graustufenbild, wie eine Kamera es saehe.
(Uint8List, int) _male(List<List<bool>> feld, {int modul = 5, int rand = 4}) {
  final n = feld.length;
  final kante = (n + 2 * rand) * modul;
  final bild = Uint8List(kante * kante)..fillRange(0, kante * kante, 235);
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      if (!feld[y][x]) continue;
      for (var dy = 0; dy < modul; dy++) {
        final zeile = ((y + rand) * modul + dy) * kante;
        for (var dx = 0; dx < modul; dx++) {
          bild[zeile + (x + rand) * modul + dx] = 20;
        }
      }
    }
  }
  return (bild, kante);
}

void main() {
  final beiAlice = _nummer(_alice, _bob);
  final beiBob = _nummer(_bob, _alice);

  test('der Code der Gegenseite passt, in beide Richtungen', () {
    expect(beiAlice.passtZuQr(beiBob.qrPayload), isTrue);
    expect(beiBob.passtZuQr(beiAlice.qrPayload), isTrue);
  });

  test('das eigene Spiegelbild passt NICHT', () {
    // Ein Bildschirmfoto des eigenen Codes, oder das zweite eigene Geraet im
    // selben Chat: beide zeigen dieselben Teile in derselben Reihenfolge.
    expect(beiAlice.passtZuQr(beiAlice.qrPayload), isFalse,
        reason: 'sonst bestaetigt man sich selbst');
  });

  test('ein Code mit einem anderen Schluessel passt nicht', () {
    // Mallory sitzt dazwischen: Alice hat Mallorys Schluessel statt Bobs.
    final beiAliceFalsch = _nummer(_alice, _mallory);
    expect(beiAliceFalsch.passtZuQr(beiBob.qrPayload), isFalse);
    // Und Bob sieht dasselbe von seiner Seite.
    expect(beiBob.passtZuQr(_nummer(_mallory, _bob).qrPayload), isFalse);
    // Der Code aus einem anderen Chat der Gegenseite.
    expect(beiAlice.passtZuQr(_nummer(_bob, _mallory).qrPayload), isFalse);
  });

  test('nur Pruef-QR von BitDM zaehlen', () {
    expect(SafetyNumber.istPruefQr(beiBob.qrPayload), isTrue);
    for (final fremd in [
      '',
      'muwlhp6gz5ctvhas35udstzqe3ilaay5gdceqgamn4whunuo55ji2cnf', // eine Adresse
      'WIFI:T:WPA;S:Cafe;P:geheim;;',
      'bitdm-sn:alt', // das Format vor Dezember 2026
      'bitdm-pruef:2:$_bob:$_alice', // eine spaetere Fassung
      'bitdm-pruef:1:$_bob', // ein Teil fehlt
      'bitdm-pruef:1::$_alice',
      'bitdm-pruef:1:$_bob:$_alice:mehr',
    ]) {
      expect(SafetyNumber.istPruefQr(fremd), isFalse, reason: fremd);
      expect(beiAlice.passtZuQr(fremd), isFalse, reason: fremd);
    }
  });

  test('Leerraum am Rand stoert nicht, mitten drin schon', () {
    expect(beiAlice.passtZuQr('${beiBob.qrPayload}\n'), isTrue);
    expect(beiAlice.passtZuQr(beiBob.qrPayload.replaceFirst(':', ': ')), isFalse);
  });

  test('DER RUNDLAUF: gezeigt, abgefilmt, gelesen, passt', () {
    final feld = QrBild.matrixVon(beiBob.qrPayload);
    expect(feld, isNotNull, reason: 'der Kodierer liefert nichts');
    final (bild, kante) = _male(feld!);
    final gelesen = QrLeser().lies(bild, kante, kante, kante);
    expect(gelesen, beiBob.qrPayload);
    expect(beiAlice.passtZuQr(gelesen!), isTrue);
  });
}
