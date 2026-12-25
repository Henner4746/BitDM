// web_push.dart — Meldungen bei GESCHLOSSENER Web-App, ueber den Push-Dienst
// des Browsers. AB WERK AUS, und zwar zweimal: der Relay bietet es nur an, wenn
// der Betreiber es einschaltet, und dann nur dem, der es in BitDM einschaltet.
//
// WARUM SO VORSICHTIG: es ist der einzige Weg in BitDM, auf dem ein fremder
// Dienst (Apple, Google oder Mozilla) erfaehrt, dass und wann ein Geraet BitDM
// bekommt. Auf Android vermeidet UnifiedPush genau das; im Browser gibt es
// diese Wahl nicht. Was der Dienst sieht und was nicht: docs/WEB-PUSH.md.
//
// Hier steht nur die Schnittstelle, damit sich der Schalter ohne Browser testen
// laesst. Die Umsetzung ist browser/melder_web.dart, die Gegenstelle
// server/push_bote.py.

/// Ob es in diesem Browser geht.
enum WebPushLage {
  geht,

  /// iPhone und iPad: nur, wenn BitDM auf dem Home-Bildschirm liegt.
  erstHomeBildschirm,

  gehtNicht,
}

enum WebPushHindernis {
  /// Der Browser laesst keine Meldungen zu.
  keineErlaubnis,

  /// Der Push-Dienst antwortet nicht oder will nicht.
  gescheitert,
}

class WebPushException implements Exception {
  const WebPushException(this.grund);
  final WebPushHindernis grund;
  @override
  String toString() => 'WebPushException: ${grund.name}';
}

abstract interface class WebPush {
  WebPushLage get lage;

  /// Ob der Browser BitDM Hinweise zeigen laesst. Das kann der Nutzer dort
  /// jederzeit entziehen, ohne dass BitDM es erfaehrt.
  bool get erlaubt;

  /// Wem der Anstoss hier gehoert: "Apple", "Google" oder "Mozilla".
  String get dienst;

  /// Fragt nach der Erlaubnis und meldet an. Aus einem Tippen heraus rufen.
  /// Rueckgabe: die Adresse fuer den Relay. Wirft [WebPushException].
  Future<String> melde(String schluessel);

  /// Die geltende Adresse, ohne zu fragen. Meldet neu an, wenn der Browser die
  /// Anmeldung verloren hat (Safari tut das manchmal von selbst). Null, wenn
  /// die Erlaubnis fehlt oder es nicht geht.
  Future<String?> aktuell(String schluessel);

  Future<void> meldeAb();

  /// Was der Service Worker schreibt, wenn ein Anstoss kommt, und wann er es
  /// lautlos tut: von [ruheVon] bis [ruheBis], Minuten nach Mitternacht, -1 fuer
  /// keine Ruhezeit. GANZ WEGLASSEN DARF ER ES NICHT: ein Anstoss ohne Meldung
  /// kostet in Safari die Anmeldung, und Chrome zeigt dann eine eigene.
  Future<void> setzeMeldung(String text, {required int ruheVon, required int ruheBis});

  /// Nimmt die Meldung eines Anstosses weg: BitDM ist wieder offen.
  Future<void> raeumeAuf();
}
