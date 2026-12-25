// Ein Speicher, der auf Kommando nichts mehr annimmt, und ein Nutzer, dessen
// Datenbank sich auf einen frueheren Stand zuruecksetzen laesst.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/store/speicherlage.dart';

import 'nutzer.dart';

class Lage implements Speicherlage {
  final _wechsel = StreamController<bool>.broadcast(sync: true);
  bool _voll = false;

  @override
  bool klemmt = false;
  @override
  Stream<bool> get klemmen => _wechsel.stream;
  @override
  Future<bool> Function()? get bisAllesFest => () async {
        // Bemerkt wird es erst beim naechsten Schreiben, wie im Browser.
        if (klemmt != _voll) _wechsel.add(klemmt = _voll);
        return !_voll;
      };

  void voll() => _voll = true;
  void wiederPlatz() {
    _voll = false;
    if (klemmt) _wechsel.add(klemmt = false);
  }
}

class NutzerMitLage extends Nutzer {
  NutzerMitLage(super.name, super.pfad, super.relayUri);
  Lage lage = Lage();

  @override
  RealMessengerCore neuerKern() => RealMessengerCore(
      secretStore: tresor, databasePath: pfad, relayUri: relayUri, speicherlage: lage)
    ..quittungsVerzug = (() => Duration.zero);

  final _abschrift = <String, List<int>>{};

  /// Ab jetzt nimmt der Speicher nichts mehr an.
  void speicherVoll() {
    abschrift();
    lage.voll();
  }

  /// Merkt sich den Stand der Datenbank. [neuLaden] kehrt dorthin zurueck.
  void abschrift() {
    _abschrift.clear();
    for (final endung in ['', '-wal']) {
      final f = File('$pfad$endung');
      if (f.existsSync()) _abschrift[endung] = f.readAsBytesSync();
    }
  }

  /// Zu und wieder auf, mit der Datenbank von der [abschrift]: die Seite neu
  /// geladen, nachdem der Speicher voll war, oder ein Ordner zurueckgespielt.
  Future<void> neuLaden() async {
    await core.disconnect();
    await schliesse();
    for (final endung in ['', '-wal', '-shm']) {
      final f = File('$pfad$endung');
      final alt = _abschrift[endung];
      if (alt != null) {
        f.writeAsBytesSync(alt);
      } else if (f.existsSync()) {
        f.deleteSync();
      }
    }
    lage = Lage();
    await oeffne();
  }
}
