// reisefunk_test.dart — das Weiterreichen am Nahbereich.
//
// Hier sitzt an jedem Ende ein ECHTER Nahbereich mit echtem Kern; gespielt ist
// nur die Luft (support/funk_netz.dart). Geprueft wird, was erst zu mehreren
// auffaellt: wer ruft wen an, wer ist derselbe wie eben, und was passiert, wenn
// es mittendrin abreisst.

import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/core/nah/leuchtfeuer.dart';
import 'package:bitdm/core/nah/nahbereich.dart';
import 'package:bitdm/core/nah/reisefunk.dart';
import 'package:bitdm/core/nah/reisepaket.dart';
import 'package:bitdm/core/nah/rucksack.dart';
import 'package:bitdm/core/nah/weiterreichen.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';

import '../support/funk_netz.dart';
import '../support/handyfeld.dart' show SpeicherAblage, umschlag;

const _ms = Duration(milliseconds: 1);

/// Alles, was im Betrieb Sekunden dauert, dauert hier Millisekunden.
const _takt = Reisetakt(
    ruhe: Duration(milliseconds: 25),
    pause: Duration(milliseconds: 40),
    hoechstens: Duration(seconds: 2));
const _grenzen = Reisegrenzen(
    angebotAbstand: Duration.zero,
    quittungFruehestens: Duration(milliseconds: 60),
    quittungSpaetestens: Duration(milliseconds: 80));

class Handy {
  Handy(this.name, this.paar, this.oeffentlich, this.funk);
  final String name;
  final SimpleKeyPair paar;
  final Uint8List oeffentlich;
  final NetzFunk funk;
  final kontakte = <NahKontakt>[];
  late final nah = Nahbereich(funk: funk, reisetakt: _takt);
  Weiterreichen? w;
  final angekommen = <Reisepost>[];
  final zugestellt = <String>[];
  final direkt = <NahUmschlag>[];

  int get traegt => w!.rucksack.pakete.length;
}

