// leuchtfeuer_anzahl_test.dart — Dart und Kotlin muessen dieselbe Zahl kennen.
//
// DER FEHLER, DEN ES BIS 2.3.1 GAB: NahfunkKanal.kt nimmt
// hoechstens WERBUNG_BYTES / LEUCHTFEUER_BYTES = 120 / 6 = 20 Leuchtfeuer je
// Werbung an und lehnt alles darueber mit FORM ab. nahbereich.dart schickte
// bis zu 40 — so hatte es die erste Messung ergeben, bevor die Leuchtwerbung
// verbindbar wurde. Der Kommentar in Kotlin sagte ebenfalls 40. Ab dem 21.
// Nahkontakt ging deshalb GAR KEINE Werbung mehr hinaus, und das Telefon war
// fuer alle unsichtbar, nicht nur fuer die zu vielen.
//
// Kein Test sah das, weil die Funk-Attrappe jede Laenge annimmt. Deshalb
// zweierlei: die Zahl wird aus der Kotlin-Datei gerechnet und verglichen, und
// eine strenge Attrappe weist ab wie der native Teil.

import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/core/nah/leuchtfeuer.dart';
import 'package:bitdm/core/nah/nahbereich.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/funk_attrappe.dart';

const _kotlin = 'android/app/src/main/kotlin/com/bitdm/bitdm/NahfunkKanal.kt';
const _pcBruecke = '../tools/pc_kontakt/pc_funk_bruecke.py';

int _konstante(String quelle, String name) {
  final m = RegExp('const val $name = (\\d+)').firstMatch(quelle);
  if (m == null) fail('$name steht nicht mehr in $_kotlin');
  return int.parse(m.group(1)!);
}

/// Weist ab wie NahfunkKanal.kt `werbeAn`: mehr als [grenze] ist FORM.
class StrengerFunk extends FunkAttrappe {
  StrengerFunk(this.grenze);
  final int grenze;
  int abgelehnt = 0;

  @override
  Future<void> werbeAn(List<Uint8List> l) async {
    if (l.length > grenze) {
      abgelehnt++;
      throw FunkFehler('FORM', 'hoechstens $grenze Leuchtfeuer je Werbung');
    }
    await super.werbeAn(l);
  }
}

void main() {
  late String kotlin;

  setUpAll(() {
    kotlin = File(_kotlin).readAsStringSync();
  });

  test('Dart sendet je Werbung genau so viele, wie Kotlin annimmt', () {
    final bytes = _konstante(kotlin, 'WERBUNG_BYTES');
    final je = _konstante(kotlin, 'LEUCHTFEUER_BYTES');
    expect(je, leuchtfeuerLaenge);
    expect(Nahbereich.jeWerbung, bytes ~/ je,
        reason: 'NahfunkKanal.kt nimmt ${bytes ~/ je} an; wer mehr schickt, '
            'bekommt FORM und das Telefon ist fuer alle unsichtbar');
  });

  test('der Kommentar an JE_WERBUNG nennt die richtige Zahl', () {
    // Er sagte 40, waehrend 20 galt. Ein falscher Kommentar an genau der
    // Zahl, die zwei Sprachen teilen, ist die Einladung, sie falsch zu
    // uebernehmen.
    final zeile = kotlin
        .split('\n')
        .firstWhere((z) => z.contains('const val JE_WERBUNG ='));
    expect(zeile.trim().endsWith('// ${Nahbereich.jeWerbung}'), isTrue,
        reason: zeile);
  });

  test('der Vorgabewert im Funkzustand ist derselbe', () {
    // Schickt eine alte Fassung des nativen Teils das Feld nicht mit, nimmt
    // Dart diesen Wert an. Er war 40.
    expect(Funkzustand.vonKarte(const {}).jeWerbung, Nahbereich.jeWerbung);
  });

  group('AB 21 NAHKONTAKTEN BLEIBT DAS TELEFON SICHTBAR', () {
    for (final anzahl in [19, 20, 21, 40, 41, 63]) {
      test('$anzahl Kontakte', () async {
        final funk = StrengerFunk(_konstante(kotlin, 'WERBUNG_BYTES') ~/
            _konstante(kotlin, 'LEUCHTFEUER_BYTES'));
        final nah = Nahbereich(
            funk: funk,
            uhr: () => DateTime.utc(2026, 10, 18, 12),
            wechselAlle: const Duration(milliseconds: 5));
        await nah.starte(
          kontakte: [
            for (var i = 0; i < anzahl; i++)
              NahKontakt(
                adresse: 'K$i',
                identitaet: Uint8List.fromList(List.filled(32, i + 1)),
                geheimnis: Uint8List.fromList(List.filled(32, 100 + i)),
              )
          ],
          eigenerOeffentlicher: Uint8List.fromList(List.filled(32, 7)),
        );
        await Future<void>.delayed(const Duration(milliseconds: 60));
        await nah.dispose();

        expect(funk.abgelehnt, 0,
            reason: 'jede abgelehnte Werbung ist eine Zeit, in der man fuer '
                'niemanden sichtbar ist');
        expect(funk.werbungen, isNotEmpty);
        final alle = <String>{
          for (final w in funk.werbungen)
            for (final l in w) l.join(',')
        };
        expect(alle, hasLength(anzahl),
            reason: 'reihum kommt jeder Kontakt dran');
      });
    }
  });

  test('DIE FUNKKENNUNGEN SIND AUF TELEFON UND PC DIESELBEN', () {
    // Der Uebergang auf Funkrahmen-Fassung 2 haengt an neuen Kennungen
    // (NahfunkKanal.kt, LEUCHTFEUER). Der PC-Kontakt (pc_funk_bruecke.py)
    // muss sie mitziehen, sonst sieht er die Telefone nicht mehr.
    final py = File(_pcBruecke).readAsStringSync();
    for (final kennung in ['0000b27d', '0000b282', '0000b283']) {
      expect(kotlin.contains('$kennung-0000-1000-8000-00805f9b34fb'), isTrue,
          reason: '$kennung fehlt in $_kotlin');
      expect(py.contains('$kennung-0000-1000-8000-00805f9b34fb'), isTrue,
          reason: '$kennung fehlt in $_pcBruecke');
    }
    for (final alt in ['0000b17d', '0000b182', '0000b183']) {
      expect(kotlin.contains(alt), isFalse,
          reason: 'die Kennung bis 2.3.1 ($alt) darf nicht mehr benutzt '
              'werden: alte und neue App verstehen sich nicht, und beide '
              'hielten Nachrichten fuer zugestellt');
      expect(py.contains(alt), isFalse);
    }
  });
}
