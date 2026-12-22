// abbruch.dart — "Abbrechen" beim Schicken und Holen von Anhaengen.
//
// WARUM MEHR ALS EIN SCHALTER, DEN MAN ABFRAGT (seit 22.12.2026). Vorher sah
// der Versand nur ZWISCHEN zwei Stuecken nach, ob jemand abgebrochen hat. Ein
// Stueck sind 32 MiB — bei allem, was kleiner ist, also bei jedem Foto, gab es
// kein "dazwischen": der Druck auf × tat nichts, und die Datei ging trotzdem
// hinaus. Dasselbe, wenn die Leitung steht: dann laeuft keine Schleife weiter,
// in der jemand nachsehen koennte, bis die Frist des Lagers um ist (60 s).
//
// [oder] loest deshalb das Warten selbst auf: wer auf das Netz wartet, wird im
// Augenblick des Abbrechens geweckt.

import 'dart:async';

/// Der Nutzer hat das Schicken oder Holen abgebrochen. Kein Fehler, den
/// jemand sehen muss.
class AnhangAbgebrochen implements Exception {
  const AnhangAbgebrochen();
  @override
  String toString() => 'AnhangAbgebrochen';
}

/// Ein Abbruchwunsch, den der Kern ausloest und auf den das Lager hoert.
/// Einmal ausgeloest bleibt er es — fuer jeden Versand gibt es einen neuen.
class Abbruch {
  bool _aus = false;
  final Set<void Function()> _wartende = {};

  bool get ausgeloest => _aus;

  void loeseAus() {
    if (_aus) return;
    _aus = true;
    for (final w in _wartende.toList()) {
      w();
    }
    _wartende.clear();
  }

  /// Wirft [AnhangAbgebrochen], wenn abgebrochen wurde.
  void pruefe() {
    if (_aus) throw const AnhangAbgebrochen();
  }

  /// Wartet auf [f] — oder wirft [AnhangAbgebrochen], sobald abgebrochen wird.
  ///
  /// [f] laeuft dabei zu Ende; ihr Ergebnis und ihr Fehler werden verworfen.
  /// Aufraeumen (die Verbindung schliessen) ist Sache des Aufrufers.
  Future<T> oder<T>(Future<T> f) {
    final c = Completer<T>();
    void weg() {
      if (!c.isCompleted) c.completeError(const AnhangAbgebrochen());
    }

    f.then((v) {
      _wartende.remove(weg);
      if (!c.isCompleted) c.complete(v);
    }, onError: (Object e, StackTrace s) {
      _wartende.remove(weg);
      if (!c.isCompleted) c.completeError(e, s);
    });
    if (_aus) {
      weg();
    } else {
      _wartende.add(weg);
    }
    return c.future;
  }
}
