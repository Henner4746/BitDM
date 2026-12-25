// weiterreichen_kern_test.dart — "Fuer andere weiterreichen" am echten Kern.
//
// Auf unserer Seite der ganze RealMessengerCore mit Datenbank und Signal. Anna
// ist ein zweites Telefon mit eigenem Signal-Speicher und eigenem Weiterreichen.
// Zwischen beiden steht ein Fremder, der nichts kennt. Der Funk dazwischen ist
// hier egal (dafuer: reisefunk_test.dart); geprueft wird, was der KERN daraus
// macht: was hinausgeht, was hereinkommt, wann ein Haken entsteht.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/crypto/address.dart';
import 'package:bitdm/core/net/prekey_bundle_bridge.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/nah/leuchtfeuer.dart';
import 'package:bitdm/core/nah/nahbereich.dart';
import 'package:bitdm/core/nah/rucksack.dart';
import 'package:bitdm/core/nah/weiterreichen.dart';
import 'package:bitdm/core/net/envelope.dart';
import 'package:bitdm/core/net/payload.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/net/relay_protocol.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/store/signal_store.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/funk_attrappe.dart';
import '../support/handyfeld.dart' show SpeicherAblage;
import '../support/signal_hilfe.dart';
import 'nahweg_test.dart' show Gegenstelle, SpeicherImKopf, SteuerbarerRelay;

const _grenzen = Reisegrenzen(
    angebotAbstand: Duration.zero,
    quittungFruehestens: Duration.zero,
    quittungSpaetestens: Duration.zero);

