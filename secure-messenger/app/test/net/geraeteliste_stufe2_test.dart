// geraeteliste_stufe2_test.dart — die App prueft die Geraeteliste selbst.
//
// Stufe 1 der Geraeteabmeldung sitzt im Relay: er laesst ein abgemeldetes
// Geraet nicht mehr herein (test_relay.py, geraeteabmeldung_test.dart). Stufe 2
// sitzt hier: auch ein Relay, der luegt, bekommt keine Kopie fuer ein Geraet,
// das nicht in der SIGNIERTEN Liste steht — weder von einer Gegenstelle noch
// als Spiegel von uns selbst. Die Liste faelschen kann er nicht, sie ist vom
// Identitaetsschluessel unterschrieben; zuruecknehmen auch nicht, die App geht
// nie hinter eine gesehene Epoche zurueck.
//
// GEGEN DIE ATTRAPPE, weil genau das gebraucht wird: ein Relay, der etwas
// anderes ausliefert, als er sollte. Der echte relay_server.py tut das nicht.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/crypto/signal_identity.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/envelope.dart';
import 'package:bitdm/core/net/geraeteliste.dart';
import 'package:bitdm/core/net/payload.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/store/signal_store.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libsignal/libsignal.dart';

import '../support/absender.dart';
import '../support/relay_attrappe.dart';
import '../support/signal_hilfe.dart';

