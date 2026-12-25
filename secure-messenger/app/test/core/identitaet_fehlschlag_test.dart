// identitaet_fehlschlag_test.dart — ein gescheitertes Anlegen hinterlaesst
// nichts, und der naechste Versuch geht.
//
// Der Kern schreibt die Entropie VOR dem Oeffnen der Datenbank. Ging das
// Oeffnen schief, blieb sie bis 21.12.2026 liegen: jeder weitere Versuch
// scheiterte an "es gibt bereits eine Identitaet", und die zwoelf Woerter
// dazu hatte nie jemand gesehen.
//
// Echter Kern, echte Datenbank, kein Netz.

import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/errors.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loescht nur, solange [belegt] nein sagt.
class _EngerSpeicher extends InMemorySecretStore {
  _EngerSpeicher(this.belegt);
  final bool Function() belegt;
  @override
  Future<void> delete() async {
    if (belegt()) throw const SchluesselspeicherException('voll');
    await super.delete();
  }
}

void main() {
  late Directory ordner;
  late String pfad;
  late InMemorySecretStore tresor;
  late RealMessengerCore kern;

  RealMessengerCore neuerKern(SecretStore speicher) => RealMessengerCore(
        secretStore: speicher,
        databasePath: pfad,
        relayUri: Uri.parse('http://127.0.0.1:1'),
      );

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('bitdm-fehlschlag');
    pfad = '${ordner.path}${Platform.pathSeparator}b.db';
    tresor = InMemorySecretStore();
    kern = neuerKern(tresor);
    await kern.initialize();
  });

  tearDown(() async {
    await kern.dispose();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {}
  });

  test('ANLEGEN: laesst sich die Datenbank nicht oeffnen, bleibt nichts '
      'zurueck, und danach geht es', () async {
    // Ein Ordner an der Stelle der Datei: oeffnen geht nicht.
    final imWeg = Directory(pfad)..createSync();
    await expectLater(kern.createIdentity(), throwsA(anything));
    expect(await tresor.read(), isNull,
        reason: 'die Entropie einer Identitaet, deren Woerter niemand sah');
    expect(kern.hasIdentity, isFalse);

    imWeg.deleteSync();

    // Diesmal entsteht die Datei, und erst danach geht es schief: ein Ordner
    // dort, wo SQLite sein Schreibprotokoll anlegt. Die angefangene Datei
    // darf der naechste Versuch nicht fuer "alte Nachrichten" halten.
    final protokollImWeg = Directory('$pfad-wal')..createSync();
    await expectLater(kern.createIdentity(), throwsA(anything));
    expect(kern.alteDatenDa, isFalse);
    protokollImWeg.deleteSync();

    final woerter = await kern.createIdentity();
    expect(await kern.getRecoveryPhrase(), woerter);
    expect(kern.isInitialized, isTrue);
  });

  test('ANLEGEN BEI VOLLEM GERAET: erst wenn die angefangene Datenbank weg ist, '
      'laesst sich auch die Entropie loeschen', () async {
    final eng = _EngerSpeicher(() => File(pfad).existsSync());
    await kern.dispose();
    kern = neuerKern(eng);
    await kern.initialize();
    final protokollImWeg = Directory('$pfad-wal')..createSync();
    await expectLater(kern.createIdentity(), throwsA(anything));
    expect(await eng.read(), isNull);
    expect(kern.hasIdentity, isFalse);
    protokollImWeg.deleteSync();
    await kern.createIdentity();
  });

  test('WIEDERHERSTELLEN: gehoert die Datenbank zu anderen Woertern, bleibt '
      'das Geraet offen fuer die richtigen', () async {
    final woerter = await kern.createIdentity();
    final adresse = kern.myId;
    await kern.dispose();

    // Ein abgemeldetes Geraet: die Datenbank liegt da, die Entropie nicht.
    tresor = InMemorySecretStore();
    kern = neuerKern(tresor);
    expect(await kern.initialize(), isFalse);

    // Seit dem 22.12.2026 eine Frage statt eines Fehlers ohne Ausweg.
    await expectLater(kern.restoreIdentity(Bip39.generate()),
        throwsA(isA<AlteDatenException>()));
    expect(await tresor.read(), isNull);
    expect(kern.hasIdentity, isFalse);

    expect(await kern.restoreIdentity(woerter), adresse);
  });
}
