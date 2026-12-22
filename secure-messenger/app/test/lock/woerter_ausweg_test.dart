// woerter_ausweg_test.dart — die zwoelf Woerter als Ausweg am
// Sperrbildschirm, und was danach mit den alten Faktoren geschieht.
//
// DER NACHWEIS STEHT HIER: aus den Woertern entsteht derselbe
// Datenbankschluessel wie aus dem Fach. Deshalb echter Kern, echte
// verschluesselte Datenbank, echter Tresor, echtes Argon2id — nur kein Netz.
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/empfang.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/key_vault.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const altesPw = 'Kupfer-Regen-Turm-Zaun-9042';
const neuesPw = 'Lampe-Feder-Moos-Kran-7315';

/// Der gesicherte Bereich, wie Android ihn macht: EIN Schluessel fuer alle
/// Eintraege einer Anmeldeart. Ist er weg oder ungueltig, oeffnet keiner mehr.
class Bereich implements SchluesselAblage, EintragLoeschbar {
  final Map<String, (int, String)> eintraege = {};
  int generation = 1;
  bool ungueltig = false;

  /// Ein neuer Finger am Telefon.
  void neuerFinger() => ungueltig = true;

  @override
  Future<String?> lies(String k) async {
    final e = eintraege[k];
    if (e == null) return null;
    if (ungueltig || e.$1 != generation) throw const FachschluesselUngueltig();
    return e.$2;
  }

  @override
  Future<void> schreibe(String k, String v) async {
    // Wie SchluesselfachKanal.kt: beim Verschliessen entsteht ein neuer
    // Schluessel, wenn der alte ungueltig ist.
    if (ungueltig) {
      generation++;
      ungueltig = false;
    }
    eintraege[k] = (generation, v);
  }

  @override
  Future<void> loesche(String k) async {
    eintraege.remove(k);
    generation++;
  }

  @override
  Future<void> loescheNurEintrag(String k) async => eintraege.remove(k);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory ordner;
  late String pfad;
  late InMemorySecretStore basis;
  late Bereich bereich;
  late AppState st;

  AppState neu() {
    final tresor = VaultSecretStore(
        datei: vaultDateiIn(ordner.path), basis: basis, jetzt: () => 1000);
    return AppState(
      RealMessengerCore(
          secretStore: tresor,
          databasePath: pfad,
          relayUri: Uri.parse('http://127.0.0.1:1')),
      tresor: tresor,
      ablagen: (_) => bereich,
    );
  }

