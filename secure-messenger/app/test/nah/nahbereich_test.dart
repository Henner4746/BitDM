// nahbereich_test.dart — aus einem Sechser einen Kontakt, aus einem Kontakt
// ein Geraet.
//
// Diese Schicht ist die einzige im Naheteil, die BEIDES kennt: die Kontakte
// mit ihren Schluesseln und die Bluetooth-Adressen. Genau deshalb sitzen hier
// die Fehler, die man auf zwei Telefonen sieht und im Test nicht — wenn man
// den Test nicht schreibt.
//
// Sechs Sorten Fehler werden geprueft:
//   1. Jemanden erkennen, den man nicht kennt (oder umgekehrt nicht erkennen).
//   2. Jemanden fuer erreichbar halten, der laengst weg ist.
//   3. Jemanden fuer erreichbar halten, nur weil irgendwo sein Leuchtfeuer zu
//      sehen ist. Dagegen steht die Gegenprobe.
//   4. Einen Rahmen glauben, der nicht echt ist oder schon einmal da war.
//   5. Mehr aussenden, als in eine Werbung passt — der native Teil weist das
//      ab, und dann geht gar nichts mehr hinaus.
//   6. Beim Fensterwechsel stehenbleiben. Der faellt am Schreibtisch nie auf,
//      weil kein Test 15 Minuten laeuft.

import 'dart:async';
import 'dart:typed_data';

import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/core/nah/leuchtfeuer.dart';
import 'package:bitdm/core/nah/nahbereich.dart';
import 'package:bitdm/core/nah/rahmen.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';

import '../support/funk_attrappe.dart';
import '../support/funk_partner.dart';

class Teilnehmer {
  Teilnehmer(this.paar, this.oeffentlich, this.adresse);

  final SimpleKeyPair paar;
  final Uint8List oeffentlich;
  final String adresse;

  static Future<Teilnehmer> neu(String adresse) async {
    final paar = await X25519().newKeyPair();
    final pub = await paar.extractPublicKey();
    return Teilnehmer(paar, Uint8List.fromList(pub.bytes), adresse);
  }

  Future<Uint8List> geheimnisMit(Teilnehmer a) =>
      Leuchtfeuer.gemeinsamesGeheimnis(
          eigenerSchluessel: paar, fremderOeffentlicher: a.oeffentlich);
}

