// weiterreichen_funk_test.dart — "Fuer andere weiterreichen" ueber ECHTES
// Bluetooth (NahfunkKanal.kt), mit demselben Nahbereich wie in der App.
//
// Drei Rollen, gewaehlt mit einer Datei im Ordner der App:
//
//   adb shell run-as com.bitdm.bitdm sh -c "'mkdir -p files; echo du > files/rolle'"
//
// Nicht mit `am start --es route`: die App behaelt ihre Flutter-Maschine
// (MainActivity.getCachedEngineId), und die sieht den Startbefehl nicht.
//
//   fremder  (ohne Datei) kennt niemanden, traegt nur. Du und Freund spielt
//            tools/weiterreichen_gegenstelle.py ueber das simulierte Bluetooth
//            des Emulators (netsim). Dafuer genuegt EIN Emulator.
//   du       schreibt dem Freund eine Nachricht und wartet auf den Haken.
//   freund   nimmt sie an und bestaetigt. Mit "du" auf einem zweiten Emulator
//            am selben netsim reden zwei echte Android-Bluetooth-Teile.
//
//   flutter build apk --debug --target-platform android-x64 \
//       -t integration_test/weiterreichen_funk_test.dart
//   adb install -r -g build/app/outputs/flutter-apk/app-debug.apk
//   adb shell am start -n com.bitdm.bitdm/.MainActivity
//   python tools/weiterreichen_gegenstelle.py <hci-port>
//   adb logcat -s flutter
//
// WAS DER EMULATOR NICHT ZEIGT: Entfernung, Signalstaerke, Abrisse am Rand und
// wie lange ein Handy mit dunklem Bildschirm zum Finden braucht.

import 'dart:io';
import 'dart:math';

import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/core/nah/leuchtfeuer.dart';
import 'package:bitdm/core/nah/nahbereich.dart';
import 'package:bitdm/core/nah/rucksack.dart';
import 'package:bitdm/core/nah/weiterreichen.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/support/handyfeld.dart' show SpeicherAblage;

final _rolle = () {
  final datei = File('/data/data/com.bitdm.bitdm/files/rolle');
  final r = datei.existsSync() ? datei.readAsStringSync().trim() : '';
  return const {'du', 'freund'}.contains(r) ? r : 'fremder';
}();
const _dauer = int.fromEnvironment('SEKUNDEN', defaultValue: 150);

Future<SimpleKeyPair> _paar(int n) =>
    X25519().newKeyPairFromSeed(List.filled(32, n));

Future<Uint8List> _pub(SimpleKeyPair p) async =>
    Uint8List.fromList((await p.extractPublicKey()).bytes);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Weiterreichen als $_rolle', (_) async {
    final uhr = Stopwatch()..start();
    void sag(String s) => debugPrint(
        'WEITER ${(uhr.elapsedMilliseconds / 1000).toStringAsFixed(1)}s $s');

    final funk = Nahfunk();
    sag('$_rolle ${await funk.zustand()}');
    final gesehen = <String>{};
    funk.gesehen.listen((g) {
      if (gesehen.add(g.geraet)) sag('gesehen ${g.geraet} ${g.rssi} dBm');
    });
    funk.abonniert.listen((g) => sag('angerufen von $g'));
    funk.verbindungZu.listen((g) => sag('Verbindung zu: $g'));
    funk.pannen.listen((p) => sag('Panne: $p'));
    funk.eingang.listen((e) => sag('von ${e.geraet}: Art '
        '${e.umschlag.length > 1 ? e.umschlag[1] : -1}, '
        '${e.umschlag.length} Byte'));

    // Feste Schluessel, damit zwei Emulatoren sich kennen, ohne zu reden.
    final ich = await _paar(_rolle == 'freund' ? 2 : 1);
    final er = await _pub(await _paar(_rolle == 'freund' ? 1 : 2));
    final kontakte = [
      if (_rolle != 'fremder')
        NahKontakt(
            adresse: _rolle == 'freund' ? 'du' : 'freund',
            identitaet: er,
            geheimnis: await Leuchtfeuer.gemeinsamesGeheimnis(
                eigenerSchluessel: ich, fremderOeffentlicher: er)),
    ];

    final w = Weiterreichen(
        ablage: SpeicherAblage(),
        fuerAndere: true,
        grenzen: const Reisegrenzen(
            quittungFruehestens: Duration(seconds: 3),
            quittungSpaetestens: Duration(seconds: 8)));
    final angekommen = <Uint8List>[];
    final zugestellt = <String>[];
    w.eingang.listen((p) {
      sag('ANGEKOMMEN ${p.umschlag.length} Byte von ${p.von}');
      angekommen.add(p.umschlag);
      w.verarbeitet(p);
    });
    w.zugestellt.listen((k) {
      sag('ZUGESTELLT $k');
      zugestellt.add(k);
    });
    final eigener = await _pub(ich);
    await w.starte(kontakte: kontakte, eigenerOeffentlicher: eigener);

    final nah = Nahbereich(funk: funk);
    await nah.starte(
        kontakte: kontakte, eigenerOeffentlicher: eigener, weiter: w);
    sag('BEREIT');

    final post = Uint8List.fromList(List.generate(2000, (i) => i * 7 & 255));
    if (_rolle == 'du') await w.sende('freund', post, 'n1');

    var getragen = 0, quittiert = 0;
    bool fertig() => switch (_rolle) {
          'du' => zugestellt.isNotEmpty,
          'freund' => angekommen.isNotEmpty,
          _ => quittiert > 0,
        };
    // Nach dem Ziel noch weiterlaufen: der andere holt sich noch die Quittung,
    // und wer jetzt noch anruft, obwohl alles gesagt ist, faellt auf.
    var nachlauf = _rolle == 'du' ? 5 : 45;
    while (uhr.elapsed.inSeconds < _dauer && nachlauf > 0) {
      await Future<void>.delayed(const Duration(seconds: 1));
      getragen = max(getragen, w.rucksack.zahl(Packart.fremd));
      quittiert =
          w.rucksack.gemerkt.where((g) => g.quittiert(DateTime.now())).length;
      if (fertig()) nachlauf--;
    }
    await nah.halt();
    sag('ERGEBNIS $_rolle getragen=$getragen quittiert=$quittiert '
        'angekommen=${angekommen.length} zugestellt=${zugestellt.length} '
        'uebrig=${w.rucksack.pakete.length}');
    await nah.dispose();
    switch (_rolle) {
      case 'du':
        expect(zugestellt, ['n1']);
      case 'freund':
        expect(angekommen, [post]);
      default:
        expect(getragen, 1);
        expect(quittiert, 1);
    }
    expect(w.rucksack.pakete, isEmpty);
  }, timeout: const Timeout(Duration(seconds: _dauer + 60)));
}