void main() {
  late Directory ordner;
  late RealMessengerCore kern;
  late SpeicherImKopf tresor;
  late Gegenstelle anna;
  late Weiterreichen annas, fremder;
  final annaBekam = <Reisepost>[];
  final annaZugestellt = <String>[];
  SteuerbarerRelay? relay;
  FunkAttrappe? funk;

  Future<void> warteBis(bool Function() fertig) async {
    for (var i = 0; i < 400 && !fertig(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  RealMessengerCore baue() => RealMessengerCore(
        secretStore: tresor,
        databasePath: '${ordner.path}${Platform.pathSeparator}t.db',
        relayUri: Uri.parse('http://127.0.0.1:1'),
        relayFactory: (uri, id) =>
            relay = SteuerbarerRelay(id, (_) => anna.antwort),
        nahFactory: () => Nahbereich(funk: funk = FunkAttrappe()),
      )..reisegrenzen = _grenzen;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('bitdm-reise');
    tresor = SpeicherImKopf();
    annaBekam.clear();
    annaZugestellt.clear();
    relay = null;
    anna = await Gegenstelle.neu();
    kern = baue();
    await kern.initialize();
    await kern.createIdentity();
    kern.ablageFuerTest.speichereKontakt(
        Contact(id: anna.adresse, addedAt: DateTime.now().toUtc()));

    final paar =
        await X25519().newKeyPairFromSeed(anna.identitaet.keyPair.privateKey);
    final wir = BitdmAddress.decode(kern.myId);
    annas = Weiterreichen(
        ablage: SpeicherAblage(), grenzen: _grenzen, fuerAndere: true);
    annas.eingang.listen(annaBekam.add);
    annas.zugestellt.listen(annaZugestellt.add);
    await annas.starte(kontakte: [
      NahKontakt(
          adresse: kern.myId,
          identitaet: wir,
          geheimnis: await Leuchtfeuer.gemeinsamesGeheimnis(
              eigenerSchluessel: paar, fremderOeffentlicher: wir)),
    ], eigenerOeffentlicher: anna.oeffentlich);
    fremder = Weiterreichen(
        ablage: SpeicherAblage(), grenzen: _grenzen, fuerAndere: true);
  });

  tearDown(() async {
    await kern.dispose();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<void> schalte({bool weiter = true, bool nahe = true}) async {
    await kern
        .setPreferences(AppPreferences(naheAn: nahe, weiterreichen: weiter));
    await kern.nahRuhtFuerTest;
  }

  /// Eine Begegnung zweier Handys, ohne Funk.
  Future<void> begegne(Weiterreichen a, String an, Weiterreichen b, String bn) async {
    Future<void> trage(Weiterreichen von, String vn, Weiterreichen zu, String zn,
        Uint8List roh) async {
      for (final x in await zu.nimm(vn, roh)) {
        await trage(zu, zn, von, vn, x);
      }
    }

    for (final (x, xn, y, yn) in [(a, an, b, bn), (b, bn, a, an)]) {
      final q = x.quittungenFuer(yn);
      if (q != null) await trage(x, xn, y, yn, q);
      final g = x.angebot(yn);
      if (g != null) await trage(x, xn, y, yn, g);
    }
    a.abgeschlossen(bn);
    b.abgeschlossen(an);
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }

  /// Wir, dann der Fremde, dann Anna, und zurueck.
  Future<void> rundgang() async {
    final wir = kern.weiterFuerTest!;
    await begegne(wir, 'wir', fremder, 'fremd');
    await begegne(fremder, 'fremd', annas, 'anna');
  }

  Future<void> rueckweg() async {
    await begegne(annas, 'anna', fremder, 'fremd');
    await begegne(fremder, 'fremd', kern.weiterFuerTest!, 'wir');
  }

  /// Eine Sitzung mit Anna, ueber den Relay, wie im Betrieb. Danach ist er weg.
  Future<void> sitzung() async {
    await kern.connect();
    await kern.sendMessage(anna.adresse, 'der Sitzungsaufbau');
    await warteBis(() => relay!.gesendet.isNotEmpty);
    await Envelope.fromBytes(relay!.gesendet.single.umschlag)
        .decrypt(chiffreVon(anna.store), adr(kern.myId));
    relay!
      ..gesendet.clear()
      ..verbunden = false
      ..sendenWirft = true;
    await kern.disconnect();
  }

  Future<Message> letzte() async =>
      (await kern.getMessages(anna.adresse)).last;

  Future<Payload> lies(Uint8List umschlag) async =>
      Payload.fromBytes(await Envelope.fromBytes(umschlag)
          .decrypt(chiffreVon(anna.store), adr(kern.myId)));

  /// Anna schreibt uns ueber Fremde.
  Future<void> annaSchreibt(Uint8List umschlag, String kennung) async {
    await annas.sende(kern.myId, umschlag, kennung);
    await rueckweg();
  }

  Future<Uint8List> annasUmschlag(String id, String text) async =>
      Envelope.of(await chiffreVon(anna.store).encrypt(adr(kern.myId),
              Payload.text(id, text, DateTime.now().toUtc()).toBytes()))
          .toBytes();

  bool tabellen() => kern.ablageFuerTest.db.raw
      .select("SELECT name FROM sqlite_master WHERE name LIKE 'reise%'")
      .isNotEmpty;

  test('AB WERK AUS: nichts wird angelegt, nichts geht auf Reisen', () async {
    expect(const AppPreferences().weiterreichen, isFalse);
    await schalte(weiter: false);
    await sitzung();
    await kern.sendMessage(anna.adresse, 'ohne Netz');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(kern.weiterFuerTest, isNull);
    expect(tabellen(), isFalse);
    expect((await letzte()).status, MessageStatus.sending);
  });

  test('OHNE BLUETOOTH tut der Schalter nichts', () async {
    await schalte(nahe: false);
    expect(kern.weiterFuerTest, isNull);
    expect(tabellen(), isFalse);
  });

  test('HIN UND ZURUECK: Anna liest es, und erst ihre Bestaetigung setzt den '
      'Haken', () async {
    await schalte();
    await sitzung();
    await kern.sendMessage(anna.adresse, 'ueber einen Fremden');
    await warteBis(() => kern.weiterFuerTest!.rucksack.pakete.isNotEmpty);
    expect(kern.weiterFuerTest!.rucksack.pakete, hasLength(1));
    expect((await letzte()).status, MessageStatus.sending);

    await rundgang();
    expect(annaBekam, hasLength(1));
    expect((await lies(annaBekam.single.umschlag)).text, 'ueber einen Fremden');
    expect((await letzte()).status, MessageStatus.sending,
        reason: 'Anna hat es, wir wissen es noch nicht');

    annas.verarbeitet(annaBekam.single);
    await rueckweg();
    await warteBis(() => kern.weiterFuerTest!.rucksack.pakete.isEmpty);
    final m = await letzte();
    expect(m.status, MessageStatus.delivered);
    expect(m.ueberNaehe, isFalse, reason: 'das Zeichen hiesse "direkt"');
  });

  test('ZUGESTELLT HEISST ERLEDIGT: ist der Relay wieder da, geht es nicht noch '
      'einmal hinaus', () async {
    await schalte();
    await sitzung();
    await kern.sendMessage(anna.adresse, 'einmal genuegt');
    await warteBis(() => kern.weiterFuerTest!.rucksack.pakete.isNotEmpty);
    await rundgang();
    annas.verarbeitet(annaBekam.single);
    await rueckweg();
    relay!.sendenWirft = false;
    await kern.connect();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(relay!.gesendet, isEmpty);
  });

  test('KOMMT DAS NETZ VORHER ZURUECK, geht es normal hinaus, und Anna sieht es '
      'einmal', () async {
    await schalte();
    await sitzung();
    await kern.sendMessage(anna.adresse, 'zwei Wege');
    await warteBis(() => kern.weiterFuerTest!.rucksack.pakete.isNotEmpty);
    await rundgang();
    await kern.connect();
    await warteBis(() => relay!.gesendet.isNotEmpty);
    final a = await lies(annaBekam.single.umschlag);
    final b = await lies(relay!.gesendet.last.umschlag);
    expect(a.messageId, b.messageId,
        reason: 'daran verwirft der Empfaenger die zweite Kopie');
    expect(b.text, 'zwei Wege');
  });

  test('GELOESCHT ODER ZUGESTELLT: sie wird keinem mehr angeboten', () async {
    await schalte();
    await sitzung();
    await kern.sendMessage(anna.adresse, 'doch nicht');
    await kern.sendMessage(anna.adresse, 'kommt anders an');
    await kern.sendMessage(anna.adresse, 'reist weiter');
    final wir = kern.weiterFuerTest!;
    await warteBis(() => wir.rucksack.pakete.length == 3);
    final [a, b, c] = (await kern.getMessages(anna.adresse)).sublist(1);
    await kern.loescheFuerMich(anna.adresse, a.id);
    kern.ablageFuerTest.setzeStatus(
        anna.adresse, kern.myId, b.id, MessageStatus.delivered);
    kern.ablageFuerTest
        .setzeStatus(anna.adresse, kern.myId, c.id, MessageStatus.sent);
    await rundgang();
    expect(wir.rucksack.pakete, hasLength(1));
    expect(annaBekam, hasLength(1));
  });

  test('MIT NETZ geht nichts ueber Fremde', () async {
    await schalte();
    await kern.connect();
    await kern.sendMessage(anna.adresse, 'ueber den Relay');
    await warteBis(() => relay!.gesendet.isNotEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(kern.weiterFuerTest!.rucksack.pakete, isEmpty);
  });

  test('OHNE SITZUNG geht nichts ueber Fremde', () async {
    await schalte();
    await kern.sendMessage(anna.adresse, 'die allererste');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(kern.weiterFuerTest!.rucksack.pakete, isEmpty);
    expect((await letzte()).status, MessageStatus.sending);
  });

  test('GEHEIMES geht nicht ueber Fremde', () async {
    await schalte();
    await sitzung();
    await kern.sendMessage(anna.adresse, 'nur fuer dich', geheim: true);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(kern.weiterFuerTest!.rucksack.pakete, isEmpty);
  });

  test('GEPLANT, OHNE NETZ, ZEIT UM: auf Reisen kann sie schon jemand haben, ohne '
      'Weiterreichen ist sie sicher noch hier', () async {
    await sitzung();
    Future<bool> loeschbar(String text) async {
      final id = (await kern.sendMessage(anna.adresse, text,
              um: DateTime.now().add(const Duration(milliseconds: 200))))
          .id;
      await Future<void>.delayed(const Duration(milliseconds: 600));
      await kern.nachversandRuhtFuerTest;
      expect(kern.ablageFuerTest.nachricht(anna.adresse, kern.myId, id)!.status,
          MessageStatus.sending);
      return kern.loescheGeplante(anna.adresse, id);
    }

    await schalte(weiter: false);
    expect(await loeschbar('bleibt hier'), isTrue);
    await schalte();
    expect(await loeschbar('auf Reisen'), isFalse);
  });

  test('WAS SCHON WARTETE, geht mit dem Einschalten auf die Reise', () async {
    await schalte(weiter: false);
    await sitzung();
    await kern.sendMessage(anna.adresse, 'liegt schon');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await schalte();
    await warteBis(() => kern.weiterFuerTest!.rucksack.pakete.isNotEmpty);
    expect(kern.weiterFuerTest!.rucksack.pakete, hasLength(1));
  });

  test('ANNA SCHREIBT UEBER FREMDE: es steht im Verlauf, und sie erfaehrt es',
      () async {
    await schalte();
    await sitzung();
    await annaSchreibt(await annasUmschlag('von-anna', 'hallo ueber drei Ecken'), 'k1');
    await warteBis(() => kern.weiterFuerTest!.rucksack.gemerkt
        .any((g) => g.quittung != null));
    final m = await letzte();
    expect(m.text, 'hallo ueber drei Ecken');
    expect(m.isMine, isFalse);
    expect(m.ueberNaehe, isFalse, reason: 'das Zeichen hiesse "direkt"');
    await begegne(kern.weiterFuerTest!, 'wir', fremder, 'fremd');
    await begegne(fremder, 'fremd', annas, 'anna');
    expect(annaZugestellt, ['k1']);
  });

  // ─────────────────────────────── dieselbe Nachricht kommt zweimal
  //
  // Einmal ueber den Relay und spaeter noch einmal mit einem Fremden, jedes Mal
  // neu verschluesselt. Signal haelt das fuer zwei Nachrichten.

  Future<void> ueberRelay(Uint8List umschlag) async {
    relay!.herein(RelayMessage(
        from: anna.adresse, ciphertext: umschlag, at: DateTime.now(), q: 1));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }

  int imVerlauf(String text) => kern.ablageFuerTest.db.raw
      .select('SELECT 1 FROM messages WHERE body = ?', [text]).length;

  Future<void> zweiteKopieKommt(String id, String text) async {
    await annaSchreibt(await annasUmschlag(id, text), 'k-$id');
    await warteBis(() => kern.weiterFuerTest!.rucksack.gemerkt
        .any((g) => g.quittung != null));
  }

  test('GELESEN UND GELOESCHT: die zweite Kopie bleibt draussen, und Anna '
      'bekommt trotzdem ihre Bestaetigung', () async {
    await schalte();
    await sitzung();
    await kern.connect();
    await ueberRelay(await annasUmschlag('m1', 'nur einmal'));
    expect(imVerlauf('nur einmal'), 1);
    await kern.loescheFuerMich(anna.adresse, 'm1');
    await zweiteKopieKommt('m1', 'nur einmal');
    expect(imVerlauf('nur einmal'), 0);
    await begegne(kern.weiterFuerTest!, 'wir', fremder, 'fremd');
    await begegne(fremder, 'fremd', annas, 'anna');
    expect(annaZugestellt, ['k-m1']);
  });

  test('NOCH IM VERLAUF: die zweite Kopie legt nichts Zweites an', () async {
    await schalte();
    await sitzung();
    await kern.connect();
    await ueberRelay(await annasUmschlag('m1', 'steht noch da'));
    await zweiteKopieKommt('m1', 'steht noch da');
    expect(imVerlauf('steht noch da'), 1);
  });

  test('GELOESCHT NACH DEM EINSCHALTEN, angekommen davor: auch das zaehlt',
      () async {
    await schalte(weiter: false);
    await sitzung();
    await kern.connect();
    await ueberRelay(await annasUmschlag('m1', 'von vorher'));
    await schalte();
    await kern.loescheFuerMich(anna.adresse, 'm1');
    await zweiteKopieKommt('m1', 'von vorher');
    expect(imVerlauf('von vorher'), 0);
  });

  test('ZURUECKGENOMMEN, BEVOR SIE ANKAM: sie bleibt draussen', () async {
    await schalte();
    await sitzung();
    await kern.connect();
    await ueberRelay(Envelope.of(await chiffreVon(anna.store).encrypt(
            adr(kern.myId),
            Payload.control(
                PayloadKind.widerruf, 'w1', DateTime.now().toUtc(),
                refs: ['m1']).toBytes()))
        .toBytes());
    await zweiteKopieKommt('m1', 'doch lieber nicht');
    expect(imVerlauf('doch lieber nicht'), 0);
  });

  test('SELBST ZURUECKGENOMMEN: sie wird keinem mehr angeboten', () async {
    await schalte();
    await sitzung();
    await kern.sendMessage(anna.adresse, 'vergiss das');
    final wir = kern.weiterFuerTest!;
    await warteBis(() => wir.rucksack.pakete.isNotEmpty);
    await kern.widerrufe(anna.adresse, (await letzte()).id);
    await rundgang();
    expect(wir.rucksack.pakete, isEmpty);
    expect(annaBekam, isEmpty);
  });

  test('ANNAS ZWEITES GERAET bekommt sie nachgereicht', () async {
    await schalte();
    await sitzung();
    final tablet = BitdmSignalStore(identity: anna.identitaet);
    await bauerVon(kern.signalStoreFuerTest).processPreKeyBundle(
        adr(anna.adresse, 2),
        PreKeyBundleBridge.fromRelay(
            RelayBundleResponse.fromJson({
          ...await legePrekeysAb(tablet),
          'user_id': anna.adresse,
          'identity_key': identitaetB64(tablet),
        })));
    await kern.sendMessage(anna.adresse, 'fuer alle deine Geraete');
    await warteBis(() => kern.weiterFuerTest!.rucksack.pakete.isNotEmpty);
    await rundgang();
    annas.verarbeitet(annaBekam.single);
    await rueckweg();
    final m = await letzte();
    expect(m.status, MessageStatus.delivered);
    final n = kern.ablageFuerTest.nachzuegler().single;
    expect((n.an, n.id), (anna.adresse, m.id));
    expect(n.geraete, {2});
  });

  test('DIE PLATTE IST VOLL: keine Bestaetigung, auch spaeter nicht', () async {
    await schalte();
    await sitzung();
    final raw = kern.ablageFuerTest.db.raw;
    raw.execute('CREATE TRIGGER voll BEFORE INSERT ON messages '
        "BEGIN SELECT RAISE(ABORT, 'voll'); END");
    await annaSchreibt(await annasUmschlag('m1', 'passt nicht hin'), 'k1');
    await Future<void>.delayed(const Duration(milliseconds: 150));
    raw.execute('DROP TRIGGER voll');
    // Neu aufsetzen: was offen blieb, kaeme jetzt noch einmal.
    await schalte(nahe: false);
    await schalte();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await begegne(kern.weiterFuerTest!, 'wir', fremder, 'fremd');
    await begegne(fremder, 'fremd', annas, 'anna');
    expect(annaZugestellt, isEmpty);
  });

  test('UNLESBAR: keine Bestaetigung', () async {
    await schalte();
    await sitzung();
    final kaputt = await annasUmschlag('x', 'verdorben');
    kaputt[kaputt.length - 1] ^= 1;
    await annaSchreibt(kaputt, 'k1');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final sack = kern.weiterFuerTest!.rucksack;
    expect(sack.gemerkt.single.quittung, isNull);
    expect(sack.zahl(Packart.fuerMich), 0, reason: 'sonst kaeme es bei jedem '
        'Start wieder');
    await begegne(kern.weiterFuerTest!, 'wir', fremder, 'fremd');
    await begegne(fremder, 'fremd', annas, 'anna');
    expect(annaZugestellt, isEmpty);
  });

  test('BLOCKIERT: nichts im Verlauf, keine Bestaetigung', () async {
    await schalte();
    await sitzung();
    final post = await annasUmschlag('x', 'hoerst du mich');
    await kern.blockiere(anna.adresse);
    await kern.nahRuhtFuerTest;
    await annaSchreibt(post, 'k1');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(
        kern.ablageFuerTest.db.raw.select(
            "SELECT 1 FROM messages WHERE body = 'hoerst du mich'"),
        isEmpty);
    await begegne(kern.weiterFuerTest!, 'wir', fremder, 'fremd');
    await begegne(fremder, 'fremd', annas, 'anna');
    expect(annaZugestellt, isEmpty);
  });

  test('GESPERRT UND WIEDER AUF: der Rucksack ist noch da', () async {
    await schalte();
    await sitzung();
    await kern.sendMessage(anna.adresse, 'ueberlebt die Sperre');
    await warteBis(() => kern.weiterFuerTest!.rucksack.pakete.isNotEmpty);
    await kern.lock();
    expect(kern.weiterFuerTest, isNull, reason: 'gesperrt traegt es nichts');
    await kern.initialize();
    await kern.nahRuhtFuerTest;
    await warteBis(() => kern.weiterFuerTest != null);
    expect(kern.weiterFuerTest!.rucksack.pakete, hasLength(1));
    await rundgang();
    expect((await lies(annaBekam.single.umschlag)).text, 'ueberlebt die Sperre');
  });

  /// Eines, das weder von uns noch fuer uns ist, liegt bei uns im Rucksack.
  Future<void> wirTragenFremdes() async {
    final einer = await X25519().newKeyPair(), anderer = await X25519().newKeyPair();
    final an = Uint8List.fromList((await anderer.extractPublicKey()).bytes);
    final sender = Weiterreichen(
        ablage: SpeicherAblage(), grenzen: _grenzen, fuerAndere: true);
    await sender.starte(
        kontakte: [
          NahKontakt(
              adresse: 'anderer',
              identitaet: an,
              geheimnis: await Leuchtfeuer.gemeinsamesGeheimnis(
                  eigenerSchluessel: einer, fremderOeffentlicher: an)),
        ],
        eigenerOeffentlicher:
            Uint8List.fromList((await einer.extractPublicKey()).bytes));
    await sender.sende('anderer', Uint8List(100), 'x');
    await begegne(sender, 'sender', kern.weiterFuerTest!, 'wir');
    expect(kern.weiterFuerTest!.rucksack.zahl(Packart.fremd), 1);
  }

  test('SPERREN: im Speicher ist SOFORT nichts mehr, Fremdes bleibt '
      'verschlossen liegen und geht nach dem Aufschliessen weiter', () async {
    await schalte();
    await sitzung();
    await wirTragenFremdes();
    await kern.sendMessage(anna.adresse, 'unterwegs');
    final w = kern.weiterFuerTest!;
    await warteBis(() => w.rucksack.zahl(Packart.eigen) == 1);

    final zu = kern.lock();
    // Kein Warten dazwischen.
    expect(kern.weiterFuerTest, isNull);
    expect(w.rucksack.pakete, isEmpty);
    expect(w.rucksack.gemerkt, isEmpty);
    expect(w.angebot('fremd'), isNull);
    await zu;

    await kern.initialize();
    await kern.nahRuhtFuerTest;
    await warteBis(() => kern.weiterFuerTest != null);
    final sack = kern.weiterFuerTest!.rucksack;
    expect([sack.zahl(Packart.eigen), sack.zahl(Packart.fremd)], [1, 1]);
  });

  test('SPERREN, WAEHREND ES GERADE ANGEHT: der Funk geht nicht mehr an',
      () async {
    await schalte(weiter: false);
    final an = kern.setPreferences(
        const AppPreferences(naheAn: true, weiterreichen: true));
    for (var i = 0; i < 20000 && kern.weiterFuerTest == null; i++) {
      i % 500 == 499
          ? await Future<void>.delayed(Duration.zero)
          : await Future<void>.microtask(() {});
    }
    // Jetzt liest er den Rucksack, und der Funk weiss noch von nichts.
    expect(kern.weiterFuerTest, isNotNull, reason: 'GEGENPROBE');
    final werbungen = funk!.werbungen.length;
    final zu = kern.lock();
    expect(kern.weiterFuerTest, isNull);
    await zu;
    try {
      await an;
    } catch (_) {
      // Die Einstellung kam an eine geschlossene Datenbank.
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(funk!.werbungen, hasLength(werbungen));
    expect(funk!.suchtGerade, isFalse);
    expect(funk!.postfachOffen, isFalse);
    expect(kern.weiterFuerTest, isNull);
  });

  test('SPERREN UND GLEICH WIEDER AUF, bevor das Telefon den Funk aus hat: '
      'danach traegt es weiter', () async {
    await schalte();
    await wirTragenFremdes();
    final tor = funk!.ausTor = Completer<void>();
    final zu = kern.lock();
    await kern.initialize();
    await kern.nahRuhtFuerTest;
    await warteBis(() => kern.weiterFuerTest != null);
    expect(kern.weiterFuerTest, isNotNull, reason: 'GEGENPROBE');
    // Erst jetzt wird das Sperren von vorhin fertig.
    tor.complete();
    await zu;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(kern.weiterFuerTest, isNotNull);
    expect(kern.weiterFuerTest!.rucksack.zahl(Packart.fremd), 1);
    expect(kern.weiterFuerTest!.angebot('fremd'), isNotNull);
  });

  test('ALLES LOESCHEN: auch Fremdes ist weg, und schon waehrenddessen gibt es '
      'nichts mehr heraus', () async {
    await schalte();
    await sitzung();
    await wirTragenFremdes();
    await kern.sendMessage(anna.adresse, 'unterwegs');
    final w = kern.weiterFuerTest!;
    await warteBis(() => w.rucksack.zahl(Packart.eigen) == 1);
    final pfad = '${ordner.path}${Platform.pathSeparator}t.db';
    expect(File(pfad).existsSync(), isTrue, reason: 'GEGENPROBE');

    final tor = tresor.loeschTor = Completer<void>();
    final fertig = kern.wipeEverything();
    expect(kern.weiterFuerTest, isNull);
    expect(w.rucksack.pakete, isEmpty);
    expect(w.rucksack.gemerkt, isEmpty);
    final a = annas.angebot('x');
    if (a != null) expect(await w.nimm('anna', a), isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(kern.weiterFuerTest, isNull);
    tor.complete();
    await fertig;
    for (final endung in ['', '-wal', '-shm', '-journal']) {
      expect(File('$pfad$endung').existsSync(), isFalse, reason: endung);
    }
    expect(kern.weiterFuerTest, isNull);
  });

  test('AUSSCHALTEN loescht, was wir fuer andere trugen', () async {
    await schalte();
    await sitzung();
    await kern.sendMessage(anna.adresse, 'unterwegs');
    await warteBis(() => kern.weiterFuerTest!.rucksack.pakete.isNotEmpty);
    expect(tabellen(), isTrue);
    await schalte(weiter: false);
    expect(kern.weiterFuerTest, isNull);
    expect(tabellen(), isFalse);
    expect((await letzte()).status, MessageStatus.sending,
        reason: 'die Nachricht selbst wartet weiter');
  });

  test('WER UNSERE ANWESENHEIT NICHT SIEHT, dessen Pakete erkennen wir trotzdem',
      () async {
    kern.ablageFuerTest.speichereKontakt(Contact(
        id: anna.adresse,
        addedAt: DateTime.now().toUtc(),
        zeigtAnwesenheit: false));
    await schalte();
    await sitzung();
    await annaSchreibt(await annasUmschlag('von-anna', 'ich bins'), 'k1');
    await warteBis(() => kern.weiterFuerTest!.rucksack.gemerkt
        .any((g) => g.quittung != null));
    expect((await letzte()).text, 'ich bins');
  });

  test('DIE EINSTELLUNG ueberlebt einen Neustart', () async {
    await schalte();
    await kern.dispose();
    kern = baue();
    await kern.initialize();
    await kern.nahRuhtFuerTest;
    expect((await kern.getPreferences()).weiterreichen, isTrue);
    await warteBis(() => kern.weiterFuerTest != null);
    expect(kern.weiterFuerTest, isNotNull);
  });

  test('DASS GEFRAGT WURDE, ueberlebt ihn auch; ab Werk ist nicht gefragt',
      () async {
    expect((await kern.getPreferences()).weiterGefragt, isFalse);
    await kern.setPreferences(const AppPreferences(weiterGefragt: true));
    await kern.dispose();
    kern = baue();
    await kern.initialize();
    final e = await kern.getPreferences();
    expect([e.weiterGefragt, e.weiterreichen], [true, false]);
  });
}
