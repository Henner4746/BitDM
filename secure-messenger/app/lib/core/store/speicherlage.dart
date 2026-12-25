// speicherlage.dart — ob das, was BitDM schreibt, noch dauerhaft wird.
//
// Auf dem Geraet steht es nach dem COMMIT in der Datei, oder SQLite wirft. Im
// Browser schreibt SQLite in den Arbeitsspeicher und der Rest folgt gleich
// danach (ablage_vfs.dart) — ist der Platz voll, folgt er nicht.
//
// Eigene Klasse, damit die Tests einen vollen Speicher einsetzen koennen.

import 'sqlite_zugang.dart' as zugang;

class Speicherlage {
  const Speicherlage();

  /// Kehrt zurueck, wenn alles bisher Geschriebene das Neuladen uebersteht,
  /// und sagt, ob es das tut. `null`: hier ist nichts abzuwarten.
  Future<bool> Function()? get bisAllesFest => zugang.bisAllesFest;

  /// Ob gerade nichts mehr dauerhaft wird.
  bool get klemmt => zugang.speicherKlemmt;

  /// Meldet jeden Wechsel von [klemmt].
  Stream<bool> get klemmen => zugang.speicherKlemmen;
}