void main() {
  final r = Random(21);
  late FunkNetz netz;
  final alle = <Handy>[];

  Future<Handy> handy(String name) async {
    final paar = await X25519().newKeyPair();
    final pub = await paar.extractPublicKey();
    final h = Handy(
        name, paar, Uint8List.fromList(pub.bytes), netz.handy(name));
    h.nah.eingang.listen(h.direkt.add);
    alle.add(h);
    return h;
  }

  Future<void> freunde(Handy a, Handy b) async {
    for (final (x, y) in [(a, b), (b, a)]) {
      x.kontakte.add(NahKontakt(
          adresse: y.name,
          identitaet: y.oeffentlich,
          geheimnis: await Leuchtfeuer.gemeinsamesGeheimnis(
              eigenerSchluessel: x.paar, fremderOeffentlicher: y.oeffentlich)));
    }
  }

  Future<void> an(Handy h, {bool weiter = true}) async {
    if (weiter) {
      final w = h.w =
          Weiterreichen(ablage: SpeicherAblage(), grenzen: _grenzen, fuerAndere: true);
      w.eingang.listen((p) {
        h.angekommen.add(p);
        w.verarbeitet(p);
      });
      w.zugestellt.listen(h.zugestellt.add);
      await w.starte(
          kontakte: h.kontakte, eigenerOeffentlicher: h.oeffentlich);
    }
    await h.nah.starte(
        kontakte: h.kontakte, eigenerOeffentlicher: h.oeffentlich, weiter: h.w);
  }

  setUp(() => netz = FunkNetz());
  tearDown(() async {
    for (final h in alle) {
      await h.nah.dispose();
    }
    alle.clear();
  });

  late Handy du, fremder, freund;

  /// Du und Freund kennen sich und hoeren sich nicht. Der Fremde kennt niemanden.
  Future<void> dreier() async {
    du = await handy('du');
    fremder = await handy('fremder');
    freund = await handy('freund');
    await freunde(du, freund);
    netz.trenne(du.funk, freund.funk);
    for (final h in [du, fremder, freund]) {
      await an(h);
    }
  }

  test('DU, FREMDER, FREUND: es kommt an, und die Bestaetigung kommt zurueck',
      () async {
    await dreier();
    final post = umschlag(r);
    await du.w!.sende('freund', post, 'n1');
    await netz.laufe(_ms * 3000, bis: () => du.zugestellt.isNotEmpty);
    expect(freund.angekommen.single.umschlag, post);
    expect(freund.angekommen.single.von, 'du');
    expect(du.zugestellt, ['n1']);
    await netz.laufe(_ms * 200);
    expect([du.traegt, fremder.traegt, freund.traegt], [0, 0, 0]);
    expect(freund.angekommen, hasLength(1));
  });

  test('DANACH IST RUHE: niemand ruft an, wenn es nichts zu sagen gibt',
      () async {
    await dreier();
    await netz.laufe(_ms * 200);
    expect([for (final h in alle) h.funk.anrufe], [0, 0, 0]);
    await du.w!.sende('freund', umschlag(r), 'n1');
    await netz.laufe(_ms * 3000, bis: () => du.zugestellt.isNotEmpty);
    await netz.laufe(_ms * 200);
    final bisher = [for (final h in alle) h.funk.anrufe];
    await netz.laufe(_ms * 400);
    expect([for (final h in alle) h.funk.anrufe], bisher);
  });

  test('DIE BESTAETIGUNG AUF SEIN ANGEBOT HIN genuegt: dafuer ruft ihn niemand '
      'noch einmal an', () async {
    await dreier();
    await du.w!.sende('freund', umschlag(r), 'n1');
    await netz.laufe(_ms * 3000, bis: () => du.zugestellt.isNotEmpty);
    // Einer, der das Paket auch noch traegt, kommt vorbei und bietet es an.
    final vierter = await handy('vierter');
    netz.trenne(vierter.funk, du.funk);
    netz.trenne(vierter.funk, freund.funk);
    netz.trenne(fremder.funk, du.funk);
    netz.trenne(fremder.funk, freund.funk);
    await an(vierter);
    final id = fremder.w!.rucksack.gemerkt.single;
    final paket = netz.luft
        .map((x) => x.roh)
        .firstWhere((b) => b.length > 4000 && b[1] == Weiterreichen.artPaket);
    vierter.w!.rucksack.lege(Reisepaket.lies(Uint8List.sublistView(paket, 2))!,
        art: Packart.fremd, gruppe: 1, jetzt: DateTime.now());
    expect(vierter.w!.rucksack.gemerkt.single.id, id.id);
    final vorher = fremder.funk.anrufe;
    await netz.laufe(_ms * 3000, bis: () => vierter.traegt == 0);
    expect(vierter.traegt, 0, reason: 'er weiss jetzt, dass es ankam');
    await netz.laufe(_ms * 300);
    expect(fremder.funk.anrufe, vorher);
    expect(vierter.funk.anrufe, 1);
  });

  test('DER GRUSS: der Angerufene weiss, wer das ist, und bietet ihm sein '
      'eigenes Paket nicht wieder an', () async {
    await dreier();
    netz.trenne(fremder.funk, freund.funk);
    await du.w!.sende('freund', umschlag(r), 'n1');
    await netz.laufe(_ms * 400);
    expect(fremder.traegt, 1);
    expect(fremder.funk.anrufe, 0,
        reason: 'er kennt Du nur als Anrufer; ohne Gruss riefe er dessen '
            'Werbung an, als waere es jemand Neues');
  });

  test('BEIDE RUFEN SICH ZUGLEICH AN: jeder bietet einmal, beide bekommen alles',
      () async {
    await dreier();
    final d = await handy('d');
    await freunde(fremder, d);
    netz
      ..trenne(d.funk, du.funk)
      ..trenne(d.funk, fremder.funk)
      ..trenne(d.funk, freund.funk);
    await an(d);
    await fremder.nah.halt();
    await an(fremder);
    netz.trenne(fremder.funk, freund.funk);
    await du.w!.sende('freund', umschlag(r), 'a');
    await fremder.w!.sende('d', umschlag(r), 'b');
    await netz.laufe(_ms * 1500,
        bis: () => du.traegt == 2 && fremder.traegt == 2);
    expect([du.traegt, fremder.traegt], [2, 2]);
    // Beide sehen sich im selben Augenblick und rufen beide an. Trotzdem macht
    // jeder nur EIN Angebot: ein zweites machte das erste ungueltig.
    expect([du.funk.anrufe, fremder.funk.anrufe], [1, 1]);
    for (final h in [du, fremder]) {
      expect(
          netz.luft.where((l) =>
              identical(l.von, h.funk) &&
              l.roh[0] == Weiterreichen.kennung &&
              l.roh[1] == Weiterreichen.artAngebot),
          hasLength(1),
          reason: h.name);
    }
  });

  test('HOECHSTENS EINE VERBINDUNG JE SEITE ZUM SELBEN HANDY', () async {
    await dreier();
    for (var i = 0; i < 20; i++) {
      await du.w!.sende('freund', umschlag(r, 40), 'hin$i');
      await freund.w!.sende('du', umschlag(r, 40), 'her$i');
    }
    await netz.laufe(_ms * 6000,
        bis: () => du.zugestellt.length + freund.zugestellt.length == 40);
    expect(du.angekommen, hasLength(20));
    expect(freund.angekommen, hasLength(20));
    for (final h in alle) {
      expect(h.funk.hoechstensZugleich, lessThanOrEqualTo(1), reason: h.name);
    }
  });

  test('REISST ES MITTEN IM PAKET AB, kommt es beim naechsten Mal', () async {
    await dreier();
    var risse = 0;
    netz.reisstAb = (von, an, roh) =>
        roh.length > 2 &&
        roh[0] == Weiterreichen.kennung &&
        roh[1] == Weiterreichen.artPaket &&
        risse++ < 3;
    await du.w!.sende('freund', umschlag(r), 'n1');
    await netz.laufe(_ms * 6000, bis: () => du.zugestellt.isNotEmpty);
    expect(risse, greaterThanOrEqualTo(3));
    expect(freund.angekommen, hasLength(1));
    expect(du.zugestellt, ['n1']);
  });

  for (final fehlerZuerst in [false, true]) {
    test('REISST ES BEIM ANGEBOT AB (${fehlerZuerst ? 'erst der Fehler, dann '
        'das Auflegen' : 'erst das Auflegen, dann der Fehler'}), gilt nichts '
        'davon als gesagt', () async {
      await dreier();
      netz.fehlerZuerst = fehlerZuerst;
      var risse = 0;
      netz.reisstAb = (von, an, roh) =>
          roh.length > 2 &&
          roh[0] == Weiterreichen.kennung &&
          roh[1] == Weiterreichen.artAngebot &&
          identical(von, du.funk) &&
          risse++ < 2;
      await du.w!.sende('freund', umschlag(r), 'n1');
      await netz.laufe(_ms * 6000, bis: () => du.zugestellt.isNotEmpty);
      expect(risse, greaterThanOrEqualTo(2));
      expect(du.zugestellt, ['n1']);
    });
  }

  test('MITTEN IN EINER NACHRICHT AN EINEN KONTAKT wird nicht aufgelegt',
      () async {
    await dreier();
    await freunde(du, fremder);
    for (final h in [du, fremder]) {
      await h.nah.halt();
      await an(h);
    }
    await netz.laufe(_ms * 2000, bis: () => du.nah.bereitFuer('fremder'));
    // Die Nachricht an den Kontakt dauert laenger als die Stille, nach der
    // aufgelegt wird.
    netz.sendedauer = (roh) => Reisefunk.istReise(roh) ? _ms : _ms * 80;
    final post = umschlag(r);
    Future<void>? geht;
    bool? stand;
    // Sobald das Paket drueben ist, beginnt die Stille. Genau da hinein.
    netz.reisstAb = (von, an, roh) {
      if (geht == null &&
          identical(von, du.funk) &&
          roh[0] == Weiterreichen.kennung &&
          roh[1] == Weiterreichen.artPaket) {
        geht = Future.delayed(_ms * 5, () {
          stand = du.funk.verbunden(fremder.funk.wirbtAls);
          return du.nah.schicke('fremder', post);
        });
      }
      return false;
    };
    await du.w!.sende('freund', umschlag(r), 'n1');
    await netz.laufe(_ms * 4000, bis: () => geht != null);
    await geht;
    expect(stand, isTrue, reason: 'sonst prueft der Test nichts');
    await netz.laufe(_ms * 1000, bis: () => fremder.direkt.isNotEmpty);
    expect(fremder.direkt.any((d) => listEquals(d.umschlag, post)), isTrue,
        reason: '${fremder.direkt.length} direkt angekommen');
  });

  test('SCHWACHER EMPFANG: niemand ruft an', () async {
    await dreier();
    netz.rssi = -95;
    await du.w!.sende('freund', umschlag(r), 'n1');
    await netz.laufe(_ms * 300);
    expect(du.funk.anrufe, 0);
    netz.rssi = -70;
    await netz.laufe(_ms * 3000, bis: () => du.zugestellt.isNotEmpty);
    expect(du.zugestellt, ['n1']);
  });

  test('WER DEN SCHALTER AUS HAT, bekommt nichts davon mit', () async {
    du = await handy('du');
    fremder = await handy('fremder');
    freund = await handy('freund');
    await freunde(du, freund);
    // Der Fremde hat selbst einen Kontakt, sonst wirbt er gar nicht.
    final x = await handy('x');
    await freunde(fremder, x);
    netz.trenne(du.funk, freund.funk);
    await an(du);
    await an(freund);
    await an(fremder, weiter: false);
    await du.w!.sende('freund', umschlag(r), 'n1');
    await netz.laufe(_ms * 400);
    expect(freund.angekommen, isEmpty);
    expect(netz.luft.where((l) => identical(l.von, fremder.funk)), isEmpty);
    expect(fremder.funk.empfaengtFremde, isFalse);
    expect(du.funk.empfaengtFremde, isTrue);
    // Dass er es aus hat, zeigt sich erst beim Anruf. Danach ist Ruhe.
    expect(du.funk.anrufe, 1);
  });

  test('KONTAKTE UND FREMDE ZUGLEICH: die direkte Nachricht geht nicht unter',
      () async {
    await dreier();
    // Der Fremde ist diesmal auch ein Kontakt von Du.
    await freunde(du, fremder);
    for (final h in [du, fremder]) {
      await h.nah.halt();
      await an(h);
    }
    await du.w!.sende('freund', umschlag(r), 'n1');
    await netz.laufe(_ms * 2000, bis: () => du.nah.bereitFuer('fremder'));
    final direkt = <Uint8List>[];
    for (var i = 0; i < 10; i++) {
      final u = umschlag(r);
      direkt.add(u);
      await du.nah.schicke('fremder', u);
      await netz.laufe(_ms * 15);
    }
    await netz.laufe(_ms * 3000, bis: () => du.zugestellt.isNotEmpty);
    expect([for (final d in fremder.direkt) d.umschlag], direkt);
    expect(freund.angekommen, hasLength(1));
  });

  test('OHNE KONTAKTE traegt man trotzdem fuer andere', () async {
    await dreier();
    expect(fremder.kontakte, isEmpty);
    expect(fremder.funk.werbung, hasLength(1));
    expect(fremder.funk.werbung!.single, hasLength(leuchtfeuerLaenge));
  });

  test('ANGEHALTEN heisst still', () async {
    await dreier();
    await du.w!.sende('freund', umschlag(r), 'n1');
    await fremder.nah.halt();
    await netz.laufe(_ms * 300);
    expect(fremder.traegt, 0);
    expect(freund.angekommen, isEmpty);
  });

  test('VERGESSEN HEISST SOFORT STILL, auch mitten in einer Begegnung',
      () async {
    // Zu verschiedenen Augenblicken: beim Anruf, beim Gruss, mitten im Paket.
    netz.sendedauer = (_) => _ms * 4;
    var mitten = 0;
    for (var ms = 0; ms < 60; ms += 4) {
      final du = await handy('du$ms');
      final fremder = await handy('fremder$ms');
      final weg = await handy('weg$ms');
      await freunde(du, weg);
      netz.trenne(weg.funk, du.funk);
      netz.trenne(weg.funk, fremder.funk);
      await an(du);
      await an(fremder);
      await du.w!.sende(weg.name, umschlag(r), 'n1');
      await netz.laufe(_ms * 1000, bis: () => du.funk.anrufe > 0);
      await Future<void>.delayed(_ms * ms);
      if (fremder.funk.verbunden(du.funk.ruftAls)) mitten++;

      for (final h in [du, fremder]) {
        h.nah.vergiss();
      }
      final stand = [
        for (final h in [du, fremder]) (h.funk.anrufe, h.funk.ansagen),
      ];
      await netz.laufe(_ms * 60);
      expect([
        for (final h in [du, fremder]) (h.funk.anrufe, h.funk.ansagen),
      ], stand, reason: 'nach $ms ms');
      await du.nah.halt();
      await fremder.nah.halt();
    }
    expect(mitten, greaterThan(3), reason: 'GEGENPROBE');
  });

  test('ANGEHALTEN, WAEHREND DIE ANTWORT ENTSTEHT: sie geht nicht mehr hinaus',
      () async {
    var knapp = 0;
    for (var n = 0; n < 40; n++) {
      final du = await handy('du$n'), weg = await handy('weg$n');
      await freunde(du, weg);
      final sender = Weiterreichen(
          ablage: SpeicherAblage(), grenzen: _grenzen, fuerAndere: true);
      await sender.starte(
          kontakte: du.kontakte, eigenerOeffentlicher: du.oeffentlich);
      await sender.sende(weg.name, umschlag(r), 'n');

      final traeger = netz.handy('traeger$n')
        ..postfach = true
        ..empfaengtFremde = true;
      final reise = Reisefunk(
          funk: traeger,
          kern: Weiterreichen(
              ablage: SpeicherAblage(), grenzen: _grenzen, fuerAndere: true),
          gruss: () => null)
        ..starte();
      await du.funk.begegne(traeger.wirbtAls);
      await Future<void>.delayed(Duration.zero);

      unawaited(reise
          .nimm(Eingegangen(du.funk.ruftAls, sender.angebot('traeger')!)));
      for (var i = 0; i < n; i++) {
        await Future<void>.microtask(() {});
      }
      final stand = traeger.ansagen;
      reise.halt();
      await Future<void>.delayed(_ms * 2);
      expect(traeger.ansagen, stand, reason: 'Schritt $n');
      if (stand == 0) knapp++;
      await traeger.allesAus();
    }
    expect(knapp, inInclusiveRange(1, 39), reason: 'GEGENPROBE');
  });

  test('UNSINN VON FREMDEN stoert die Kontakte nicht', () async {
    await dreier();
    final boese = netz.handy('boese');
    await boese.begegne(fremder.funk.wirbtAls);
    for (var i = 0; i < 300; i++) {
      final roh = umschlag(r, 1 + r.nextInt(60));
      if (i.isEven) roh[0] = Weiterreichen.kennung;
      if (i.isEven && roh.length > 1) roh[1] = r.nextInt(8);
      await boese.sageAuf(fremder.funk.wirbtAls, roh);
    }
    await du.w!.sende('freund', umschlag(r), 'n1');
    await netz.laufe(_ms * 3000, bis: () => du.zugestellt.isNotEmpty);
    expect(du.zugestellt, ['n1']);
  });
}
