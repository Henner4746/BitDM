// sicherung_dazu.dart — was ausser Kontakten, Gruppen und Verlauf noch in eine
// Sicherung gehoert: Markierungen, Blockierungen, Verteilerlisten und die
// Einstellungen.
//
// WARUM: nach einem Umzug auf ein neues Geraet fehlte all das (Nachttest vom
// 22.12.2026). Schlimm war weniger der fehlende Stern als das, was still
// wieder da war: wer blockiert war, konnte wieder schreiben, und wer die
// Lesebestaetigung abgeschaltet hatte, verschickte sie wieder.
//
// EIGENE FELDER IM INHALT, `v` und `stand` bleiben (sicherung.dart): eine
// aeltere App ueberliest sie, und eine aeltere Sicherung hat sie nicht. Fehlt
// ein Feld oder ist ein Eintrag unlesbar, faellt nur der weg.
//
// WAS NICHT MITGEHT: was an diesem einen Geraet haengt. Tor (ohne Orbot auf
// dem neuen Geraet kaeme dort gar nichts mehr an), Nahfunk (braucht eine
// Erlaubnis), Sprache (gerade erst gewaehlt), Panik-Fach und die Vermerke,
// welche Fassung schon gemeldet ist.

import '../models.dart';
import 'chat_repository.dart';

/// Baut die zusaetzlichen Teile einer neuen Sicherung.
Map<String, Object?> sicherungDazu(ChatRepository chats, AppPreferences e) => {
      'sterne': [
        // Nichts, was verschwinden soll — dieselbe Regel wie im Verlauf.
        for (final r in chats.db.raw.select(
            'SELECT chat_id, sender_id, id, stern FROM messages '
            'WHERE stern IS NOT NULL AND widerrufen = 0 AND expires_at IS NULL'))
          Map<String, Object?>.from(r),
      ],
      'blockiert': [for (final b in chats.blockierte()) b.alsJson()],
      'verteiler': [for (final v in chats.verteiler()) v.alsJson()],
      'einstellungen': {
        'readReceipts': e.readReceipts,
        'messageLifetime': e.messageLifetime?.inSeconds,
        'blockScreenshots': e.blockScreenshots,
        'autoScroll': e.autoScroll,
        'bilderHolen': e.bilderHolen,
        'tippAnzeige': e.tippAnzeige,
        'entschluesseln': e.entschluesseln,
        'tarnverkehr': e.tarnverkehr,
        'ruheAn': e.ruheAn,
        'ruheVon': e.ruheVon,
        'ruheBis': e.ruheBis,
        'sicherungErinnern': e.sicherungErinnern,
      },
    };

Iterable<Map<String, Object?>> _eintraege(Map<String, Object?> inhalt, String k) {
  final l = inhalt[k];
  return l is! List
      ? const []
      : l.whereType<Map>().map((e) => e.cast<String, Object?>());
}

/// Setzt Markierungen und Verteilerlisten. NACH dem Verlauf: ein Stern
/// braucht seine Nachricht. Vorhandenes bleibt.
void spieleMarkenEin(ChatRepository chats, Map<String, Object?> inhalt) {
  chats.db.transaction((raw) {
    for (final z in _eintraege(inhalt, 'sterne')) {
      if (z['stern'] is! int) continue;
      raw.execute(
          'UPDATE messages SET stern = ? WHERE chat_id = ? AND sender_id = ? '
          'AND id = ? AND stern IS NULL AND widerrufen = 0',
          [z['stern'], z['chat_id'], z['sender_id'], z['id']]);
    }
  });
  final da = chats.verteiler();
  final neu = <Verteiler>[];
  for (final j in _eintraege(inhalt, 'verteiler')) {
    try {
      final v = Verteiler.ausJson(j);
      // `cast` prueft erst beim Lesen, und das waere dann in der Liste.
      v.mitglieder.toList();
      if (![...da, ...neu].any((x) => x.id == v.id)) neu.add(v);
    } catch (_) {
      // Ein Eintrag, der nicht so aussieht wie einer: auslassen.
    }
  }
  if (neu.isNotEmpty) chats.speichereVerteiler([...da, ...neu]);
}

