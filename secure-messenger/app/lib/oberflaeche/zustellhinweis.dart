// zustellhinweis.dart — an welchen eigenen Nachrichten steht, dass ihre
// Bestaetigung fehlt.
//
// WARUM ES DAS BRAUCHT (T07, 22.12.2026). Wer einen Kontakt entfernt, liest
// nichts mehr von ihm; seine Nachrichten fallen auf dem anderen Geraet still
// weg. Der Absender merkte es nicht: ein Haken blieb ein Haken, und niemand
// weiss, dass ein Haken nach zwei Tagen etwas anderes bedeutet als nach zwei
// Minuten.
//
// KEIN GRUND GENANNT, nur die Tatsache. "Entfernt" oder "blockiert" weiss die
// App nicht, und wuesste sie es, ginge es den Absender nichts an.
//
// UND NUR, WAS STIMMT: "nicht bestaetigt", nicht "nicht angekommen". Eine
// Kopie vom anderen eigenen Geraet oder aus einer aelteren Sicherung steht
// ebenso auf "gesendet", obwohl die Nachricht drueben laengst da sein kann —
// ihre Quittung ist nur nicht hier.
//
// Reine Rechnung ohne Oberflaeche, damit sie sich ohne Bildschirm pruefen
// laesst (test/oberflaeche/zustellhinweis_test.dart).

import '../core/models.dart';

enum Zustellhinweis {
  /// Seit ueber einem Tag ohne Bestaetigung. Sie kann noch ankommen.
  nochNicht,

  /// Eine spaetere ist bestaetigt, diese nicht: sie kommt kaum noch.
  uebersprungen,
}

/// Ab wann ein einzelner Haken eine Bemerkung wert ist. Ein Geraet, das ueber
/// Nacht aus ist, soll noch keine Unruhe ausloesen.
const Duration zustellhinweisAb = Duration(hours: 24);

/// Bis wann. So lange hebt der Relay eine Nachricht auf (relay_server.py,
/// QUEUE_TTL_SECONDS, dazu die Stunde bis zum Aufraeumen). Danach stimmt
/// "vielleicht ist das andere Geraet aus" nicht mehr.
const Duration zustellhinweisBis = Duration(days: 14, hours: 1);

/// Kennung → Hinweis fuer die eigenen Nachrichten in [verlauf] (aelteste
/// zuerst).
///
/// Stehen mehrere hintereinander mit demselben Hinweis, bekommt ihn nur die
/// letzte: derselbe Satz fuenfmal untereinander sagt nicht mehr.
///
/// NUR FUER EINZELCHATS. In einer Gruppe heisst ein Haken "noch nicht bei
/// allen" und laesst sich antippen (gruppen.dart), und an den Notizen haengt
/// gar kein Empfaenger.
Map<String, Zustellhinweis> zustellhinweise(
    List<Message> verlauf, DateTime jetzt) {
  final aus = <String, Zustellhinweis>{};
  var spaetereKam = false;
  Zustellhinweis? darunter;
  for (final m in verlauf.reversed) {
    if (!m.isMine || m.widerrufen) continue;
    Zustellhinweis? h;
    switch (m.status) {
      case MessageStatus.delivered:
      case MessageStatus.read:
        spaetereKam = true;
      case MessageStatus.sent:
        final alter = jetzt.difference(m.timestamp);
        if (alter >= zustellhinweisAb && alter <= zustellhinweisBis) {
          h = spaetereKam
              ? Zustellhinweis.uebersprungen
              : Zustellhinweis.nochNicht;
        }
      // Noch gar nicht hinaus, oder schon als gescheitert gezeichnet: das sagt
      // die Uhr bzw. das Ausrufezeichen.
      case MessageStatus.sending:
      case MessageStatus.failed:
        break;
    }
    if (h != null && h != darunter) aus[m.id] = h;
    darunter = h;
  }
  return aus;
}
