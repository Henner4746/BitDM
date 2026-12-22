// chat_vorschau.dart — was die Chatliste je Unterhaltung braucht: die neueste
// Nachricht, und wann dort zuletzt etwas war.
//
// WARUM EIN EIGENER STAND NEBEN DEN VERLAEUFEN: bis Dezember 2026 las die
// Liste ihre Zeile aus dem geladenen Verlauf und sortierte nach "wann
// hinzugefuegt". Eine neue Nachricht schob den Chat nicht nach oben, und nach
// dem Einspielen einer Sicherung stand ueberall "Neuer Kontakt", weil noch
// kein Verlauf geladen war. Jetzt kommt beides aus EINER Abfrage fuer alle
// Unterhaltungen (ChatRepository.vorschauen).

import 'models.dart';

/// Die neueste Nachricht einer Unterhaltung und ihr Platz in der Liste.
class ChatVorschau {
  const ChatVorschau({this.nachricht, required this.aktiv});

  /// Null, solange in der Unterhaltung nichts steht.
  final Message? nachricht;

  /// Wonach die Liste sortiert: wann die neueste Nachricht HIER ankam (oder
  /// wann ich sie schrieb). Ohne Nachricht: wann der Kontakt hinzukam oder die
  /// Gruppe angelegt wurde.
  ///
  /// NICHT DIE VERFASSZEIT EINER FREMDEN NACHRICHT: die setzt die Uhr der
  /// Gegenstelle. Geht sie ein Jahr vor, stuende dieser Chat ein Jahr lang
  /// ganz oben.
  final DateTime aktiv;

  /// Die Zeit in der Zeile: wann die Nachricht geschrieben wurde, aber nie
  /// spaeter, als sie hier ankam (siehe [aktiv]). Null ohne Nachricht.
  DateTime? get zeit {
    final n = nachricht;
    if (n == null) return null;
    return n.timestamp.isAfter(aktiv) ? aktiv : n.timestamp;
  }
}

/// Eine Unterhaltung, wie die Reihenfolge sie braucht. [seit] gilt, solange es
/// zu ihr noch keine [ChatVorschau] gibt.
typedef ChatPlatz = ({String id, bool angeheftet, DateTime seit});

/// Die Reihenfolge der Chatliste: Angeheftete oben, sonst zaehlt nur, wo
/// zuletzt etwas war. Kontakte und Gruppen gemischt.
List<String> ordneChats(
    Iterable<ChatPlatz> chats, Map<String, ChatVorschau> vorschauen) {
  DateTime aktiv(ChatPlatz c) => vorschauen[c.id]?.aktiv ?? c.seit;
  final liste = chats.toList()
    ..sort((a, b) {
      if (a.angeheftet != b.angeheftet) return a.angeheftet ? -1 : 1;
      final zeit = aktiv(b).compareTo(aktiv(a));
      // Bei Gleichstand eine feste Reihenfolge: `sort` verspricht keine, und
      // zwei Zeilen, die bei jedem Zeichnen tauschen, trifft niemand.
      return zeit != 0 ? zeit : a.id.compareTo(b.id);
    });
  return [for (final c in liste) c.id];
}
