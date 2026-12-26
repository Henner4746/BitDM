// update_liste_test.dart — gilt eine Liste genau dann, wenn sie gelten soll?
//
// Jeder Fall hier ist einer, in dem jemand BitDM eine fremde, alte oder kaputte Datei
// unterschieben will. Der gute Fall steht einmal da, damit "wirft immer" nicht als gruen gilt.

import 'dart:convert';
import 'dart:typed_data';

import 'package:bitdm/core/update/update_liste.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/update_hilfe.dart';

void main() {
  late WegwerfSchluessel ich, fremd;
  setUpAll(() {
    ich = WegwerfSchluessel.neu();
    fremd = WegwerfSchluessel.neu();
  });

  UpdateListe lies(Uint8List roh) => UpdateListe.lies(roh, schluessel: [ich.oeffentlich]);
  Uint8List roh(String s) => latin1.encode(s);
  Matcher giltNicht(ListenGrund g) =>
      throwsA(isA<ListeGiltNicht>().having((e) => e.grund, 'grund', g));

  UpdateDatei fuer(UpdateListe l,
          {String angesagt = '3.0.1',
          String eigene = '3.0.0',
          String system = 'linux-x64',
          String name = 'bitdm-linux-x64-3.0.1.tar.gz',
          DateTime? jetzt}) =>
      l.fuer(
          angesagt: angesagt,
          eigene: eigene,
          system: system,
          name: name,
          jetzt: jetzt ?? DateTime.utc(2026, 12, 27));

  test('EINE GUTE LISTE GILT', () {
    final d = fuer(lies(unterschrieben(listenText(), ich)));
    expect((d.name, d.groesse, d.sha256),
        ('bitdm-linux-x64-3.0.1.tar.gz', 1000, '0f' * 32));
  });

  group('Unterschrift', () {
    test('EIN VERAENDERTES BYTE, WO AUCH IMMER: gilt nicht', () {
      final gut = unterschrieben(listenText(), ich);
      final ende = latin1.decode(gut).indexOf('\nende\n') + 6;
      // Jedes Byte des unterschriebenen Teils, und in der Unterschrift jedes zehnte.
      for (var i = 0; i < gut.length; i += i < ende ? 1 : 10) {
        final b = Uint8List.fromList(gut);
        // Bleibt druckbar: sonst fiele es schon an den Zeichen auf.
        b[i] = b[i] == 0x41 ? 0x42 : 0x41;
        if (b[i] == gut[i]) continue;
        expect(() => lies(b), giltNicht(ListenGrund.unterschrift), reason: 'Byte $i');
      }
    });

    test('ein fremder Schluessel, auch unter derselben Kennung', () {
      expect(() => lies(unterschrieben(listenText(), fremd)), giltNicht(ListenGrund.unterschrift));
    });

    test('gar keine', () {
      for (final hinten in ['', '\n', 'unterschrift\n', 'unterschrift abcdef01\n']) {
        expect(() => lies(roh(listenText() + hinten)), giltNicht(ListenGrund.unterschrift),
            reason: '"$hinten"');
      }
      expect(() => lies(Uint8List(0)), giltNicht(ListenGrund.unterschrift));
      expect(() => lies(roh('<html>Wartung</html>\n')), giltNicht(ListenGrund.unterschrift));
    });

    test('ZWEI, EINE DAVON UNBEKANNT: gilt, in beiden Reihenfolgen', () {
      final text = listenText();
      final andere = WegwerfSchluessel.neu(kennung: '99999999');
      final a = ich.zeile(roh(text)), b = andere.zeile(roh(text));
      expect(lies(roh('$text$a$b')).fassung, '3.0.1');
      expect(lies(roh('$text$b$a')).fassung, '3.0.1');
      expect(() => lies(roh('$text$b')), giltNicht(ListenGrund.unterschrift));
    });

    test('mehr als drei, eine leere Zeile oder Text dahinter: gilt nicht', () {
      final text = listenText(), z = ich.zeile(roh(listenText()));
      for (final h in ['$z$z$z$z', '$z\n', '\n$z', '${z}noch etwas\n', z.trimRight(), '$z ']) {
        expect(() => lies(roh('$text$h')), giltNicht(ListenGrund.unterschrift));
      }
    });

    bool gilt(Uint8List u, List<int> daten) =>
        unterschriftGilt(Uint8List.fromList(daten), u, ich.oeffentlich);

    test('zu kurz, zu lang, null, eins, groesser als der Modulus', () {
      final daten = utf8.encode('etwas');
      final gut = ich.unterschreibe(daten);
      expect(gilt(gut, daten), isTrue);
      expect(gilt(gut.sublist(1), daten), isFalse);
      expect(gilt(Uint8List.fromList([0, ...gut]), daten), isFalse);
      expect(gilt(Uint8List(256), daten), isFalse);
      expect(gilt(Uint8List(256)..[255] = 1, daten), isFalse);
      final zahl = BigInt.parse(hexVon(gut), radix: 16);
      final plus = zahl + ich.modulus;
      if (plus.bitLength <= 2048) {
        expect(gilt(ich.bytes(plus), daten), isFalse, reason: 'dieselbe Zahl, anders geschrieben');
      }
      expect(gilt(ich.bytes(ich.modulus - BigInt.one), daten), isFalse);
    });

    test('EIN ANDERS GEBAUTER BLOCK GILT NICHT, auch wenn der Pruefwert darin stimmt', () {
      final daten = utf8.encode('etwas');
      const mitNull = '3031300d060960864801650304020105000420';
      final bloecke = <String, String Function(String)>{
        // So faelschte man Unterschriften bei kleinem Exponenten: wenig Auffuellen, dafuer Muell
        // hinter dem Pruefwert.
        'Muell dahinter': (b) {
          final kern = b.substring(b.indexOf('00$mitNull'));
          return '0001${'f' * 16}$kern'.padRight(512, 'a');
        },
        'ohne NULL': (b) {
          final sha = b.substring(b.length - 64);
          final kern = '00302f300b0609608648016503040201' '0420$sha';
          return '0001${'f' * (512 - 4 - kern.length)}$kern';
        },
        'Auffuellen mit einer Luecke': (b) => b.replaceRange(100, 102, 'fe'),
        'falsche Blockart': (b) => b.replaceRange(0, 4, '0002'),
        'SHA-512 behauptet': (b) => b.replaceFirst('0402010500', '0402030500'),
      };
      for (final MapEntry(key: was, value: block) in bloecke.entries) {
        expect(gilt(ich.unterschreibe(daten, block: block), daten), isFalse, reason: was);
      }
    });
  });

  group('Form', () {
    void nicht(String text, ListenGrund g, String was) =>
        expect(() => fuer(lies(unterschrieben(text, ich))), giltNicht(g), reason: was);

    test('andere Zeichen als druckbares ASCII gibt es nicht', () {
      nicht(listenText().replaceAll('\n', '\r\n'), ListenGrund.unterschrift, 'CRLF');
      nicht(listenText(dateien: ['# äh']), ListenGrund.unterschrift, 'Umlaut');
      nicht(listenText(dateien: ['a\tb']), ListenGrund.unterschrift, 'Tabulator');
    });

    test('ueber 16 KB: gilt nicht', () {
      nicht(listenText(dateien: ['x' * updateListeHoechstens]), ListenGrund.unterschrift, '16 KB');
    });

    test('ZWEIMAL "ende": was dahinter steht, waere sonst ungeprueft', () {
      final text = listenText();
      final z = ich.zeile(roh('${text}fassung 9.9.9\nende\n'));
      expect(() => lies(roh('${text}fassung 9.9.9\nende\n$z')),
          giltNicht(ListenGrund.unterschrift));
    });

    test('Pflichtzeilen fehlen oder stehen doppelt da', () {
      nicht(listenText().replaceFirst('fassung 3.0.1\n', ''), ListenGrund.unlesbar, 'ohne Fassung');
      nicht(listenText().replaceFirst('fassung 3.0.1\n', 'fassung 3.0.1\nfassung 3.0.2\n'),
          ListenGrund.unlesbar, 'zwei Fassungen');
      nicht(listenText().replaceFirst('gueltig-bis 2027-07-15\n', ''), ListenGrund.unlesbar,
          'ohne Ablauf');
      nicht(listenText(gueltigBis: '2027-02-31'), ListenGrund.unlesbar, 'den Tag gibt es nicht');
      nicht(listenText(gueltigBis: 'immer'), ListenGrund.unlesbar, 'kein Tag');
      nicht(listenText(fassung: '3.0.1-beta'), ListenGrund.unlesbar, 'Vorabfassung');
      nicht(listenText(kopf: 'Irgendwas 1'), ListenGrund.unlesbar, 'andere Datei');
    });

    test('ein spaeteres Format: nur der Hinweis, kein Verdacht', () {
      nicht(listenText(kopf: 'BitDM-Update 2'), ListenGrund.formatZuNeu, 'Format 2');
      expect(ListenGrund.formatZuNeu.verdaechtig, isFalse);
    });

    test('unbekannte Zeilen und Systeme stoeren nicht', () {
      final l = lies(unterschrieben(
          listenText(dateien: [
            'hinweis lies mich',
            'datei toaster toast.bin 5 ${'a' * 64}',
            'datei kaputt',
            'datei linux-x64 bitdm-linux-x64-3.0.1.tar.gz 7 ${'b' * 64}',
          ]),
          ich));
      expect(fuer(l).groesse, 7);
    });

    test('DER NAME MUSS DER SEIN, DEN DIE APP SELBST BILDET', () {
      for (final name in [
        '../../.bashrc',
        '/etc/passwd',
        'bitdm-linux-x64-3.0.1.tar.gz/../x',
        'bitdm-linux-x64-3.0.2.tar.gz'
      ]) {
        nicht(listenText(dateien: ['datei linux-x64 $name 5 ${'a' * 64}']), ListenGrund.unlesbar,
            name);
      }
    });

    test('Groesse und Pruefwert muessen wie welche aussehen', () {
      const n = 'datei linux-x64 bitdm-linux-x64-3.0.1.tar.gz';
      final a = 'a' * 64;
      for (final z in [
        '$n 0 $a',
        '$n -5 $a',
        '$n 05 $a',
        '$n 5.0 $a',
        '$n 200000001 $a',
        '$n 99999999999 $a',
        '$n 5 ${'a' * 63}',
        '$n 5 ${'A' * 64}',
        '$n 5 ${'g' * 64}',
        '$n 5',
        '$n 5 $a extra',
        '$n  5 $a',
      ]) {
        nicht(listenText(dateien: [z]), ListenGrund.unlesbar, z);
      }
    });

    test('das eigene System fehlt oder steht zweimal da', () {
      nicht(listenText(dateien: ['datei mac x 5 ${'a' * 64}']), ListenGrund.nichtsFuerHier, 'fehlt');
      final z = 'datei linux-x64 bitdm-linux-x64-3.0.1.tar.gz 5 ${'a' * 64}';
      nicht(listenText(dateien: [z, z]), ListenGrund.unlesbar, 'doppelt');
    });
  });

  group('Fassung und Datum', () {
    test('NIE EINE AELTERE ODER DIESELBE, auch wenn sie echt ist', () {
      for (final (liste, eigene) in [('3.0.1', '3.0.1'), ('3.0.1', '3.0.2'), ('3.0.9', '3.0.10')]) {
        final l = lies(unterschrieben(listenText(fassung: liste), ich));
        expect(
            () => fuer(l,
                angesagt: liste, eigene: eigene, name: 'bitdm-linux-x64-$liste.tar.gz'),
            giltNicht(ListenGrund.andereFassung),
            reason: '$liste auf $eigene');
      }
    });

    test('EINE ALTE LISTE AN DER STELLE DER NEUEN: faellt auf', () {
      final l = lies(unterschrieben(listenText(fassung: '3.0.1'), ich));
      expect(() => fuer(l, angesagt: '3.0.2', name: 'bitdm-linux-x64-3.0.2.tar.gz'),
          giltNicht(ListenGrund.andereFassung));
      expect(ListenGrund.andereFassung.verdaechtig, isTrue);
    });

    test('GILT BIS ZUM ENDE DES TAGES IN UTC, danach nicht mehr', () {
      final l = lies(unterschrieben(listenText(gueltigBis: '2027-07-15'), ich));
      expect(fuer(l, jetzt: DateTime.utc(2027, 7, 15, 23, 59, 59)).groesse, 1000);
      expect(() => fuer(l, jetzt: DateTime.utc(2027, 7, 16)), giltNicht(ListenGrund.abgelaufen));
      expect(ListenGrund.abgelaufen.verdaechtig, isFalse);
      // Der letzte Tag eines Monats.
      final m = lies(unterschrieben(listenText(gueltigBis: '2027-02-28'), ich));
      expect(fuer(m, jetzt: DateTime.utc(2027, 2, 28, 12)).groesse, 1000);
      expect(() => fuer(m, jetzt: DateTime.utc(2027, 3)), giltNicht(ListenGrund.abgelaufen));
    });
  });

  test('updateFassungTaugt: aus nichts anderem wird je eine Adresse', () {
    expect(updateFassungTaugt('3.0.1'), isTrue);
    for (final f in ['3.0', '3.0.1-beta', '3.0.1+29', '../3.0.1', '3.0.1/x', '', '3.0.12345', '3.0.1\n']) {
      expect(updateFassungTaugt(f), isFalse, reason: f);
    }
  });
}