void main() {
  late Teilnehmer ich;
  late Teilnehmer anna;
  late Teilnehmer bert;
  late Teilnehmer fremder;
  late FunkAttrappe funk;
  late Nahbereich nah;

  /// Die Uhr des Tests. Ohne sie liefe kein Fenster- und kein Fristtest.
  var jetzt = DateTime.utc(2026, 7, 26, 12, 0);

  Future<NahKontakt> kontakt(Teilnehmer t) async => NahKontakt(
        adresse: t.adresse,
        identitaet: t.oeffentlich,
        geheimnis: await ich.geheimnisMit(t),
      );

  /// Das Leuchtfeuer, das [t] gerade aussendet, damit WIR ihn finden.
  Future<Uint8List> seinesFuerUns(Teilnehmer t) async => Leuchtfeuer.eigenesFuer(
        geheimnis: await t.geheimnisMit(ich),
        eigenerOeffentlicher: t.oeffentlich,
        zeit: jetzt,
      );

  /// [t] als Telefon am Funk, das unter [geraet] wirbt.
  ///
  /// [anhaengen] heisst: es beantwortet unsere Proben. Ohne Anhaengen ist es
  /// nur ein Rahmenbauer.
  Future<FunkPartner> partner(Teilnehmer t,
      {String geraet = 'AA:11', bool anhaengen = true}) async {
    final p = FunkPartner(
      geheimnis: await t.geheimnisMit(ich),
      seiner: t.oeffentlich,
      unserer: ich.oeffentlich,
      geraet: geraet,
    );
    if (anhaengen) p.haengeAn(funk, () => jetzt);
    return p;
  }

  Future<void> warteBis(bool Function() fertig) async {
    for (var i = 0; i < 200 && !fertig(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  /// Ein paar Runden der Ereignisschleife: Probe hinaus, Antwort herein,
  /// Antwort geoeffnet. Wer danach nachsieht, sieht das Ergebnis.
  Future<void> ruhe() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }

  setUp(() async {
    jetzt = DateTime.utc(2026, 7, 26, 12, 0);
    ich = await Teilnehmer.neu('ICH');
    anna = await Teilnehmer.neu('ANNA');
    bert = await Teilnehmer.neu('BERT');
    fremder = await Teilnehmer.neu('FREMD');
    funk = FunkAttrappe();
    nah = Nahbereich(
      funk: funk,
      uhr: () => jetzt,
      vergessenNach: const Duration(seconds: 90),
      wechselAlle: const Duration(milliseconds: 20),
      warteFrist: const Duration(milliseconds: 300),
    );
  });

  tearDown(() async {
    await nah.dispose();
    await funk.dispose();
  });

  Future<void> starte(List<Teilnehmer> kontakte) async {
    await nah.starte(
      kontakte: [for (final k in kontakte) await kontakt(k)],
      eigenerOeffentlicher: ich.oeffentlich,
    );
  }

  /// [t] taucht an [geraet] auf und beantwortet die Probe.
  Future<void> zeigt(Teilnehmer t, String geraet) async {
    funk.sieh(Gesehen(
        geraet: geraet, rssi: -40, leuchtfeuer: [await seinesFuerUns(t)]));
    await warteBis(() => nah.inReichweite.contains(t.adresse));
  }

  Uint8List fuellbyte(int n) => Uint8List.fromList(List.filled(6, n));

  group('Erkennen', () {
    test('das Leuchtfeuer eines Kontakts wird ihm zugeordnet', () async {
      await starte([anna, bert]);
      final a = await partner(anna);
      funk.sieh(Gesehen(
        geraet: 'AA:11',
        rssi: -40,
        // So kommt es wirklich an: ein echtes Leuchtfeuer zwischen
        // Fuellbytes.
        leuchtfeuer: [
          fuellbyte(1), await seinesFuerUns(anna), fuellbyte(2),
        ],
      ));
      await ruhe();
      expect(a.proben, 1, reason: 'erst eine Probe, dann ein Eintrag');
      expect(nah.inReichweite, ['ANNA']);
    });

    test('EIN FREMDER BLEIBT UNSICHTBAR', () async {
      // Nicht "wird ignoriert", sondern: es gibt gar nichts zu erkennen. Das
      // gemeinsame Geheimnis fehlt, also steht sein Leuchtfeuer in keiner
      // Tabelle. Genau das ist der Grund, warum nicht die Adresse ausgesendet
      // wird. Und es geht nicht einmal eine Probe hinaus.
      await starte([anna]);
      funk.sieh(Gesehen(
        geraet: 'FF:FF',
        rssi: -40,
        leuchtfeuer: [await seinesFuerUns(fremder)],
      ));
      await ruhe();
      expect(nah.inReichweite, isEmpty);
      expect(funk.gesendet, isEmpty);
    });

    test('reine Fuellbytes ergeben niemanden', () async {
      await starte([anna, bert]);
      funk.sieh(Gesehen(
        geraet: 'AA:11', rssi: -40,
        leuchtfeuer: [for (var i = 0; i < 20; i++) fuellbyte(i)],
      ));
      await ruhe();
      expect(nah.inReichweite, isEmpty);
    });

    test('wechselt jemand die Bluetooth-Adresse, folgt der Eintrag', () async {
      // Android wechselt die Adresse regelmaessig. Wer stattdessen einen
      // zweiten Eintrag anlegte, schickte spaeter an eine Adresse, die es
      // nicht mehr gibt. Seit der Gegenprobe folgt er erst, wenn die neue
      // Adresse die Probe beantwortet hat.
      await starte([anna]);
      await partner(anna, geraet: 'AA:11');
      await partner(anna, geraet: 'BB:22');
      await zeigt(anna, 'AA:11');
      funk.sieh(Gesehen(
          geraet: 'BB:22', rssi: -50, leuchtfeuer: [await seinesFuerUns(anna)]));
      await ruhe();

      expect(nah.inReichweite, ['ANNA']);
      await nah.schicke('ANNA', Uint8List.fromList([1]));
      expect(funk.gesendet.single.geraet, 'BB:22');
      expect(funk.gesendet.single.offen?.typ, Nahtyp.umschlag);
    });
  });

  group('Die Gegenprobe', () {
    // Ein Leuchtfeuer ist oeffentlich. Erreichbar ist erst, wer die Probe
    // beantwortet; `EV:IL` ist hier immer ein Geraet, das das nicht kann.

    test('EIN LEUCHTFEUER ALLEIN MACHT NIEMANDEN ERREICHBAR',
        () async {
      await starte([anna]);
      final gemeldet = <String>[];
      final abo = nah.neuInReichweite.listen(gemeldet.add);

      funk.sieh(Gesehen(
          geraet: 'EV:IL', rssi: -30, leuchtfeuer: [await seinesFuerUns(anna)]));
      await ruhe();

      expect(nah.inReichweite, isEmpty);
      expect(nah.bereitFuer('ANNA'), isFalse);
      expect(gemeldet, isEmpty,
          reason: 'sonst stiesse der Kern den Nachversand an EV:IL an');
      await expectLater(nah.schicke('ANNA', Uint8List.fromList([1])),
          throwsA(isA<FunkFehler>()));

      // Was hinausging: genau eine Probe, versiegelt.
      expect(funk.gesendet, hasLength(1));
      expect(funk.gesendet.single.geraet, 'EV:IL');
      final a = await partner(anna, anhaengen: false);
      expect((await a.oeffne(funk.gesendet.single.umschlag, jetzt))!.typ,
          Nahtyp.probe,
          reason: 'lesbar nur fuer die echte Anna');
      await abo.cancel();
    });

    test('...AUCH NICHT, WENN ES IMMER WIEDER AUFTAUCHT', () async {
      await starte([anna]);
      final l = await seinesFuerUns(anna);
      for (var i = 0; i < 30; i++) {
        funk.sieh(Gesehen(geraet: 'EV:IL', rssi: -30, leuchtfeuer: [l]));
        await Future<void>.delayed(Duration.zero);
      }
      await ruhe();
      expect(nah.inReichweite, isEmpty);
      expect(funk.gesendet, hasLength(1),
          reason: 'eine Probe je Abstand, nicht eine je Werbung');
    });

    test('EIN BEWIESENES GERAET BLEIBT ZIEL', () async {
      // Anna ist da und bewiesen. Daneben zeigt noch ein Geraet ihr
      // Leuchtfeuer, naeher und spaeter gesehen.
      await starte([anna]);
      await partner(anna, geraet: 'AA:11');
      await zeigt(anna, 'AA:11');

      funk.sieh(Gesehen(
          geraet: 'EV:IL', rssi: -20, leuchtfeuer: [await seinesFuerUns(anna)]));
      await ruhe();
      funk.gesendet.clear();

      await nah.schicke('ANNA', Uint8List.fromList([7]));
      expect(funk.gesendet.single.geraet, 'AA:11');
    });

    test('EINE ANTWORT MIT DER FALSCHEN FRAGE BEWEIST NICHTS', () async {
      await starte([anna]);
      final a = await partner(anna)..antwortet = false;
      funk.sieh(Gesehen(
          geraet: 'AA:11', rssi: -40, leuchtfeuer: [await seinesFuerUns(anna)]));
      await ruhe();
      expect(a.proben, 1);

      // Echt versiegelt, aber mit anderen 16 Byte.
      funk.empfange(Eingegangen(a.absender,
          await a.rahmen(Nahtyp.probeAntwort, Uint8List(16), jetzt)));
      await ruhe();
      expect(nah.inReichweite, isEmpty);

      // Die Gegenprobe: mit der richtigen Frage geht es.
      funk.empfange(Eingegangen(a.absender,
          await a.rahmen(Nahtyp.probeAntwort, a.letzteFrage!, jetzt)));
      await ruhe();
      expect(nah.inReichweite, ['ANNA']);
    });

    test('EINE ANTWORT ZAEHLT NICHT NOCH EINMAL', () async {
      // Die neue Probe hat eine neue Frage, und der Rahmen selbst steht schon
      // in der Nonce-Liste.
      await starte([anna]);
      await partner(anna, geraet: 'AA:11');
      final gehoert = <Eingegangen>[];
      final abo = funk.eingang.listen(gehoert.add);
      await zeigt(anna, 'AA:11');
      await abo.cancel();
      expect(gehoert, hasLength(1));

      jetzt = jetzt.add(const Duration(seconds: 91)); // Anna ist weg
      expect(nah.inReichweite, isEmpty);
      funk.sieh(Gesehen(
          geraet: 'EV:IL', rssi: -30, leuchtfeuer: [await seinesFuerUns(anna)]));
      await ruhe();
      funk.empfange(gehoert.single);
      await ruhe();
      expect(nah.inReichweite, isEmpty);
    });

    test('NACH DER FRIST WIRD NEU GEFRAGT, mit neuer Frage', () async {
      await starte([anna]);
      final a = await partner(anna)..antwortet = false;
      final l = await seinesFuerUns(anna);
      funk.sieh(Gesehen(geraet: 'AA:11', rssi: -40, leuchtfeuer: [l]));
      await ruhe();
      final erste = a.letzteFrage!;

      a.antwortet = true;
      jetzt = jetzt.add(const Duration(seconds: 21)); // ueber probeFrist
      funk.sieh(Gesehen(geraet: 'AA:11', rssi: -40, leuchtfeuer: [l]));
      await ruhe();
      expect(a.proben, 2);
      expect(listEquals(a.letzteFrage, erste), isFalse);
      expect(nah.inReichweite, ['ANNA']);
    });

    test('WIR BEANTWORTEN SELBST EINE PROBE — an das Geraet, an dem wir sie '
        'sehen', () async {
      await starte([anna]);
      final a = await partner(anna, geraet: 'AA:11');
      funk.sieh(Gesehen(
          geraet: 'AA:11', rssi: -40, leuchtfeuer: [await seinesFuerUns(anna)]));
      await ruhe();
      funk.gesendet.clear();

      final frage = Uint8List.fromList(List.generate(16, (i) => 200 + i));
      funk.empfange(
          Eingegangen(a.absender, await a.rahmen(Nahtyp.probe, frage, jetzt)));
      await warteBis(() => funk.gesendet.isNotEmpty);

      final g = funk.gesendet.single;
      expect(g.geraet, 'AA:11',
          reason: 'nicht an die Absenderadresse: unter der wirbt Anna nicht');
      expect(g.offen?.typ, Nahtyp.probeAntwort);
      expect(g.offen?.inhalt, frage);
    });

    test('EINE PROBE VON EINEM, DEN WIR NICHT SEHEN, bleibt unbeantwortet',
        () async {
      await starte([anna]);
      final a = await partner(anna, anhaengen: false);
      funk.empfange(Eingegangen(a.absender,
          await a.rahmen(Nahtyp.probe, Uint8List(16), jetzt)));
      await ruhe();
      expect(funk.gesendet, isEmpty);
    });

    test('schickeSonder WARTET AUF EINE LAUFENDE PROBE', () async {
      // Anna hat uns schon bewiesen und fragt nach dem Buendel; unsere Probe
      // an sie ist noch unterwegs. Ohne Warten ginge die Antwort ins Leere.
      await starte([anna]);
      final a = await partner(anna)..antwortet = false;
      funk.sieh(Gesehen(
          geraet: 'AA:11', rssi: -40, leuchtfeuer: [await seinesFuerUns(anna)]));
      await ruhe();

      final gesendet = nah.schickeSonder(
          'ANNA', Nahtyp.buendelAntwort, Uint8List.fromList([1, 2]));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      funk.empfange(Eingegangen(a.absender,
          await a.rahmen(Nahtyp.probeAntwort, a.letzteFrage!, jetzt)));
      await gesendet;

      expect(funk.gesendet.single.offen?.typ, Nahtyp.buendelAntwort);
    });

    test('...UND GIBT NACH DER FRIST AUF, ohne etwas zu senden', () async {
      await starte([anna]);
      (await partner(anna)).antwortet = false;
      funk.sieh(Gesehen(
          geraet: 'AA:11', rssi: -40, leuchtfeuer: [await seinesFuerUns(anna)]));
      await ruhe();

      Object? fehler;
      try {
        await nah.schickeSonder(
            'ANNA', Nahtyp.buendelAntwort, Uint8List.fromList([1]));
      } catch (e) {
        fehler = e;
      }
      expect(fehler, isA<FunkFehler>());
      expect((fehler! as FunkFehler).nichtsHinaus, isTrue,
          reason: 'sicher nichts hinaus, die Wegwahl soll es nicht als '
              'mehrdeutig vermerken');
      expect(funk.gesendet, isEmpty);
    });
  });

  group('In Reichweite bleiben', () {
    test('nach der Frist ist jemand nicht mehr da', () async {
      await starte([anna]);
      await partner(anna);
      await zeigt(anna, 'AA:11');
      expect(nah.bereit, isTrue);

      jetzt = jetzt.add(const Duration(seconds: 91));
      expect(nah.bereit, isFalse);
      expect(nah.inReichweite, isEmpty);
    });

    test('bereit ist falsch, bevor ueberhaupt jemand gesehen wurde', () async {
      await starte([anna]);
      expect(nah.bereit, isFalse);
    });

    test('an jemanden, der nicht da ist, wird nicht geschickt', () async {
      await starte([anna]);
      await expectLater(
        nah.schicke('ANNA', Uint8List.fromList([1])),
        throwsA(isA<FunkFehler>()),
      );
      expect(funk.gesendet, isEmpty);
    });

    test('nach dem Halten ist niemand mehr in Reichweite', () async {
      await starte([anna]);
      await partner(anna);
      await zeigt(anna, 'AA:11');
      await nah.halt();
      expect(nah.bereit, isFalse);
      expect(funk.allesAusGerufen, isTrue);
    });

    test('NACH DEM VERGESSEN wird nichts mehr angenommen, beantwortet oder '
        'gesendet, auch bevor der Funk aus ist', () async {
      await starte([anna]);
      final a = await partner(anna);
      await zeigt(anna, 'AA:11');
      final umschlaege = <NahUmschlag>[];
      final abo = nah.eingang.listen(umschlaege.add);
      final frage = Uint8List.fromList(List.generate(16, (i) => i));
      final probe = await a.rahmen(Nahtyp.probe, frage, jetzt);
      final post = await a.rahmen(Nahtyp.umschlag, Uint8List(5), jetzt);
      funk.gesendet.clear();

      // Diese zwei sind schon da und werden gerade geoeffnet, dieser Versand
      // wird gerade versiegelt.
      funk.empfange(Eingegangen(a.absender, probe));
      funk.empfange(Eingegangen(a.absender, post));
      await Future<void>.microtask(() {});
      final versand = nah.schicke('ANNA', Uint8List(5));
      final gescheitert = expectLater(versand, throwsA(isA<FunkFehler>()));
      nah.vergiss();
      final werbungen = funk.werbungen.length;
      await gescheitert;

      // Und das hier kommt danach.
      funk.empfange(Eingegangen(
          a.absender, await a.rahmen(Nahtyp.umschlag, Uint8List(6), jetzt)));
      funk.sieh(Gesehen(
          geraet: 'BB:22', rssi: -40, leuchtfeuer: [await seinesFuerUns(anna)]));
      await ruhe();
      expect(umschlaege, isEmpty);
      expect(funk.gesendet, isEmpty);
      expect(nah.bereit, isFalse);
      expect(funk.werbungen, hasLength(werbungen));
      await abo.cancel();
    });

    test('WAEHREND DES AUFBAUS ANGEHALTEN: der Funk bleibt aus', () async {
      final k = await kontakt(anna);
      // Gleich am Anfang und mitten im Werben.
      for (final beimWerben in [false, true]) {
        funk.werbungen.clear();
        final tor = funk.werbeTor = beimWerben ? Completer<void>() : null;
        final aufbau = nah.starte(
            kontakte: [k], eigenerOeffentlicher: ich.oeffentlich);
        final gescheitert = expectLater(aufbau, throwsA(isA<FunkFehler>()));
        if (beimWerben) await warteBis(() => funk.werbungen.isNotEmpty);
        await nah.halt();
        tor?.complete();
        await gescheitert;
        expect(nah.laeuft, isFalse);
        expect(funk.suchtGerade, isFalse);
        expect(funk.postfachOffen, isFalse);
      }

      // Und beim naechsten Mal geht es wieder.
      funk.werbeTor = null;
      await starte([anna]);
      await partner(anna);
      await zeigt(anna, 'AA:11');
      expect(nah.bereitFuer('ANNA'), isTrue);
    });
  });

  group('Aussenden', () {
    test('je Kontakt ein eigenes Leuchtfeuer', () async {
      await starte([anna, bert]);
      expect(funk.werbungen.single, hasLength(2));
      // Und sie sind verschieden — ein gemeinsames koennte jeder Kontakt
      // weitergeben.
      final w = funk.werbungen.single;
      expect(w[0], isNot(w[1]));
    });

    test('OHNE KONTAKTE WIRD NICHT GEFUNKT', () async {
      // Eine Werbung aus reinen Fuellbytes waere Funkverkehr ohne jeden
      // Zweck — Akku und Anwesenheit fuer nichts.
      await starte([]);
      expect(funk.werbungen, isEmpty);
      expect(funk.suchtGerade, isFalse);
      expect(funk.postfachOffen, isFalse);
    });

    test('MEHR ALS ZWANZIG KONTAKTE gehen reihum hinaus', () async {
      // 120 Byte je Werbung, seit sie verbindbar ist (NahfunkKanal.kt,
      // WERBUNG_BYTES). Wer mehr schickt, bekommt FORM und sendet dann gar
      // nichts mehr — die Funktion faellt vollstaendig aus, nicht teilweise.
      // Bis 2.3.1 stand hier 40, und dieser Test pruefte genau die
      // falsche Zahl: gegen die Attrappe, die alles annimmt.
      final viele = <Teilnehmer>[];
      for (var i = 0; i < 25; i++) {
        viele.add(await Teilnehmer.neu('K$i'));
      }
      await starte(viele);

      expect(funk.werbungen.single, hasLength(Nahbereich.jeWerbung),
          reason: 'nie mehr als in eine Werbung passt');
      expect(Nahbereich.jeWerbung, 20);

      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(funk.werbungen.length, greaterThan(1),
          reason: 'die restlichen fuenf muessen auch drankommen');
      for (final w in funk.werbungen) {
        expect(w, hasLength(Nahbereich.jeWerbung));
      }
      // Und reihum heisst: jeder kommt einmal dran.
      final gesehen = <String>{
        for (final w in funk.werbungen)
          for (final l in w) l.join(',')
      };
      expect(gesehen, hasLength(25));
    });

    test('beim Fensterwechsel wird neu gerechnet und neu ausgesendet',
        () async {
      await starte([anna]);
      final vorher = funk.werbungen.single.single;

      jetzt = jetzt.add(const Duration(minutes: 16));
      // Auf den Takt warten statt eine feste Zeit: unter Last (die ganze
      // Sammlung nebeneinander) reichten 60 ms nicht immer.
      await warteBis(() => funk.werbungen.length > 1);

      expect(funk.werbungen.length, greaterThan(1),
          reason: 'mit einem veralteten Leuchtfeuer findet einen niemand mehr');
      expect(funk.werbungen.last.single, isNot(vorher));
    });

    test('AN DER FENSTERGRENZE VERLIERT MAN NIEMANDEN', () async {
      // Der Fall, den eine ueberlebende Mutation aufgedeckt hat.
      //
      // Die Tabelle deckt drei Fenster ab (f-1, f, f+1) — genau damit zwei
      // Telefone mit leicht verschiedenen Uhren sich an der Grenze nicht
      // verlieren. Wer beim Zuordnen auf genaue Gleichheit des Fensters
      // besteht, wirft sie trotzdem weg, sobald die Grenze ueberschritten ist,
      // und erkennt bis zum naechsten Takt niemanden. Alle 15 Minuten eine
      // blinde Luecke, die am Schreibtisch nie auffaellt.
      //
      // Der Takt ist hier absichtlich lang: sonst baute er die Tabelle sofort
      // neu und der Test prueft nichts.
      final langsam = Nahbereich(
        funk: funk,
        uhr: () => jetzt,
        wechselAlle: const Duration(minutes: 10),
      );
      await langsam.starte(
        kontakte: [await kontakt(anna)],
        eigenerOeffentlicher: ich.oeffentlich,
      );
      await partner(anna);

      jetzt = jetzt.add(const Duration(minutes: 16)); // ein Fenster weiter
      funk.sieh(Gesehen(
          geraet: 'AA:11', rssi: -40, leuchtfeuer: [await seinesFuerUns(anna)]));
      await warteBis(() => langsam.inReichweite.isNotEmpty);

      expect(langsam.inReichweite, ['ANNA'],
          reason: 'die Tabelle deckt dieses Fenster noch ab — Leuchtfeuer UND '
              'Rahmen aus dem naechsten Fenster');
      await langsam.dispose();
    });

    test('zwei Fenster spaeter aber nicht mehr', () async {
      // Die Gegenprobe. Ohne Grenze wuerde ein aufgezeichnetes Leuchtfeuer
      // beliebig lange gelten.
      final langsam = Nahbereich(
        funk: funk,
        uhr: () => jetzt,
        wechselAlle: const Duration(minutes: 10),
      );
      await langsam.starte(
        kontakte: [await kontakt(anna)],
        eigenerOeffentlicher: ich.oeffentlich,
      );
      final altes = await seinesFuerUns(anna);

      jetzt = jetzt.add(const Duration(minutes: 31)); // zwei Fenster weiter
      funk.sieh(Gesehen(geraet: 'AA:11', rssi: -40, leuchtfeuer: [altes]));
      await ruhe();

      expect(langsam.inReichweite, isEmpty);
      expect(funk.gesendet, isEmpty, reason: 'nicht einmal eine Probe');
      await langsam.dispose();
    });

    test('nach dem Fensterwechsel wird auch RICHTIG erkannt', () async {
      // Die Gegenprobe zur Tabelle: sie muss mitwandern, sonst sendet man
      // zwar neu aus, findet aber niemanden mehr.
      await starte([anna]);
      await partner(anna);
      jetzt = jetzt.add(const Duration(minutes: 16));
      await Future<void>.delayed(const Duration(milliseconds: 60));

      await zeigt(anna, 'AA:11');
      expect(nah.inReichweite, ['ANNA']);
    });
  });

  group('Hereinkommende Rahmen', () {
    test('ein Umschlag wird MIT ABSENDER durchgereicht', () async {
      // Der Absender steht NICHT im Umschlag. Er kommt aus der Marke, und der
      // Schluessel beweist ihn.
      await starte([anna]);
      final a = await partner(anna, anhaengen: false);

      final kommt = nah.eingang.first;
      funk.empfange(Eingegangen(a.absender,
          await a.rahmen(Nahtyp.umschlag, Uint8List.fromList([1, 2, 3]), jetzt)));
      final u = await kommt;
      expect(u.von, 'ANNA');
      expect(u.umschlag, Uint8List.fromList([1, 2, 3]));
    });

    test('...auch von jemandem, den wir gerade nicht sehen', () async {
      // Wer schreibt, ist offensichtlich da. Die Frist beantwortet die Frage
      // "kann ich dorthin senden" — hier ist die Frage eine andere, und wer
      // sie mit derselben Frist beantwortet, verliert eine Nachricht, die
      // schon angekommen ist.
      await starte([anna]);
      await partner(anna);
      await zeigt(anna, 'AA:11');
      jetzt = jetzt.add(const Duration(seconds: 91));

      final a = await partner(anna, anhaengen: false);
      final kommt = nah.eingang.first;
      funk.empfange(Eingegangen(
          a.absender, await a.rahmen(Nahtyp.umschlag, Uint8List.fromList([9]), jetzt)));
      expect((await kommt).von, 'ANNA');
    });

    test('EIN RAHMEN DER ERSTEN FASSUNG WIRD VERWORFEN', () async {
      // Marke, Typ, Inhalt: so baut ihn eine App bis 2.3.1. Er loest nichts
      // aus, auch nicht mit einer bekannten Marke.
      await starte([anna]);
      final marke = await seinesFuerUns(anna);
      var umschlaege = 0;
      var sonder = 0;
      final a1 = nah.eingang.listen((_) => umschlaege++);
      final a2 = nah.sonderpost.listen((_) => sonder++);

      funk.empfange(Eingegangen(
          'EV:IL', Uint8List.fromList([...marke, Nahtyp.buendelAnfrage])));
      funk.empfange(Eingegangen('EV:IL',
          Uint8List.fromList([...marke, Nahtyp.umschlag, ...List.filled(80, 7)])));
      funk.empfange(Eingegangen('ZZ:99', Uint8List.fromList([1, 2, 3])));
      await ruhe();

      expect(umschlaege, 0);
      expect(sonder, 0);
      expect(funk.gesendet, isEmpty);
      await a1.cancel();
      await a2.cancel();
    });

    test('EIN GEFAELSCHTER RAHMEN MIT ECHTER MARKE WIRD VERWORFEN', () async {
      // Die Marke ist oeffentlich, das Geheimnis nicht. Wer mit einem anderen
      // Geheimnis versiegelt, kommt durch die Form, aber nicht durch das Tag.
      await starte([anna]);
      final echt = await partner(anna, anhaengen: false);
      final gefaelscht = FunkPartner(
        geheimnis: Uint8List(32),
        seiner: anna.oeffentlich,
        unserer: ich.oeffentlich,
      );
      var sonder = 0;
      final abo = nah.sonderpost.listen((_) => sonder++);

      final r = await gefaelscht.rahmen(Nahtyp.buendelAnfrage, Uint8List(0), jetzt);
      // Die echte Marke drauf, sonst prueft der Test nur die Tabelle.
      r.setAll(0, await echt.leuchtfeuer(jetzt));
      funk.empfange(Eingegangen('EV:IL', r));
      await ruhe();
      expect(sonder, 0);

      // Die Gegenprobe: der echte Rahmen kommt durch.
      funk.empfange(Eingegangen(echt.absender,
          await echt.rahmen(Nahtyp.buendelAnfrage, Uint8List(0), jetzt)));
      await ruhe();
      expect(sonder, 1);
      await abo.cancel();
    });

    test('DERSELBE RAHMEN ZWEIMAL: er gilt nur einmal', () async {
      // Er ist echt, nur nicht neu. Die Nonce steht schon in der Liste.
      await starte([anna]);
      final a = await partner(anna, anhaengen: false);
      final r = await a.rahmen(Nahtyp.buendelAnfrage, Uint8List(0), jetzt);
      var sonder = 0;
      final abo = nah.sonderpost.listen((_) => sonder++);

      funk.empfange(Eingegangen(a.absender, r));
      await ruhe();
      funk.empfange(Eingegangen('EV:IL', r));
      funk.empfange(Eingegangen(a.absender, Uint8List.fromList(r)));
      await ruhe();

      expect(sonder, 1);
      await abo.cancel();
    });

    test('auch ein Umschlag kommt nur einmal', () async {
      await starte([anna]);
      final a = await partner(anna, anhaengen: false);
      final r = await a.rahmen(Nahtyp.umschlag, Uint8List.fromList([4, 2]), jetzt);
      var kam = 0;
      final abo = nah.eingang.listen((_) => kam++);
      for (var i = 0; i < 3; i++) {
        funk.empfange(Eingegangen(a.absender, r));
      }
      await ruhe();
      expect(kam, 1);
      await abo.cancel();
    });

    test('ein Rahmen von einem Fremden kommt nicht an', () async {
      // Er kann versiegeln, was er will — mit seinem eigenen Geheimnis. Seine
      // Marke steht in keiner Tabelle.
      await starte([anna]);
      final f = await partner(fremder, anhaengen: false);
      var kam = 0;
      final abo = nah.eingang.listen((_) => kam++);
      funk.empfange(Eingegangen(
          f.absender, await f.rahmen(Nahtyp.umschlag, Uint8List.fromList([1]), jetzt)));
      await ruhe();
      expect(kam, 0);
      await abo.cancel();
    });

    test('UNSER EIGENER RAHMEN, ZURUECKGESPIEGELT, kommt nicht an', () async {
      // Was wir an Anna schicken, traegt UNSERE Marke fuer Anna. Die steht
      // nicht in unserer Tabelle (die fuehrt Annas Marken fuer uns), und der
      // Schluessel hat die andere Richtung.
      await starte([anna]);
      await partner(anna);
      await zeigt(anna, 'AA:11');
      await nah.schicke('ANNA', Uint8List.fromList([5]));
      var kam = 0;
      final abo = nah.eingang.listen((_) => kam++);
      funk.empfange(Eingegangen('EV:IL', funk.gesendet.single.umschlag));
      await ruhe();
      expect(kam, 0);
      await abo.cancel();
    });

    test('ZWEI KONTAKTE AUF EINEM GERAET: jeder Rahmen hat seinen Absender',
        () async {
      // Marke und Schluessel sagen, wer geschrieben hat; am Geraet wird nichts
      // geraten.
      await starte([anna, bert]);
      final a = await partner(anna, anhaengen: false);
      final b = await partner(bert, anhaengen: false);
      final von = <String>[];
      final abo = nah.eingang.listen((u) => von.add(u.von));
      funk.empfange(Eingegangen('AA:11',
          await a.rahmen(Nahtyp.umschlag, Uint8List.fromList([1]), jetzt)));
      funk.empfange(Eingegangen('AA:11',
          await b.rahmen(Nahtyp.umschlag, Uint8List.fromList([2]), jetzt)));
      await ruhe();
      expect(von, ['ANNA', 'BERT']);
      await abo.cancel();
    });

    test('...und an BEIDE laesst sich senden', () async {
      // Beim Senden steht die Adresse fest und das Geraet wird zu ihr
      // gesucht — das ist eindeutig. Beide bekommen ihre eigene Probe.
      await starte([anna, bert]);
      await partner(anna);
      await partner(bert);
      funk.sieh(Gesehen(geraet: 'AA:11', rssi: -40, leuchtfeuer: [
        await seinesFuerUns(anna),
        await seinesFuerUns(bert),
      ]));
      await warteBis(() => nah.inReichweite.length == 2);
      expect(nah.inReichweite, ['ANNA', 'BERT']);

      await nah.schicke('ANNA', Uint8List.fromList([1]));
      await nah.schicke('BERT', Uint8List.fromList([2]));
      expect(funk.gesendet, hasLength(2));
      expect(funk.gesendet.every((g) => g.geraet == 'AA:11'), isTrue);
      expect(funk.gesendet.map((g) => g.offen?.inhalt.single), [1, 2],
          reason: 'jeder Rahmen mit dem Schluessel seines Empfaengers');
    });

    test('Buendel-Anfragen gehen in die Sonderpost, Proben nicht', () async {
      await starte([anna]);
      final a = await partner(anna, anhaengen: false);
      final typen = <int>[];
      final abo = nah.sonderpost.listen((p) => typen.add(p.typ));
      funk.empfange(Eingegangen(a.absender,
          await a.rahmen(Nahtyp.buendelAnfrage, Uint8List(0), jetzt)));
      funk.empfange(Eingegangen(a.absender,
          await a.rahmen(Nahtyp.probe, Uint8List(16), jetzt)));
      funk.empfange(Eingegangen(a.absender,
          await a.rahmen(Nahtyp.probeAntwort, Uint8List(16), jetzt)));
      funk.empfange(Eingegangen(
          a.absender, await a.rahmen(99, Uint8List(1), jetzt)));
      await ruhe();
      expect(typen, [Nahtyp.buendelAnfrage, 99]);
      await abo.cancel();
    });
  });

  group('Wer neu in Reichweite kommt', () {
    test('wird EINMAL gemeldet, nicht bei jeder Werbung', () async {
      // Eine Werbung kommt mehrmals je Sekunde und je Geraet. Wer daran den
      // Nachversand haengt, haengt ihn an einen Dauerstrom — und schickt
      // dieselbe Liste im Sekundentakt noch einmal durch.
      await starte([anna]);
      await partner(anna);
      final gemeldet = <String>[];
      final abo = nah.neuInReichweite.listen(gemeldet.add);

      final l = await seinesFuerUns(anna);
      for (var i = 0; i < 5; i++) {
        funk.sieh(Gesehen(geraet: 'AA:11', rssi: -40, leuchtfeuer: [l]));
        await ruhe();
      }

      expect(gemeldet, ['ANNA']);
      await abo.cancel();
    });

    test('ERST NACH DER PROBE, nicht schon beim Leuchtfeuer', () async {
      await starte([anna]);
      final a = await partner(anna)..antwortet = false;
      final gemeldet = <String>[];
      final abo = nah.neuInReichweite.listen(gemeldet.add);
      funk.sieh(Gesehen(
          geraet: 'AA:11', rssi: -40, leuchtfeuer: [await seinesFuerUns(anna)]));
      await ruhe();
      expect(gemeldet, isEmpty);

      funk.empfange(Eingegangen(a.absender,
          await a.rahmen(Nahtyp.probeAntwort, a.letzteFrage!, jetzt)));
      await ruhe();
      expect(gemeldet, ['ANNA']);
      await abo.cancel();
    });

    test('WAR SIE WEG UND KOMMT WIEDER, wird sie erneut gemeldet', () async {
      // Der eigentliche Zweck. Ohne diesen Uebergang erfaehrt niemand ueber
      // dieser Schicht, dass ein Weg aufgegangen ist — und mit "nur in der
      // Naehe" gibt es sonst nichts, was einen Nachversand anstiesse.
      await starte([anna]);
      await partner(anna);
      final gemeldet = <String>[];
      final abo = nah.neuInReichweite.listen(gemeldet.add);

      await zeigt(anna, 'AA:11');

      jetzt = jetzt.add(const Duration(seconds: 91)); // sie war weg
      await zeigt(anna, 'AA:11');

      expect(gemeldet, ['ANNA', 'ANNA']);
      await abo.cancel();
    });
  });

  test('das Postfach steht offen, sobald es laeuft', () async {
    await starte([anna]);
    expect(funk.postfachOffen, isTrue);
    expect(funk.suchtGerade, isTrue);
  });

  test('was hinausgeht, ist versiegelt', () async {
    await starte([anna]);
    await partner(anna);
    await zeigt(anna, 'AA:11');
    await nah.schicke('ANNA', Uint8List.fromList(List.filled(50, 0x41)));
    final r = funk.gesendet.single.umschlag;
    expect(r[leuchtfeuerLaenge], Funkrahmen.kennung);
    expect(r.length, 50 + Funkrahmen.aufschlag);
    expect(r.sublist(Funkrahmen.kopfLaenge).where((b) => b == 0x41).length,
        lessThan(10),
        reason: '50 mal "A" saehe man');
  });
}
