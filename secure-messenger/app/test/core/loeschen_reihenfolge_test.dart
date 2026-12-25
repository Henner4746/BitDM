// loeschen_reihenfolge_test.dart — "Alles loeschen" wartet mit den Dateien nicht
// auf den Schluesselspeicher, und kein einzelner Schritt haelt die anderen auf.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/lock/fach_ablage.dart' show restVermerk;
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/nah/nahbereich.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/funk_attrappe.dart';
import '../support/relay_attrappe.dart';

/// Ein Funk, dessen Abschalten macht, was [beimHalt] sagt.
class _Nah extends Nahbereich {
  _Nah() : super(funk: FunkAttrappe());
  Future<void> Function() beimHalt = () async {};
  @override
  Future<void> halt() => beimHalt();
}

class _Speicher extends SpeicherImKopf {
  Object? fehler;
  void Function()? beimLoeschen;
  @override
  Future<void> delete() async {
    beimLoeschen?.call();
    final f = fehler;
    if (f != null) throw f;
    return super.delete();
  }
}

void main() {
  late Directory ordner;
  late _Speicher speicher;
  late _Nah nah;
  late RealMessengerCore kern;
  late File datenbank;
  late File anhang;

  setUp(() async {
    ordner = Directory.systemTemp.createTempSync('bitdm_loeschen');
    datenbank = File('${ordner.path}/t.db');
    anhang = File('${ordner.path}/anhaenge/a')..createSync(recursive: true);
    speicher = _Speicher();
    nah = _Nah();
    kern = RealMessengerCore(
      secretStore: speicher,
      databasePath: datenbank.path,
      relayUri: Uri.parse('http://127.0.0.1:1'),
      nahFactory: () => nah,
    );
    await kern.initialize();
    await kern.createIdentity();
    await kern.setPreferences(const AppPreferences(naheAn: true));
  });

  tearDown(() async {
    nah.beimHalt = () async {};
    await kern.dispose();
    try {
      ordner.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<void> allesWeg() async {
    expect(await speicher.read(), isNull);
    expect(datenbank.existsSync(), isFalse);
    expect(anhang.existsSync(), isFalse);
    expect(kern.hasIdentity, isFalse);
  }

  test('die Dateien gehen vor dem Schluesselspeicher, und bis der fertig ist, liegt '
      'der Vermerk fuer den naechsten Start da', () async {
    final folge = <String>[];
    speicher.beimLoeschen = () => folge.add('Schluessel, '
        'Datenbank ${datenbank.existsSync() ? 'da' : 'weg'}, '
        'Anhang ${anhang.existsSync() ? 'da' : 'weg'}, '
        'Vermerk ${restVermerk(datenbank).existsSync() ? 'da' : 'weg'}');
    nah.beimHalt = () async => folge.add('Funk, Datenbank '
        '${datenbank.existsSync() ? 'da' : 'weg'}');
    await kern.wipeEverything();
    expect(folge, [
      'Schluessel, Datenbank weg, Anhang weg, Vermerk da',
      'Funk, Datenbank weg'
    ]);
    expect(restVermerk(datenbank).existsSync(), isFalse);
    await allesWeg();
  });

  test('ein Funk, der wirft, haelt nichts auf', () async {
    nah.beimHalt = () async => throw StateError('Bluetooth');
    await kern.wipeEverything();
    await allesWeg();
  });

  test('ein Funk, der nie antwortet, auch nicht', () async {
    nah.beimHalt = () => Completer<void>().future;
    await kern.wipeEverything().timeout(const Duration(seconds: 6));
    await allesWeg();
  });

  test('antwortet der Schluesselspeicher mit einem Fehler, geht der Rest '
      'trotzdem, und der Fehler kommt an', () async {
    speicher.fehler = StateError('Schluesselspeicher');
    await expectLater(kern.wipeEverything(), throwsStateError);
    expect(datenbank.existsSync(), isFalse);
    expect(anhang.existsSync(), isFalse);
    expect(await speicher.read(), isA<Uint8List>());

    // Und beim zweiten Mal geht es.
    speicher.fehler = null;
    await kern.wipeEverything();
    await allesWeg();
  });
}
