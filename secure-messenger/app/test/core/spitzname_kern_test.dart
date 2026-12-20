// spitzname_kern_test.dart — der Spitzname im echten Kern, ohne Netz.
//
// DAS VERSPRECHEN ist eine Aussage darueber, was NICHT passiert: "nur auf
// diesem Geraet, wird nie gesendet". Geprueft wird deshalb, dass nichts in
// den Ausgang kommt (jede Nachricht und jede Steuernachricht an eine
// Gegenstelle geht dort zuerst hinein), dass kein Relay entsteht, und dass
// der Name in der Datei nicht im Klartext steht. Dazu, dass er einen
// Neustart uebersteht.

import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter_test/flutter_test.dart';

class SpeicherImKopf implements SecretStore {
  Uint8List? _inhalt;
  @override
  Future<Uint8List?> read() async => _inhalt;
  @override
  Future<void> write(Uint8List e) async => _inhalt = e;
  @override
  Future<void> delete() async => _inhalt = null;
}

/// Eine gueltige, fremde Adresse — aus einer eigenen Identitaet, damit sie
/// die Pruefsumme erfuellt (wie in nur_nahbereich_test.dart).
Future<String> fremdeAdresse() async {
  final ordner = await Directory.systemTemp.createTemp('bitdm-fremd');
  final k = RealMessengerCore(
    secretStore: SpeicherImKopf(),
    databasePath: '${ordner.path}${Platform.pathSeparator}f.db',
    relayUri: Uri.parse('http://127.0.0.1:1'),
  );
  await k.initialize();
  await k.createIdentity();
  final adresse = k.myId;
  await k.dispose();
  try {
    await ordner.delete(recursive: true);
  } catch (_) {}
  return adresse;
}

/// Ein Name, der sonst nirgends vorkommt — damit die Suche in der Datei
/// nichts Zufaelliges findet.
const _name = 'Oma Erna Spitzname 7731';

void main() {
  late Directory ordner;
  late String pfad;
  late SpeicherImKopf tresor;
  late RealMessengerCore kern;
  late String annaAdr;
  var relaysGebaut = 0;

  setUpAll(() async => annaAdr = await fremdeAdresse());

  RealMessengerCore neuerKern() => RealMessengerCore(
        secretStore: tresor,
        databasePath: pfad,
        relayUri: Uri.parse('http://127.0.0.1:1'),
        relayFactory: (uri, id) {
          relaysGebaut++;
          throw StateError('in diesem Test entsteht kein Relay');
        },
      );

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('bitdm-spitzname');
    pfad = '${ordner.path}${Platform.pathSeparator}t.db';
    tresor = SpeicherImKopf();
    relaysGebaut = 0;
    kern = neuerKern();
    await kern.initialize();
    await kern.createIdentity();
    kern.ablageFuerTest.speichereKontakt(
        Contact(id: annaAdr, addedAt: DateTime.now().toUtc()));
  });

  tearDown(() async {
    await kern.dispose();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {}
  });

  Future<Contact> annaKontakt() async =>
      (await kern.getContacts()).firstWhere((k) => k.id == annaAdr);

  test('SETZEN, AENDERN, LOESCHEN — und nichts geht hinaus', () async {
    final vorher = kern.ablageFuerTest.ausgang().length;

    await kern.setzeSpitzname(annaAdr, '  $_name  ');
    expect((await annaKontakt()).displayName, _name, reason: 'geglaettet gespeichert');

    await kern.setzeSpitzname(annaAdr, 'Oma');
    expect((await annaKontakt()).displayName, 'Oma');

    await kern.setzeSpitzname(annaAdr, null);
    expect((await annaKontakt()).displayName, isNull);

    await kern.setzeSpitzname(annaAdr, 'Oma');
    await kern.setzeSpitzname(annaAdr, '   ');
    expect((await annaKontakt()).displayName, isNull, reason: 'leer heisst loeschen');

    expect(kern.ablageFuerTest.ausgang().length, vorher,
        reason: 'ein Spitzname darf nichts in den Ausgang legen — weder an '
            'Anna noch als Spiegel an die eigenen Geraete');
    expect(relaysGebaut, 0, reason: 'fuer einen Namen braucht es kein Netz');
  });

  test('eine Gruppe und ein Unbekannter bekommen keinen Spitznamen', () async {
    await expectLater(kern.setzeSpitzname('g-${'a' * 22}', 'Familie'),
        throwsA(isA<UnknownContactException>()));
    await expectLater(kern.setzeSpitzname('bitdmniemand', 'Wer'),
        throwsA(isA<UnknownContactException>()));
  });

  test('der Name uebersteht den Neustart und steht nicht im Klartext',
      () async {
    await kern.setzeSpitzname(annaAdr, _name);
    await kern.dispose();

    // In der Datei (und einem etwaigen WAL daneben) darf der Name nicht
    // lesbar stehen: sie ist als Ganzes verschluesselt.
    for (final f in [File(pfad), File('$pfad-wal')]) {
      if (!f.existsSync()) continue;
      final roh = String.fromCharCodes(f.readAsBytesSync());
      expect(roh.contains(_name), isFalse,
          reason: '${f.path} enthaelt den Spitznamen im Klartext');
    }

    kern = neuerKern();
    expect(await kern.initialize(), isTrue);
    expect((await annaKontakt()).displayName, _name);
  });
}