/// Wer nach dem Einspielen blockiert gehoert, aber es noch nicht ist.
///
/// NICHT, WER HIER SCHON EIN AKTIVER KONTAKT IST: den hat jemand auf diesem
/// Geraet angenommen, und das ist juenger als die Sicherung. Eine offene
/// Anfrage dagegen kam nur durch, weil die Blockierung noch fehlte.
List<BlockierteAdresse> nochZuBlockieren(
    ChatRepository chats, Map<String, Object?> inhalt) {
  final aus = <BlockierteAdresse>[];
  for (final j in _eintraege(inhalt, 'blockiert')) {
    try {
      final b = BlockierteAdresse.ausJson(j);
      if (chats.istBlockiert(b.adresse) ||
          chats.kontakt(b.adresse)?.state == ContactState.active) {
        continue;
      }
      aus.add(b);
    } catch (_) {
      // ebenso
    }
  }
  return aus;
}

/// Ob auf diesem Geraet schon jemand geschrieben hat. VOR dem Einspielen
/// fragen: danach liegen die eigenen Nachrichten aus der Sicherung da.
bool schonInGebrauch(ChatRepository chats) =>
    chats.db.raw.select('SELECT 1 FROM messages WHERE is_mine = 1 LIMIT 1').isNotEmpty;

/// Die Einstellungen aus der Sicherung, wo hier noch die Vorgabe steht.
///
/// WAS HIER SCHON UMGESTELLT WURDE, BLEIBT — dieselbe Regel wie ueberall beim
/// Einspielen: was da ist, ist neuer.
///
/// [inGebrauch] ([schonInGebrauch]): kein Umzug, sondern eine alte Sicherung
/// auf demselben Geraet, etwa um einen geloeschten Chat zurueckzuholen. Dass
/// hier die Vorgabe steht, heisst dann nicht "noch nie angefasst", sondern
/// womoeglich "wieder zurueckgestellt". Dann kommt nur, was still etwas
/// verraten wuerde, wenn es fehlte. Sonst schaltete die Datei von damals den
/// Screenshot-Schutz wieder ab, oder neue Nachrichten loeschten sich wieder
/// von selbst, auf beiden Seiten.
AppPreferences einstellungenAusSicherung(
    AppPreferences hier, Map<String, Object?> inhalt, {bool inGebrauch = false}) {
  final roh = inhalt['einstellungen'];
  if (roh is! Map) return hier;
  const vorgabe = AppPreferences();
  T? nimm<T extends Object>(String k, T jetzt, T sonst, [bool Function(T)? taugt]) {
    final w = roh[k];
    return w is T && jetzt == sonst && (taugt == null || taugt(w)) ? w : null;
  }

  final verschwiegen = hier.copyWith(
    readReceipts: nimm('readReceipts', hier.readReceipts, vorgabe.readReceipts),
    tarnverkehr: nimm('tarnverkehr', hier.tarnverkehr, vorgabe.tarnverkehr),
  );
  if (inGebrauch) return verschwiegen;

  bool uhr(int m) => m >= 0 && m < 24 * 60;
  final frist = roh['messageLifetime'];
  // Die Ruhezeit ist EINE Einstellung aus drei Werten.
  final ruhe = !hier.ruheAn &&
      hier.ruheVon == vorgabe.ruheVon &&
      hier.ruheBis == vorgabe.ruheBis;
  return verschwiegen.copyWith(
    messageLifetime:
        hier.messageLifetime == null && frist is int && frist > 0 && frist <= 31536000
            ? Duration(seconds: frist)
            : null,
    blockScreenshots:
        nimm('blockScreenshots', hier.blockScreenshots, vorgabe.blockScreenshots),
    autoScroll: nimm('autoScroll', hier.autoScroll, vorgabe.autoScroll),
    bilderHolen: nimm('bilderHolen', hier.bilderHolen, vorgabe.bilderHolen,
        const {'nie', 'wlan', 'immer'}.contains),
    tippAnzeige: nimm('tippAnzeige', hier.tippAnzeige, vorgabe.tippAnzeige),
    entschluesseln:
        nimm('entschluesseln', hier.entschluesseln, vorgabe.entschluesseln),
    ruheAn: ruhe && roh['ruheAn'] is bool ? roh['ruheAn'] as bool : null,
    ruheVon: ruhe ? nimm('ruheVon', hier.ruheVon, vorgabe.ruheVon, uhr) : null,
    ruheBis: ruhe ? nimm('ruheBis', hier.ruheBis, vorgabe.ruheBis, uhr) : null,
    sicherungErinnern: nimm(
        'sicherungErinnern', hier.sicherungErinnern, vorgabe.sicherungErinnern),
  );
}
