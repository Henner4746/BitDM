// einladung_eingang_test.dart — wie ein Einladungslink hereinkommt und
// wartet (Paket "einladungslink_app", Dezember 2026).
//
// Das Format selbst prueft einladung_test.dart. Hier: Startargumente am
// Rechner, die Adresse der Web-Fassung, der Android-Kanal und das Warten, bis
// die App offen ist.

import 'package:bitdm/core/einladung.dart';
import 'package:bitdm/core/einladung_eingang.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const roh = 'abcd1234efgh5678';

  group('Links von aussen', () {
    test('beide Linkformen, auch mit angehaengtem Schraegstrich', () {
      expect(idAusLink(einladungsAppLink(roh)), roh);
      expect(idAusLink(einladungsLink(roh)), roh);
      expect(idAusLink('${einladungsAppLink(roh)}/'), roh);
      expect(idAusLink('  BITDM://ADD/ABCD-1234-EFGH-5678  '), roh);
    });

    test('KEIN ROHER TEXT: aus "--verbose" wird keine ID', () {
      expect(idAusLink('--verbose'), isNull);
      expect(idAusLink(roh), isNull,
          reason: 'eine nackte ID ist kein Link, den ein Programm schickt');
    });

    test('fremde, leere und kaputte Links ergeben null, ohne zu werfen', () {
      expect(idAusLink(''), isNull);
      expect(idAusLink('https://example.com/add#$roh'), isNull);
      expect(idAusLink('bitdm://loeschen/$roh'), isNull);
      expect(idAusLink('bitdm://add/'), isNull);
      expect(idAusLink('bitdm://add/%zz'), isNull,
          reason: 'ein kaputtes %-Zeichen darf die App nicht anhalten');
      expect(idAusLink('bitdm://add/${'a' * 600}'), isNull,
          reason: 'so lang ist keine ID');
      expect(idAusLink('bitdm://add/$roh?n=${'a' * 3000}'), isNull,
          reason: 'so lang ist kein Einladungslink');
    });

    test('Zusaetze spaeterer Fassungen: die ID kommt trotzdem an', () {
      expect(idAusLink('${einladungsAppLink(roh)}?n=Lisa'), roh);
      expect(idAusLink('${einladungsLink(roh)}&n=Lisa&e=x/'), roh);
      // Ein Name aus Emojis ist im Link zwoelfmal so lang.
      final name = Uri.encodeComponent('😀' * 80);
      expect(idAusLink('${einladungsLink(roh)}&n=$name'), roh);
    });

    test('Startargumente: das erste, das ein Link ist; alles andere zaehlt nicht',
        () {
      expect(idAusStartargumenten(const []), isNull);
      expect(idAusStartargumenten(const ['--verbose', 'abcd']), isNull);
      expect(
          idAusStartargumenten(['--irgendwas', einladungsAppLink(roh)]), roh);
    });
  });

  group('Adresse der Web-Fassung', () {
    test('?add=<ID> und #add=<ID>', () {
      expect(idAusWebAdresse(Uri.parse('https://bitdm.net/app/?add=$roh')),
          roh);
      expect(idAusWebAdresse(Uri.parse('https://bitdm.net/app/#add=$roh')),
          roh);
      expect(
          idAusWebAdresse(
              Uri.parse('https://bitdm.net/app/#add=ABCD-1234-EFGH-5678')),
          roh);
    });

    test('auch hinter Flutters eigenem Weg: #/?add=<ID>', () {
      expect(idAusWebAdresse(Uri.parse('https://bitdm.net/app/#/?add=$roh')),
          roh);
    });

    test('Weiteres daneben stoert nicht, auch Kaputtes nicht', () {
      for (final hinten in [
        '#add=$roh&n=Lisa',
        '#add=$roh?n=Lisa',
        '#add=$roh&n=%zz',
        '#n=%zz&add=$roh',
        '#/?x=1&add=$roh',
        '?x=1&add=$roh',
        '#add=$roh&add=zzzz9999zzzz9999',
      ]) {
        expect(idAusWebAdresse(Uri.parse('https://bitdm.net/app/$hinten')), roh,
            reason: hinten);
      }
    });

    test('ohne add, leer oder kaputt: keine Einladung', () {
      expect(idAusWebAdresse(Uri.parse('https://bitdm.net/app/')), isNull);
      expect(idAusWebAdresse(Uri.parse('https://bitdm.net/app/#/')), isNull);
      expect(idAusWebAdresse(Uri.parse('https://bitdm.net/app/?add=')), isNull);
      expect(
          idAusWebAdresse(Uri.parse('https://bitdm.net/app/#add=%zz')), isNull);
      expect(
          idAusWebAdresse(
              Uri.parse('https://bitdm.net/app/#add=https://example.com/x')),
          isNull);
    });
  });

  group('warten, bis die App offen ist', () {
    test('wartet, solange es nicht darf, und kommt genau einmal an', () {
      final e = Einladungseingang();
      var meldungen = 0;
      e.addListener(() => meldungen++);

      expect(e.nimmLink(einladungsAppLink(roh)), isTrue);
      expect(meldungen, 1);
      expect(e.wartend, roh);

      expect(e.abholen(darf: false), isNull, reason: 'gesperrt: noch nicht');
      expect(e.wartend, roh, reason: 'der Link muss bis zum Entsperren warten');

      expect(e.abholen(darf: true), roh);
      expect(e.wartend, isNull);
      expect(e.abholen(darf: true), isNull,
          reason: 'ein zweites Mal kaeme eine Einladung, die keiner schickte');
    });

    test('ein neuer Link ersetzt den wartenden; ein fremder aendert nichts',
        () {
      final e = Einladungseingang();
      e.nimmLink(einladungsAppLink(roh));
      expect(e.nimmLink('https://example.com/'), isFalse);
      expect(e.wartend, roh);
      e.nimmLink(einladungsLink('zzzz9999zzzz9999'));
      expect(e.wartend, 'zzzz9999zzzz9999');
    });

    test('vergiss: nach dem Loeschen der Identitaet wartet nichts mehr', () {
      final e = Einladungseingang()..nimmId(roh);
      e.vergiss();
      expect(e.wartend, isNull);
      expect(e.abholen(darf: true), isNull);
    });

    test('aufgehen nur offen, mit Identitaet und nicht mitten in der Einrichtung',
        () {
      bool darf({
        bool bereit = true,
        bool identitaet = true,
        bool gesperrt = false,
        String bildschirm = 'chats',
        bool beschaeftigt = false,
      }) =>
          einladungDarfAufgehen(
            bereit: bereit,
            hatIdentitaet: identitaet,
            gesperrt: gesperrt,
            bildschirm: bildschirm,
            beschaeftigt: beschaeftigt,
          );

      expect(darf(), isTrue);
      expect(darf(bildschirm: 'chat'), isTrue);
      expect(darf(bildschirm: 'id'), isTrue);
      expect(darf(bereit: false), isFalse);
      expect(darf(identitaet: false), isFalse);
      expect(darf(gesperrt: true), isFalse);
      expect(darf(beschaeftigt: true), isFalse);
      // Schritt 3 des Einstiegs zeigt sie selbst.
      expect(darf(bildschirm: 'erstkontakt'), isTrue);
      for (final s in ['onboard', 'creating', 'phrase', 'secure', 'restore']) {
        expect(darf(bildschirm: s), isFalse, reason: s);
      }
    });
  });

  group('der Android-Kanal', () {
    const kanal = MethodChannel('bitdm/einladung');
    final bote =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => bote.setMockMethodCallHandler(kanal, null));

    test('holt den Link vom Start ab und auf "neu" den naechsten', () async {
      final warteschlange = <String?>[einladungsAppLink(roh)];
      final aufrufe = <String>[];
      bote.setMockMethodCallHandler(kanal, (aufruf) async {
        aufrufe.add(aufruf.method);
        return warteschlange.isEmpty ? null : warteschlange.removeAt(0);
      });

      final angekommen = <String>[];
      Future<void> warteAuf(int anzahl) async {
        for (var i = 0; i < 50 && angekommen.length < anzahl; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      }

      final k = EinladungsKanal()..horche(angekommen.add);
      await warteAuf(1);
      expect(angekommen, [einladungsAppLink(roh)]);
      expect(aufrufe, ['holeLink']);

      // Android bringt einen neuen Link und stoesst an.
      final zweiter = einladungsLink('zzzz9999zzzz9999');
      warteschlange.add(zweiter);
      await bote.handlePlatformMessage(
          kanal.name,
          const StandardMethodCodec().encodeMethodCall(const MethodCall('neu')),
          (_) {});
      await warteAuf(2);
      expect(angekommen, [einladungsAppLink(roh), zweiter]);
      expect(aufrufe, ['holeLink', 'holeLink'],
          reason: 'abgeholt wird nur auf Anstoss, nicht laufend');

      k.schliesse();
    });

    test('ohne Kanal (Rechner, Test) wirft nichts und bringt nichts', () async {
      final angekommen = <String>[];
      await EinladungsKanal().hole(angekommen.add);
      expect(angekommen, isEmpty);
    });

    test('ein Fehler der Gegenseite haelt nichts an', () async {
      bote.setMockMethodCallHandler(
          kanal, (_) async => throw PlatformException(code: 'kaputt'));
      final angekommen = <String>[];
      await EinladungsKanal().hole(angekommen.add);
      expect(angekommen, isEmpty);
    });
  });
}
