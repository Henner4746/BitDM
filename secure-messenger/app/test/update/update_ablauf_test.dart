// update_ablauf_test.dart — wann der Updater etwas tut, und vor allem: wann nicht.
//
// Netz und Platte sind echt (ein kleiner Server, ein Ordner), nur das Einrichten ist eine
// Attrappe: was am System haengt, pruefen update_linux_test.dart und die Laeufe auf Windows.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/core/update/update_ablauf.dart';
import 'package:bitdm/core/update/update_art.dart';
import 'package:bitdm/core/update/update_einrichter.dart';
import 'package:bitdm/core/update/update_laden.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/update_hilfe.dart';

void main() {
  late WegwerfSchluessel ich;
  late UpdateServer server;
  late Directory ordner;
  late EinrichterAttrappe einrichter;
  late UpdateAblauf u;
  late DateTime uhr;
  var netz = true, vonSelbst = true;
  final paket = List.filled(5000, 7);

  setUpAll(() => ich = WegwerfSchluessel.neu());

  UpdateAblauf neu({String eigene = '3.0.0', Duration pause = Duration.zero}) => UpdateAblauf(
      einrichter: einrichter,
      lader: UpdateLader(
          basis: server.basis,
          stille: const Duration(seconds: 2),
          listenFrist: const Duration(seconds: 2)),
      schluessel: [ich.oeffentlich],
      eigene: eigene,
      probe: true,
      jetzt: () => uhr,
      pause: () => pause)
    ..darfInsNetz = (() => netz)
    ..darfVonSelbst = (() => vonSelbst);

  setUp(() async {
    server = await UpdateServer.starte();
    ordner = Directory.systemTemp.createTempSync('bitdm-ablauf');
    einrichter = EinrichterAttrappe(wo: ordner);
    uhr = DateTime.utc(2026, 12, 27);
    netz = vonSelbst = true;
    server.gibHeraus(ich, '3.0.1', 'linux-x64', 'bitdm-linux-x64-3.0.1.tar.gz', paket);
    u = neu();
  });
  tearDown(() async {
    u.dispose();
    await server.halt();
    for (var i = 0; ordner.existsSync() && i < 20; i++) {
      try {
        ordner.deleteSync(recursive: true);
      } on FileSystemException {
        // Das Aufraeumen des Updaters loescht vielleicht gerade darin. Dann gleich noch einmal.
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  Future<void> bis(UpdateLage l, [UpdateAblauf? a]) async {
    for (var i = 0; (a ?? u).lage != l && i < 400; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect((a ?? u).lage, l);
  }

  Future<void> ruhe() => Future<void>.delayed(const Duration(milliseconds: 120));
  List<String> liegt() {
    final o = Directory('${ordner.path}/update');
    return !o.existsSync()
        ? []
        : ([for (final e in o.listSync()) e.uri.pathSegments.last]..sort());
  }

  Future<void> richteEin(UpdateAblauf a, [List<String>? schritte]) => a.einrichten(
      schliesse: () async => schritte?.add('zu'), beende: () async => schritte?.add('ende'));

  test('DER GANZE WEG: angesagt, still geladen, bereit, auf Tipp eingerichtet', () async {
    final gesehen = <(UpdateLage, bool)>[];
    u.addListener(() => gesehen.add((u.lage, u.still)));
    await u.angesagt('3.0.1');
    await bis(UpdateLage.bereit);
    // Bis "bereit" war alles still: keine Karte.
    expect(gesehen.takeWhile((e) => e.$1 != UpdateLage.bereit).where((e) => !e.$2 && e.$1 != UpdateLage.nichts),
        isEmpty);
    expect(u.still, isFalse);
    expect(einrichter.auftraege, isEmpty, reason: 'eingerichtet wird nie ungefragt');
    final schritte = <String>[];
    await richteEin(u, schritte);
    expect(schritte, ['zu', 'ende']);
    expect(einrichter.auftraege.single.paket.readAsBytesSync(), paket);
    expect(einrichter.auftraege.single.fassung, '3.0.1');
  });

  group('Keine Anfrage', () {
    Future<void> bleibtStill(Future<void> Function() tu) async {
      await tu();
      await ruhe();
      expect(server.anfragen, isEmpty);
    }

    test('ohne neue Fassung', () => bleibtStill(() async {
          await u.angesagt(null);
          await u.angesagt('3.0.0');
          await u.angesagt('2.9.9');
          expect(u.lage, UpdateLage.nichts);
          expect(u.neu, isNull);
        }));

    test('bei "Nur in der Naehe" oder gesperrt, auch nicht auf Tipp', () => bleibtStill(() async {
          netz = false;
          await u.angesagt('3.0.1');
          await u.laden();
        }));

    test('bei Schalter aus oder ueber Tor: nur ein Angebot, sofort zu sehen',
        () => bleibtStill(() async {
              vonSelbst = false;
              await u.angesagt('3.0.1');
              expect((u.lage, u.still), (UpdateLage.angeboten, false));
            }));

    test('auf dem Handy und am Mac nie von selbst', () => bleibtStill(() async {
          for (final a in [UpdateArt.androidPaket, UpdateArt.macPaket]) {
            einrichter.welche = a;
            final v = neu();
            addTearDown(v.dispose);
            await v.angesagt('3.0.1');
            expect((v.lage, v.still), (UpdateLage.angeboten, false), reason: '$a');
          }
        }));

    test('wo nur der Hinweis geht, und fuer eine Vorabfassung', () => bleibtStill(() async {
          await u.angesagt('3.0.1-beta');
          expect(u.lage, UpdateLage.hinweis);
          einrichter.welche = UpdateArt.hinweis;
          final v = neu();
          addTearDown(v.dispose);
          await v.angesagt('3.0.1');
          expect(v.lage, UpdateLage.hinweis);
          await v.laden();
          expect(v.lage, UpdateLage.hinweis);
        }));

    test('solange die Pause laeuft, und nach dem Ende von BitDM', () => bleibtStill(() async {
          final v = neu(pause: const Duration(milliseconds: 60));
          await v.angesagt('3.0.1');
          v.dispose();
        }));
  });

  test('auf Tipp geht es, auch wenn von selbst nicht', () async {
    vonSelbst = false;
    await u.angesagt('3.0.1');
    await u.laden();
    expect((u.lage, u.still), (UpdateLage.bereit, false));
  });

  test('DER SCHALTER WIRKT SOFORT, in beide Richtungen', () async {
    vonSelbst = false;
    await u.angesagt('3.0.1');
    vonSelbst = true;
    u.geaendert();
    await bis(UpdateLage.bereit);
    final v = neu(pause: const Duration(milliseconds: 80));
    addTearDown(v.dispose);
    server.anfragen.clear();
    await v.angesagt('3.0.1');
    expect(v.still, isTrue);
    vonSelbst = false;
    v.geaendert();
    expect((v.lage, v.still), (UpdateLage.angeboten, false));
    await ruhe();
    expect(server.anfragen, isEmpty);
  });

  test('"NUR IN DER NAEHE" WAEHREND DES LADENS: bricht sofort ab', () async {
    final haengt = Completer<void>();
    server.antworte = (r) async {
      if (!r.uri.path.endsWith('.gz')) return false;
      r.response.contentLength = paket.length;
      r.response.add(paket.sublist(0, 100));
      await r.response.flush();
      haengt.complete();
      return Completer<bool>().future;
    };
    await u.angesagt('3.0.1');
    await haengt.future;
    expect(u.lage, UpdateLage.laedt);
    netz = false;
    u.geaendert();
    await bis(UpdateLage.angeboten);
    server.anfragen.clear();
    await ruhe();
    expect(server.anfragen, isEmpty);
  });

  test('DER WEG WECHSELT WAEHREND DES LADENS (Tor an oder aus): Schluss, auch auf Tipp', () async {
    var tor = false;
    u.weg = () => tor;
    vonSelbst = false;
    final haengt = Completer<void>();
    server.antworte = (r) async {
      if (!r.uri.path.endsWith('.gz')) return false;
      r.response
        ..contentLength = paket.length
        ..bufferOutput = false;
      r.response.add(paket.sublist(0, 100));
      await r.response.flush();
      if (!haengt.isCompleted) haengt.complete();
      return Completer<bool>().future;
    };
    await u.angesagt('3.0.1');
    unawaited(u.laden());
    await haengt.future;
    u.geaendert();
    await ruhe();
    expect(u.lage, UpdateLage.laedt, reason: 'derselbe Weg');
    tor = true;
    u.geaendert();
    await bis(UpdateLage.angeboten);
    expect(u.mangel, isNull, reason: 'abgebrochen, nicht am schweigenden Server gescheitert');
    server.antworte = null;
    await u.laden();
    expect(u.lage, UpdateLage.bereit);
    expect(server.bereiche.last, 'bytes=100-', reason: 'was da war, bleibt');
  });

  test('ANSAGE ZURUECKGENOMMEN: auch "bereit" ist weg, samt der Datei', () async {
    await u.angesagt('3.0.1');
    await bis(UpdateLage.bereit);
    expect(liegt(), ['bitdm-linux-x64-3.0.1.tar.gz']);
    await u.angesagt(null);
    expect(u.lage, UpdateLage.nichts);
    await richteEin(u);
    expect(einrichter.auftraege, isEmpty);
    await ruhe();
    expect(liegt(), isEmpty);
  });

  test('EINE NOCH NEUERE loest die bereite ab', () async {
    await u.angesagt('3.0.1');
    await bis(UpdateLage.bereit);
    server.gibHeraus(ich, '3.0.2', 'linux-x64', 'bitdm-linux-x64-3.0.2.tar.gz', [1, 2, 3]);
    await u.angesagt('3.0.2');
    expect(u.lage, isNot(UpdateLage.bereit));
    await bis(UpdateLage.bereit);
    expect(u.neu, '3.0.2');
    expect(liegt(), ['bitdm-linux-x64-3.0.2.tar.gz']);
  });

  test('NACH EINEM NEUSTART liegt das Paket noch da und wird nicht noch einmal geladen', () async {
    await u.angesagt('3.0.1');
    await bis(UpdateLage.bereit);
    final v = neu();
    addTearDown(v.dispose);
    server.anfragen.clear();
    await v.angesagt('3.0.1');
    await bis(UpdateLage.bereit, v);
    expect(server.anfragen, ['GET /update/3.0.1/liste']);
  });

  group('Was nicht stimmt', () {
    Future<void> endetBei(UpdateLage l) async {
      await u.angesagt('3.0.1');
      await bis(l);
      expect(liegt(), isEmpty);
      // Und dabei bleibt es bis zum naechsten Start.
      server.anfragen.clear();
      await u.angesagt('3.0.1');
      u.geaendert();
      await ruhe();
      expect(server.anfragen, isEmpty);
      expect(u.lage, l);
    }

    test('FREMDER SCHLUESSEL: verworfen, danach Ruhe', () async {
      server.gibHeraus(WegwerfSchluessel.neu(), '3.0.1', 'linux-x64',
          'bitdm-linux-x64-3.0.1.tar.gz', paket);
      await endetBei(UpdateLage.verworfen);
    });

    test('OHNE UNTERSCHRIFT: verworfen', () async {
      server.lege('3.0.1', 'liste', listenText().codeUnits);
      await endetBei(UpdateLage.verworfen);
    });

    test('ANDERE DATEI: verworfen', () async {
      server.lege('3.0.1', 'bitdm-linux-x64-3.0.1.tar.gz', List.filled(5000, 8));
      await endetBei(UpdateLage.verworfen);
    });

    test('DIE ALTE LISTE AN DER STELLE DER NEUEN: verworfen', () async {
      server.lege('3.0.1', 'liste', unterschrieben(listenText(fassung: '2.9.0'), ich));
      await endetBei(UpdateLage.verworfen);
    });

    test('ABGELAUFEN: nur der Hinweis, kein Fehler', () async {
      uhr = DateTime.utc(2100);
      await endetBei(UpdateLage.hinweis);
    });

    test('FUER DIESES SYSTEM NICHTS DABEI: nur der Hinweis', () async {
      server.lege('3.0.1', 'liste',
          unterschrieben(listenText(dateien: ['datei mac x 5 ${'a' * 64}'], gueltigBis: '2099-01-01'), ich));
      await endetBei(UpdateLage.hinweis);
    });

    test('NEUES FORMAT: nur der Hinweis', () async {
      server.lege('3.0.1', 'liste', unterschrieben(listenText(kopf: 'BitDM-Update 2'), ich));
      await endetBei(UpdateLage.hinweis);
    });
  });

  test('KEINE LISTE DA (404): der Hinweis, und beim naechsten Anmelden frueheste in 10 Minuten',
      () async {
    server.dateien.clear();
    await u.angesagt('3.0.1');
    await bis(UpdateLage.hinweis);
    server.gibHeraus(ich, '3.0.1', 'linux-x64', 'bitdm-linux-x64-3.0.1.tar.gz', paket);
    server.anfragen.clear();
    await u.angesagt('3.0.1');
    await ruhe();
    expect(server.anfragen, isEmpty, reason: 'zu frueh');
    final v = neu();
    addTearDown(v.dispose);
    await v.angesagt('3.0.1');
    await bis(UpdateLage.bereit, v);
  });

  test('AUF TIPP KEIN NETZ: es steht da, und ein zweiter Tipp geht', () async {
    vonSelbst = false;
    server.antworte = (r) async {
      r.response.statusCode = 503;
      await r.response.close();
      return true;
    };
    await u.angesagt('3.0.1');
    await u.laden();
    expect((u.lage, u.mangel), (UpdateLage.angeboten, UpdateMangel.netz));
    server.antworte = null;
    await u.laden();
    expect((u.lage, u.mangel), (UpdateLage.bereit, null));
  });

  test('KEIN PLATZ ODER KEIN SCHREIBRECHT: BitDM laeuft weiter und sagt es', () async {
    if (Platform.isWindows) return markTestSkipped('Rechte wie unter Linux');
    vonSelbst = false;
    Process.runSync('chmod', ['500', ordner.path]);
    addTearDown(() => Process.runSync('chmod', ['700', ordner.path]));
    await u.angesagt('3.0.1');
    await u.laden();
    expect((u.lage, u.mangel), (UpdateLage.angeboten, UpdateMangel.netz));
    Process.runSync('chmod', ['700', ordner.path]);
    if (!File('/dev/full').existsSync()) return;
    Directory('${ordner.path}/update').createSync();
    Link('${ordner.path}/update/bitdm-linux-x64-3.0.1.tar.gz.teil').createSync('/dev/full');
    await u.laden();
    expect((u.lage, u.mangel), (UpdateLage.angeboten, UpdateMangel.platz));
  });

  test('UNTER ANDROID ERST DIE ZUSTIMMUNG, mit der Groesse aus der geprueften Liste', () async {
    einrichter.welche = UpdateArt.androidPaket;
    server.gibHeraus(ich, '3.0.1', 'android', 'bitdm-3.0.1.apk', paket);
    await u.angesagt('3.0.1');
    final gefragt = <int>[];
    await u.laden(frage: (d) async {
      gefragt.add(d.groesse);
      return false;
    });
    expect(gefragt, [paket.length]);
    expect(u.lage, UpdateLage.angeboten);
    expect(server.anfragen, ['GET /update/3.0.1/liste'], reason: 'ohne Ja kein Paket');
    await u.laden(frage: (d) async => true);
    expect(u.lage, UpdateLage.bereit);
  });

  test('"ABBRECHEN": haelt an, und von selbst faengt es heute nicht wieder an', () async {
    final haengt = Completer<void>();
    server.antworte = (r) async {
      if (!r.uri.path.endsWith('.gz')) return false;
      r.response.contentLength = paket.length;
      r.response.add(paket.sublist(0, 100));
      await r.response.flush();
      if (!haengt.isCompleted) haengt.complete();
      return Completer<bool>().future;
    };
    await u.angesagt('3.0.1');
    await haengt.future;
    u.brichAb();
    await bis(UpdateLage.angeboten);
    server.anfragen.clear();
    await ruhe();
    expect(server.anfragen, isEmpty);
  });

  group('Einrichten', () {
    setUp(() async {
      await u.angesagt('3.0.1');
      await bis(UpdateLage.bereit);
    });

    test('ES GEHT NICHT: BitDM laeuft weiter, nichts ist zu, und es steht da', () async {
      einrichter.wirft = const EinrichtenGescheitert('Versuch');
      final schritte = <String>[];
      await richteEin(u, schritte);
      expect(schritte, isEmpty);
      expect(u.lage, UpdateLage.misslungen);
      // Noch einmal: das Paket liegt noch da.
      einrichter.wirft = null;
      await u.laden();
      expect(u.lage, UpdateLage.bereit);
    });

    test('irgendein anderer Fehler auch', () async {
      einrichter.wirft = StateError('damit hat niemand gerechnet');
      await richteEin(u);
      expect(u.lage, UpdateLage.misslungen);
    });

    test('ABGELEHNT (Android): es bleibt bereit', () async {
      einrichter.wirft = const EinrichtenAbgelehnt();
      await richteEin(u);
      expect(u.lage, UpdateLage.bereit);
    });

    test('DAS SYSTEM SAGT ERST SPAETER NEIN (Android): dann steht es da', () async {
      einrichter.beiFehlschlag!();
      expect(u.lage, UpdateLage.misslungen);
      await u.angesagt(null);
      einrichter.beiFehlschlag!();
      expect(u.lage, UpdateLage.nichts, reason: 'das gehoert zu etwas, das es nicht mehr gibt');
    });

    test('INZWISCHEN AUSGETAUSCHT: verworfen und geloescht', () async {
      einrichter.wirft = const EinrichtenGescheitert('andere Datei', falscheDatei: true);
      await richteEin(u);
      expect(u.lage, UpdateLage.verworfen);
      expect(liegt(), isEmpty);
    });

    test('INZWISCHEN ABGELAUFEN: es wird nicht mehr eingerichtet', () async {
      uhr = DateTime.utc(2100);
      await richteEin(u);
      expect(einrichter.auftraege, isEmpty);
      expect(u.lage, UpdateLage.hinweis);
    });

    test('"Spaeter" merkt sich das nur bis zum naechsten Start', () async {
      u.spaeter();
      expect(u.weggelegt, isTrue);
      await u.angesagt('3.0.1');
      expect((u.lage, u.weggelegt), (UpdateLage.bereit, true), reason: 'neu angemeldet');
      final v = neu();
      addTearDown(v.dispose);
      await v.angesagt('3.0.1');
      await bis(UpdateLage.bereit, v);
      expect(v.weggelegt, isFalse);
    });

    test('ALLES LOESCHEN: das Paket geht mit', () async {
      await u.vergiss();
      expect(u.lage, UpdateLage.nichts);
      expect(Directory('${ordner.path}/update').existsSync(), isFalse);
    });
  });

  test('DER LETZTE START BRACH AB: nicht gleich noch einmal von selbst', () async {
    u.ebenMisslungen = true;
    await u.angesagt('3.0.1');
    await ruhe();
    expect(u.lage, UpdateLage.misslungen);
    expect(server.anfragen, isEmpty);
    // Von Hand schon.
    await u.laden();
    expect(u.lage, UpdateLage.bereit);
  });

  test('DIE ALTE FASSUNG LAEUFT VON NEBENAN (Windows, letzter Ausweg): das Setup bleibt liegen', () async {
    // Windows macht damit beim naechsten Anmelden weiter (windows/bitdm.iss).
    final o = Directory('${ordner.path}/update')..createSync();
    File('${o.path}/bitdm-windows-setup-3.0.1.exe').writeAsStringSync('Setup');
    einrichter.welche = UpdateArt.hinweis;
    u.ebenMisslungen = true;
    await u.angesagt('3.0.1');
    await ruhe();
    expect(u.lage, UpdateLage.hinweis);
    expect(liegt(), ['bitdm-windows-setup-3.0.1.exe']);
    // Nimmt der Relay die Fassung zurueck, geht es mit weg.
    await u.angesagt(null);
    await ruhe();
    expect(liegt(), isEmpty);
  });

  test('ALTE PAKETE VERSCHWINDEN, wenn BitDM aktuell ist', () async {
    final o = Directory('${ordner.path}/update')..createSync();
    File('${o.path}/bitdm-linux-x64-3.0.0.tar.gz').writeAsStringSync('alt');
    await u.angesagt('3.0.0');
    await ruhe();
    expect(o.existsSync(), isFalse);
    expect(einrichter.geraeumt, 1);
  });

  test('MEHRERE ANMELDUNGEN HINTEREINANDER laden nur einmal', () async {
    for (var i = 0; i < 5; i++) {
      unawaited(u.angesagt('3.0.1'));
    }
    await bis(UpdateLage.bereit);
    await ruhe();
    expect(server.anfragen, hasLength(2));
  });
}