  setUp(() {
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final k in ['bitdm/fenster', 'bitdm/schluesselfach']) {
      bote.setMockMethodCallHandler(MethodChannel(k), (_) async => null);
    }
    ordner = Directory.systemTemp.createTempSync('bitdm-ausweg');
    pfad = '${ordner.path}${Platform.pathSeparator}b.db';
    basis = InMemorySecretStore();
    bereich = Bereich();
    st = neu();
  });

  tearDown(() async {
    st.dispose();
    await st.core.dispose();
    try {
      ordner.deleteSync(recursive: true);
    } catch (_) {}
  });

  File fachdatei() => File(vaultDateiIn(ordner.path).path);

  /// Identitaet, ein Kontakt, dann [sperre] und die App neu gestartet.
  Future<List<String>> vorbereitet(Future<void> Function() sperre) async {
    await st.boot();
    await st.identitaetAnlegen();
    final woerter = List.of(st.frischePhrase!);
    await sperre();
    st.dispose();
    await st.core.dispose();
    st = neu();
    await st.boot();
    expect(st.gesperrt, isTrue);
    return woerter;
  }

  test('DIE WOERTER OEFFNEN DIESELBE DATENBANK: Adresse und Einstellungen '
      'sind wieder da', () async {
    late String adresse;
    final woerter = await vorbereitet(() async {
      adresse = st.meineAdresse;
      await st.setzeEinstellungen(st.einstellungen.copyWith(blockScreenshots: true));
      await st.fuegePasswortHinzu(altesPw);
    });

    expect(await st.entsperreMitWoertern(woerter), isTrue);
    expect(st.gesperrt, isFalse);
    expect(st.meineAdresse, adresse);
    expect(st.einstellungen.blockScreenshots, isTrue,
        reason: 'steht nur in der verschluesselten Datenbank');
    expect(st.mitWoerternOffen, isTrue);
  });

  test('FALSCHE WOERTER AENDERN NICHTS, und die richtigen gehen danach',
      () async {
    final woerter = await vorbereitet(() => st.fuegePasswortHinzu(altesPw));
    final fach = fachdatei().readAsBytesSync();
    final daten = File(pfad).readAsBytesSync();

    await expectLater(st.entsperreMitWoertern(Bip39.generate()),
        throwsA(isA<UnlockFailedException>()));
    // Zwoelf bekannte Woerter, die zusammen keine Phrase sind.
    await expectLater(st.entsperreMitWoertern(List.filled(12, 'abandon')),
        throwsA(isA<InvalidRecoveryPhraseException>()));

    expect(st.gesperrt, isTrue);
    expect(st.mitWoerternOffen, isFalse);
    expect(fachdatei().readAsBytesSync(), fach);
    expect(File(pfad).readAsBytesSync(), daten);
    expect(await basis.read(), isNull,
        reason: 'keine Entropie im Schluesselspeicher');

    expect(await st.entsperreMitPasswort(altesPw), isTrue);
    await st.sperreWieder();
    expect(await st.entsperreMitWoertern(woerter), isTrue);
  });

  test('BIS EINE NEUE SPERRE DA IST, GILT DIE ALTE: nach "Spaeter" ist die '
      'App beim naechsten Mal wieder zu', () async {
    final woerter = await vorbereitet(() => st.fuegePasswortHinzu(altesPw));
    await st.entsperreMitWoertern(woerter);
    st.verwirfNachweis();
    expect(await basis.read(), isNull);

    // Und ohne Beleg legt niemand einen eigenen Zugang an.
    await expectLater(st.fuegePasswortHinzu(neuesPw),
        throwsA(isA<NachweisNoetigException>()));

    await st.sperreWieder();
    expect(st.gesperrt, isTrue);
    expect(st.mitWoerternOffen, isFalse);
    expect(await st.entsperreMitPasswort(altesPw), isTrue);
  });

  test('NEUES PASSWORT STATT DES VERGESSENEN: das alte geht nicht mehr, das '
      'Panik-Wort bleibt', () async {
    final woerter = await vorbereitet(() async {
      await st.fuegePasswortHinzu(altesPw);
      await st.bestaetigeMitPasswort(altesPw);
      await st.setzePanikPasswort('Notausgang jetzt');
    });
    await st.entsperreMitWoertern(woerter);
    await st.ersetzePasswort(neuesPw);
    expect(st.sichtbareFaktoren, hasLength(1));
    expect(st.hatPanikPasswort, isTrue);

    await st.sperreWieder();
    await expectLater(st.entsperreMitPasswort(altesPw),
        throwsA(isA<UnlockFailedException>()));
    expect(await st.entsperreMitPasswort(neuesPw), isTrue);
  });

  test('DIE WOERTER SIND AUCH EIN NACHWEIS, wenn der Beleg abgelaufen ist',
      () async {
    final woerter = await vorbereitet(() => st.fuegePasswortHinzu(altesPw));
    await st.entsperreMitWoertern(woerter);
    st.verwirfNachweis();
    expect(await st.bestaetigeMitWoertern(Bip39.generate()), isFalse);
    await expectLater(st.ersetzePasswort(neuesPw),
        throwsA(isA<NachweisNoetigException>()));
    expect(await st.bestaetigeMitWoertern(woerter), isTrue);
    await st.ersetzePasswort(neuesPw);
    expect(st.sichtbareFaktoren, hasLength(1));
  });

  group('Neuer Finger am Telefon', () {
    test('DER GRUND KOMMT DURCH, und nach den Woertern gilt der neue '
        'Fingerabdruck', () async {
      final woerter = await vorbereitet(st.fuegeBiometrieHinzu);
      bereich.neuerFinger();
      await expectLater(st.entsperreMitBiometrie(),
          throwsA(isA<FachschluesselUngueltig>()));
      expect(st.gesperrt, isTrue);
      expect(st.ungueltigeFaktoren, {UnlockFactorKind.biometric});

      await st.entsperreMitWoertern(woerter);
      await st.ersetzeBiometrie();
      expect(st.ungueltigeFaktoren, isEmpty);
      expect(st.sichtbareFaktoren, hasLength(1));
      expect(bereich.eintraege, hasLength(1), reason: 'der alte Eintrag ist weg');

      await st.sperreWieder();
      expect(await st.entsperreMitBiometrie(), isTrue,
          reason: 'mit dem alten Fach darf der gemeinsame Schluessel nicht '
              'mit geloescht werden');
    });

    test('mit App-Passwort daneben geht es ohne die Woerter', () async {
      await vorbereitet(() async {
        await st.fuegePasswortHinzu(altesPw);
        await st.bestaetigeMitPasswort(altesPw);
        await st.fuegeBiometrieHinzu();
      });
      bereich.neuerFinger();
      await expectLater(st.entsperreMitBiometrie(),
          throwsA(isA<FachschluesselUngueltig>()));
      expect(await st.entsperreMitPasswort(altesPw), isTrue);
      await st.bestaetigeMitPasswort(altesPw);
      await st.ersetzeBiometrie();
      expect(st.sichtbareFaktoren, hasLength(2));
      await st.sperreWieder();
      expect(await st.entsperreMitBiometrie(), isTrue);
    });
  });

  test('NACH EINEM NEUSTART mit dem Passwort offen: es laesst sich ersetzen, '
      'und der Platzhalter zaehlt nicht als zweites', () async {
    await vorbereitet(() => st.fuegePasswortHinzu(altesPw));
    expect(await st.entsperreMitPasswort(altesPw), isTrue);
    expect(st.sichtbareFaktoren, hasLength(1),
        reason: 'der Platzhalter steht als Faktor da');
    await st.bestaetigeMitPasswort(altesPw);
    await st.ersetzePasswort(neuesPw);
    expect(st.sichtbareFaktoren, hasLength(1));
    await st.sperreWieder();
    expect(await st.entsperreMitPasswort(neuesPw), isTrue);
  });

  test('"NIE" UND DIE FRIST GELTEN AUCH NACH EINEM NEUSTART, sobald entsperrt '
      'ist', () async {
    await vorbereitet(() async {
      await st.fuegePasswortHinzu(altesPw);
      await st.setzeSperrfrist(-1);
    });
    expect(st.sperrfristAlsZahl, 0, reason: 'zu ist sie noch nicht geprueft');
    await st.entsperreMitPasswort(altesPw);
    expect(st.sperrfristAlsZahl, -1,
        reason: 'die App sperrte beim ersten Weglegen, und der Empfang endete');
  });

  group('Das neue Passwort darf nicht das Panik-Wort sein', () {
    const panikSatz = 'Moewe-Anker-Salz-Kran-7715';

    test('SONST LOESCHTE DAS NAECHSTE ENTSPERREN ALLES', () async {
      final woerter = await vorbereitet(() async {
        await st.fuegePasswortHinzu(altesPw);
        await st.bestaetigeMitPasswort(altesPw);
        await st.setzePanikPasswort(panikSatz);
      });
      await st.entsperreMitWoertern(woerter);
      await expectLater(st.ersetzePasswort(panikSatz),
          throwsA(isA<PanikGleichException>()));

      // Es ist nichts passiert, und der Beleg gilt noch fuer ein anderes.
      expect(st.hatIdentitaet, isTrue);
      expect(st.sichtbareFaktoren, hasLength(1));
      await st.ersetzePasswort(neuesPw);
      await st.sperreWieder();
      expect(await st.entsperreMitPasswort(neuesPw), isTrue);
      expect(st.hatIdentitaet, isTrue);
    });

    test('auch nicht als erstes Passwort neben dem Fingerabdruck — und ohne '
        'frische Anmeldung sagt die App nicht, dass es das Panik-Wort ist',
        () async {
      await vorbereitet(() async {
        await st.fuegeBiometrieHinzu();
        await st.bestaetigeMitBiometrie();
        await st.setzePanikPasswort(panikSatz);
      });
      await st.entsperreMitBiometrie();
      await expectLater(st.fuegePasswortHinzu(panikSatz),
          throwsA(isA<NachweisNoetigException>()));
      await st.bestaetigeMitBiometrie();
      await expectLater(st.fuegePasswortHinzu(panikSatz),
          throwsA(isA<PanikGleichException>()));
      expect(st.hatFaktor(UnlockFactorKind.passphrase), isFalse);
    });
  });

  group('Die Bildschirmsperre des Geraets war zwischendurch aus', () {
    test('DER GRUND KOMMT DURCH, und nach den Woertern gilt sie wieder',
        () async {
      final woerter = await vorbereitet(st.fuegeGeraetePinHinzu);
      bereich.neuerFinger();
      await expectLater(
          st.entsperreMitGeraetePin(),
          throwsA(isA<FachschluesselUngueltig>().having(
              (e) => e.art, 'art', UnlockFactorKind.deviceCredential)));
      expect(st.ungueltigeFaktoren, {UnlockFactorKind.deviceCredential});

      await st.entsperreMitWoertern(woerter);
      await st.ersetzeGeraetePin();
      expect(st.ungueltigeFaktoren, isEmpty);
      expect(st.sichtbareFaktoren, hasLength(1));
      await st.sperreWieder();
      expect(await st.entsperreMitGeraetePin(), isTrue);
    });
  });

  group('Die Fachdatei ist beschaedigt', () {
    test('ES GAB GAR KEINE SPERRE: dann oeffnet die App wie immer', () async {
      // Die Datei gibt es auch ohne Faktor — sie haelt den Empfangstakt. Die
      // Entropie liegt dann offen im Schluesselspeicher, und nach den Woertern
      // zu fragen sperrte jemanden aus, der nie eine Sperre hatte.
      await st.boot();
      await st.identitaetAnlegen();
      final adresse = st.meineAdresse;
      await st.setzeEmpfangsTakt(EmpfangsTakt.stunde);
      expect(fachdatei().existsSync(), isTrue);
      st.dispose();
      await st.core.dispose();
      fachdatei().writeAsStringSync('{"kaputt": ');

      st = neu();
      await st.boot();
      expect(st.gesperrt, isFalse);
      expect(st.hatIdentitaet, isTrue);
      expect(st.meineAdresse, adresse);

      // Und eine Sperre laesst sich danach einrichten.
      await st.fuegePasswortHinzu(neuesPw);
      await st.sperreWieder();
      expect(await st.entsperreMitPasswort(neuesPw), isTrue);
      expect(st.meineAdresse, adresse);
    });

    test('KEIN ERSTER START: die App ist gesperrt, und die Woerter oeffnen sie',
        () async {
      final woerter = await vorbereitet(() => st.fuegePasswortHinzu(altesPw));
      final adresse = KeyVault.fromJsonString(fachdatei().readAsStringSync());
      expect(adresse.slots, isNotEmpty);
      st.dispose();
      await st.core.dispose();
      fachdatei().writeAsStringSync('{"kaputt": ');

      st = neu();
      await st.boot();
      expect(st.bereit, isTrue);
      expect(st.hatIdentitaet, isTrue,
          reason: 'das Onboarding wuerde beim Anlegen die Datenbank loeschen');
      expect(st.gesperrt, isTrue);

      await expectLater(st.entsperreMitWoertern(Bip39.generate()),
          throwsA(isA<UnlockFailedException>()));
      expect(fachdatei().readAsStringSync(), '{"kaputt": ');

      expect(await st.entsperreMitWoertern(woerter), isTrue);
      expect(st.faktoren, isEmpty);
      await st.fuegePasswortHinzu(neuesPw);
      await st.sperreWieder();
      expect(await st.entsperreMitPasswort(neuesPw), isTrue);
    });

    test('ZURUECKSETZEN geht auch dann, und danach ist wirklich nichts mehr da',
        () async {
      await vorbereitet(() => st.fuegePasswortHinzu(altesPw));
      st.dispose();
      await st.core.dispose();
      fachdatei().writeAsStringSync('kaputt');
      st = neu();
      await st.boot();

      await st.allesLoeschen();
      expect(st.gesperrt, isFalse);
      expect(st.hatIdentitaet, isFalse);
      expect(fachdatei().existsSync(), isFalse);
      expect(File(pfad).existsSync(), isFalse);
    });
  });

  test('DIE DATENBANK IST BESCHAEDIGT: die App bleibt zu, die Woerter sind '
      'nicht schuld', () async {
    final woerter = await vorbereitet(() => st.fuegePasswortHinzu(altesPw));
    final f = File(pfad);
    final b = f.readAsBytesSync();
    for (var i = 0; i < 4096 && i < b.length; i++) {
      b[i] ^= 0xA5;
    }
    f.writeAsBytesSync(Uint8List.fromList(b));

    await expectLater(st.entsperreMitWoertern(woerter),
        throwsA(isA<DatabaseUnlockException>()));
    expect(st.gesperrt, isTrue);
    expect(st.mitWoerternOffen, isFalse);
  });

  test('EIN GEWOEHNLICHER FEHLSCHLAG BLEIBT OHNE GRUND: abgebrochen klingt '
      'wie falsch', () async {
    await vorbereitet(st.fuegeBiometrieHinzu);
    bereich.eintraege.clear();
    await expectLater(st.entsperreMitBiometrie(),
        throwsA(isA<UnlockFailedException>()));
    expect(st.ungueltigeFaktoren, isEmpty);
  });
}
