// weiterreichen_test.dart — Du → Fremder → Freund, mit gespielten Handys.
//
// Die Handys stehen auf einem Weg (support/handyfeld.dart). `du` und `freund`
// sind immer weiter auseinander, als ein Sprung reicht; was ankommt, kam ueber
// jemand anderen.

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bitdm/core/nah/leuchtfeuer.dart';
import 'package:bitdm/core/nah/reisepaket.dart';
import 'package:bitdm/core/nah/rucksack.dart';
import 'package:bitdm/core/nah/weiterreichen.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/rucksack_ablage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/handyfeld.dart';

const _s = Duration(seconds: 1);
const _min = Duration(minutes: 1);

void main() {
  final r = Random(11);

  test('DER SCHALTER IST VOREINGESTELLT AUS', () {
    expect(Weiterreichen(ablage: SpeicherAblage()).fuerAndere, isFalse);
  });

  group('Die Kette: Du, Fremder, Freund', () {
    late Feld feld;
    late Handy du, fremder, freund;
    late Uint8List post;

    setUp(() async {
      feld = Feld();
      du = await feld.handy('du', ort: 0);
      fremder = await feld.handy('fremder', ort: 90);
      freund = await feld.handy('freund', ort: 180);
      await feld.freunde(du, freund);
      post = umschlag(r);
    });

    test('ohne den Fremden kommt nichts an', () async {
      feld.handys.remove(fremder);
      await du.w.sende('freund', post, 'n1');
      await feld.laufe(_min * 10);
      expect(freund.angekommen, isEmpty);
    });

    test('ES KOMMT AN: einmal, unveraendert, mit dem richtigen Absender',
        () async {
      expect(await du.w.sende('freund', post, 'n1'), Reisebescheid.unterwegs);
      await feld.laufe(_min);
      expect(freund.angekommen, hasLength(1));
      expect(freund.angekommen.single.von, 'du');
      expect(freund.angekommen.single.umschlag, post);
      expect(fremder.angekommen, isEmpty);
    });

    test('DIE BESTAETIGUNG KOMMT ZURUECK, und alle Kopien sind weg', () async {
      await du.w.sende('freund', post, 'n1');
      await feld.laufe(_s * 30);
      expect(fremder.traegt, 1);
      await feld.laufe(_min * 3);
      expect(du.zugestellt, ['n1']);
      expect([du.traegt, fremder.traegt, freund.traegt], [0, 0, 0]);
      // Und es faengt nicht von vorn an.
      feld.luft.clear();
      await feld.laufe(_min * 10);
      expect(feld.luft, isEmpty);
      expect(freund.angekommen, hasLength(1));
    });

    test('in beide Richtungen, mehrere auf einmal', () async {
      for (var i = 0; i < 5; i++) {
        await du.w.sende('freund', umschlag(r), 'hin$i');
        await freund.w.sende('du', umschlag(r), 'her$i');
      }
      await feld.laufe(_min * 5);
      expect(freund.angekommen, hasLength(5));
      expect(du.angekommen, hasLength(5));
      expect(du.zugestellt.toSet(), {for (var i = 0; i < 5; i++) 'hin$i'});
      expect(freund.zugestellt.toSet(), {for (var i = 0; i < 5; i++) 'her$i'});
    });

    test('dieselbe Nachricht zweimal abgeschickt ergibt ein Paket', () async {
      await du.w.sende('freund', post, 'n1');
      await du.w.sende('freund', post, 'n1');
      expect(du.traegt, 1);
    });

    test('keine Bestaetigung, bevor der Kern die Nachricht hat', () async {
      freund.verarbeitet = false;
      await du.w.sende('freund', post, 'n1');
      await feld.laufe(_min * 10);
      expect(freund.angekommen, hasLength(1));
      expect(du.zugestellt, isEmpty);
      freund.w.verarbeitet(freund.angekommen.single);
      await feld.laufe(_min * 3);
      expect(du.zugestellt, ['n1']);
    });
  });

  group('Vergessen', () {
    late Feld feld;
    late Handy du, freund;

    setUp(() async {
      feld = Feld();
      du = await feld.handy('du', ort: 0);
      freund = await feld.handy('freund', ort: 0);
      await feld.freunde(du, freund);
    });

    test('es ist SOFORT nichts mehr im Speicher, und die Ablage bleibt, wie sie '
        'ist', () async {
      await du.w.sende('freund', umschlag(r), 'n1');
      final vorher = du.ablage.lade();
      expect(vorher.pakete.single.kennung, 'n1');
      du.w.vergiss();
      expect(du.w.rucksack.pakete, isEmpty);
      expect(du.w.rucksack.gemerkt, isEmpty);
      expect(du.w.lohnt('jemand'), isFalse);
      expect(du.w.angebot('jemand'), isNull);
      expect(du.w.quittungenFuer('jemand'), isNull);
      expect(await du.w.sende('freund', umschlag(r), 'n2'),
          Reisebescheid.ausgeschaltet);
      final danach = du.ablage.lade();
      expect(danach.pakete.map((p) => p.kennung), ['n1']);
      expect(danach.gemerkt, hasLength(1));
    });

    test('MITTEN IM EINPACKEN: es wird nichts mehr abgelegt', () async {
      var abgelegt = 0;
      for (var n = 0; n < 40; n++) {
        final h = await feld.handy('h$n', ort: 0);
        await feld.freunde(h, freund);
        final fertig = h.w.sende('freund', umschlag(r), 'n');
        for (var i = 0; i < n; i++) {
          await Future<void>.microtask(() {});
        }
        final stand = h.ablage.lade().pakete.length;
        h.w.vergiss();
        await fertig;
        expect(h.ablage.lade().pakete, hasLength(stand), reason: 'Schritt $n');
        expect(h.w.rucksack.pakete, isEmpty, reason: 'Schritt $n');
        abgelegt += stand;
      }
      expect(abgelegt, lessThan(40), reason: 'GEGENPROBE: mittendrin erwischt');
    });

    test('MITTEN IM OEFFNEN: es kommt nichts mehr heraus', () async {
      var heraus = 0;
      for (var n = 0; n < 40; n++) {
        final von = await feld.handy('von$n', ort: 0);
        final an = await feld.handy('an$n', ort: 0);
        await feld.freunde(von, an);
        await von.w.sende('an$n', umschlag(r), 'n');
        final wunsch = (await an.w.nimm('von', von.w.angebot('an')!)).single;
        final paket = (await von.w.nimm('an', wunsch)).single;
        final fertig = an.w.nimm('von', paket);
        for (var i = 0; i < n; i++) {
          await Future<void>.microtask(() {});
        }
        final stand = an.ablage.lade().pakete.length;
        an.w.vergiss();
        await fertig;
        expect(an.ablage.lade().pakete, hasLength(stand), reason: 'Schritt $n');
        expect(an.w.rucksack.pakete, isEmpty, reason: 'Schritt $n');
        heraus += stand;
      }
      expect(heraus, lessThan(40), reason: 'GEGENPROBE: mittendrin erwischt');
    });

    test('ein neuer Kern an derselben Ablage macht weiter', () async {
      await du.w.sende('freund', umschlag(r), 'n1');
      du.w.vergiss();
      // MIT DER UHR DES TESTS: mit der echten lief dieser Test am 26.12.2026 ab.
      final neu = Weiterreichen(ablage: du.ablage, fuerAndere: true, uhr: () => feld.zeit);
      expect(neu.unterwegs('n1'), isTrue);
      expect(neu.angebot('jemand'), isNotNull);
    });
  });

  group('Der Fremde laeuft', () {
    test('ER TRIFFT DEN FREUND ERST SPAETER und bringt die Bestaetigung zurueck',
        () async {
      final feld = Feld();
      final du = await feld.handy('du', ort: 0);
      final fremder = await feld.handy('fremder', ort: 50);
      final freund = await feld.handy('freund', ort: 1000);
      await feld.freunde(du, freund);
      await du.w.sende('freund', umschlag(r), 'n1');
      await feld.laufe(_min);
      expect(fremder.traegtFremde, 1);
      expect(freund.angekommen, isEmpty);

      // 4 km/h: ein Kilometer in 15 Minuten.
      const gang = 4000 / 3600;
      await feld.laufe(_min * 12,
          bewege: (t) => fremder.ort = 50 + gang * t.inSeconds);
      expect(freund.angekommen, isEmpty, reason: 'noch nicht nah genug');
      final von = fremder.ort;
      await feld.laufe(_min * 3,
          bewege: (t) => fremder.ort = von + gang * t.inSeconds);
      expect(freund.angekommen, hasLength(1));
      expect(du.zugestellt, isEmpty);

      await feld.laufe(_min * 20,
          bewege: (t) => fremder.ort = max(0, 1000 - gang * t.inSeconds));
      expect(du.zugestellt, ['n1']);
      expect([du.traegt, fremder.traegt, freund.traegt], [0, 0, 0]);
    });

    test('trifft er ihn nie, ist nach zwei Tagen alles geloescht', () async {
      final feld = Feld();
      final du = await feld.handy('du', ort: 0);
      final fremder = await feld.handy('fremder', ort: 50);
      final freund = await feld.handy('freund', ort: 9000);
      await feld.freunde(du, freund);
      await du.w.sende('freund', umschlag(r), 'n1');
      await feld.laufe(_min);
      fremder.ort = 3000;
      await feld.laufe(const Duration(hours: 49), takt: _min * 30);
      fremder.w.angebot('irgendwer');
      du.w.angebot('irgendwer');
      expect([du.traegt, fremder.traegt], [0, 0]);
      expect(du.zugestellt, isEmpty);
    });
  });

  group('Mehrere Wege', () {
    test('DOPPELTE WEGE: fuenf Fremde, eine Nachricht, jeder nur eine Kopie',
        () async {
      final feld = Feld();
      final du = await feld.handy('du', ort: 0);
      final fremde = [
        for (var i = 0; i < 5; i++) await feld.handy('f$i', ort: 80.0 + i),
      ];
      final freund = await feld.handy('freund', ort: 170);
      await feld.freunde(du, freund);
      await du.w.sende('freund', umschlag(r), 'n1');
      await feld.laufe(_min * 5);
      expect(freund.angekommen, hasLength(1));
      expect(du.zugestellt, ['n1']);
      expect([for (final f in fremde) f.traegt], everyElement(0));
      // Sechs Handys sind nicht der Absender, jedes bekommt es genau einmal.
      expect(feld.paketeInDerLuft(), hasLength(6));
    });

    test('DER ZAEHLER HAELT ES AUF: eine lange Kette wird nicht durchlaufen',
        () async {
      final feld = Feld();
      final kette = [
        for (var i = 0; i < 40; i++) await feld.handy('h$i', ort: i * 90.0),
      ];
      await feld.freunde(kette.first, kette.last);
      for (var i = 0; i < 10; i++) {
        await kette.first.w.sende('h39', umschlag(r), 'n$i');
      }
      await feld.laufe(_min * 10);
      expect(kette[18].w.rucksack.gemerkt, hasLength(10),
          reason: 'achtzehn Uebergaben gehen immer');
      expect(kette.last.angekommen, isEmpty);
      expect(kette[35].traegt, 0);
    });

    test('60 HANDYS AUF EINEM KILOMETER: jede Nachricht genau einmal',
        () async {
      final feld = Feld(saat: 5);
      final alle = [
        for (var i = 0; i < 60; i++)
          await feld.handy('h$i', ort: feld.wuerfel.nextDouble() * 1000),
      ];
      final tempo = {
        for (final h in alle) h: (feld.wuerfel.nextDouble() - 0.5) * 3,
      };
      final paare = [for (var i = 0; i < 10; i++) (alle[2 * i], alle[2 * i + 1])];
      final geschickt = <Handy, Uint8List>{};
      for (final (a, b) in paare) {
        await feld.freunde(a, b);
        geschickt[b] = umschlag(r);
        expect(await a.w.sende(b.name, geschickt[b]!, 'an-${b.name}'),
            Reisebescheid.unterwegs);
      }
      await feld.laufe(_min * 25, bewege: (_) {
        for (final h in alle) {
          h.ort += tempo[h]! * 10;
          if (h.ort < 0 || h.ort > 1000) {
            h.ort = h.ort.clamp(0, 1000);
            tempo[h] = -tempo[h]!;
          }
        }
      });
      for (final (a, b) in paare) {
        expect(b.angekommen.map((p) => hex(p.umschlag)), [hex(geschickt[b]!)]);
        expect(a.zugestellt, ['an-${b.name}']);
      }
      for (final h in alle.skip(20)) {
        expect(h.angekommen, isEmpty);
      }
      // Kein Handy bekam dasselbe Paket zweimal.
      final gesehen = <String>{};
      for (final f in feld.paketeInDerLuft()) {
        final id = Reisepaket.lies(f.roh.sublist(2))!.id;
        expect(gesehen.add('${f.an.name} ${hex(id)}'), isTrue);
      }
    }, timeout: const Timeout(Duration(minutes: 4)));
  });

  group('Wann sich eine Begegnung lohnt', () {
    late Feld feld;
    late Handy du, fremder, freund;
    setUp(() async {
      feld = Feld();
      du = await feld.handy('du', ort: 0);
      fremder = await feld.handy('fremder', ort: 90);
      freund = await feld.handy('freund', ort: 180);
      await feld.freunde(du, freund);
    });
    bool lohnt(Handy a, Handy b) => a.w.lohnt(b.funkadresse);

    test('nur, solange es etwas Neues gibt', () async {
      expect(lohnt(du, fremder), isFalse, reason: 'nichts dabei');
      await du.w.sende('freund', umschlag(r), 'n1');
      expect(lohnt(du, fremder), isTrue);
      await feld.begegne(du, fremder);
      expect(lohnt(du, fremder), isFalse, reason: 'er hat es jetzt');
      expect(lohnt(fremder, du), isFalse, reason: 'er hat es von dort');
      expect(lohnt(fremder, freund), isTrue);
      await du.w.sende('freund', umschlag(r), 'n2');
      feld.zeit = feld.zeit.add(_s * 7);
      expect(lohnt(du, fremder), isTrue, reason: 'ein neues Paket');
    });

    test('GLEICH DANACH NOCH EINE: gewartet wird, bis er wieder zuhoert',
        () async {
      await du.w.sende('freund', umschlag(r), 'n1');
      await feld.begegne(du, fremder);
      await du.w.sende('freund', umschlag(r), 'n2');
      feld.zeit = feld.zeit.add(_s * 3);
      expect(lohnt(du, fremder), isFalse,
          reason: 'ein Angebot jetzt uebergeht er, und wir hielten sein '
              'Schweigen fuer "kennt er schon"');
      feld.zeit = feld.zeit.add(_s * 4);
      expect(lohnt(du, fremder), isTrue);
      await feld.begegne(du, fremder);
      expect(fremder.traegt, 2);
    });

    test('REISST ES MITTEN IM PAKET AB, wird es wieder angeboten', () async {
      await du.w.sende('freund', umschlag(r), 'n1');
      final angebot = du.w.angebot(fremder.funkadresse)!;
      final wunsch = (await fremder.w.nimm(du.funkadresse, angebot)).single;
      final paket = await du.w.nimm(fremder.funkadresse, wunsch);
      expect(paket, hasLength(1));
      // ... und hier geht die Verbindung verloren: kein nimm, kein
      // abgeschlossen.
      feld.zeit = feld.zeit.add(_s * 10);
      expect(lohnt(du, fremder), isTrue, reason: 'nie abgeschlossen');
      await feld.begegne(du, fremder);
      expect(fremder.traegt, 1);
      expect(lohnt(du, fremder), isFalse);
    });

    test('DIE BESTAETIGUNG LAEUFT VON SELBST ZURUECK, Handy fuer Handy',
        () async {
      await du.w.sende('freund', umschlag(r), 'n1');
      await feld.begegne(du, fremder);
      await feld.begegne(fremder, freund);
      expect(lohnt(freund, fremder), isFalse, reason: 'die Frist laeuft');
      feld.zeit = feld.zeit.add(_min);
      expect(lohnt(freund, fremder), isTrue);
      expect(lohnt(fremder, du), isFalse);
      await feld.begegne(freund, fremder);
      expect(lohnt(freund, fremder), isFalse, reason: 'einmal genuegt');
      expect(fremder.traegt, 0);
      expect(lohnt(fremder, du), isTrue, reason: 'von dort kam das Paket');
      await feld.begegne(fremder, du);
      expect(du.zugestellt, ['n1']);
      expect([lohnt(fremder, du), lohnt(du, fremder)], [false, false]);
    });

    test('MEHR ALS AUF EINMAL GEHT: der Rest folgt beim naechsten Mal',
        () async {
      for (var i = 0; i < 50; i++) {
        await du.w.sende('freund', umschlag(r, 40), 'n$i');
      }
      await feld.begegne(du, fremder);
      expect(fremder.traegt, 30);
      feld.zeit = feld.zeit.add(_s * 10);
      expect(lohnt(du, fremder), isTrue, reason: 'zwanzig fehlen noch');
      await feld.begegne(du, fremder);
      expect(fremder.traegt, 50);
      expect(lohnt(du, fremder), isFalse);
    });

    test('NICHT LESBAR: keine Bestaetigung, und nach einem Neustart Ruhe',
        () async {
      freund.verarbeitet = false;
      await du.w.sende('freund', umschlag(r), 'n1');
      await feld.begegne(du, fremder);
      await feld.begegne(fremder, freund);
      freund.w.nichtLesbar(freund.angekommen.single);
      feld.zeit = feld.zeit.add(_min * 5);
      await feld.begegne(freund, fremder);
      await feld.begegne(fremder, du);
      expect(du.zugestellt, isEmpty);
      await feld.starte(freund);
      expect(freund.angekommen, hasLength(1));
      expect(freund.traegtFremde, 1, reason: 'er traegt es weiter wie jeder');
    });

    test('WER DAS PAKET NIE HATTE, bekommt auch keine Bestaetigung', () async {
      final neu = await feld.handy('neu', ort: 5000);
      await du.w.sende('freund', umschlag(r), 'n1');
      await feld.begegne(du, fremder);
      await feld.begegne(fremder, freund);
      feld.zeit = feld.zeit.add(_min);
      await feld.begegne(fremder, freund);
      feld.luft.clear();
      await feld.begegne(fremder, neu);
      await feld.begegne(freund, neu);
      expect(feld.luft, isEmpty);
    });
  });

  group('Zumuellen', () {
    /// Ein Angreifer, der sich an kein Protokoll haelt ausser an das, was er
    /// braucht, um Pakete loszuwerden.
    Future<int> schuette(Feld feld, Handy opfer, int zahl,
        {required String Function(int) adresse, int jeAngebot = 50}) async {
      var los = 0;
      for (var i = 0; i < zahl; i += jeAngebot) {
        final muell = [
          for (var j = 0; j < jeAngebot; j++)
            Reisepaket.lies(umschlag(r, Reisepaket.groesse)
              ..[0] = 1
              ..[1] = 7)!,
        ];
        // Er benutzt unser eigenes Angebotsformat, also baut es eine Ablage
        // voller Muell und fragt sie.
        final ablage = SpeicherAblage();
        final sack = Rucksack(ablage);
        for (final m in muell) {
          sack.lege(m, art: Packart.fremd, gruppe: 1, jetzt: feld.zeit);
        }
        final angreifer = Weiterreichen(
            ablage: ablage, uhr: () => feld.zeit, wuerfel: r, fuerAndere: true);
        final a = angreifer.angebot('opfer')!;
        final wer = adresse(i ~/ jeAngebot);
        for (final wunsch in await opfer.w.nimm(wer, a)) {
          for (final p in await angreifer.nimm('opfer', wunsch)) {
            await opfer.w.nimm(wer, p);
            los++;
          }
        }
        feld.zeit = feld.zeit.add(_s * 6);
      }
      return los;
    }

    test('EIN NACHBAR: 60 je Stunde, danach nimmt ihm niemand mehr etwas ab',
        () async {
      final feld = Feld();
      final fremder = await feld.handy('fremder');
      expect(await schuette(feld, fremder, 2000, adresse: (_) => 'boese'), 60);
      expect(fremder.traegtFremde, 60);
      feld.zeit = feld.zeit.add(const Duration(hours: 1));
      expect(await schuette(feld, fremder, 200, adresse: (_) => 'boese'), 60);
    });

    test('IMMER NEUE ADRESSEN: 240 je Stunde fuer alle zusammen', () async {
      final feld = Feld();
      final fremder = await feld.handy('fremder');
      expect(
          await schuette(feld, fremder, 5000, adresse: (i) => 'boese$i'), 240);
      expect(fremder.traegtFremde, 240);
    });

    test('NEBEN DEM ANGREIFER GEHT DIE NACHRICHT TROTZDEM DURCH', () async {
      final feld = Feld();
      final du = await feld.handy('du', ort: 0);
      final fremder = await feld.handy('fremder', ort: 90);
      final freund = await feld.handy('freund', ort: 180);
      await feld.freunde(du, freund);
      await schuette(feld, fremder, 2000, adresse: (_) => 'boese');
      await du.w.sende('freund', umschlag(r), 'n1');
      await schuette(feld, fremder, 2000, adresse: (_) => 'boese');
      await feld.laufe(_min * 5);
      expect(freund.angekommen, hasLength(1));
      expect(du.zugestellt, ['n1']);
    });

    test('ein voller Rucksack verdraengt den Angreifer, nicht die Nachricht',
        () async {
      final feld = Feld(
          grenzen: const Reisegrenzen(fremdeBytes: 100 * Reisepaket.groesse));
      final du = await feld.handy('du', ort: 0);
      final fremder = await feld.handy('fremder', ort: 90);
      final freund = await feld.handy('freund', ort: 5000);
      await feld.freunde(du, freund);
      await du.w.sende('freund', umschlag(r), 'n1');
      await feld.begegne(du, fremder);
      for (var h = 0; h < 5; h++) {
        await schuette(feld, fremder, 200, adresse: (_) => 'boese');
        feld.zeit = feld.zeit.add(const Duration(hours: 1));
        expect(fremder.traegtFremde, lessThanOrEqualTo(100));
      }
      fremder.ort = 4950;
      // Das Angebot fasst 256, der Freund nimmt je Nachbar 60 in der Stunde:
      // es kommt an, aber nicht zwingend beim ersten Mal.
      for (var h = 0; h < 4 && freund.angekommen.isEmpty; h++) {
        await feld.begegne(fremder, freund);
        feld.zeit = feld.zeit.add(const Duration(hours: 1));
      }
      expect(freund.angekommen, hasLength(1));
    });

    test('UNGEBETENES wird weder getragen noch gemerkt', () async {
      final feld = Feld();
      final fremder = await feld.handy('fremder');
      // Er bietet erst etwas an, damit ein Wunsch offen ist, und schickt dann
      // etwas ganz anderes.
      final antwort = await fremder.w.nimm('boese', Uint8List.fromList(
          [Weiterreichen.kennung, Weiterreichen.artAngebot, ...umschlag(r, 16)]));
      expect(antwort.single[1], Weiterreichen.artWunsch);
      for (var i = 0; i < 500; i++) {
        final p = umschlag(r, Reisepaket.groesse)
          ..[0] = 1
          ..[1] = 7;
        await fremder.w.nimm('boese',
            Uint8List.fromList([Weiterreichen.kennung, Weiterreichen.artPaket, ...p]));
      }
      expect(fremder.traegt, 0);
      expect(fremder.w.rucksack.gemerkt, isEmpty);
    });

    test('ERFUNDENE BESTAETIGUNGEN loeschen nichts', () async {
      final feld = Feld();
      final du = await feld.handy('du', ort: 0);
      final fremder = await feld.handy('fremder', ort: 90);
      final freund = await feld.handy('freund', ort: 5000);
      await feld.freunde(du, freund);
      await du.w.sende('freund', umschlag(r), 'n1');
      await feld.begegne(du, fremder);
      // Auch alles, was offen auf dem Paket steht, ist keine Quittung.
      final paket = feld.paketeInDerLuft().single.roh.sublist(2);
      final versuche = [
        for (var i = 0; i + 16 <= 64; i++) paket.sublist(i, i + 16),
        for (var i = 0; i < 200; i++) umschlag(r, 16),
      ];
      for (final h in [du, fremder]) {
        for (final v in versuche) {
          await h.w.nimm('boese', Uint8List.fromList(
              [Weiterreichen.kennung, Weiterreichen.artQuittung, ...v]));
        }
        expect(h.traegt, 1);
      }
      expect(du.zugestellt, isEmpty);
    });

    test('EINE VERDORBENE KOPIE versperrt der echten nicht den Weg', () async {
      final feld = Feld();
      final du = await feld.handy('du', ort: 0);
      final fremder = await feld.handy('fremder', ort: 90);
      final freund = await feld.handy('freund', ort: 180);
      await feld.freunde(du, freund);
      await du.w.sende('freund', umschlag(r), 'n1');
      final echt = du.w.rucksack.paket(du.w.rucksack.pakete.single.id)!;

      // Der Angreifer war zuerst da und bietet eine kaputte Fassung an, die
      // bis auf ein Bit gleich ist.
      final ablage = SpeicherAblage();
      Rucksack(ablage).lege(
          Reisepaket.lies(Uint8List.fromList(echt.bytes)..[3000] ^= 1)!,
          art: Packart.fremd, gruppe: 1, jetzt: feld.zeit);
      final boese = await feld.handy('boese', ort: 135, ablage: ablage);
      await feld.begegne(boese, fremder);
      await feld.begegne(boese, freund);
      expect(freund.angekommen, isEmpty);
      feld.handys.remove(boese);

      await feld.laufe(_min * 5);
      expect(freund.angekommen, hasLength(1));
      expect(du.zugestellt, ['n1']);
      expect(fremder.traegt, 0, reason: 'die Quittung raeumt auch die Kopie weg');
    });

    test('UNSINN wirft nie', () async {
      final feld = Feld();
      final du = await feld.handy('du');
      final freund = await feld.handy('freund');
      await feld.freunde(du, freund);
      await du.w.sende('freund', umschlag(r), 'n1');
      final echt = du.w.angebot('x')!;
      for (var i = 0; i < 3000; i++) {
        final b = switch (i % 4) {
          0 => umschlag(r, r.nextInt(80)),
          1 => umschlag(r, 2 + r.nextInt(80))
            ..[0] = Weiterreichen.kennung
            ..[1] = r.nextInt(6),
          2 => Uint8List.fromList(echt.sublist(0, r.nextInt(echt.length + 1))),
          _ => Uint8List.fromList([Weiterreichen.kennung, 1 + r.nextInt(4)]),
        };
        await du.w.nimm('n${i % 7}', b);
      }
      expect(du.traegt, 1);
      expect(du.angekommen, isEmpty);
    });
  });

  group('Was der Fremde weiss', () {
    test('WEDER INHALT NOCH BETEILIGTE, aus allem, was durch die Luft ging',
        () async {
      final feld = Feld();
      // Lange Namen: zwei Byte wie "du" kommen in Zufall staendig vor.
      final du = await feld.handy('absenderin', ort: 0);
      final fremder = await feld.handy('fremder', ort: 90);
      final freund = await feld.handy('empfaengerin', ort: 180);
      await feld.freunde(du, freund);
      // Der Fremde ist sogar mit beiden befreundet und kennt ihre Adressen.
      await feld.freunde(du, fremder);
      await feld.freunde(freund, fremder);
      final posten = [for (var i = 0; i < 4; i++) umschlag(r)];
      for (var i = 0; i < 4; i++) {
        await du.w.sende('empfaengerin', posten[i], 'n$i');
      }
      await feld.laufe(_min * 5);
      expect(freund.angekommen, hasLength(4));
      expect(fremder.angekommen, isEmpty);

      final verraeterisch = <Uint8List>[
        for (final h in [du, freund]) ...[
          h.oeffentlich,
          Uint8List.fromList(h.name.codeUnits),
          for (final k in h.kontakte) ...[
            k.geheimnis,
            ...await Leuchtfeuer.erwarteteVon(
                geheimnis: k.geheimnis,
                seinOeffentlicher: k.identitaet,
                zeit: feld.zeit),
          ],
        ],
        for (final p in posten) p.sublist(0, 12),
      ];
      expect(feld.luft, isNotEmpty);
      for (final f in feld.luft) {
        for (final v in verraeterisch) {
          expect(enthaelt(f.roh, v), isFalse);
        }
      }
      for (final f in feld.paketeInDerLuft()) {
        final p = Reisepaket.lies(f.roh.sublist(2))!;
        for (final k in fremder.kontakte) {
          expect(p.istVon(k, fremder.oeffentlich), isFalse);
        }
      }
    });

    test('DER FREUND VERHAELT SICH WIE EIN TRAEGER, bis er bestaetigt',
        () async {
      final feld = Feld(
          grenzen: const Reisegrenzen(
              quittungFruehestens: Duration(seconds: 30)));
      final du = await feld.handy('du', ort: 0);
      final fremder = await feld.handy('fremder', ort: 90);
      final freund = await feld.handy('freund', ort: 180);
      final irgendwer = await feld.handy('irgendwer', ort: 181);
      await feld.freunde(du, freund);
      await du.w.sende('freund', umschlag(r), 'n1');
      await feld.begegne(du, fremder);

      Future<List<int>> ablauf(Handy gegen) async {
        feld.luft.clear();
        await feld.begegne(fremder, gegen);
        await feld.begegne(fremder, gegen);
        return [
          for (final f in feld.luft) ...[f.art, f.roh.length],
        ];
      }

      expect(await ablauf(freund), await ablauf(irgendwer));
      expect(freund.angekommen, hasLength(1));
      expect(freund.traegtFremde, irgendwer.traegtFremde);
    });

    test('DER ZAEHLER BEWEIST NICHTS: jeder Stand des Absenders kommt auch '
        'von Traegern', () async {
      final feld = Feld(
          grenzen: const Reisegrenzen(
              eigeneMax: 300,
              jeBegegnung: 300,
              jeNachbarUndStunde: 300,
              insgesamtUndStunde: 999));
      final du = await feld.handy('du', ort: 0);
      final freund = await feld.handy('freund', ort: 9000);
      final a = await feld.handy('a', ort: 50);
      final b = await feld.handy('b', ort: 60);
      await feld.freunde(du, freund);
      for (var i = 0; i < 200; i++) {
        await du.w.sende('freund', umschlag(r, 40), 'n$i');
      }
      await feld.begegne(du, a);
      Map<int, int> staende() {
        final z = <int, int>{};
        for (final f in feld.paketeInDerLuft()) {
          final s = f.roh[3];
          z[s] = (z[s] ?? 0) + 1;
        }
        feld.luft.clear();
        return z;
      }

      final vomAbsender = staende();
      await feld.begegne(a, b);
      final vomTraeger = staende();
      expect(vomAbsender.keys.toSet(), {18, 19, 20});
      expect(vomTraeger.keys.toSet(), containsAll([18, 19, 20]));
    });

    test('zwei Angebote desselben Rucksacks haben nichts gemeinsam', () async {
      final feld = Feld();
      final du = await feld.handy('du');
      final freund = await feld.handy('freund');
      await feld.freunde(du, freund);
      for (var i = 0; i < 20; i++) {
        await du.w.sende('freund', umschlag(r), 'n$i');
      }
      final x = du.w.angebot('a')!, y = du.w.angebot('b')!;
      expect(gemeinsamesStueck(x.sublist(2), y.sublist(2), 5), isFalse);
    });

    test('ohne unser Angebot verraet ein Wunsch nicht, was im Rucksack liegt',
        () async {
      final feld = Feld();
      final du = await feld.handy('du');
      final freund = await feld.handy('freund');
      await feld.freunde(du, freund);
      await du.w.sende('freund', umschlag(r), 'n1');
      final a = du.w.angebot('x')!;
      final wunsch = Uint8List.fromList(a)..[1] = Weiterreichen.artWunsch;
      expect(await du.w.nimm('anderer', wunsch), isEmpty);
      expect(await du.w.nimm('x', wunsch), hasLength(1));
      expect(await du.w.nimm('x', wunsch), isEmpty, reason: 'einmal je Angebot');
    });
  });

  group('Neustart mit gefuelltem Rucksack', () {
    late Directory tmp;
    final schluessel = Uint8List.fromList(List.filled(32, 9));
    setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_neustart'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('ALLE DREI STARTEN NEU, nach jedem Schritt, und es kommt trotzdem an',
        () async {
      final feld = Feld();
      final offen = <String, EncryptedDatabase>{};
      RucksackAblage oeffne(String name) {
        offen[name]?.close();
        final db =
            EncryptedDatabase.open('${tmp.path}/$name.db', schluessel);
        offen[name] = db;
        return DatenbankRucksack(db);
      }

      addTearDown(() {
        for (final db in offen.values) {
          db.close();
        }
      });
      final du = await feld.handy('du', ort: 0, ablage: oeffne('du'));
      final fremder =
          await feld.handy('fremder', ort: 90, ablage: oeffne('fremder'));
      final freund =
          await feld.handy('freund', ort: 5000, ablage: oeffne('freund'));
      await feld.freunde(du, freund);

      Future<void> alleNeu() async {
        for (final h in [du, fremder, freund]) {
          h.ablage = oeffne(h.name);
          await feld.starte(h);
        }
      }

      final post = umschlag(r);
      await du.w.sende('freund', post, 'n1');
      await alleNeu();
      await feld.laufe(_min);
      await alleNeu();
      expect(fremder.traegtFremde, 1);

      // Der Freund stuerzt ab, bevor der Kern die Nachricht abgelegt hat.
      fremder.ort = 4950;
      freund.verarbeitet = false;
      await feld.laufe(_min);
      expect(freund.angekommen, hasLength(1));
      freund.verarbeitet = true;
      await alleNeu();
      expect(freund.angekommen, hasLength(2),
          reason: 'sie kommt nach dem Neustart noch einmal');
      expect(freund.angekommen.last.umschlag, post);

      await alleNeu();
      expect(freund.angekommen, hasLength(2), reason: 'jetzt ist sie erledigt');
      await feld.laufe(_min * 2);
      await alleNeu();
      expect(fremder.traegt, 0);
      fremder.ort = 90;
      await feld.laufe(_min);
      expect(du.zugestellt, ['n1']);
      expect([du.traegt, fremder.traegt, freund.traegt], [0, 0, 0]);
    });
  });

  group('Der Schalter "Fuer andere weiterreichen"', () {
    test('AUS: er traegt nichts und kann nichts ueber Fremde senden', () async {
      final feld = Feld();
      final du = await feld.handy('du', ort: 0);
      final aus = await feld.handy('aus', ort: 90, fuerAndere: false);
      final freund = await feld.handy('freund', ort: 180);
      await feld.freunde(du, freund);
      await feld.freunde(aus, freund);
      await du.w.sende('freund', umschlag(r), 'n1');
      await feld.laufe(_min * 5);
      expect(aus.traegt, 0);
      expect(freund.angekommen, isEmpty);
      expect(await aus.w.sende('freund', umschlag(r), 'n2'),
          Reisebescheid.ausgeschaltet);
      expect(aus.w.angebot('x'), isNull);
      // Und er laedt dasselbe Paket nicht bei jeder Begegnung neu.
      expect(feld.paketeInDerLuft(), hasLength(1));
    });

    test('AUS: empfangen geht trotzdem, mit Bestaetigung', () async {
      final feld = Feld();
      final du = await feld.handy('du', ort: 0);
      await feld.handy('fremder', ort: 90);
      final freund = await feld.handy('freund', ort: 180, fuerAndere: false);
      await feld.freunde(du, freund);
      await du.w.sende('freund', umschlag(r), 'n1');
      await feld.laufe(_min * 5);
      expect(freund.angekommen, hasLength(1));
      expect(du.zugestellt, ['n1']);
    });

    test('AUSSCHALTEN leert die fremden Pakete, die eigenen bleiben', () async {
      final feld = Feld();
      final du = await feld.handy('du');
      final fremder = await feld.handy('fremder');
      final freund = await feld.handy('freund', ort: 5000);
      await feld.freunde(du, freund);
      await feld.freunde(fremder, freund);
      await du.w.sende('freund', umschlag(r), 'n1');
      await fremder.w.sende('freund', umschlag(r), 'n2');
      await feld.begegne(du, fremder);
      expect(fremder.traegt, 2);
      fremder.w.fuerAndere = false;
      expect(fremder.w.rucksack.pakete.single.kennung, 'n2');
      expect(fremder.w.angebot('x'), isNull);
    });
  });

  test('zu grosse Umschlaege und Unbekannte werden benannt, nicht geworfen',
      () async {
    final feld = Feld();
    final du = await feld.handy('du');
    final freund = await feld.handy('freund');
    await feld.freunde(du, freund);
    expect(
        await du.w.sende(
            'freund', umschlag(r, Reisepaket.umschlagMax + 1), 'gross'),
        Reisebescheid.zuGross);
    expect(await du.w.sende('niemand', umschlag(r), 'x'),
        Reisebescheid.keinKontakt);
    for (var i = 0; i < 64; i++) {
      expect(await du.w.sende('freund', umschlag(r, 40), 'n$i'),
          Reisebescheid.unterwegs);
    }
    expect(await du.w.sende('freund', umschlag(r, 40), 'n64'),
        Reisebescheid.voll);
  });
}
