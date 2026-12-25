// merkzettel.dart — ein kurzer Vermerk, dass ein Loeschen im Browser noch offen ist.
//
// Er liegt woanders als das, was weg soll: klemmt IndexedDB, muss localStorage ihn
// halten. Die Browserfassung steht in core/browser/merkzettel_web.dart.

abstract interface class Merkzettel {
  String? lies();

  /// Wirft nicht. Geht es nicht, weiss der naechste Start eben nichts davon.
  void schreibe(String wert);
  void leere();
}