void main() {
  late Directory ordner;
  late Relaylage lage;
  late RealMessengerCore kern;
  late List<String> woerter;

  Future<bool> warteBis(bool Function() fertig,
      {Duration frist = const Duration(seconds: 10)}) async {
    final ende = DateTime.now().add(frist);
    while (!fertig() && DateTime.now().isBefore(ende)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    return fertig();
  }

  setUp(() async {
    await signalBereit();
    ordner = await Directory.systemTemp.createTemp('bitdm-stufe2');
    lage = Relaylage()
      // EIN RELAY MIT GERAETELISTE: `geraeteliste()` antwortet (sonst bliebe
      // der Kern beim alten Verhalten), und Listen werden abgelegt.
      ..liste = []
      ..kenntListen = true;
    kern = RealMessengerCore(
      secretStore: SpeicherImKopf(),
      databasePath: '${ordner.path}${Platform.pathSeparator}k.db',
      relayUri: Uri.parse('http://127.0.0.1:1'),
      relayFactory: (uri, id) {
        final r = ZaehlRelay(id, lage);
        lage.gebaut.add(r);
        return r;
      },
    );
    await kern.initialize();
    woerter = await kern.createIdentity();
    await kern.connect();
  });

  tearDown(() async {
    await kern.dispose();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {
      // Windows gibt Handles verzoegert frei.
    }
  });

  ZaehlRelay relay() => lage.gebaut.last as ZaehlRelay;

  Future<SignalIdentity> ich() async => SignalIdentityBridge.fromDerived(
      await KeyDerivation.fromMnemonic(woerter),
      registrationId: 1);

  Future<BitdmSignalStore> eigenerSpeicher() async =>
      SignalStoreRepository(kern.datenbankFuerTest)
          .openStore(await KeyDerivation.fromMnemonic(woerter));

  PrivateKey meinGeraeteschluessel() => PrivateKey.deserialize(
      bytes: base64.decode(kern.datenbankFuerTest.meta('geraeteschluessel')!));

  Geraeteliste eigeneListe() =>
      Geraeteliste.pruefe(lage.listen[kern.myId], adresse: kern.myId);

  List<String> sitzungen() => kern.datenbankFuerTest.raw
      .select('SELECT address FROM sessions')
      .map((r) => r['address']! as String)
      .toList();

  test('beim ersten Verbinden legt die App ihre Liste an und steht darin',
      () async {
    expect(kern.geraeteStand, ListenStand.mitglied);
    final l = eigeneListe();
    expect(l.epoche, 1);
    expect(l.kennungen, {kern.geraetId});
    expect(relay().geraeteSchluessel, isNotNull,
        reason: 'mit Liste unterschreibt die Anmeldung auch der Geraeteschluessel');
    expect(kern.eigeneGeraete.single.istDieses, isTrue);
    expect(kern.eigeneGeraete.single.name, isNotNull,
        reason: 'der Name steht verschluesselt in der Liste und ist lesbar');
  });

  test(
      'EIN EIGENES GERAET AUSSERHALB DER LISTE BEKOMMT KEINEN SPIEGEL — auch '
      'mit echtem, von uns unterschriebenem Prekey', () async {
    // So saehe das Buendel eines abgemeldeten Zweitgeraets aus, das ein Relay
    // weiter ausliefert: der signierte Prekey ist ECHT, mit unserem
    // Identitaetsschluessel unterschrieben, als das Geraet noch dazugehoerte.
    // Der Reflexionsriegel (§12.1) greift hier nicht — es ist nicht unser
    // eigener Prekey, sondern der eines anderen Geraets. Nur die Liste hilft.
    final speicher = await eigenerSpeicher();
    final spk = neuerSpk(speicher.identity.keyPair, 55);
    final kyber = neuerKyber(speicher.identity.keyPair, 55);
    final otk = neuerPreKey(5500);
    Map<String, Object?> geraet5() => {
          'device_id': 5,
          'registration_id': 99,
          'signed_prekey_id': spk.id(),
          'signed_prekey': base64.encode(spk.publicKey()),
          'signed_prekey_sig': base64.encode(spk.signature()),
          'one_time_prekey': {
            'key_id': otk.id(),
            'public_key': base64.encode(otk.publicKey()),
          },
          'kyber_prekey_id': kyber.id(),
          'kyber_prekey': base64.encode(kyber.getPublicKey().serialize()),
          'kyber_prekey_sig': base64.encode(kyber.signature()),
        };
    lage.liste = [kern.geraetId, 5];
    lage.buendel = (wen) => wen == kern.myId
        ? {
            'user_id': kern.myId,
            'identity_key': base64.encode(speicher.identity.rawPublicKey),
            ...geraet5(),
            'geraete': [geraet5()],
          }
        : <String, Object?>{};

    await kern.disconnect();
    await kern.connect();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(sitzungen().where((s) => s.endsWith(':5')), isEmpty,
        reason: 'Geraet 5 steht nicht in der signierten Liste');

    // Ein Mitglied (wir) nimmt Geraet 5 auf: Fassung 2.
    final gs5 = PrivateKey.generate();
    final eins = eigeneListe();
    final zwei = Geraeteliste.unterschreibe(
      identitaet: await ich(),
      geraeteschluessel: meinGeraeteschluessel(),
      epoche: 2,
      geraete: [...eins.geraete, GeraeteEintrag(5, rohOeffentlich(gs5), '')],
      unterzeichner: kern.geraetId,
    );
    lage.listen[kern.myId] = zwei.alsJson();
    relay().herein(const RelayGeraetelisteNeu(2));
    expect(await warteBis(() => sitzungen().any((s) => s.endsWith(':5'))), isTrue,
        reason: 'GEGENPROBE: in der Liste bekommt Geraet 5 seine Sitzung');

    // Und wieder abgemeldet: Fassung 3 ohne Geraet 5.
    final drei = Geraeteliste.unterschreibe(
      identitaet: await ich(),
      geraeteschluessel: meinGeraeteschluessel(),
      epoche: 3,
      geraete: eins.geraete,
      unterzeichner: kern.geraetId,
    );
    lage.listen[kern.myId] = drei.alsJson();
    relay().herein(const RelayGeraetelisteNeu(3));
    expect(await warteBis(() => !sitzungen().any((s) => s.endsWith(':5'))), isTrue,
        reason: 'mit der Abmeldung geht die Sitzung zum abgemeldeten Geraet');

    // EIN RELAY, DER DIE ALTE FASSUNG WIEDER EINSPIELT, holt es nicht zurueck.
    lage.listen[kern.myId] = zwei.alsJson();
    relay().herein(const RelayGeraetelisteNeu(2));
    await kern.disconnect();
    await kern.connect();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(sitzungen().where((s) => s.endsWith(':5')), isEmpty,
        reason: 'nie zurueck hinter eine gesehene Epoche');
  });

  /// Ein Relay, der fuer die eigene Adresse ein Geraet 5 mit echtem, von uns
  /// unterschriebenem Buendel anbietet — ob es eine Sitzung bekommt, haengt
  /// dann allein an der Liste.
  Future<void> bieteGeraet5An() async {
    final speicher = await eigenerSpeicher();
    final spk = neuerSpk(speicher.identity.keyPair, 55);
    final kyber = neuerKyber(speicher.identity.keyPair, 55);
    final geraet5 = <String, Object?>{
      'device_id': 5,
      'registration_id': 99,
      'signed_prekey_id': spk.id(),
      'signed_prekey': base64.encode(spk.publicKey()),
      'signed_prekey_sig': base64.encode(spk.signature()),
      'kyber_prekey_id': kyber.id(),
      'kyber_prekey': base64.encode(kyber.getPublicKey().serialize()),
      'kyber_prekey_sig': base64.encode(kyber.signature()),
    };
    lage.liste = [kern.geraetId, 5];
    lage.buendel = (wen) => wen == kern.myId
        ? {
            'user_id': kern.myId,
            'identity_key': base64.encode(speicher.identity.rawPublicKey),
            ...geraet5,
            'geraete': [geraet5],
          }
        : <String, Object?>{};
  }

  /// Eine Fassung der eigenen Liste; ohne [mit] unterschreibt dieses Geraet.
  Future<Geraeteliste> eigeneFassung(int epoche, List<GeraeteEintrag> geraete,
          {(int, PrivateKey)? mit}) async =>
      Geraeteliste.unterschreibe(
        identitaet: await ich(),
        geraeteschluessel: mit?.$2 ?? meinGeraeteschluessel(),
        epoche: epoche,
        geraete: geraete,
        unterzeichner: mit?.$1 ?? kern.geraetId,
      );

  int gemerkteEpoche() => Geraeteliste.pruefe(
          jsonDecode(
              kern.datenbankFuerTest.meta('geraeteliste:${kern.myId}')!),
          adresse: kern.myId)
      .epoche;
  int merker() =>
      int.parse(kern.datenbankFuerTest.meta('geraeteliste_mitglied')!);

  Future<void> nimmFassung(Geraeteliste l) async {
    lage.listen[kern.myId] = l.alsJson();
    relay().herein(RelayGeraetelisteNeu(l.epoche));
    expect(await warteBis(() => gemerkteEpoche() == l.epoche), isTrue);
  }

  Future<void> neuVerbinden() async {
    await kern.disconnect();
    await kern.connect();
  }

  test('EINE NEUE LISTE LOESCHT DIE SITZUNG AUCH, WENN GERADE EIN ANDERER '
      'VORGANG DEN SPEICHER HAELT', () async {
    await bieteGeraet5An();
    final eins = eigeneListe();
    final gs5 = PrivateKey.generate();
    await nimmFassung(await eigeneFassung(
        2, [...eins.geraete, GeraeteEintrag(5, rohOeffentlich(gs5), '')]));
    final store = kern.signalStoreFuerTest;
    bool steht() => store.state.sessions.keys.any((s) => s.endsWith(':5'));
    expect(await warteBis(steht), isTrue, reason: 'GEGENPROBE');

    // Ein Vorgang, der seinen Schnappschuss zuruecksetzt, waehrend die Liste
    // ohne Geraet 5 eintrifft.
    final tor = Completer<void>();
    final lauf = kern.signalExklusivFuerTest(() async {
      final vorher = store.schnappschuss();
      await tor.future;
      store.stelleWiederHer(vorher);
    });
    await nimmFassung(await eigeneFassung(3, eins.geraete));
    tor.complete();
    await lauf;

    expect(await warteBis(() => !steht(), frist: const Duration(seconds: 2)),
        isTrue,
        reason: 'im Arbeitsspeicher stand die Sitzung danach wieder');
    expect(sitzungen().where((s) => s.endsWith(':5')), isEmpty);
  });

  group('Der Relay kennt die eigene Liste ploetzlich nicht mehr', () {
    final gs6 = PrivateKey.generate();
    test('DIE GEMERKTE FASSUNG GILT WEITER — auch gegen eine aeltere danach',
        () async {
      // Ein Relay bis 2.3.1, der sie nicht wieder annimmt.
      lage.nurFassungEinsAlsAnlage = true;
      await bieteGeraet5An();
      final eins = eigeneListe();
      final gs5 = PrivateKey.generate();
      final zwei = await eigeneFassung(
          2, [...eins.geraete, GeraeteEintrag(5, rohOeffentlich(gs5), '')]);
      final drei = await eigeneFassung(3, eins.geraete);
      await nimmFassung(zwei);
      expect(await warteBis(() => sitzungen().any((s) => s.endsWith(':5'))),
          isTrue,
          reason: 'GEGENPROBE: in der Liste bekommt Geraet 5 seine Sitzung');
      await nimmFassung(drei);
      expect(await warteBis(() => !sitzungen().any((s) => s.endsWith(':5'))),
          isTrue);
      await neuVerbinden();
      expect(merker(), 3);

      lage.listen.remove(kern.myId);
      await neuVerbinden();
      expect(kern.connectionState, ConnectionState.online);
      expect(kern.geraeteStand, ListenStand.mitglied);
      expect(relay().geraeteSchluessel, isNotNull);
      expect(gemerkteEpoche(), 3, reason: 'nie zurueck hinter eine gesehene');
      expect(merker(), 3);
      expect(kern.relayVerschweigtListe, 3,
          reason: '"Geraete verwalten" muss es sagen');

      lage.listen[kern.myId] = zwei.alsJson();
      relay().herein(const RelayGeraetelisteNeu(2));
      await neuVerbinden();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(gemerkteEpoche(), 3);
      expect(sitzungen().where((s) => s.endsWith(':5')), isEmpty,
          reason: 'Geraet 5 ist seit Fassung 3 abgemeldet');
    });

    test('EINE AELTERE FASSUNG OHNE DIESES GERAET MELDET ES DANACH NICHT AB',
        () async {
      final ichHier = eigeneListe().geraete;
      final gs5 = PrivateKey.generate();
      final e5 = GeraeteEintrag(5, rohOeffentlich(gs5), '');
      // In Fassung 3 stand nur Geraet 5; seit Fassung 4 ist dieses dabei.
      final drei = await eigeneFassung(3, [e5], mit: (5, gs5));
      await nimmFassung(
          await eigeneFassung(4, [...ichHier, e5], mit: (5, gs5)));
      await neuVerbinden();

      lage.listen.remove(kern.myId);
      await neuVerbinden();
      lage.listen[kern.myId] = drei.alsJson();
      await neuVerbinden();
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(kern.geraeteStand, ListenStand.mitglied);
      expect(await kern.secretStore.read(), isNotNull,
          reason: 'die Woerter gehen nur bei einer NEUEREN Liste ohne uns');
    });

    test('FASSUNG 1 BEKOMMT ER WIEDER, Zeichen fuer Zeichen dieselbe', () async {
      final eins = eigeneListe();
      lage.listen.remove(kern.myId);
      await neuVerbinden();
      expect(kern.geraeteStand, ListenStand.mitglied);
      expect(eigeneListe().roh, eins.roh,
          reason: 'eine zweite Fassung 1 saehe fuer Kontakte aus wie ein '
              'Widerspruch');
      expect(kern.relayVerschweigtListe, isNull);
    });

    test('EINE SPAETERE FASSUNG BEKOMMT ER AUCH WIEDER, und die Schluessel '
        'werden neu hinterlegt', () async {
      final gs5 = PrivateKey.generate();
      final e5 = GeraeteEintrag(5, rohOeffentlich(gs5), '');
      final beide = [...eigeneListe().geraete, e5];
      await nimmFassung(await eigeneFassung(2, beide));
      // Unterschrieben von einem ANDEREN Geraet der Liste.
      final drei = await eigeneFassung(3, beide, mit: (5, gs5));
      await nimmFassung(drei);
      await neuVerbinden();
      final anmeldungen = lage.anmeldungen.length;

      lage.listen.remove(kern.myId);
      await neuVerbinden();
      expect(eigeneListe().roh, drei.roh, reason: 'Zeichen fuer Zeichen');
      expect(kern.connectionState, ConnectionState.online);
      expect(kern.relayVerschweigtListe, isNull);
      expect(lage.anmeldungen.length, anmeldungen + 1,
          reason: 'ohne Liste speichert der Relay keinen Geraetenachweis am '
              'signierten Prekey — er muss ihn noch einmal bekommen');

      await neuVerbinden();
      expect(lage.anmeldungen.length, anmeldungen + 1,
          reason: 'aber nicht bei jedem Verbinden');
    });

    test('EINE FASSUNG, MIT DER SICH IHR UNTERZEICHNER ABMELDETE, reicht die '
        'App nicht ein, sondern unterschreibt die naechste', () async {
      final gs5 = PrivateKey.generate();
      final ichHier = eigeneListe().geraete;
      await nimmFassung(await eigeneFassung(
          2, [...ichHier, GeraeteEintrag(5, rohOeffentlich(gs5), '')]));
      await nimmFassung(await eigeneFassung(3, ichHier, mit: (5, gs5)));

      lage.listen.remove(kern.myId);
      await neuVerbinden();
      expect(lage.eingereicht.where((e) => e.liste.epoche == 3), isEmpty,
          reason: 'der Relay koennte die zweite Unterschrift nicht pruefen');
      expect(eigeneListe().epoche, 4);
      expect(eigeneListe().unterzeichner, kern.geraetId);
      expect(eigeneListe().kennungen, {kern.geraetId});
      expect(gemerkteEpoche(), 4);
      expect(kern.connectionState, ConnectionState.online);
      expect(kern.relayVerschweigtListe, isNull);

      // HOECHSTENS EINMAL IN ZEHN MINUTEN von selbst.
      await nimmFassung(await eigeneFassung(
          5, [...ichHier, GeraeteEintrag(6, rohOeffentlich(gs6), '')]));
      await nimmFassung(await eigeneFassung(6, ichHier, mit: (6, gs6)));
      lage.listen.remove(kern.myId);
      await neuVerbinden();
      expect(lage.listen[kern.myId], isNull);
      expect(kern.connectionState, ConnectionState.online);
      expect(kern.relayVerschweigtListe, 6);
      // Auf Wunsch jederzeit.
      await kern.meldeAlleAnderenAb();
      expect(eigeneListe().epoche, 7);
    });
  });

  // ═══════════════════════ Der Relay steht zurueck (GERAETEABMELDUNG §13)

  group('Der Relay hat Daten verloren und eine andere Liste', () {
    final gs5 = PrivateKey.generate();
    GeraeteEintrag e5() => GeraeteEintrag(5, rohOeffentlich(gs5), '');

    /// Der Relay liefert [l] und dazu [beleg], wie einer nach 3.0.0.
    void liefere(Geraeteliste l, {Map<String, Object?>? beleg}) =>
        lage.listen[kern.myId] = {...l.alsJson(), 'beleg': beleg};

    test('EIN BELEG OHNE DIESES GERAET HAELT ES AN, geloescht wird nichts; '
        'Zuruecksetzen geht darueber', () async {
      final eins = eigeneListe();
      liefere(eins, beleg: (await eigeneFassung(16, [e5()], mit: (5, gs5))).alsJson());
      relay().herein(const RelayGeraetelisteNeu(1));
      expect(await warteBis(() => kern.listeBeimServerAelter), isTrue);
      expect(kern.geraeteStand, ListenStand.beitrittNoetig);
      expect(await warteBis(() => kern.connectionState == ConnectionState.error),
          isTrue);
      expect(kern.abgewiesen, isTrue);
      expect(gemerkteEpoche(), 1);
      expect(await kern.secretStore.read(), isNotNull);

      // Auch beim naechsten Verbinden.
      await kern.connect();
      expect(kern.listeBeimServerAelter, isTrue);
      expect(kern.connectionState, isNot(ConnectionState.online));

      final kennung = kern.geraetId;
      await kern.setzeZurueck();
      expect(lage.eingereicht.last.zweck, zweckZuruecksetzen);
      expect(eigeneListe().epoche, 17);
      expect(eigeneListe().kennungen, {kennung}, reason: 'es bleibt dasselbe');
      expect(await warteBis(() => kern.connectionState == ConnectionState.online),
          isTrue);
      expect(kern.listeBeimServerAelter, isFalse);
    });

    test('EIN BELEG, DER DIESES GERAET NENNT, AENDERT NICHTS — auch kein '
        'falsch unterschriebener', () async {
      final eins = eigeneListe();
      final neun =
          await eigeneFassung(9, [...eins.geraete, e5()], mit: (5, gs5));
      final kaputt = {
        ...(await eigeneFassung(9, [e5()], mit: (5, gs5))).alsJson(),
        'sig_identitaet': base64.encode(List.filled(64, 1)),
      };
      for (final beleg in [neun.alsJson(), kaputt]) {
        liefere(eins, beleg: beleg);
        await neuVerbinden();
        expect(kern.connectionState, ConnectionState.online);
        expect(kern.geraeteStand, ListenStand.mitglied);
        expect(gemerkteEpoche(), 1);
        expect(kern.eigeneGeraete, hasLength(1));
      }
      expect(lage.eingereicht, hasLength(1), reason: 'nur die Anlage');
    });

    test('STEHT ES NICHT IN DER LISTE DES RELAYS, zeigt es seine nur als Beleg, '
        'und das nur einem, der Belege kennt', () async {
      final drei = await eigeneFassung(3, eigeneListe().geraete);
      await nimmFassung(drei);
      final fremd = await eigeneFassung(1, [e5()], mit: (5, gs5));
      final ab = lage.eingereicht.length;

      // Ein Relay bis 3.0.0 hat das Feld nicht.
      lage.listen[kern.myId] = fremd.alsJson();
      await neuVerbinden();
      expect(lage.eingereicht.skip(ab), isEmpty);

      liefere(fremd);
      await neuVerbinden();
      final e = lage.eingereicht.skip(ab).single;
      expect(e.zweck, zweckBeleg);
      expect(e.liste.roh, drei.roh);
      expect(gemerkteEpoche(), 3);
    });

    test('EIN ABGEMELDETER SCHLUESSEL GILT NIE WIEDER: nennt ihn eine neuere '
        'Fassung, kommt gleich die naechste ohne ihn', () async {
      await bieteGeraet5An();
      final ichHier = eigeneListe().geraete;
      await nimmFassung(await eigeneFassung(2, [...ichHier, e5()]));
      expect(await warteBis(() => sitzungen().any((s) => s.endsWith(':5'))), isTrue);
      await nimmFassung(await eigeneFassung(3, ichHier));
      final gs7 = PrivateKey.generate();
      final e7 = GeraeteEintrag(7, rohOeffentlich(gs7), '');
      lage.listen[kern.myId] =
          (await eigeneFassung(4, [...ichHier, e5(), e7])).alsJson();
      relay().herein(const RelayGeraetelisteNeu(4));
      expect(await warteBis(() => eigeneListe().epoche == 5), isTrue);
      expect(eigeneListe().kennungen, {kern.geraetId, 7});
      expect(kern.eigeneGeraete.map((g) => g.id), isNot(contains(5)));
      // DIE SITZUNG GEHT EINEN AUGENBLICK SPAETER AUS DER DATEI: festgeschrieben wird erst, wenn der
      // laufende Vorgang fertig ist ([_nimmListe]). Gesendet wird an 5 schon vorher nichts, das
      // entscheidet die Liste. Danach muss sie wegbleiben.
      expect(await warteBis(() => !sitzungen().any((s) => s.endsWith(':5'))), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(sitzungen().where((s) => s.endsWith(':5')), isEmpty);
    });
  });

  test(
      'AN EIN GERAET AUSSERHALB DER LISTE EINER GEGENSTELLE GEHT NICHTS — '
      'auch wenn der Relay es anbietet', () async {
    final fremd = await Fremder.mitGeraeten([1, 7]);
    final gs1 = PrivateKey.generate();
    final gs7 = PrivateKey.generate();
    final e1 = GeraeteEintrag(1, rohOeffentlich(gs1), '');
    final e7 = GeraeteEintrag(7, rohOeffentlich(gs7), '');
    Geraeteliste fassung(int epoche, List<GeraeteEintrag> g) =>
        Geraeteliste.unterschreibe(
            identitaet: fremd.identitaet,
            geraeteschluessel: gs1,
            epoche: epoche,
            geraete: g,
            unterzeichner: 1);
    final eins = fassung(1, [e1, e7]);
    final zwei = fassung(2, [e1]); // Geraet 7 abgemeldet

    // Der Relay liefert die Fassung, die wir ihm geben — und IMMER beide
    // Geraete, als haette es keine Abmeldung gegeben.
    var gezeigt = eins;
    lage.listen[fremd.adresse] = eins.alsJson();
    lage.liste = [1, 7];
    lage.buendel = (wen) => wen == fremd.adresse
        ? {...fremd.karte(), 'geraeteliste': gezeigt.alsJson()}
        : <String, Object?>{};
    kern.ablageFuerTest.speichereKontakt(Contact(
        id: fremd.adresse,
        addedAt: DateTime.now().toUtc(),
        state: ContactState.active));

    Set<int> geraeteVon(int ab) => {
          for (final s in lage.gesendet.skip(ab))
            if (s.an == fremd.adresse) s.geraet,
        };

    await kern.sendMessage(fremd.adresse, 'vorher');
    expect(await warteBis(() => geraeteVon(0).length == 2), isTrue);
    expect(geraeteVon(0), {1, 7}, reason: 'GEGENPROBE: beide stehen in Fassung 1');

    // Geraet 7 wird abgemeldet. Der Relay zeigt die neue Fassung (wie
    // bei der Auffrischung), bietet Geraet 7 aber weiter an.
    gezeigt = zwei;
    lage.listen[fremd.adresse] = zwei.alsJson();
    kern.ablageFuerTest.setzeGeraeteGeprueft(fremd.adresse, 0);
    var ab = lage.gesendet.length;
    await kern.sendMessage(fremd.adresse, 'nachher');
    expect(await warteBis(() => geraeteVon(ab).isNotEmpty), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(geraeteVon(ab), {1}, reason: 'Geraet 7 steht nicht mehr in der Liste');

    // DER RELAY SPIELT FASSUNG 1 WIEDER EIN — mit Geraet 7.
    gezeigt = eins;
    lage.listen[fremd.adresse] = eins.alsJson();
    kern.ablageFuerTest.setzeGeraeteGeprueft(fremd.adresse, 0);
    ab = lage.gesendet.length;
    await kern.sendMessage(fremd.adresse, 'wiedereingespielt');
    expect(await warteBis(() => geraeteVon(ab).isNotEmpty), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(geraeteVon(ab), {1}, reason: 'nie zurueck hinter eine gesehene Epoche');
  });

  /// Eine fremde Adresse mit Geraeten [1, 7], als aktiver Kontakt, und ein
  /// Relay, der beide anbietet — mit der Liste, die [gezeigt] liefert.
  Future<({Fremder fremd, PrivateKey gs1, GeraeteEintrag e1, GeraeteEintrag e7})>
      fremderMitZwei(Map<String, Object?>? Function() gezeigt,
          {Map<String, Object?> Function()? karte}) async {
    final fremd = await Fremder.mitGeraeten([1, 7]);
    final gs1 = PrivateKey.generate();
    final gs7 = PrivateKey.generate();
    lage.liste = [1, 7];
    lage.buendel = (wen) {
      if (wen != fremd.adresse) return <String, Object?>{};
      final l = gezeigt();
      return {...(karte?.call() ?? fremd.karte()), 'geraeteliste': ?l};
    };
    kern.ablageFuerTest.speichereKontakt(Contact(
        id: fremd.adresse,
        addedAt: DateTime.now().toUtc(),
        state: ContactState.active));
    return (
      fremd: fremd,
      gs1: gs1,
      e1: GeraeteEintrag(1, rohOeffentlich(gs1), ''),
      e7: GeraeteEintrag(7, rohOeffentlich(gs7), ''),
    );
  }

  Set<int> geraeteAn(String adresse, int ab) => {
        for (final s in lage.gesendet.skip(ab))
          if (s.an == adresse) s.geraet,
      };

  test(
      'DIE ERSTE NACHRICHT AN EINE GEGENSTELLE MIT LISTE geht nur an gelistete '
      'Geraete', () async {
    // Der Sitzungsaufbau aus dem vollen Buendel: der Relay bietet 1 und 7,
    // die signierte Liste kennt nur 1.
    Map<String, Object?>? liste;
    final f = await fremderMitZwei(() => liste);
    liste = Geraeteliste.unterschreibe(
            identitaet: f.fremd.identitaet,
            geraeteschluessel: f.gs1,
            epoche: 1,
            geraete: [f.e1],
            unterzeichner: 1)
        .alsJson();
    lage.listen[f.fremd.adresse] = liste;
    await kern.sendMessage(f.fremd.adresse, 'erste Nachricht');
    expect(await warteBis(() => geraeteAn(f.fremd.adresse, 0).isNotEmpty), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(geraeteAn(f.fremd.adresse, 0), {1});
    expect(sitzungen().where((s) => s.endsWith(':7')), isEmpty);
  });

  test(
      'ALTE SITZUNGEN, DANN DIE ERSTE LISTE: an ein nicht gelistetes Geraet geht '
      'trotz bestehender Sitzung nichts', () async {
    // Eine Gegenstelle mit alter App (ohne Liste): Sitzungen zu 1 und 7
    // entstehen. Dann aktualisiert sie und legt ihre Liste an — Geraet 7 ist
    // (noch) nicht beigetreten. Die Sitzung zu 7 besteht weiter, darf aber
    // nicht mehr benutzt werden.
    Map<String, Object?>? liste;
    final f = await fremderMitZwei(() => liste);
    await kern.sendMessage(f.fremd.adresse, 'ohne Liste');
    expect(await warteBis(() => geraeteAn(f.fremd.adresse, 0).length == 2), isTrue);

    liste = Geraeteliste.unterschreibe(
            identitaet: f.fremd.identitaet,
            geraeteschluessel: f.gs1,
            epoche: 1,
            geraete: [f.e1],
            unterzeichner: 1)
        .alsJson();
    lage.listen[f.fremd.adresse] = liste;
    kern.ablageFuerTest.setzeGeraeteGeprueft(f.fremd.adresse, 0);
    final ab = lage.gesendet.length;
    await kern.sendMessage(f.fremd.adresse, 'mit Liste');
    expect(await warteBis(() => geraeteAn(f.fremd.adresse, ab).isNotEmpty), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(geraeteAn(f.fremd.adresse, ab), {1});
  });

  test(
      'NEUER SCHLUESSEL UNTER ALTER KENNUNG: die alte Sitzung geht, eine neue '
      'entsteht', () async {
    // Geraet 7 wird abgemeldet und ein ANDERES Geraet tritt unter derselben
    // Kennung bei. Bliebe die alte Sitzung stehen, verschluesselte die App
    // weiter an die Schluessel des abgemeldeten Geraets — der Filter nach
    // Kennung allein saehe das nicht.
    Map<String, Object?>? liste;
    Map<String, Object?>? neuesBuendel;
    final f = await fremderMitZwei(() => liste, karte: () => neuesBuendel ?? {});
    final gs7neu = PrivateKey.generate();
    neuesBuendel = f.fremd.karte();
    Geraeteliste fassung(int e, List<GeraeteEintrag> g) => Geraeteliste.unterschreibe(
        identitaet: f.fremd.identitaet,
        geraeteschluessel: f.gs1,
        epoche: e,
        geraete: g,
        unterzeichner: 1);
    liste = fassung(1, [f.e1, f.e7]).alsJson();
    lage.listen[f.fremd.adresse] = liste;
    await kern.sendMessage(f.fremd.adresse, 'an das alte Geraet 7');
    expect(await warteBis(() => geraeteAn(f.fremd.adresse, 0).length == 2), isTrue);
    /// Gegen welchen signierten Prekey der letzte Umschlag an Geraet 7 gebaut
    /// ist. Solange keine Antwort kam, traegt jeder Umschlag das noch mit.
    int spkVonGeraet7() {
      final u = lage.gesendet
          .lastWhere((s) => s.an == f.fremd.adresse && s.geraet == 7)
          .umschlag;
      final env = Envelope.fromBytes(u);
      expect(env.startetSitzung, isTrue);
      return PreKeySignalMessage.deserialize(data: env.ciphertext).signedPreKeyId();
    }
    final alt = spkVonGeraet7();

    // Das neue Geraet 7: eigenes Buendel, eigener Geraeteschluessel.
    final speicher7 = BitdmSignalStore(identity: f.fremd.identitaet);
    final karte7 = await legePrekeysAb(speicher7,
        spkId: 77, kyberId: 770, preKeyId: 7700);
    neuesBuendel = {
      ...f.fremd.karte(),
      'geraete': [
        f.fremd.geraetekarte(1),
        {'device_id': 7, ...karte7},
      ],
    };
    liste = fassung(2, [f.e1, GeraeteEintrag(7, rohOeffentlich(gs7neu), '')]).alsJson();
    lage.listen[f.fremd.adresse] = liste;
    kern.ablageFuerTest.setzeGeraeteGeprueft(f.fremd.adresse, 0);
    final ab = lage.gesendet.length;
    await kern.sendMessage(f.fremd.adresse, 'an das neue Geraet 7');
    expect(await warteBis(() => geraeteAn(f.fremd.adresse, ab).length == 2), isTrue);
    expect(alt, isNot(77));
    expect(spkVonGeraet7(), 77,
        reason: 'die Sitzung zum abgemeldeten Geraet 7 darf nicht weiterlaufen — '
            'an das neue Geraet geht ein frischer Aufbau gegen SEINEN Prekey');
  });

  test('POST VON EINEM GERAET AUSSERHALB DER LISTE WIRD NICHT EINMAL '
      'ENTSCHLUESSELT', () async {
    final a = await Absender.neu();
    final gsA = PrivateKey.generate();
    lage.listen[a.adresse] = Geraeteliste.unterschreibe(
      identitaet: a.store.identity,
      geraeteschluessel: gsA,
      epoche: 1,
      geraete: [GeraeteEintrag(1, rohOeffentlich(gsA), '')],
      unterzeichner: 1,
    ).alsJson();
    // EIN KONTAKT: fuer ihn gilt Stufe 2. (Bei einem Fremden, der zum
    // ersten Mal schreibt, gibt es nichts zu schuetzen — dort fragt die App
    // den Relay gar nicht erst.)
    kern.ablageFuerTest.speichereKontakt(Contact(
        id: a.adresse,
        addedAt: DateTime.now().toUtc(),
        state: ContactState.active));
    final angekommen = <Message>[];
    final abo = kern.incomingMessages.listen(angekommen.add);
    final buendel = await buendelAusSpeicher(await eigenerSpeicher());

    // Der Relay behauptet Geraet 7 — die Liste des Absenders kennt es nicht.
    relay().herein(RelayMessage(
        from: a.adresse,
        vonGeraet: 7,
        ciphertext: await a.an(kern.myId, buendel,
            Payload.text('m-7', 'von einem abgemeldeten Geraet', DateTime.now().toUtc())),
        at: DateTime.now().toUtc(),
        q: 701));
    expect(await warteBis(() => relay().bestaetigt.contains(701)), isTrue,
        reason: 'quittiert, damit es nicht bei jedem Verbinden wiederkommt');
    expect(angekommen, isEmpty);
    expect(sitzungen().where((s) => s.startsWith(a.adresse)), isEmpty,
        reason: 'nicht entschluesselt — sonst stuende jetzt eine Sitzung da');

    // GEGENPROBE: derselbe Absender von Geraet 1 kommt an.
    relay().herein(RelayMessage(
        from: a.adresse,
        vonGeraet: 1,
        ciphertext: await a.an(kern.myId, buendel,
            Payload.text('m-1', 'von Geraet 1', DateTime.now().toUtc())),
        at: DateTime.now().toUtc(),
        q: 702));
    expect(await warteBis(() => angekommen.any((m) => m.id == 'm-1')), isTrue);
    expect(angekommen.where((m) => m.id == 'm-7'), isEmpty);
    await abo.cancel();
  });

  test('EIN ALTER RELAY OHNE LISTEN: alles wie bisher, nichts angelegt',
      () async {
    final alt = Relaylage()..liste = [];
    final k = RealMessengerCore(
      secretStore: SpeicherImKopf(),
      databasePath: '${ordner.path}${Platform.pathSeparator}alt.db',
      relayUri: Uri.parse('http://127.0.0.1:1'),
      relayFactory: (uri, id) {
        final r = RelayAttrappe(id, alt);
        alt.gebaut.add(r);
        return r;
      },
    );
    await k.initialize();
    await k.createIdentity();
    await k.connect();
    expect(k.connectionState, ConnectionState.online);
    expect(k.geraeteStand, ListenStand.unbekannt);
    expect(alt.gebaut.last.geraeteSchluessel, isNull);
    expect(alt.listen, isEmpty);
    await k.dispose();
  });
}
