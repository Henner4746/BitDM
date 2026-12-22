// fenster_fokus_web.dart — im Browser gibt es kein Fenster, das BitDM gehoert.
// Siehe fenster_fokus.dart.

class FensterFokus {
  FensterFokus(void Function(bool fokus) beiWechsel);

  static bool get hier => false;

  void hoere() {}
  void schluss() {}
  Future<void> frage() async {}
}
