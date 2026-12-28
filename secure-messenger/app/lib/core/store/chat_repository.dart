// chat_repository.dart — Kontakte und Nachrichten in der verschluesselten
// Datenbank.
//
// Anders als signal_store_repository.dart schreibt diese Schicht sofort. Der
// Grund ist der Unterschied im Schadensbild: geht eine Sitzung halb verloren,
// koennen sich zwei Leute dauerhaft nicht mehr erreichen, ohne dass ein Fehler
// gemeldet wird. Geht eine Nachricht verloren, fehlt eine Nachricht — aergerlich,
// aber sichtbar und behebbar. Der Aufwand einer Nachbuchschicht lohnt hier
// nicht.
//
// Was trotzdem gilt: eine EMPFANGENE Nachricht und der Sitzungsfortschritt, der
// beim Entschluesseln entstanden ist, gehoeren in dieselbe Transaktion. Sonst
// ist der Ratchet weitergerueckt, die Nachricht aber nicht gespeichert — und
// sie ist unwiederbringlich weg, weil sie sich kein zweites Mal entschluesseln
// laesst. Dafuer gibt es [speichereEmpfangen].

import 'dart:convert';
import 'dart:typed_data';

import 'package:sqlite3/common.dart';

import '../chat_vorschau.dart';
import '../fern_codewort.dart';
import '../gruppen_hinweise.dart';
import '../models.dart';
import '../spitzname.dart';
import '../suchwort.dart';
import '../zahlung/zahlungsanfrage.dart';
import '../zahlung/zahlungsbeleg.dart';
import 'encrypted_database.dart';
import 'sicherung.dart';
import 'sicherung_reihenfolge.dart';
import 'signal_store.dart';
import 'signal_store_repository.dart';

/// Eine herausgenommene Nachricht mit allem, was daran hing — nur im Speicher
/// und nur fuer die paar Sekunden "Rueckgaengig" ([ChatRepository.nimmHeraus]).
class Herausgenommen {
  const Herausgenommen(this.chatId, this.id, this.zeilen, this.dateien);
  final String chatId;
  final String id;

  /// Tabelle → Zeilen, in der Reihenfolge des Zuruecklegens.
  final Map<String, List<Map<String, Object?>>> zeilen;
  final List<String> dateien;
}

/// Was beim Aufraeumen weggefallen ist.
///
/// [dateien] sind lokale Pfade, die der AUFRUFER loeschen muss. Diese Schicht
/// fasst nur die Datenbank an: Dateien liegen woanders, das Loeschen ist
/// asynchron, und ein fehlgeschlagenes Loeschen darf keine Transaktion
/// zurueckrollen, die schon richtig war.
class Aufgeraeumt {
  const Aufgeraeumt(this.nachrichten, this.dateien);
  final int nachrichten;
  final List<String> dateien;
}

class ChatRepository {
  ChatRepository(this.db, this.signalRepo);

  final EncryptedDatabase db;
  final SignalStoreRepository signalRepo;

  // ══════════════════════════════════════════════════════════════ Kontakte

  /// WAS ZWISCHEN ZWEI EIGENEN GERAETEN NICHT ABGEGLICHEN WIRD.
  ///
  /// Beim Koppeln kommen seit 22.12.2026 Kontakte, Gruppen, Blockierte und
  /// Namen mit (eigene_geraete.dart); bis dahin fing das zweite Geraet leer
  /// an. NICHT mit kommen der alte Verlauf (dafuer gibt es die Sicherung),
  /// [Contact.verified] und stumm — und ein hier ENTFERNTER Kontakt bleibt
  /// auf den anderen Geraeten stehen: kein Geraet loescht einem anderen einen
  /// Verlauf.
  List<Contact> alleKontakte() {
    return db.raw
        .select('SELECT * FROM contacts ORDER BY added_at DESC')
        .map(_zuKontakt)
        .toList();
  }

  Contact? kontakt(String adresse) {
    final r = db.raw
        .select('SELECT * FROM contacts WHERE address = ?', [adresse]);
    return r.isEmpty ? null : _zuKontakt(r.first);
  }

  bool kennt(String adresse) => db.raw
      .select('SELECT 1 FROM contacts WHERE address = ?', [adresse]).isNotEmpty;

  /// Wann zuletzt nachgesehen wurde, welche Geraete dieser Kontakt hat.
  ///
  /// 0 fuer "nie" — und ebenso fuer eine Adresse, die gar kein Kontakt ist.
  /// Beides bedeutet dasselbe: nachsehen.
  int geraeteGeprueft(String adresse) {
    final r = db.raw.select(
        'SELECT geraete_geprueft FROM contacts WHERE address = ?', [adresse]);
    return r.isEmpty ? 0 : r.first['geraete_geprueft'] as int;
  }

  /// Haelt fest, wann zuletzt nachgesehen wurde. 0 setzt die Frist zurueck.
  ///
  /// Zurueckgesetzt wird, wenn der Relay ein Zielgeraet nicht mehr kennt: dann
  /// stimmt die Liste nachweislich nicht mehr, und auf das Sechs-Stunden-
  /// Fenster zu warten hiesse, sechs Stunden lang gegen ein totes Geraet zu
  /// senden.
  void setzeGeraeteGeprueft(String adresse, int wann) {
    db.transaction((raw) => raw.execute(
        'UPDATE contacts SET geraete_geprueft = ? WHERE address = ?',
        [wann, adresse]));
  }

  /// Haelt fest, ob dieser Kontakt erst BitDM aktualisieren muss
  /// ([Contact.brauchtNeuereApp]).
  ///
  /// Rueckgabe: ob sich etwas geaendert hat. ERST LESEN, DANN SCHREIBEN:
  /// geloescht wird bei jedem gelungenen Sitzungsaufbau, und fast immer steht
  /// dort schon die 0. Eine Transaktion je Sitzungsaufbau, die nichts
  /// aendert, waere ein Schreibvorgang ohne Inhalt. Eine Adresse, die kein
  /// Kontakt ist (die eigene, ein Gruppenmitglied ohne Kontakt), aendert
  /// nichts.
  bool setzeBrauchtNeuereApp(String adresse, bool braucht) {
    final r = db.raw.select(
        'SELECT braucht_neuere_app FROM contacts WHERE address = ?', [adresse]);
    if (r.isEmpty) return false;
    if (((r.first['braucht_neuere_app'] as int) != 0) == braucht) return false;
    db.transaction((raw) => raw.execute(
        'UPDATE contacts SET braucht_neuere_app = ? WHERE address = ?',
        [braucht ? 1 : 0, adresse]));
    return true;
  }

  void speichereKontakt(Contact c) {
    db.transaction((raw) => _schreibeKontakt(raw, c));
  }

  static void _schreibeKontakt(CommonDatabase raw, Contact c) {
    raw.execute(
      'INSERT INTO contacts '
      '(address, display_name, added_at, state, verified, zeigt_anwesenheit, '
      ' angeheftet, archiviert, stumm, frist, braucht_neuere_app) '
      'VALUES (?,?,?,?,?,?,?,?,?,?,?) '
      'ON CONFLICT(address) DO UPDATE SET '
      '  display_name       = excluded.display_name,'
      '  state              = excluded.state,'
      '  verified           = excluded.verified,'
      '  zeigt_anwesenheit  = excluded.zeigt_anwesenheit,'
      '  angeheftet         = excluded.angeheftet,'
      '  archiviert         = excluded.archiviert,'
      '  stumm              = excluded.stumm,'
      '  frist              = excluded.frist,'
      '  braucht_neuere_app = excluded.braucht_neuere_app',
      [
        c.id,
        c.displayName,
        c.addedAt.toUtc().millisecondsSinceEpoch,
        c.state.index,
        c.verified ? 1 : 0,
        c.zeigtAnwesenheit ? 1 : 0,
        c.angeheftet ? 1 : 0,
        c.archiviert ? 1 : 0,
        c.stumm ? 1 : 0,
        c.fristSekunden,
        c.brauchtNeuereApp ? 1 : 0,
      ],
    );
  }

  /// Entfernt einen Kontakt samt Unterhaltung.
  ///
  /// Die Sitzung wird mitgeloescht: bliebe sie stehen, koennte die Gegenstelle
  /// weiter Nachrichten schicken, die sich entschluesseln liessen, obwohl der
  /// Nutzer sie entfernt hat.
  ///
  /// Rueckgabe: die lokalen Dateien der Anhaenge. Der Aufrufer muss sie
  /// loeschen — siehe [loescheAbgelaufene].
  ///
  /// [behalte]: was im Ausgang bleibt, obwohl der Kontakt geht — Staende und
  /// Austritte gemeinsamer Gruppen (gruppen_kern.dart).
  Aufgeraeumt entferneKontakt(String adresse,
      {bool Function(Uint8List nutzlast)? behalte}) {
    var dateien = <String>[];
    db.transaction((raw) {
      dateien = _anhangDateien(
          raw, 'SELECT pfad FROM anhaenge WHERE chat_id = ?', [adresse]);
      raw.execute('DELETE FROM anhaenge WHERE chat_id = ?', [adresse]);
      raw.execute('DELETE FROM messages WHERE chat_id = ?', [adresse]);
      raw.execute('DELETE FROM reaktionen WHERE chat_id = ?', [adresse]);
      raw.execute('DELETE FROM stimmen WHERE chat_id = ?', [adresse]);
      // Was noch an diesen Kontakt hinaus wollte, will jetzt nirgendwohin
      // mehr: eine Reaktion an jemanden, der nicht mehr in der Liste steht,
      // waere ein Lebenszeichen, das der Nutzer gerade abgestellt hat.
      if (behalte == null) {
        raw.execute('DELETE FROM ausgang WHERE chat_id = ?', [adresse]);
      } else {
        for (final r in raw.select(
            'SELECT seq, nutzlast FROM ausgang WHERE chat_id = ?', [adresse])) {
          if (behalte(r['nutzlast'] as Uint8List)) continue;
          raw.execute('DELETE FROM ausgang WHERE seq = ?', [r['seq']]);
        }
      }
      raw.execute('DELETE FROM contacts WHERE address = ?', [adresse]);
      // Und was man ihm gerade schreiben wollte.
      final angefangen = entwuerfe();
      if (angefangen.remove(adresse) != null) _schreibeEntwuerfe(raw, angefangen);
      // Auch der Vermerk "ruht" ([ruhendeAnfragen]): seine Adresse soll nicht
      // liegenbleiben, und eine neue Anfrage faengt von vorn an.
      final ruht = ruhendeAnfragen();
      if (ruht.remove(adresse)) _schreibeRuhende(raw, ruht);
      final ungesendet = ungesendeteAnfragen();
      if (ungesendet.remove(adresse)) _schreibeUngesendete(raw, ungesendet);
      // UND SEIN LOESCHRECHT. Bis 25.09.2026 blieb ein entfernter Kontakt in
      // der Liste der Vertrauten stehen: wer ihn rauswarf, weil er ihm nicht
      // mehr traute, liess ihm ausgerechnet die Stimme fuer "loesch dieses
      // Telefon". In DERSELBEN Transaktion — ein Kontakt, der weg ist, aber
      // noch vertraut, darf auch nach einem Absturz dazwischen nicht bleiben.
      final roh = raw
          .select("SELECT value FROM meta WHERE key = 'fernloeschung'");
      if (roh.isNotEmpty) {
        final vorher = _fernloeschungAus(roh.first['value'] as String?);
        if (vorher.vertraute.contains(adresse) ||
            vorher.anfragen.containsKey(adresse)) {
          final nachher = vorher.copyWith(
            vertraute: [...vorher.vertraute]..remove(adresse),
            anfragen: {...vorher.anfragen}..remove(adresse),
          );
          raw.execute(
              "UPDATE meta SET value = ? WHERE key = 'fernloeschung'",
              [jsonEncode(nachher.alsJson())]);
        }
      }
    });
    return Aufgeraeumt(0, dateien);
  }

  static Contact _zuKontakt(Row r) => Contact(
        id: r['address'] as String,
        displayName: r['display_name'] as String?,
        addedAt: DateTime.fromMillisecondsSinceEpoch(r['added_at'] as int,
            isUtc: true),
        state: ContactState.values[r['state'] as int],
        verified: (r['verified'] as int) != 0,
        // Kein `?? true` als Rueckfall: die Spalte ist NOT NULL DEFAULT 1,
        // und ein stiller Rueckfall wuerde einen Lesefehler in ein
        // "zeigt sich allen" verwandeln — die falsche Richtung.
        zeigtAnwesenheit: (r['zeigt_anwesenheit'] as int) != 0,
        angeheftet: (r['angeheftet'] as int) != 0,
        archiviert: (r['archiviert'] as int) != 0,
        stumm: (r['stumm'] as int) != 0,
        fristSekunden: r['frist'] as int?,
        brauchtNeuereApp: (r['braucht_neuere_app'] as int) != 0,
      );

  // ═══════════════════════════════════════════════════════════ Nachrichten

  /// Verlauf einer Unterhaltung, aelteste zuerst.
  ///
  /// [before] blaettert rueckwaerts und meint die lokale Reihenfolge, nicht die
  /// Uhrzeit — siehe die Begruendung zu `seq` im Schema.
  List<Message> verlauf(String chatId, {int limit = 50, int? beforeSeq}) {
    final zeilen = beforeSeq == null
        ? db.raw.select(
            'SELECT * FROM messages WHERE chat_id = ? AND ${_sichtbar()} '
            'ORDER BY seq DESC LIMIT ?',
            [chatId, limit])
        : db.raw.select(
            'SELECT * FROM messages WHERE chat_id = ? AND seq < ? '
            'AND ${_sichtbar()} '
            'ORDER BY seq DESC LIMIT ?',
            [chatId, beforeSeq, limit]);
    // Rueckwaerts geholt, damit LIMIT die NEUESTEN nimmt; fuer die Anzeige
    // wieder umgedreht.
    return zeilen.map(_zuNachricht).toList().reversed.toList();
  }

  /// Einzelne Nachrichten, egal wie weit zurueck: die mit einer Kennung aus
  /// [ids] und dazu alle angehefteten, aelteste zuerst.
  List<Message> einzelne(String chatId, Set<String> ids) {
    // In Portionen: SQLite nimmt nicht beliebig viele Platzhalter.
    final alle = ids.toList();
    final zeilen = <int, Message>{};
    for (var i = 0; i == 0 || i < alle.length; i += 500) {
      final teil = alle.sublist(i, i + 500 > alle.length ? alle.length : i + 500);
      for (final r in db.raw.select(
          'SELECT * FROM messages WHERE chat_id = ? AND ${_sichtbar()} '
          'AND (angeheftet > 0 '
          'OR id IN (${List.filled(teil.length, '?').join(',')}))',
          [chatId, ...teil])) {
        zeilen[r['seq'] as int] = _zuNachricht(r);
      }
    }
    return [for (final seq in zeilen.keys.toList()..sort()) zeilen[seq]!];
  }

  /// Ist [messageId] in [chatId] schon an einen ANDEREN Absender vergeben?
  ///
  /// Die Kennung vergibt der Absender selbst; eindeutig ist sie nur zusammen
  /// mit ihm (Index auf chat_id, sender_id, id). Mehrere Stellen fragen aber
  /// nur nach (chat_id, id) — Reaktionen, Anheften, Einmal-Ansicht, die Karte
  /// der Anhaenge, der Dateiname. Eine Gegenstelle, die eine Kennung von MIR
  /// wiederverwendet, haette damit an meiner Nachricht gedreht. Der Empfang
  /// fragt hier und verwirft eine solche Nachricht.
  bool kennungFremdBelegt(String chatId, String messageId, String senderId) =>
      db.raw.select(
          'SELECT 1 FROM messages WHERE chat_id = ? AND id = ? AND sender_id <> ? '
          'LIMIT 1',
          [chatId, messageId, senderId]).isNotEmpty;

  int? seqVon(String chatId, String messageId, String senderId) {
    final r = db.raw.select(
        'SELECT seq FROM messages WHERE chat_id=? AND sender_id=? AND id=?',
        [chatId, senderId, messageId]);
    return r.isEmpty ? null : r.first['seq'] as int;
  }

  /// Legt eine eigene Nachricht an, noch bevor sie verschickt ist.
  ///
  /// [anhang] und [rezept] gehoeren zusammen und werden in DERSELBEN
  /// Transaktion geschrieben wie die Nachricht. Auseinander waere die
  /// Nachricht da und der Anhang unauffindbar — oder umgekehrt eine Anleitung
  /// ohne Nachricht, die niemand je zu Gesicht bekommt.
  void speichereEigene(Message m,
      {Duration? lebensdauer, AnhangEintrag? anhang, String? rezept}) {
    db.transaction((raw) {
      _schreibeNachricht(raw, m, empfangen: false, lebensdauer: lebensdauer);
      if (anhang != null) _schreibeAnhang(raw, anhang, rezept!);
    });
  }

  /// Speichert eine empfangene Nachricht UND den Sitzungsfortschritt in
  /// derselben Transaktion.
  ///
  /// Das ist der Kern dieser Datei. Beim Entschluesseln rueckt der Ratchet
  /// weiter; genau diese Nachricht laesst sich danach nie wieder
  /// entschluesseln. Wuerde der Sitzungsfortschritt festgeschrieben und das
  /// Speichern der Nachricht scheitern, waere sie fuer immer verloren — und
  /// niemand haette einen Fehler gesehen.
  ///
  /// Rueckgabe: false, wenn die Nachricht schon vorlag (doppelt zugestellt).
  /// Der Sitzungsfortschritt wird trotzdem geschrieben.
  bool speichereEmpfangen(Message m, BitdmSignalStore store,
      {Duration? lebensdauer, AnhangEintrag? anhang, String? rezept}) {
    var neu = false;
    db.transaction((raw) {
      neu = _schreibeNachricht(raw, m, empfangen: true, lebensdauer: lebensdauer);
      // Ohne `neu &&`: die Vorsicht gegen doppelt zugestellte Nachrichten
      // sitzt im ON CONFLICT von [_schreibeAnhang] und gehoert dorthin — an
      // die Ablage, wo sie fuer JEDEN Aufrufer gilt. Sie hier ein zweites Mal
      // zu bauen, hiesse zwei Schutzwaelle fuer dieselbe Sache: eine
      // Mutationsprobe kann dann keinen von beiden mehr sehen, weil der
      // andere einspringt.
      if (anhang != null) _schreibeAnhang(raw, anhang, rezept!);
      SignalStoreRepository.schreibeDelta(raw, store);
    });
    store.markClean();
    return neu;
  }

  /// Wie [speichereEmpfangen], zusaetzlich mit einem Kontakt.
  ///
  /// Der Fall: eine Nachricht von jemandem, den es lokal noch nicht gibt. Der
  /// Kontakt entsteht dabei und muss zusammen mit der Nachricht bestehen —
  /// sonst laege eine Nachricht ohne Unterhaltung in der Datenbank.
  bool speichereEmpfangenMitKontakt(Message m, Contact c,
      BitdmSignalStore store,
      {Duration? lebensdauer, AnhangEintrag? anhang, String? rezept}) {
    var neu = false;
    db.transaction((raw) {
      _schreibeKontakt(raw, c);
      neu = _schreibeNachricht(raw, m, empfangen: true, lebensdauer: lebensdauer);
      if (anhang != null) _schreibeAnhang(raw, anhang, rezept!);
      SignalStoreRepository.schreibeDelta(raw, store);
    });
    store.markClean();
    return neu;
  }

  // ═══════════════════════════════════════════════════════════════ Anhaenge

  /// Alle Anhaenge einer Unterhaltung, nach Nachrichtenkennung.
  ///
  /// In EINER Abfrage und nicht je Nachricht: eine Unterhaltung mit fuenfzig
  /// Anhaengen ergaebe sonst fuenfzig Abfragen beim Zeichnen einer einzigen
  /// Liste.
  Map<String, AnhangEintrag> anhaenge(String chatId) {
    final zeilen =
        db.raw.select('SELECT * FROM anhaenge WHERE chat_id = ?', [chatId]);
    return {
      for (final r in zeilen) r['message_id'] as String: _zuAnhang(r),
    };
  }

  AnhangEintrag? anhang(String chatId, String senderId, String messageId) {
    final r = db.raw.select(
        'SELECT * FROM anhaenge WHERE chat_id=? AND sender_id=? AND message_id=?',
        [chatId, senderId, messageId]);
    return r.isEmpty ? null : _zuAnhang(r.first);
  }

  /// Die Anleitung — erst hier, nicht schon beim Anzeigen der Liste.
  ///
  /// Bei einer grossen Datei sind das rund 23 KB, und gebraucht werden sie
  /// genau einmal: wenn jemand herunterlaedt.
  String? rezeptText(String chatId, String senderId, String messageId) {
    final r = db.raw.select(
        'SELECT rezept FROM anhaenge WHERE chat_id=? AND sender_id=? AND message_id=?',
        [chatId, senderId, messageId]);
    return r.isEmpty ? null : r.first['rezept'] as String;
  }

  void setzeAnhangZustand(
    String chatId,
    String senderId,
    String messageId,
    AnhangZustand zustand, {
    String? pfad,
  }) {
    db.transaction((raw) => raw.execute(
        'UPDATE anhaenge SET zustand=?, pfad=COALESCE(?, pfad) '
        'WHERE chat_id=? AND sender_id=? AND message_id=?',
        [zustand.index, pfad, chatId, senderId, messageId]));
  }

  /// Setzt alle "laedt gerade" auf "gescheitert" zurueck.
  ///
  /// BEIM START AUFZURUFEN. Wird die App waehrend eines Downloads
  /// weggewischt, bleibt der Zustand sonst fuer immer auf "laedt", und die
  /// Oberflaeche zeigt einen Fortschritt, hinter dem nichts mehr laeuft.
  int raeumeHaengendeAnhaengeAuf() {
    var betroffen = 0;
    db.transaction((raw) {
      raw.execute('UPDATE anhaenge SET zustand=? WHERE zustand=?',
          [AnhangZustand.gescheitert.index, AnhangZustand.laedt.index]);
      betroffen = raw.updatedRows;
    });
    return betroffen;
  }

  static void _schreibeAnhang(
      CommonDatabase raw, AnhangEintrag a, String rezept) {
    raw.execute(
      'INSERT INTO anhaenge '
      '(chat_id, sender_id, message_id, name, groesse, rezept, zustand, pfad, einmal) '
      'VALUES (?,?,?,?,?,?,?,?,?) '
      // Bei einer doppelt zugestellten Nachricht darf der oertliche Zustand
      // NICHT zurueckfallen — sonst boete die Oberflaeche an, eine Datei noch
      // einmal zu holen, die schon dasteht.
      'ON CONFLICT(chat_id, sender_id, message_id) DO NOTHING',
      [
        a.chatId,
        a.senderId,
        a.messageId,
        a.name,
        a.groesse,
        rezept,
        a.zustand.index,
        a.pfad,
        a.einmal ? 1 : 0,
      ],
    );
  }

  /// Eine Einmal-Ansicht ist angesehen: Zustand "verbraucht", der Pfad weg —
  /// UND DIE ANLEITUNG. Bis 25.09.2026 blieb sie stehen; mit ihr liess sich
  /// dieselbe Datei aus dem Lager einfach noch einmal holen (die Bloecke
  /// bleiben dort liegen, bis die Marke ablaeuft). Die Spalte ist NOT NULL,
  /// deshalb die leere Zeichenkette statt NULL.
  /// Gibt den alten Pfad zurueck, damit der Aufrufer die Datei loescht.
  String? verbraucheAnhang(String chatId, String messageId) {
    final r = db.raw.select(
        'SELECT pfad FROM anhaenge WHERE chat_id = ? AND message_id = ? AND einmal = 1',
        [chatId, messageId]);
    if (r.isEmpty) return null;
    db.transaction((raw) => raw.execute(
        "UPDATE anhaenge SET zustand = ?, pfad = NULL, rezept = '' "
        'WHERE chat_id = ? AND message_id = ? AND einmal = 1',
        [AnhangZustand.verbraucht.index, chatId, messageId]));
    return r.first['pfad'] as String?;
  }

  static AnhangEintrag _zuAnhang(Row r) => AnhangEintrag(
        messageId: r['message_id'] as String,
        chatId: r['chat_id'] as String,
        senderId: r['sender_id'] as String,
        name: r['name'] as String,
        groesse: r['groesse'] as int,
        zustand: AnhangZustand.values[r['zustand'] as int],
        pfad: r['pfad'] as String?,
        einmal: ((r['einmal'] as int?) ?? 0) != 0,
      );

  /// Legt einen Kontakt an und schreibt den Sitzungsfortschritt zusammen.
  ///
  /// Fuer eine Kontaktanfrage OHNE Text: sie legt nichts in den Verlauf — ein
  /// leerer Gespraechsbeitrag waere in der Oberflaeche eine leere Blase —, aber
  /// der Kontakt und der Ratchet-Fortschritt gehoeren trotzdem zusammen
  /// festgeschrieben.
  void speichereKontaktUndSitzung(Contact c, BitdmSignalStore store) {
    db.transaction((raw) {
      _schreibeKontakt(raw, c);
      SignalStoreRepository.schreibeDelta(raw, store);
    });
    store.markClean();
  }

  /// Schreibt nur den Sitzungsfortschritt — fuer Steuernachrichten, die nichts
  /// in den Verlauf legen (Bestaetigungen, Kontaktantworten).
  void speichereNurSitzung(BitdmSignalStore store) {
    if (!store.isDirty) return;
    db.transaction((raw) => SignalStoreRepository.schreibeDelta(raw, store));
    store.markClean();
  }

  static bool _schreibeNachricht(CommonDatabase raw, Message m,
      {required bool empfangen, Duration? lebensdauer}) {
    // DAS NETZ UNTER [kennungFremdBelegt]: der Kern fragt vorher, aber eine
    // Stelle, die es vergisst, soll trotzdem keine zweite Nachricht unter
    // derselben Kennung in den Chat legen.
    if (empfangen &&
        raw.select(
            'SELECT 1 FROM messages WHERE chat_id = ? AND id = ? AND sender_id <> ? '
            'LIMIT 1',
            [m.chatId, m.id, m.senderId]).isNotEmpty) {
      return false;
    }
    // Der Verfallszeitpunkt wird beim Speichern festgelegt, nicht bei jeder
    // Abfrage aus Alter plus Frist gerechnet. Sonst wuerde eine spaeter
    // geaenderte Einstellung rueckwirkend Nachrichten loeschen — oder, noch
    // schlimmer, geglaubt-geloeschte wieder auftauchen lassen.
    //
    // BEI EINER EIGENEN GILT ER VORLAEUFIG: bis sie hinausgeht, verfaellt sie
    // nicht, und dann beginnt die Frist neu ([_beginneFrist]). Hier steht er
    // trotzdem schon, denn "hat einen Verfall" entscheidet, was nicht in die
    // Sicherung und nicht in den Export kommt.
    final verfall = lebensdauer == null
        ? null
        : DateTime.now().toUtc().add(lebensdauer).millisecondsSinceEpoch;

    raw.execute(
      'INSERT OR IGNORE INTO messages '
      '(id, chat_id, sender_id, body, kind, is_mine, sent_at, received_at, '
      ' status, expires_at, ueber_naehe, schon_beim_relay, antwort_auf, '
      ' faellig, frist, weitergeleitet) '
      'VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
      [
        m.id,
        m.chatId,
        m.senderId,
        m.text,
        m.kind.index,
        m.isMine ? 1 : 0,
        m.timestamp.toUtc().millisecondsSinceEpoch,
        empfangen ? DateTime.now().toUtc().millisecondsSinceEpoch : null,
        m.status.index,
        verfall,
        m.ueberNaehe ? 1 : 0,
        m.schonBeimRelay ? 1 : 0,
        m.antwortAuf,
        m.geplantFuer?.toUtc().millisecondsSinceEpoch,
        // Die Frist beim VERFASSEN, fuer den Nachversand (Schema 14). 0 heisst
        // "ohne"; bei Empfangenem bleibt es NULL — dort gilt `expires_at`.
        empfangen ? null : (lebensdauer?.inSeconds ?? 0),
        m.weitergeleitet ? 1 : 0,
      ],
    );
    return raw.updatedRows > 0;
  }

  /// Die SQL-Bedingung fuer "die Zeit dieser Nachricht ist um". [t] ist der
  /// Tabellenname vor den Spalten, etwa `m.`.
  ///
  /// EINE EIGENE, DIE NICHT HINAUSGING, IST NIE ABGELAUFEN. Bis 22.12.2026
  /// zaehlte die Frist ab dem Schreiben: eine fuer in zwei Stunden geplante
  /// oder im Funkloch geschriebene Nachricht mit "1 Stunde" war weg, bevor sie
  /// jemals gesendet wurde, und niemand erfuhr es. Ihre Frist beginnt mit dem
  /// Senden ([setzeStatus]). Eine zurueckgenommene geht nicht mehr hinaus und
  /// darf gehen.
  ///
  /// EINE BEDINGUNG FUER LOESCHEN, LESEN UND DEN WECKER: liefen sie
  /// auseinander, klingelte der Wecker im Sekundentakt fuer eine Nachricht,
  /// die das Loeschen stehen laesst.
  static String _abgelaufen(String t, int jetzt) =>
      '(${t}expires_at IS NOT NULL AND ${t}expires_at <= $jetzt '
      'AND NOT ${_ungesendet(t)})';

  static String _ungesendet(String t) =>
      '(${t}is_mine = 1 AND ${t}widerrufen = 0 AND ${t}status IN '
      '(${MessageStatus.sending.index}, ${MessageStatus.failed.index}))';

  /// Das Gegenstueck fuer jede Abfrage, deren Ergebnis jemand zu sehen
  /// bekommt. GELOESCHT WIRD NUR, WENN JEMAND AUFRAEUMT, und nach einer Weile
  /// im Hintergrund kam das Zeichnen zuerst: Abgelaufenes blitzte noch einmal
  /// auf (Testlauf vom 22.12.2026).
  static String _sichtbar([String t = '']) =>
      'NOT ${_abgelaufen(t, DateTime.now().toUtc().millisecondsSinceEpoch)}';

  /// Loescht alles, dessen Zeit abgelaufen ist ([_abgelaufen]).
  ///
  /// Billig, wenn nichts zu tun ist — der Index auf expires_at deckt nur die
  /// Zeilen ab, die ueberhaupt einen Verfall haben.
  ///
  /// GIBT DIE DATEIEN ZURUECK, statt sie zu loeschen. Diese Schicht fasst nur
  /// die Datenbank an; Dateien liegen woanders und werden asynchron
  /// weggeraeumt. Der Aufrufer MUSS das tun — eine verschwundene Nachricht,
  /// deren Anhang weiter im Speicher des Telefons liegt, ist genau die Sorte
  /// gebrochene Zusage, wegen der es die Verfallsfrist ueberhaupt gibt.
  Aufgeraeumt loescheAbgelaufene() {
    var weg = 0;
    var dateien = <String>[];
    db.transaction((raw) {
      final jetzt = DateTime.now().toUtc().millisecondsSinceEpoch;
      // Erst die Anhaenge einsammeln, DANN die Nachrichten loeschen — danach
      // liesse sich nicht mehr feststellen, welche es waren.
      dateien = _anhangDateien(
          raw,
          'SELECT a.pfad FROM anhaenge a JOIN messages m '
          '  ON a.chat_id=m.chat_id AND a.sender_id=m.sender_id '
          ' AND a.message_id=m.id '
          'WHERE ${_abgelaufen('m.', jetzt)}',
          const []);
      raw.execute(
          'DELETE FROM anhaenge WHERE (chat_id, sender_id, message_id) IN ('
          '  SELECT chat_id, sender_id, id FROM messages '
          '  WHERE ${_abgelaufen('', jetzt)})');
      raw.execute('DELETE FROM messages WHERE ${_abgelaufen('', jetzt)}');
      weg = raw.updatedRows;
      // Reaktionen auf eine verschwundene Nachricht verschwinden mit ihr —
      // sonst verriete die Tabelle noch Wochen spaeter, dass es sie gab.
      if (weg > 0) _raeumeReaktionenAuf(raw);
    });
    return Aufgeraeumt(weg, dateien);
  }

  static List<String> _anhangDateien(
          CommonDatabase raw, String abfrage, List<Object?> werte) =>
      raw
          .select(abfrage, werte)
          .map((r) => r['pfad'] as String?)
          .whereType<String>()
          .toList();

  /// Wann die naechste geplante Nachricht faellig wird, oder null.
  DateTime? naechsteGeplante() {
    final r = db.raw.select(
        'SELECT MIN(faellig) v FROM messages WHERE faellig > ? AND status = ?',
        [
          DateTime.now().toUtc().millisecondsSinceEpoch,
          MessageStatus.sending.index,
        ]);
    final v = r.isEmpty ? null : r.first['v'] as int?;
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v, isUtc: true);
  }

  /// Wann die naechste geplante Nachricht hinaus soll — AUCH, wenn ihre Zeit
  /// schon vorbei ist und sie noch hier liegt. Danach stellt Android seinen
  /// Wecker; [naechsteGeplante] ist nur fuer den Zeitgeber in Dart.
  DateTime? offeneGeplante() {
    final r = db.raw.select(
        'SELECT MIN(faellig) v FROM messages '
        'WHERE faellig IS NOT NULL AND status = ? AND is_mine = 1 '
        'AND widerrufen = 0',
        [MessageStatus.sending.index]);
    final v = r.isEmpty ? null : r.first['v'] as int?;
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v, isUtc: true);
  }

  /// Wann die naechste Nachricht ablaeuft — damit der Aufrufer einen Wecker
  /// stellen kann, statt im Sekundentakt nachzusehen.
  DateTime? naechsterVerfall() {
    final r = db.raw.select(
        'SELECT MIN(expires_at) v FROM messages '
        "WHERE expires_at IS NOT NULL AND NOT ${_ungesendet('')}");
    final v = r.isEmpty ? null : r.first['v'] as int?;
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v, isUtc: true);
  }

  // ══════════════════════════════════════════════════════════ Einstellungen

  static const _praefix = 'pref_';

  AppPreferences ladeEinstellungen() {
    String? lies(String k) => db.meta('$_praefix$k');
    final dauer = int.tryParse(lies('lifetime_seconds') ?? '');
    return AppPreferences(
      // DER SCHALTER "LIQUID GLASS" (nur in der Mac-Vorschau vom Dezember 2026) ist
      // seither ein Thema: wer ihn an hatte, bekommt es.
      thema: lies('glas') == '1'
          ? 'liquidGlass'
          : (lies('thema') ?? '').isEmpty
              ? 'nocturne'
              : lies('thema')!,
      materialAngeboten: lies('material_angeboten') == '1',
      themaWandern: int.tryParse(lies('thema_wandern') ?? '') ?? 0,
      schriftGroesse: const ['normal', 'gross', 'sehrgross'].contains(lies('schrift_groesse'))
          ? lies('schrift_groesse')!
          : 'normal',
      hoherKontrast: lies('hoher_kontrast') == '1',
      menueleiste: lies('menueleiste') != '0',
      glasStufe: lies('glas_stufe') ?? '',
      webPush: lies('webPush') == '1',
      sprache: (lies('sprache') ?? '').isEmpty ? null : lies('sprache'),
      entschluesseln: lies('entschluesseln') != '0',
      tor: lies('tor') == '1',
      tarnverkehr: lies('tarnverkehr') == '1',
      torPort: int.tryParse(lies('tor_port') ?? '') ?? 9050,
      ruheAn: lies('ruhe_an') == '1',
      ruheVon: int.tryParse(lies('ruhe_von') ?? '') ?? 22 * 60,
      ruheBis: int.tryParse(lies('ruhe_bis') ?? '') ?? 7 * 60,
      hinweisStand: int.tryParse(lies('hinweis_stand') ?? '') ?? 0,
      readReceipts: lies('read_receipts') != '0',
      messageLifetime:
          (dauer == null || dauer <= 0) ? null : Duration(seconds: dauer),
      blockScreenshots: lies('block_screenshots') != '0',
      // Ab Werk AUS. Ein Messenger, der beim ersten Start nichts zustellt,
      // waere kaputt und nicht vorsichtig.
      nurNahbereich: lies('nur_nahbereich') == '1',
      // Ebenfalls ab Werk aus, aber aus einem anderen Grund: Funk kostet Akku
      // und zeigt Anwesenheit. Das schaltet man ein, wenn man es will.
      naheAn: lies('nahe_an') == '1',
      weiterreichen: lies('weiterreichen') == '1',
      weiterGefragt: lies('weiter_gefragt') == '1',
      // `!= '0'` und nicht `== '1'`: dieser ist ab Werk AN, ein fehlender
      // Eintrag muss also true ergeben. Bei den beiden darueber ist es
      // umgekehrt, und die Schreibweise ist der einzige Unterschied.
      autoScroll: lies('auto_scroll') != '0',
      bilderHolen: const ['nie', 'wlan', 'immer'].contains(lies('bilder_holen'))
          ? lies('bilder_holen')!
          : 'wlan',
      tippAnzeige: lies('tipp_anzeige') == '1',
      panikFach: (lies('panik_fach') ?? '').isEmpty ? null : lies('panik_fach'),
      fassungSpaeter: (lies('fassung_spaeter') ?? '').isEmpty ? null : lies('fassung_spaeter'),
      fassungGemeldet: (lies('fassung_gemeldet') ?? '').isEmpty ? null : lies('fassung_gemeldet'),
      // Ab Werk AN, also `!= '0'` wie bei autoScroll.
      updateVonSelbst: lies('update_von_selbst') != '0',
      woerterPruefen: lies('woerter_pruefen') == '1',
      woerterGefragt: lies('woerter_gefragt') == '1',
      schutzAnbieten: lies('schutz_anbieten') == '1',
      sicherungAngebot: lies('sicherung_angebot') == '1',
      // Ab Werk AN, also `!= '0'` wie bei autoScroll.
      sicherungErinnern: lies('sicherung_erinnern') != '0',
      sicherungSeit: _zeitpunkt(lies('sicherung_seit')),
      sicherungErinnert: _zeitpunkt(lies('sicherung_erinnert')),
    );
  }

  void speichereEinstellungen(AppPreferences p) {
    db.transaction((raw) {
      void setze(String k, String v) => raw.execute(
          'INSERT INTO meta (key, value) VALUES (?,?) '
          'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
          ['$_praefix$k', v]);
      setze('thema', p.thema);
      setze('material_angeboten', p.materialAngeboten ? '1' : '0');
      setze('thema_wandern', '${p.themaWandern}');
      setze('schrift_groesse', p.schriftGroesse);
      setze('hoher_kontrast', p.hoherKontrast ? '1' : '0');
      setze('glas', '0');
      setze('menueleiste', p.menueleiste ? '1' : '0');
      setze('glas_stufe', p.glasStufe);
      setze('webPush', p.webPush ? '1' : '0');
      setze('sprache', p.sprache ?? '');
      setze('entschluesseln', p.entschluesseln ? '1' : '0');
      setze('tor', p.tor ? '1' : '0');
      setze('tarnverkehr', p.tarnverkehr ? '1' : '0');
      setze('tor_port', '${p.torPort}');
      setze('ruhe_an', p.ruheAn ? '1' : '0');
      setze('ruhe_von', '${p.ruheVon}');
      setze('ruhe_bis', '${p.ruheBis}');
      setze('hinweis_stand', '${p.hinweisStand}');
      setze('read_receipts', p.readReceipts ? '1' : '0');
      setze('lifetime_seconds', '${p.messageLifetime?.inSeconds ?? 0}');
      setze('block_screenshots', p.blockScreenshots ? '1' : '0');
      setze('nur_nahbereich', p.nurNahbereich ? '1' : '0');
      setze('nahe_an', p.naheAn ? '1' : '0');
      setze('weiterreichen', p.weiterreichen ? '1' : '0');
      setze('weiter_gefragt', p.weiterGefragt ? '1' : '0');
      setze('auto_scroll', p.autoScroll ? '1' : '0');
      setze('bilder_holen', p.bilderHolen);
      setze('tipp_anzeige', p.tippAnzeige ? '1' : '0');
      setze('panik_fach', p.panikFach ?? '');
      setze('fassung_spaeter', p.fassungSpaeter ?? '');
      setze('fassung_gemeldet', p.fassungGemeldet ?? '');
      setze('update_von_selbst', p.updateVonSelbst ? '1' : '0');
      setze('woerter_pruefen', p.woerterPruefen ? '1' : '0');
      setze('woerter_gefragt', p.woerterGefragt ? '1' : '0');
      setze('schutz_anbieten', p.schutzAnbieten ? '1' : '0');
      setze('sicherung_angebot', p.sicherungAngebot ? '1' : '0');
      setze('sicherung_erinnern', p.sicherungErinnern ? '1' : '0');
      setze('sicherung_seit',
          '${p.sicherungSeit?.toUtc().millisecondsSinceEpoch ?? ''}');
      setze('sicherung_erinnert',
          '${p.sicherungErinnert?.toUtc().millisecondsSinceEpoch ?? ''}');
    });
  }

  /// Ein gespeicherter Zeitpunkt (ms, UTC) oder null, wenn leer oder unlesbar.
  static DateTime? _zeitpunkt(String? roh) {
    final ms = int.tryParse(roh ?? '');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  /// [ueberNaehe] wird nur geschrieben, wenn es dasteht.
  ///
  /// Das COALESCE ist kein Zierrat: den Weg kennt genau EIN Aufrufer, naemlich
  /// der, der gerade gesendet hat. Alle anderen — die eintreffenden
  /// Quittungen etwa — setzen nur den Status. Stuende hier ein schlichtes
  /// `ueber_naehe = ?` mit einem Standardwert, loeschte die erste eintreffende
  /// Zustellbestaetigung das Zeichen wieder, das die Nachricht sich verdient
  /// hat. Derselbe Kniff wie bei `pfad` in [setzeAnhangZustand].
  void setzeStatus(String chatId, String senderId, String messageId,
      MessageStatus status, {bool? ueberNaehe}) {
    // NUR VORWAERTS, NIE ZURUECK.
    //
    // Die Zustaende sind eine Reihenfolge: sending -> sent -> delivered ->
    // read. Geschrieben wurde bisher bedingungslos, und das laesst ein
    // Haekchen zurueckfallen:
    //
    //   Die Nachricht ist raus, die Gegenseite hat sie gelesen (read). Danach
    //   laeuft der Nachversand noch einmal ueber dieselbe Nachricht — etwa
    //   weil sie ueber beide Wege ging — und setzt "sent". Aus zwei Haken wird
    //   wieder einer. Der Nutzer sieht eine gelesene Nachricht ungelesen
    //   werden und hat keine Erklaerung dafuer.
    //
    // `failed` steht in der Reihenfolge zwar hinten, ist aber kein
    // Fortschritt, sondern ein Abbruch — und umgekehrt darf ein spaeter doch
    // gelungener Versand ein `failed` wieder ueberschreiben. Beide Richtungen
    // sind hier also erlaubt; die Sperre gilt allein zwischen den vier
    // Fortschrittsstufen.
    //
    // IN DERSELBEN TRANSAKTION GELESEN UND GESCHRIEBEN. Zwei getrennte
    // Zugriffe waeren ein Wettlauf: zwischen Lesen und Schreiben koennte ein
    // Lesehaken eintreffen, den der zweite Zugriff dann ueberschriebe — genau
    // der Fehler, der hier behoben wird, nur seltener und schwerer zu finden.
    db.transaction((raw) {
      final vorher = raw.select(
          'SELECT status, faellig FROM messages '
          'WHERE chat_id=? AND sender_id=? AND id=?',
          [chatId, senderId, messageId]);
      if (vorher.isEmpty) return;
      final alt = MessageStatus.values[vorher.first['status'] as int];

      final beideFortschritt =
          alt != MessageStatus.failed && status != MessageStatus.failed;
      final neu = beideFortschritt && status.index < alt.index ? alt : status;

      raw.execute(
          'UPDATE messages SET status = ?, '
          'ueber_naehe = COALESCE(?, ueber_naehe) '
          'WHERE chat_id=? AND sender_id=? AND id=?',
          [
            neu.index,
            ueberNaehe == null ? null : (ueberNaehe ? 1 : 0),
            chatId,
            senderId,
            messageId
          ]);

      if (!alt.istDraussen && neu.istDraussen) {
        _beginneFrist(raw, chatId, senderId, messageId,
            geplant: vorher.first['faellig'] != null);
      }
    });
  }

  /// Eine eigene Nachricht ist gerade hinausgegangen: ab JETZT laeuft ihre
  /// Loeschfrist, wie beim Empfaenger, der ab dem Eintreffen rechnet.
  ///
  /// NUR BEIM ERSTEN MAL (der Aufrufer prueft den Wechsel): jede Quittung und
  /// jeder Nachtrag ueber den zweiten Weg setzte die Frist sonst neu.
  ///
  /// Ohne gemerkte Frist (vor Schema 14 gespeichert) gilt der Abstand, der
  /// beim Schreiben hineinkam.
  static void _beginneFrist(
      CommonDatabase raw, String chatId, String senderId, String messageId,
      {required bool geplant}) {
    final jetzt = DateTime.now().toUtc().millisecondsSinceEpoch;
    raw.execute(
        'UPDATE messages SET expires_at = CASE '
        '  WHEN frist > 0 THEN ?1 + frist * 1000 '
        '  ELSE ?1 + MAX(expires_at - sent_at, 60000) END '
        'WHERE chat_id=?2 AND sender_id=?3 AND id=?4 '
        'AND is_mine = 1 AND expires_at IS NOT NULL',
        [jetzt, chatId, senderId, messageId]);
    if (!geplant) return;
    // EINE GEPLANTE RUECKT ANS ENDE. Sie stand an der Stelle, an der sie
    // geschrieben wurde: 00:58 ueber 00:55, waehrend sie beim anderen richtig
    // stand. `seq` ist die Reihenfolge des Verlaufs, und in dem erscheint sie
    // erst jetzt. Eigene Nachrichten zaehlen nicht als ungelesen, die Marke in
    // `gelesen` stoert das also nicht.
    //
    // DER ZAEHLER DER TABELLE GEHT MIT. Ein UPDATE zieht ihn nicht von selbst
    // nach: war diese Nachricht wieder verschwunden, bekam die naechste
    // empfangene dieselbe Nummer — und die galt in `gelesen` schon als
    // gelesen. Sie kam an, ohne je als ungelesen zu zaehlen.
    raw.execute(
        'UPDATE messages SET seq = 1 + MAX((SELECT MAX(seq) FROM messages), '
        "  (SELECT MAX(seq) FROM sqlite_sequence WHERE name = 'messages')) "
        'WHERE chat_id=? AND sender_id=? AND id=? '
        'AND seq < (SELECT MAX(seq) FROM messages)',
        [chatId, senderId, messageId]);
    raw.execute('UPDATE sqlite_sequence SET seq = '
        'MAX(seq, (SELECT MAX(m.seq) FROM messages m)) '
        "WHERE name = 'messages'");
  }

  /// Haelt fest, dass dieser Umschlag schon einmal beim Relay war.
  ///
  /// EIGENE METHODE UND KEIN WEITERES FELD AN [setzeStatus]: der Vermerk faellt
  /// genau dann an, wenn der Status sich NICHT aendert — die Nachricht bleibt
  /// auf "sending" liegen, nur ihr Weg hat sich verengt. Ihn an eine
  /// Statusaenderung zu haengen hiesse, ihn im wichtigsten Fall nicht zu
  /// schreiben.
  ///
  /// NUR VORWAERTS. Die Spalte faellt nie auf 0 zurueck; was einmal beim Relay
  /// war, war es. Einzige Ausnahme: [setzeNochmal].
  ///
  /// SEIT 22.12.2026 STEHT DIE ZEIT DARIN statt einer 1 (Millisekunden). Der
  /// Relay hebt eine Nachricht vierzehn Tage auf, und nur mit diesem Zeitpunkt
  /// laesst sich danach sagen, dass sie nicht ankam
  /// ([Message.nichtAngekommen]). Aeltere Fassungen lesen "ungleich 0", fuer
  /// sie bleibt es ein Vermerk; dafuer braucht es keine neue Spalte.
  void merkeBeimRelay(String chatId, String senderId, String messageId) {
    db.transaction((raw) => raw.execute(
        'UPDATE messages SET schon_beim_relay = ? '
        'WHERE chat_id=? AND sender_id=? AND id=?', [
          DateTime.now().toUtc().millisecondsSinceEpoch,
          chatId,
          senderId,
          messageId
        ]));
  }

  /// In welchen Unterhaltungen eine eigene Nachricht auf "gesendet" steht, die
  /// (vor [vor]) beim Relay ankam. Fuer die Anzeige, die sich danach aendert.
  List<String> chatsMitRelayZeit({DateTime? vor}) => [
        for (final r in db.raw.select(
            'SELECT DISTINCT chat_id FROM messages WHERE schon_beim_relay > 1 '
            'AND schon_beim_relay < ? AND status = ?', [
          (vor ?? DateTime.utc(9999)).millisecondsSinceEpoch,
          MessageStatus.sent.index
        ]))
          r['chat_id'] as String
      ];

  /// Macht aus jedem Zeitpunkt wieder den blossen Vermerk (1): sie WAREN beim
  /// Relay, aber ob sie ankamen, laesst sich nicht mehr sagen
  /// (RealMessengerCore `_pruefeEigeneFunkstille`).
  void vergissRelayZeiten() => db.transaction((raw) => raw.execute(
      'UPDATE messages SET schon_beim_relay = 1 WHERE schon_beim_relay > 1'));

  /// Stellt eine eigene Nachricht, die nie ankam, zurueck auf "wird gesendet":
  /// der Nachversand nimmt sie wieder mit. Rueckgabe: ob sie noch auf
  /// "gesendet" stand.
  ///
  /// MIT DERSELBEN KENNUNG: kam sie doch an und nur die Quittung ging
  /// verloren, erkennt der Empfaenger die Wiederholung, zeigt sie nicht
  /// zweimal und quittiert noch einmal. BEIDE WEGE SIND WIEDER OFFEN — was vor
  /// zwei Wochen beim Relay lag, hat er laengst weggeworfen.
  bool setzeNochmal(String chatId, String senderId, String messageId) =>
      db.transaction((raw) {
        raw.execute(
            'UPDATE messages SET status = ?, schon_beim_relay = 0, '
            'schon_in_der_naehe = 0, ueber_naehe = 0 '
            'WHERE chat_id=? AND sender_id=? AND id=? AND is_mine = 1 '
            'AND widerrufen = 0 AND status = ?', [
          MessageStatus.sending.index,
          chatId,
          senderId,
          messageId,
          MessageStatus.sent.index,
        ]);
        return raw.updatedRows > 0;
      });

  /// Eigene Nachrichten an [chatId], die der Relay seit [seit] angenommen hat
  /// und die noch niemand quittiert hat — die juengsten [hoechstens], aelteste
  /// zuerst. Fuer ein neues Geraet der Gegenstelle (core/nachreichen.dart).
  ///
  /// Ohne die, bei denen die Zeit unbekannt ist (0 oder 1): Kopien vom
  /// eigenen Zweitgeraet. Nachreichen soll nur das Geraet, das sie schrieb.
  List<String> unzugestellt(String chatId,
          {required DateTime seit, int hoechstens = 200}) =>
      [
        for (final r in db.raw.select(
            'SELECT id FROM messages WHERE chat_id = ? AND is_mine = 1 '
            'AND status = ? AND widerrufen = 0 AND schon_beim_relay > ? '
            'ORDER BY seq DESC LIMIT ?',
            [
              chatId,
              MessageStatus.sent.index,
              seit.toUtc().millisecondsSinceEpoch,
              hoechstens,
            ]).toList().reversed)
          r['id'] as String
      ];

  /// Dasselbe fuer den anderen Weg — siehe [merkeBeimRelay].
  void merkeInDerNaehe(String chatId, String senderId, String messageId) {
    db.transaction((raw) => raw.execute(
        'UPDATE messages SET schon_in_der_naehe = 1 '
        'WHERE chat_id=? AND sender_id=? AND id=?',
        [chatId, senderId, messageId]));
  }

  /// Setzt alle ZUGESTELLTEN eigenen Nachrichten eines Gespraechs bis
  /// [bisSeq] auf gelesen und gibt ihre Kennungen zurueck.
  ///
  /// Nur vorwaerts: eine bereits gelesene Nachricht faellt nicht auf
  /// "zugestellt" zurueck, wenn eine spaete Bestaetigung eintrudelt.
  ///
  /// NUR WAS WIRKLICH ANKAM. "Gelesen bis hierher" sagt etwas ueber die
  /// Nachrichten, die drueben liegen, und nichts ueber die uebrigen. Bis
  /// 22.12.2026 hob die Bestaetigung auch jede fruehere mit EINEM Haken auf
  /// "gelesen" (G2, Fund 5) — also gerade die, die drueben nie ankam: im
  /// Relay abgelaufen, waehrend einer Blockierung verworfen, an einen
  /// entfernten Kontakt geschickt. Der Absender sah zwei Haken an einer
  /// verlorenen Nachricht. Die in der Bestaetigung GENANNTEN hebt der
  /// Aufrufer selbst ([RealMessengerCore._quittiere]): sie wurden gelesen,
  /// auch wenn ihre Zustellquittung noch unterwegs ist.
  ///
  /// Dasselbe galt fuer eine, die erst nur ueber die Naehe ging: sie fiel mit
  /// "gelesen" aus dem Nachversand ueber den Relay ([unversandt]).
  ///
  /// UND NIE, WAS NOCH NICHT DRAUSSEN IST. Bis 25.09.2026 hiess die Bedingung
  /// `status < read` — und darunter liegt auch `sending`. Eine Lesebestaetigung fuer
  /// eine SPAETERE Nachricht setzte damit jede fruehere, die noch gar nicht
  /// verschickt war, auf "gelesen": eine geplante Nachricht (im Emulatorlauf
  /// fuer 12:57 geplant, um 12:11 schon mit zwei Haken) ebenso wie eine, die
  /// im Funkloch haengengeblieben war. Der Nachversand sucht nur nach
  /// `sending` — beide waeren nie mehr hinausgegangen.
  List<String> markiereGelesenBis(String chatId, String senderId, int bisSeq) {
    var gehoben = const <String>[];
    db.transaction((raw) {
      final wo = [chatId, senderId, bisSeq, MessageStatus.delivered.index];
      gehoben = [
        for (final r in raw.select(
            'SELECT id FROM messages '
            'WHERE chat_id=? AND sender_id=? AND seq <= ? AND status = ?',
            wo))
          r['id'] as String
      ];
      if (gehoben.isEmpty) return;
      raw.execute(
          'UPDATE messages SET status = ? '
          'WHERE chat_id=? AND sender_id=? AND seq <= ? AND status = ?',
          [MessageStatus.read.index, ...wo]);
    });
    return gehoben;
  }

  // ═══════════════════════════════════ Antworten, Bearbeiten, Widerrufen

  /// Eine einzelne Nachricht, oder null.
  Message? nachricht(String chatId, String senderId, String id) {
    final r = db.raw.select(
        'SELECT * FROM messages WHERE chat_id=? AND sender_id=? AND id=?',
        [chatId, senderId, id]);
    return r.isEmpty ? null : _zuNachricht(r.first);
  }

  /// Ersetzt den Text einer Textnachricht, wenn die Regeln es zulassen.
  ///
  /// DIE REGELN STEHEN IN DER ABFRAGE, nicht davor. Eine Pruefung mit
  /// anschliessendem Schreiben liesse zwischen beidem Platz; hier ist beides
  /// ein Schritt:
  ///
  /// * nur [senderId] — der Absender der BEARBEITUNG muss der der Nachricht
  ///   sein; der Aufrufer setzt dafuer die Adresse ein, von der sie kam,
  /// * nur Text, nie ein Anhang (dessen `body` ist ein Dateiname),
  /// * nicht nach einem Widerruf,
  /// * hoechstens [hoechstens] Mal,
  /// * nur neuere als die zuletzt uebernommene ([am]) — zwei Wege koennen
  ///   die Reihenfolge vertauschen,
  /// * nur innerhalb von [frist] nach dem Absenden, gerechnet in der Uhr des
  ///   ABSENDERS auf beiden Seiten,
  /// * und nur, solange der Empfang HIER nicht laenger her ist als [frist] plus
  ///   die laengste Laufzeit ([_nochRechtzeitig], die eigene Uhr).
  ///
  /// [store] ist der Sitzungsfortschritt beim Empfang — dieselbe
  /// Transaktion, aus demselben Grund wie in [speichereEmpfangen].
  bool bearbeite(String chatId, String senderId, String id, String text,
      DateTime am,
      {required int hoechstens,
      required Duration frist,
      BitdmSignalStore? store}) {
    var ging = false;
    final t = am.toUtc().millisecondsSinceEpoch;
    db.transaction((raw) {
      raw.execute(
          'UPDATE messages SET body = ?, bearbeitet_zahl = bearbeitet_zahl + 1,'
          ' bearbeitet_at = ? '
          'WHERE chat_id = ? AND sender_id = ? AND id = ? AND kind = ? '
          '  AND widerrufen = 0 AND bearbeitet_zahl < ? '
          '  AND (bearbeitet_at IS NULL OR bearbeitet_at < ?) '
          '  AND ? - sent_at BETWEEN 0 AND ? AND $_nochRechtzeitig',
          [
            text,
            t,
            chatId,
            senderId,
            id,
            MessageKind.text.index,
            hoechstens,
            t,
            t,
            frist.inMilliseconds,
            _fruehesterEmpfang(frist),
          ]);
      ging = raw.updatedRows > 0;
      if (store != null) SignalStoreRepository.schreibeDelta(raw, store);
    });
    store?.markClean();
    return ging;
  }

  /// DIE FRIST NACH DER EIGENEN UHR, fuer [bearbeite] und [widerrufe]. Beide
  /// Zeiten der Regel davor nennt der Absender; der Empfang steht hier fest.
  /// Eigene Nachrichten haben keinen (`received_at` ist NULL) und bleiben bei
  /// der Regel davor.
  static const _nochRechtzeitig = '(received_at IS NULL OR received_at >= ?)';

  /// Wie lange eine Bearbeitung oder ein Widerruf hoechstens unterwegs sein
  /// kann: 14 Tage im Ausgang des Absenders und danach 14 beim Relay.
  static const Duration steuerungUnterwegs = Duration(days: 28);

  static int _fruehesterEmpfang(Duration frist) => DateTime.now()
      .toUtc()
      .subtract(frist + steuerungUnterwegs)
      .millisecondsSinceEpoch;

  /// Aendert den Text einer GEPLANTEN eigenen Nachricht, deren Zeit noch nicht
  /// da ist. Sie liegt nur hier: es gibt niemanden, dem eine Bearbeitung zu
  /// melden waere, und keinen Vermerk "bearbeitet".
  ///
  /// [bearbeite] lehnt sie ab, weil ihr Zeitpunkt in der Zukunft liegt.
  bool aendereGeplante(
      String chatId, String senderId, String id, String text, DateTime jetzt) {
    var ging = false;
    db.transaction((raw) {
      raw.execute(
          'UPDATE messages SET body = ? '
          'WHERE chat_id = ? AND sender_id = ? AND id = ? AND kind = ? '
          '  AND widerrufen = 0 AND status = ? AND faellig > ?',
          [
            text,
            chatId,
            senderId,
            id,
            MessageKind.text.index,
            MessageStatus.sending.index,
            jetzt.toUtc().millisecondsSinceEpoch,
          ]);
      ging = raw.updatedRows > 0;
    });
    return ging;
  }

  /// Geplante eigene Nachrichten in [chatId], die naechste zuerst.
  List<Message> geplanteIn(String chatId) => db.raw
      .select(
          'SELECT * FROM messages WHERE chat_id = ? AND is_mine = 1 '
          'AND widerrufen = 0 AND status = ? AND faellig > ? '
          'ORDER BY faellig, seq',
          [
            chatId,
            MessageStatus.sending.index,
            DateTime.now().toUtc().millisecondsSinceEpoch,
          ])
      .map(_zuNachricht)
      .toList();

  /// Verschiebt eine geplante eigene Nachricht auf [um]. Liegt [um] nicht in
  /// der Zukunft, nimmt der naechste Nachversand sie mit.
  ///
  /// `faellig` BLEIBT AUCH DANN GESETZT: daran erkennt [setzeStatus], dass sie
  /// im Verlauf ans Ende gehoert. Und `sent_at` geht mit, sonst stuende beim
  /// Empfaenger die alte geplante Zeit.
  ///
  /// [auchFaellige]: auch eine, deren Zeit schon um ist. Das darf nur, wer weiss,
  /// dass sie noch nicht hinausging (RealMessengerCore `_geplanteNochHier`).
  bool verschiebeGeplante(String chatId, String senderId, String id,
      DateTime um, DateTime jetzt, {bool auchFaellige = false}) {
    var ging = false;
    final t = um.toUtc().millisecondsSinceEpoch;
    db.transaction((raw) {
      raw.execute(
          'UPDATE messages SET faellig = ?, sent_at = ? '
          'WHERE chat_id = ? AND sender_id = ? AND id = ? '
          '  AND widerrufen = 0 AND status = ? AND faellig > ?',
          [
            t,
            t,
            chatId,
            senderId,
            id,
            MessageStatus.sending.index,
            auchFaellige ? 0 : jetzt.toUtc().millisecondsSinceEpoch,
          ]);
      ging = raw.updatedRows > 0;
    });
    return ging;
  }

  /// "Fuer alle loeschen": leert eine Nachricht und laesst die Stelle stehen.
  ///
  /// Dieselben Regeln fuer den Absender wie bei [bearbeite]; die Frist
  /// ([frist]) gilt genauso, in der Uhr des Absenders und ab dem Empfang hier.
  /// Anhang und Reaktionen fallen mit weg.
  ///
  /// Rueckgabe: die lokalen Dateien — der Aufrufer muss sie loeschen, sonst
  /// laege der "geloeschte" Anhang weiter im Speicher. Null, wenn nichts
  /// passiert ist.
  Aufgeraeumt? widerrufe(String chatId, String senderId, String id,
      DateTime am,
      {required Duration frist, BitdmSignalStore? store}) {
    Aufgeraeumt? ergebnis;
    final t = am.toUtc().millisecondsSinceEpoch;
    db.transaction((raw) {
      raw.execute(
          "UPDATE messages SET body = '', widerrufen = 1, angeheftet = NULL "
          'WHERE chat_id = ? AND sender_id = ? AND id = ? AND widerrufen = 0 '
          '  AND ? - sent_at BETWEEN 0 AND ? AND $_nochRechtzeitig',
          [
            chatId,
            senderId,
            id,
            t,
            frist.inMilliseconds,
            _fruehesterEmpfang(frist),
          ]);
      if (raw.updatedRows > 0) {
        final dateien = _anhangDateien(
            raw,
            'SELECT pfad FROM anhaenge '
            'WHERE chat_id = ? AND sender_id = ? AND message_id = ?',
            [chatId, senderId, id]);
        raw.execute(
            'DELETE FROM anhaenge '
            'WHERE chat_id = ? AND sender_id = ? AND message_id = ?',
            [chatId, senderId, id]);
        raw.execute(
            'DELETE FROM reaktionen WHERE chat_id = ? AND message_id = ?',
            [chatId, id]);
        raw.execute(
            'DELETE FROM stimmen WHERE chat_id = ? AND umfrage_id = ?',
            [chatId, id]);
        ergebnis = Aufgeraeumt(1, dateien);
      }
      if (store != null) SignalStoreRepository.schreibeDelta(raw, store);
    });
    store?.markClean();
    return ergebnis;
  }

  /// Wie viele Nachrichten je Unterhaltung angeheftet sein duerfen — Signals
  /// Zahl.
  static const int maxAngeheftet = 3;

  /// Heftet eine Nachricht an ([an]) oder loest sie, wenn [am] neuer ist als
  /// alles, was dieser Nachricht bisher widerfahren ist.
  ///
  /// Beim vierten Anheften faellt die am laengsten angeheftete heraus, wie
  /// bei Signal — und zwar auf beiden Seiten gleich, weil beide dieselben
  /// Zeitpunkte sehen.
  bool hefteAn(String chatId, String messageId, bool an, DateTime am,
      {BitdmSignalStore? store}) {
    var ging = false;
    final t = am.toUtc().millisecondsSinceEpoch;
    db.transaction((raw) {
      raw.execute(
          'UPDATE messages SET angeheftet = ? '
          'WHERE chat_id = ? AND id = ? AND widerrufen = 0 '
          '  AND (angeheftet IS NULL OR abs(angeheftet) < ?)',
          [an ? t : -t, chatId, messageId, t]);
      ging = raw.updatedRows > 0;
      if (ging && an) {
        raw.execute(
            'UPDATE messages SET angeheftet = -angeheftet '
            'WHERE chat_id = ? AND angeheftet > 0 AND seq NOT IN ('
            '  SELECT seq FROM messages WHERE chat_id = ? AND angeheftet > 0 '
            '  ORDER BY angeheftet DESC LIMIT ?)',
            [chatId, chatId, maxAngeheftet]);
      }
      if (store != null) SignalStoreRepository.schreibeDelta(raw, store);
    });
    store?.markClean();
    return ging;
  }

  /// Merkt sich, dass [mitglied] die eigene Gruppennachricht hat. Gibt alle
  /// zurueck, die sie bisher bestaetigt haben — oder null, wenn es keine
  /// eigene Nachricht dieser Gruppe ist (dann wird auch nichts gemerkt).
  Set<String>? merkeGruppenQuittung(String gid, String messageId, String mitglied, String ich) {
    final eigen = db.raw.select(
        'SELECT 1 FROM messages WHERE chat_id = ? AND id = ? AND sender_id = ?',
        [gid, messageId, ich]);
    if (eigen.isEmpty) return null;
    // `am = 0` heisst "ging an ihn, noch nicht bestaetigt"
    // (gruppen_ablage.dart, merkeEmpfaenger).
    db.transaction((raw) => raw.execute(
        'INSERT INTO gruppen_quittung (chat_id, message_id, mitglied, am) '
        'VALUES (?,?,?,?) '
        'ON CONFLICT(chat_id, message_id, mitglied) DO UPDATE SET am = excluded.am '
        'WHERE am = 0',
        [gid, messageId, mitglied, DateTime.now().toUtc().millisecondsSinceEpoch]));
    return zugestelltAn(gid, messageId);
  }

  Set<String> zugestelltAn(String gid, String messageId) => {
        for (final r in db.raw.select(
            'SELECT mitglied FROM gruppen_quittung '
            'WHERE chat_id = ? AND message_id = ? AND am > 0',
            [gid, messageId]))
          r['mitglied'] as String,
      };

  Fernloeschung fernloeschung() => _fernloeschungAus(db.meta('fernloeschung'));

  static Fernloeschung _fernloeschungAus(String? roh) {
    if (roh == null || roh.isEmpty) return const Fernloeschung();
    try {
      return Fernloeschung.ausJson((jsonDecode(roh) as Map).cast<String, Object?>());
    } catch (_) {
      return const Fernloeschung();
    }
  }

  void speichereFernloeschung(Fernloeschung f) {
    db.transaction((raw) => raw.execute(
        'INSERT INTO meta (key, value) VALUES (?,?) '
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        ['fernloeschung', jsonEncode(f.alsJson())]));
  }

  /// Das Fernloesch-Codewort (siehe fern_codewort.dart) — nur Salz und Hash,
  /// oder null, wenn keins gesetzt ist.
  FernCodewort? fernCodewort() => FernCodewort.ausJson(db.meta('fern_codewort'));

  /// Setzt das Codewort oder nimmt es weg ([c] null).
  void speichereFernCodewort(FernCodewort? c) {
    db.transaction((raw) {
      if (c == null) {
        raw.execute("DELETE FROM meta WHERE key = 'fern_codewort'");
      } else {
        raw.execute(
            'INSERT INTO meta (key, value) VALUES (?,?) '
            'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
            ['fern_codewort', c.alsJson()]);
      }
    });
  }

  /// GEHEIME NACHRICHTEN (seit 25.09.2026): Kennungen eigener Nachrichten,
  /// deren Text nach der Zustellung aus dem eigenen Verlauf verschwindet und
  /// die nicht an die eigenen Zweitgeraete gespiegelt werden — die Teile der
  /// zwoelf Woerter fuer Vertrauenskontakte. In der Datenbank und nicht im
  /// Speicher: ein Neustart vor der Zustellung darf das nicht vergessen.
  Set<String> geheimeNachrichten() {
    final roh = db.meta('geheim');
    if (roh == null || roh.isEmpty) return <String>{};
    try {
      return (jsonDecode(roh) as List).whereType<String>().toSet();
    } catch (_) {
      return <String>{};
    }
  }

  void setzeGeheim(String id, bool geheim) {
    final alle = geheimeNachrichten();
    if (geheim ? !alle.add(id) : !alle.remove(id)) return;
    db.transaction((raw) => raw.execute(
        'INSERT INTO meta (key, value) VALUES (?,?) '
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        ['geheim', jsonEncode(alle.toList())]));
  }

  /// EIGENE ANFRAGEN, AUF DIE EINE ABSAGE KAM (seit 22.12.2026): sie bleiben
  /// in der Liste stehen, werden aber nicht mehr wiederholt — siehe
  /// [RealMessengerCore._lehnteAb]. In der Datenbank, denn wiederholt wird
  /// gerade nach einem Neustart.
  Set<String> ruhendeAnfragen() => _adressen('anfragen_ruhen');

  /// Eigene Anfragen, die noch nie hinausgingen. Steht in der Datenbank, damit
  /// die Oberflaeche es auch nach einem Neustart ohne Netz weiss.
  Set<String> ungesendeteAnfragen() => _adressen('anfragen_ungesendet');

  void merkeAnfrageUngesendet(String adresse, bool ja) {
    final alle = ungesendeteAnfragen();
    if (!(ja ? alle.add(adresse) : alle.remove(adresse))) return;
    db.transaction((raw) => _schreibeUngesendete(raw, alle));
  }

  static void _schreibeUngesendete(CommonDatabase raw, Set<String> alle) =>
      _schreibeAdressen(raw, 'anfragen_ungesendet', alle);

  Set<String> _adressen(String schluessel) {
    final roh = db.meta(schluessel);
    if (roh == null || roh.isEmpty) return <String>{};
    try {
      return (jsonDecode(roh) as List).whereType<String>().toSet();
    } catch (_) {
      return <String>{};
    }
  }

  void lasseAnfrageRuhen(String adresse) {
    final alle = ruhendeAnfragen();
    if (!alle.add(adresse)) return;
    db.transaction((raw) => _schreibeRuhende(raw, alle));
  }

  void weckeAnfrage(String adresse) {
    final alle = ruhendeAnfragen();
    if (!alle.remove(adresse)) return;
    db.transaction((raw) => _schreibeRuhende(raw, alle));
  }

  static void _schreibeRuhende(CommonDatabase raw, Set<String> alle) =>
      _schreibeAdressen(raw, 'anfragen_ruhen', alle);

  static void _schreibeAdressen(
          CommonDatabase raw, String schluessel, Set<String> alle) =>
      raw.execute(
          'INSERT INTO meta (key, value) VALUES (?,?) '
          'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
          [schluessel, jsonEncode(alle.toList())]);

  /// Ersetzt den Text einer EIGENEN Nachricht — fuer [geheimeNachrichten]
  /// nach der Zustellung. Anders als [bearbeite] ohne Zaehler und Frist: das
  /// ist keine Bearbeitung, die die Gegenstelle sieht, sondern ein lokales
  /// Schwaerzen.
  bool schwaerze(String chatId, String senderId, String id, String ersatz) {
    var ging = false;
    db.transaction((raw) {
      raw.execute(
          'UPDATE messages SET body = ? WHERE chat_id = ? AND sender_id = ? AND id = ?',
          [ersatz, chatId, senderId, id]);
      ging = raw.updatedRows > 0;
    });
    return ging;
  }

  /// Die Verteilerlisten — als JSON in der verschluesselten Datenbank.
  List<Verteiler> verteiler() {
    final roh = db.meta('verteiler');
    if (roh == null || roh.isEmpty) return const [];
    try {
      return (jsonDecode(roh) as List)
          .map((e) => Verteiler.ausJson((e as Map).cast<String, Object?>()))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  void speichereVerteiler(List<Verteiler> liste) {
    db.transaction((raw) => raw.execute(
        'INSERT INTO meta (key, value) VALUES (?,?) '
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        ['verteiler', jsonEncode(liste.map((v) => v.alsJson()).toList())]));
  }

  // ════════════════════════════════════════════════════════════ Entwuerfe

  /// Angefangene Nachrichten — als JSON in der verschluesselten Datenbank, wie
  /// die Verteilerlisten. Bis 22.12.2026 lagen sie nur im Speicher: wen ein
  /// Anruf unterbrach und wem Android die App beendete, dessen Absatz war weg
  /// (Testlauf t04).
  Map<String, Entwurf> entwuerfe() {
    final roh = db.meta('entwuerfe');
    if (roh == null || roh.isEmpty) return {};
    try {
      return {
        for (final MapEntry(key: chat, value: e) in (jsonDecode(roh) as Map).entries)
          if (e case {'t': final String text})
            '$chat': (text: text, antwortAuf: e['a'] is String ? e['a'] as String : null),
      };
    } catch (_) {
      return {};
    }
  }

  void speichereEntwurf(String chatId, Entwurf? e) {
    final alle = entwuerfe();
    if (alle[chatId] == e) return;
    e == null ? alle.remove(chatId) : alle[chatId] = e;
    db.transaction((raw) => _schreibeEntwuerfe(raw, alle));
  }

  static void _schreibeEntwuerfe(CommonDatabase raw, Map<String, Entwurf> alle) =>
      raw.execute(
          'INSERT INTO meta (key, value) VALUES (?,?) '
          'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
          [
            'entwuerfe',
            jsonEncode({
              for (final MapEntry(key: chat, value: e) in alle.entries)
                chat: {'t': e.text, 'a': ?e.antwortAuf},
            })
          ]);

  // ════════════════════════════════════════════════════════════ Blockiert

  /// Die blockierten Adressen (Paket "blockieren", Dezember 2026) — als JSON
  /// in der verschluesselten Datenbank, wie die Verteilerlisten. Keine eigene
  /// Tabelle: es sind wenige Zeilen, und eine Tabelle hiesse eine neue
  /// Schemafassung fuer jede Datenbank auf jedem Geraet.
  ///
  /// EIN KAPUTTER EINTRAG KOSTET NUR SICH SELBST, nicht die ganze Liste. Eine
  /// Sperrliste, die beim ersten unlesbaren Eintrag leer zurueckkaeme, hoebe
  /// still jede Blockierung auf.
  List<BlockierteAdresse> blockierte() {
    final roh = db.meta('blockiert');
    if (roh == null || roh.isEmpty) return const [];
    final Object? liste;
    try {
      liste = jsonDecode(roh);
    } on FormatException {
      return const [];
    }
    if (liste is! List) return const [];
    final aus = <BlockierteAdresse>[];
    for (final e in liste) {
      if (e is! Map) continue;
      try {
        aus.add(BlockierteAdresse.ausJson(e.cast<String, Object?>()));
      } catch (_) {
        // Ein Eintrag, der nicht so aussieht wie einer: auslassen.
      }
    }
    return aus;
  }

  /// Ob von [adresse] alles still verworfen wird.
  bool istBlockiert(String adresse) =>
      blockierte().any((b) => b.adresse == adresse);

  /// Nimmt [b] in die Liste auf. Steht die Adresse schon darin, bleibt der
  /// alte Eintrag — samt Zeitpunkt und Namen von damals.
  void blockiere(BlockierteAdresse b) {
    final alle = blockierte();
    if (alle.any((x) => x.adresse == b.adresse)) return;
    _schreibeBlockierte([...alle, b]);
  }

  /// Nimmt [adresse] aus der Liste. Rueckgabe: ob sie darin stand.
  bool hebeBlockierungAuf(String adresse) {
    final alle = blockierte();
    final rest = [for (final b in alle) if (b.adresse != adresse) b];
    if (rest.length == alle.length) return false;
    _schreibeBlockierte(rest);
    return true;
  }

  void _schreibeBlockierte(List<BlockierteAdresse> liste) {
    db.transaction((raw) => raw.execute(
        'INSERT INTO meta (key, value) VALUES (?,?) '
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        ['blockiert', jsonEncode([for (final b in liste) b.alsJson()])]));
  }

  /// WER AUS EINER GRUPPE SELBST AUSGETRETEN IST — Gruppenkennung → Adressen,
  /// in der Reihenfolge des Austritts. Fuer die Liste "Ausgetreten" im
  /// Gruppenblatt, aus der der Admin jemanden wieder aufnehmen kann.
  ///
  /// NUR OERTLICH, wie die Verteilerlisten: als JSON in der verschluesselten
  /// Datenbank, nie auf der Leitung und nicht in der Sicherung (die Gruppen
  /// selbst reisen dort auch nicht mit). In `meta` und nicht als Spalte an
  /// `gruppen`: das ist eine Anzeige, kein Teil des Gruppenstands, und eine
  /// eigene Schema-Stufe waere fuer eine Liste von Namen zu viel.
  ///
  /// Was nicht taugt, gilt als leer — die Liste ist eine Bequemlichkeit, und
  /// "Mitglieder hinzufuegen" bleibt der Weg, der immer geht.
  Map<String, List<String>> ausgetretene() {
    final roh = db.meta('gruppen_ausgetreten');
    if (roh == null || roh.isEmpty) return {};
    try {
      final j = jsonDecode(roh);
      if (j is! Map) return {};
      return {
        for (final e in j.entries)
          if (e.key is String && e.value is List)
            e.key as String: (e.value as List).whereType<String>().toList(),
      };
    } on FormatException {
      return {};
    }
  }

  /// Schreibt [ausgetretene]. Gruppen ohne Eintrag fallen heraus.
  void speichereAusgetretene(Map<String, List<String>> alle) {
    final rein = {
      for (final e in alle.entries)
        if (e.value.isNotEmpty) e.key: e.value,
    };
    db.transaction((raw) => raw.execute(
        'INSERT INTO meta (key, value) VALUES (?,?) '
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        ['gruppen_ausgetreten', jsonEncode(rein)]));
  }

  /// Merkt sich, dass [chatId] bis zur neuesten Nachricht gelesen ist.
  /// Nur vorwaerts — ein spaeterer Aufruf mit weniger Nachrichten setzt nichts
  /// zurueck.
  void merkeGelesen(String chatId) {
    db.transaction((raw) => raw.execute(
        'INSERT INTO gelesen (chat_id, bis_seq) '
        'SELECT ?, COALESCE(MAX(seq), 0) FROM messages WHERE chat_id = ? '
        'ON CONFLICT(chat_id) DO UPDATE SET bis_seq = MAX(bis_seq, excluded.bis_seq)',
        [chatId, chatId]));
  }

  /// Die Kennungen, die eine Lesebestaetigung nennt: die neueste fremde
  /// Nachricht und dazu alle, die seit dem letzten [merkeGelesen] kamen —
  /// hoechstens [hoechstens], die neueste zuerst.
  ///
  /// Muss deshalb VOR [merkeGelesen] gefragt werden.
  List<String> zuBestaetigen(String chatId, {int hoechstens = 50}) => [
        for (final r in db.raw.select(
            'SELECT id FROM messages WHERE chat_id = ?1 AND is_mine = 0 AND ('
            '  seq > COALESCE((SELECT bis_seq FROM gelesen WHERE chat_id = ?1), 0)'
            '  OR seq = (SELECT MAX(seq) FROM messages '
            '            WHERE chat_id = ?1 AND is_mine = 0)) '
            'ORDER BY seq DESC LIMIT ?2',
            [chatId, hoechstens]))
          r['id'] as String,
      ];

  /// Die Kennungen aller Nachrichten der Gegenseite in [chatId], aelteste
  /// zuerst — fuer die Quittungen, die beim Annehmen nachgeholt werden.
  List<String> fremdeKennungen(String chatId) => [
        for (final r in db.raw.select(
            'SELECT id FROM messages WHERE chat_id = ? AND is_mine = 0 '
            'ORDER BY seq',
            [chatId]))
          r['id'] as String,
      ];

  /// Wie viele fremde Nachrichten je Unterhaltung noch nicht gelesen sind.
  /// Unterhaltungen ohne ungelesene fehlen in der Karte.
  Map<String, int> ungelesenJeChat() => {
        for (final r in db.raw.select(
            'SELECT m.chat_id AS c, COUNT(*) AS n FROM messages m '
            'LEFT JOIN gelesen g ON g.chat_id = m.chat_id '
            'WHERE m.is_mine = 0 AND m.widerrufen = 0 AND m.seq > COALESCE(g.bis_seq, 0) '
            "AND ${_sichtbar('m.')} "
            'GROUP BY m.chat_id'))
          r['c'] as String: r['n'] as int,
      };

  /// "Als ungelesen markieren": die neueste fremde Nachricht zaehlt wieder.
  ///
  /// DERSELBE ZAEHLER WIE SONST, nur zurueckgestellt — kein eigenes Zeichen,
  /// das eine zweite Wahrheit neben [ungelesenJeChat] waere. Das naechste
  /// Oeffnen ([merkeGelesen]) raeumt ihn weg. Rueckgabe: false, wenn es keine
  /// fremde Nachricht gibt; dann bleibt alles, wie es ist.
  bool merkeUngelesen(String chatId) {
    var ging = false;
    db.transaction((raw) {
      final r = raw.select(
          'SELECT MAX(seq) s FROM messages '
          'WHERE chat_id = ? AND is_mine = 0 AND widerrufen = 0',
          [chatId]);
      final seq = r.first['s'] as int?;
      if (seq == null) return;
      // MIN, UND KEINE NEUE ZEILE: sind schon mehr ungelesen, bleibt die
      // groessere Zahl stehen — und wo noch nie gelesen wurde (keine Zeile),
      // zaehlt ohnehin alles.
      raw.execute(
          'UPDATE gelesen SET bis_seq = MIN(bis_seq, ?) WHERE chat_id = ?',
          [seq - 1, chatId]);
      ging = true;
    });
    return ging;
  }

  /// Je Unterhaltung die neueste Nachricht und wann dort zuletzt etwas war —
  /// fuer die Zeilen und die Reihenfolge der Chatliste ([ordneChats]).
  ///
  /// EINE ABFRAGE FUER ALLE. Bis Dezember 2026 fragte der Start je Chat
  /// einzeln; bei 300 Chats waren das 300 Abfragen, und so etwas laesst sich
  /// nicht nach jeder neuen Nachricht wiederholen. Die Unterabfrage springt
  /// ueber den Index (chat_id, seq) direkt ans Ende jedes Chats, die Laenge
  /// des Verlaufs spielt keine Rolle.
  ///
  /// GEPLANTE NACHRICHTEN ZAEHLEN ERST, WENN SIE DRAN SIND: ihre Zeit liegt in
  /// der Zukunft, und der Chat stuende bis dahin ganz oben.
  Map<String, ChatVorschau> vorschauen() => {
        for (final r in db.raw.select(
            'SELECT c.chat AS v_chat, c.seit AS v_seit, '
            '  COALESCE(m.received_at, m.sent_at) AS v_aktiv, m.* '
            'FROM (SELECT address AS chat, added_at AS seit FROM contacts '
            '      UNION ALL SELECT id, angelegt FROM gruppen) c '
            'LEFT JOIN messages m ON m.seq = ('
            '  SELECT n.seq FROM messages n WHERE n.chat_id = c.chat '
            '    AND (n.faellig IS NULL OR n.faellig <= ?) '
            "    AND ${_sichtbar('n.')} "
            '  ORDER BY n.seq DESC LIMIT 1)',
            [DateTime.now().toUtc().millisecondsSinceEpoch]))
          r['v_chat'] as String: ChatVorschau(
              nachricht: r['id'] == null ? null : _zuNachricht(r),
              aktiv: DateTime.fromMillisecondsSinceEpoch(
                  (r['v_aktiv'] ?? r['v_seit']) as int,
                  isUtc: true)),
      };

  /// Setzt oder nimmt den Stern einer Nachricht. false = keine solche.
  bool setzeStern(String chatId, String messageId, bool an) {
    var ging = false;
    db.transaction((raw) {
      raw.execute(
          'UPDATE messages SET stern = ? WHERE chat_id = ? AND id = ? AND widerrufen = 0',
          [an ? DateTime.now().toUtc().millisecondsSinceEpoch : null, chatId, messageId]);
      ging = raw.updatedRows > 0;
    });
    return ging;
  }

  /// Alle markierten Nachrichten ueber alle Unterhaltungen, zuletzt markierte
  /// zuerst. Eine zurueckgenommene faellt heraus, auch wenn sie markiert war.
  List<Message> sterne({int limit = 200}) => db.raw
      .select(
          'SELECT * FROM messages WHERE stern IS NOT NULL AND widerrufen = 0 '
          'AND ${_sichtbar()} '
          'ORDER BY stern DESC LIMIT ?',
          [limit])
      .map(_zuNachricht)
      .toList();

  /// "Fuer mich loeschen": nur auf diesem Geraet, ohne Frist, fuer jede
  /// Nachricht — auch fremde. Die Gegenstelle erfaehrt nichts.
  Aufgeraeumt loescheNachricht(String chatId, String senderId, String id) {
    var dateien = <String>[];
    var weg = 0;
    db.transaction((raw) {
      dateien = _anhangDateien(
          raw,
          'SELECT pfad FROM anhaenge '
          'WHERE chat_id = ? AND sender_id = ? AND message_id = ?',
          [chatId, senderId, id]);
      raw.execute(
          'DELETE FROM anhaenge '
          'WHERE chat_id = ? AND sender_id = ? AND message_id = ?',
          [chatId, senderId, id]);
      raw.execute(
          'DELETE FROM messages WHERE chat_id = ? AND sender_id = ? AND id = ?',
          [chatId, senderId, id]);
      weg = raw.updatedRows;
      if (weg > 0) _raeumeReaktionenAuf(raw);
    });
    return Aufgeraeumt(weg, dateien);
  }

  /// Textnachrichten, die [nadel] enthalten — neueste zuerst.
  ///
  /// `instr(lower(..))` statt LIKE: LIKE deutet `%` und `_` in der Eingabe
  /// als Platzhalter, und wer nach "50%" sucht, bekaeme alles mit einer 50
  /// darin. Die Datenbank ist verschluesselt, ein Volltextindex laege
  /// ebenso verschluesselt darin — aber fuer ein Telefon voller Chats reicht
  /// das Durchgehen, und es gibt keine zweite Kopie der Texte.
  ///
  /// `lower()` von SQLite kennt nur ASCII. Deshalb wird in Dart verglichen:
  /// "Übung" soll auch "übung" und "uebung" finden ([Suchwort]).
  ///
  /// ERST NUR DIE TEXTE, DANN DIE TREFFER GANZ. Die Suche laeuft bei jedem
  /// getippten Buchstaben ueber alle Nachrichten; mit allen Spalten jeder
  /// Zeile stockte das Tippen auf einem Telefon mit langem Verlauf.
  List<Message> suche(String nadel, {String? chatId, int limit = 100}) {
    final wort = Suchwort(nadel);
    if (wort.leer) return const [];
    final gefunden = <int>[];
    final abfrage = db.raw.prepare(
        'SELECT seq, body FROM messages WHERE kind = ? AND widerrufen = 0 '
        'AND ${_sichtbar()} '
        '${chatId == null ? '' : 'AND chat_id = ? '}'
        'ORDER BY sent_at DESC, seq DESC');
    try {
      final zeilen = abfrage.selectCursor([MessageKind.text.index, ?chatId]);
      while (gefunden.length < limit && zeilen.moveNext()) {
        final r = zeilen.current;
        if (wort.stecktIn(r['body'] as String)) gefunden.add(r['seq'] as int);
      }
    } finally {
      abfrage.close();
    }
    if (gefunden.isEmpty) return const [];
    return db.raw
        .select(
            'SELECT * FROM messages '
            'WHERE seq IN (${List.filled(gefunden.length, '?').join(',')}) '
            'ORDER BY sent_at DESC, seq DESC',
            gefunden)
        .map(_zuNachricht)
        .toList();
  }

  /// Wie [loescheNachricht], aber fuer JEDEN Absender dieser Kennung in
  /// der Unterhaltung — im Einzelchat ich oder die Gegenstelle, in einer
  /// Gruppe irgendein Mitglied. Nur oertlich, also harmlos, wenn eine
  /// Gegenstelle ihre Kennung absichtlich gleich gewaehlt hat.
  Aufgeraeumt loescheNachrichtJeder(String chatId, String id) =>
      db.transaction((raw) => _loescheJeder(raw, chatId, id));

  static Aufgeraeumt _loescheJeder(CommonDatabase raw, String chatId, String id) {
    final dateien = _anhangDateien(raw,
        'SELECT pfad FROM anhaenge WHERE chat_id = ? AND message_id = ?',
        [chatId, id]);
    raw.execute('DELETE FROM anhaenge WHERE chat_id = ? AND message_id = ?',
        [chatId, id]);
    raw.execute('DELETE FROM messages WHERE chat_id = ? AND id = ?',
        [chatId, id]);
    final weg = raw.updatedRows;
    if (weg > 0) _raeumeReaktionenAuf(raw);
    return Aufgeraeumt(weg, dateien);
  }

  /// Wie [loescheNachrichtJeder], gibt aber alles heraus, was dazugehoerte —
  /// fuer "Rueckgaengig" ([legeZurueck]). Die Dateien loescht der Aufrufer
  /// erst, wenn die Frist dafuer um ist; bis dahin stehen sie in
  /// [nochZuLoeschen].
  Herausgenommen nimmHeraus(String chatId, String id) {
    final wo = [chatId, id];
    // Vor dem Loeschen gelesen, in der Reihenfolge des Zuruecklegens.
    final zeilen = <String, List<Map<String, Object?>>>{
      for (final (tabelle, spalte) in const [
        ('messages', 'id'),
        ('anhaenge', 'message_id'),
        ('reaktionen', 'message_id'),
        ('stimmen', 'umfrage_id'),
        // Wer sie in einer Gruppe bekommen soll und wer sie schon hat.
        ('gruppen_quittung', 'message_id'),
      ])
        tabelle: [
          for (final r in db.raw
              .select('SELECT * FROM $tabelle WHERE chat_id = ? AND $spalte = ?', wo))
            Map.of(r),
        ],
    };
    return db.transaction((raw) {
      final dateien = _loescheJeder(raw, chatId, id).dateien;
      if (dateien.isNotEmpty) {
        _merkeZuLoeschen(raw, {..._vorgemerkt(), ...dateien});
      }
      return Herausgenommen(chatId, id, zeilen, dateien);
    });
  }

  static const _zuLoeschen = 'dateien_zu_loeschen';

  Set<String> _vorgemerkt() {
    try {
      return {...(jsonDecode(db.meta(_zuLoeschen) ?? '[]') as List).cast<String>()};
    } catch (_) {
      return {};
    }
  }

  /// Alle Pfade, an denen noch ein Anhang haengt.
  List<String> anhangPfade() => [
        for (final r in db.raw
            .select('SELECT pfad FROM anhaenge WHERE pfad IS NOT NULL'))
          r['pfad'] as String
      ];

  static void _merkeZuLoeschen(CommonDatabase raw, Set<String> pfade) => pfade.isEmpty
      ? raw.execute('DELETE FROM meta WHERE key = ?', [_zuLoeschen])
      : raw.execute(
          'INSERT INTO meta (key, value) VALUES (?,?) '
          'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
          [_zuLoeschen, jsonEncode(pfade.toList())]);

  /// Dateien, deren Nachricht weg ist, die aber noch auf "Rueckgaengig"
  /// warteten. IN DER DATENBANK GEMERKT: wischt jemand die App in diesen
  /// Sekunden weg, wuesste sonst niemand mehr von ihnen, und das geloeschte
  /// Foto laege fuer immer im Speicher.
  ///
  /// Ohne die, an denen doch wieder eine Nachricht haengt.
  List<String> nochZuLoeschen() => [
        for (final p in _vorgemerkt())
          if (db.raw.select('SELECT 1 FROM anhaenge WHERE pfad = ? LIMIT 1', [p]).isEmpty) p,
      ];

  /// [pfade] sind geloescht.
  void sindGeloescht(Iterable<String> pfade) {
    final vorher = _vorgemerkt();
    if (vorher.isEmpty) return;
    db.transaction((raw) => _merkeZuLoeschen(raw, vorher.difference(pfade.toSet())));
  }

  /// Legt zurueck, was [nimmHeraus] nahm: dieselben Zeilen an dieselbe Stelle.
  void legeZurueck(Herausgenommen h) => db.transaction((raw) {
        if (h.dateien.isNotEmpty) {
          _merkeZuLoeschen(raw, _vorgemerkt().difference(h.dateien.toSet()));
        }
        for (final MapEntry(key: tabelle, value: zeilen) in h.zeilen.entries) {
          for (final z in zeilen) {
            // OR IGNORE: kam sie inzwischen ueber einen zweiten Weg noch
            // einmal an, gilt die.
            raw.execute(
                'INSERT OR IGNORE INTO $tabelle (${z.keys.join(', ')}) '
                'VALUES (${List.filled(z.length, '?').join(', ')})',
                z.values.toList());
          }
        }
      });

  /// "Chat leeren": alles, was in [chatId] steht, auch Geplantes und nicht
  /// Gesendetes. Der Kontakt, die Gruppe, die Sitzung und der Ausgang (etwa
  /// eine Reaktion, die noch hinaus soll) bleiben.
  ///
  /// Rueckgabe: die lokalen Dateien — siehe [loescheAbgelaufene].
  Aufgeraeumt leereChat(String chatId) {
    var dateien = <String>[];
    var weg = 0;
    db.transaction((raw) {
      dateien = _anhangDateien(
          raw, 'SELECT pfad FROM anhaenge WHERE chat_id = ?', [chatId]);
      for (final tabelle in const [
        'anhaenge', 'reaktionen', 'stimmen', 'gruppen_quittung'
      ]) {
        raw.execute('DELETE FROM $tabelle WHERE chat_id = ?', [chatId]);
      }
      raw.execute('DELETE FROM messages WHERE chat_id = ?', [chatId]);
      weg = raw.updatedRows;
      raw.execute('DELETE FROM meta WHERE key = ?', ['$_hinweisPraefix$chatId']);
    });
    return Aufgeraeumt(weg, dateien);
  }

  // ════════════════════════════════════════════════════════════ Reaktionen

  /// Setzt oder entfernt ([zeichen] leer) die Reaktion von [von].
  ///
  /// NUR AUF EINE NACHRICHT, DIE ES HIER GIBT. Sonst liesse sich die Tabelle
  /// mit Reaktionen auf erfundene Kennungen fuellen, die nie jemand sieht und
  /// nie jemand aufraeumt. Kommt die Reaktion vor der Nachricht an (zwei
  /// Wege), geht sie verloren — der Preis dafuer, keine Waisen zu sammeln.
  ///
  /// Neuere schlagen aeltere, nie umgekehrt ([am], Uhr des Reagierenden).
  bool setzeReaktion(String chatId, String messageId, String von,
      String zeichen, DateTime am,
      {BitdmSignalStore? store}) {
    var ging = false;
    final t = am.toUtc().millisecondsSinceEpoch;
    db.transaction((raw) {
      final gibt = raw.select(
          'SELECT 1 FROM messages WHERE chat_id = ? AND id = ? '
          'AND widerrufen = 0 LIMIT 1',
          [chatId, messageId]).isNotEmpty;
      final alt = raw.select(
          'SELECT at FROM reaktionen WHERE chat_id=? AND message_id=? AND von=?',
          [chatId, messageId, von]);
      final neuer = alt.isEmpty || (alt.first['at'] as int) < t;
      if (gibt && neuer) {
        if (zeichen.isEmpty) {
          raw.execute(
              'DELETE FROM reaktionen WHERE chat_id=? AND message_id=? AND von=?',
              [chatId, messageId, von]);
        } else {
          raw.execute(
              'INSERT INTO reaktionen (chat_id, message_id, von, zeichen, at) '
              'VALUES (?,?,?,?,?) '
              'ON CONFLICT(chat_id, message_id, von) DO UPDATE SET '
              '  zeichen = excluded.zeichen, at = excluded.at',
              [chatId, messageId, von, zeichen, t]);
        }
        ging = true;
      }
      if (store != null) SignalStoreRepository.schreibeDelta(raw, store);
    });
    store?.markClean();
    return ging;
  }

  /// Alle Reaktionen einer Unterhaltung: Nachrichtenkennung → wer → Zeichen.
  ///
  /// In EINER Abfrage, aus demselben Grund wie [anhaenge].
  Map<String, Reaktionen> reaktionen(String chatId) {
    final aus = <String, Reaktionen>{};
    for (final r in db.raw.select(
        'SELECT message_id, von, zeichen FROM reaktionen WHERE chat_id = ? '
        'ORDER BY at',
        [chatId])) {
      aus.putIfAbsent(r['message_id'] as String, () => {})[r['von'] as String] =
          r['zeichen'] as String;
    }
    return aus;
  }

  static void _raeumeReaktionenAuf(CommonDatabase raw) {
    raw.execute(
        'DELETE FROM reaktionen WHERE NOT EXISTS ('
        '  SELECT 1 FROM messages m '
        '  WHERE m.chat_id = reaktionen.chat_id AND m.id = reaktionen.message_id)');
    raw.execute(
        'DELETE FROM stimmen WHERE NOT EXISTS ('
        '  SELECT 1 FROM messages m '
        '  WHERE m.chat_id = stimmen.chat_id AND m.id = stimmen.umfrage_id)');
    // SEIT 22.12.2026 STEHT HIER JE NACHRICHT EINE ZEILE FUER JEDES MITGLIED
    // (gruppen_ablage.dart). NOT IN statt der Einzelabfrage oben: die liefe je
    // Zeile ueber die ganze Gruppe, das hier baut die Liste einmal.
    raw.execute(
        'DELETE FROM gruppen_quittung WHERE (chat_id, message_id) NOT IN ('
        '  SELECT chat_id, id FROM messages '
        '  WHERE chat_id IN (SELECT DISTINCT chat_id FROM gruppen_quittung))');
  }

  // ═══════════════════════════════════════════════════════════════ Umfragen

  /// Setzt oder zieht ([auswahl] leer) die Stimme von [von] zurueck.
  ///
  /// GEPRUEFT GEGEN DIE UMFRAGE IM EIGENEN VERLAUF: gibt es sie, sind die
  /// Stellen gueltig, ist bei Einzelwahl hoechstens eine gewaehlt. Eine
  /// Stimme fuer Antwort 7 einer Umfrage mit drei Antworten waere sonst ein
  /// Balken, der ins Nichts zeigt. Neuere schlagen aeltere.
  bool setzeStimme(String chatId, String umfrageId, String von,
      List<int> auswahl, DateTime am,
      {BitdmSignalStore? store}) {
    var ging = false;
    final t = am.toUtc().millisecondsSinceEpoch;
    db.transaction((raw) {
      final zeile = raw.select(
          'SELECT body FROM messages WHERE chat_id = ? AND id = ? AND kind = ? '
          'AND widerrufen = 0 LIMIT 1',
          [chatId, umfrageId, MessageKind.umfrage.index]);
      final umfrage =
          zeile.isEmpty ? null : Umfrage.lies(zeile.first['body'] as String);
      final alt = raw.select(
          'SELECT at FROM stimmen WHERE chat_id=? AND umfrage_id=? AND von=?',
          [chatId, umfrageId, von]);
      final neuer = alt.isEmpty || (alt.first['at'] as int) < t;
      // Nach dem Ende abgegeben zaehlt nicht; davor abgegeben und erst danach
      // angekommen zaehlt.
      final ende = umfrage?.beendetAm?.millisecondsSinceEpoch;
      final offen = ende == null || t <= ende;
      if (umfrage != null && umfrage.gueltig(auswahl) && neuer && offen) {
        if (auswahl.isEmpty) {
          raw.execute(
              'DELETE FROM stimmen WHERE chat_id=? AND umfrage_id=? AND von=?',
              [chatId, umfrageId, von]);
        } else {
          raw.execute(
              'INSERT INTO stimmen (chat_id, umfrage_id, von, auswahl, at) '
              'VALUES (?,?,?,?,?) '
              'ON CONFLICT(chat_id, umfrage_id, von) DO UPDATE SET '
              '  auswahl = excluded.auswahl, at = excluded.at',
              [chatId, umfrageId, von, jsonEncode(auswahl), t]);
        }
        ging = true;
      }
      if (store != null) SignalStoreRepository.schreibeDelta(raw, store);
    });
    store?.markClean();
    return ging;
  }

  /// Beendet eine Umfrage, wenn [von] sie gestellt hat: ab [am] zaehlt keine
  /// Stimme mehr. Es steht im Text der Umfrage selbst — so braucht es keine
  /// neue Spalte, und es reist mit, wenn ein neues Geraet den Verlauf bekommt.
  bool beendeUmfrage(String chatId, String umfrageId, String von, DateTime am) {
    var ging = false;
    db.transaction((raw) {
      final zeile = raw.select(
          'SELECT body FROM messages WHERE chat_id = ? AND id = ? '
          'AND sender_id = ? AND kind = ? AND widerrufen = 0',
          [chatId, umfrageId, von, MessageKind.umfrage.index]);
      final u =
          zeile.isEmpty ? null : Umfrage.lies(zeile.first['body'] as String);
      if (u == null || u.beendetAm != null) return;
      raw.execute(
          'UPDATE messages SET body = ? '
          'WHERE chat_id = ? AND id = ? AND sender_id = ?',
          [u.beendet(am).alsText(), chatId, umfrageId, von]);
      raw.execute(
          'DELETE FROM stimmen WHERE chat_id = ? AND umfrage_id = ? AND at > ?',
          [chatId, umfrageId, am.toUtc().millisecondsSinceEpoch]);
      ging = true;
    });
    return ging;
  }

  /// Zu welchem Zeitpunkt eine Umfrage endet, die [jetzt] beendet wird: nie vor
  /// einer Stimme, die hier schon steht. Geht die Uhr eines anderen etwas vor,
  /// fiele seine Stimme sonst beim Beenden weg, obwohl sie laengst zu sehen war.
  ///
  /// HOECHSTENS EINE VIERTELSTUNDE: wer seine Uhr weit vorstellt, soll das Ende
  /// nicht hinausschieben koennen — bis dahin zaehlten ja neue Stimmen.
  DateTime umfrageEnde(String chatId, String umfrageId, DateTime jetzt) {
    final spaeteste = db.raw.select(
        'SELECT MAX(at) v FROM stimmen WHERE chat_id = ? AND umfrage_id = ? AND at <= ?',
        [
          chatId,
          umfrageId,
          jetzt.add(const Duration(minutes: 15)).toUtc().millisecondsSinceEpoch,
        ]).first['v'] as int?;
    if (spaeteste == null) return jetzt;
    final um = DateTime.fromMillisecondsSinceEpoch(spaeteste, isUtc: true);
    return um.isAfter(jetzt) ? um : jetzt;
  }

  /// Umfrage → wer → Auswahl, fuer eine ganze Unterhaltung.
  Map<String, Stimmen> stimmen(String chatId) {
    final aus = <String, Stimmen>{};
    for (final r in db.raw.select(
        'SELECT umfrage_id, von, auswahl FROM stimmen WHERE chat_id = ?',
        [chatId])) {
      aus.putIfAbsent(r['umfrage_id'] as String, () => {})[r['von'] as String] =
          (jsonDecode(r['auswahl'] as String) as List).cast<int>();
    }
    return aus;
  }

  // ═══════════════════════════════════════════════════════════════ Ausgang

  /// Legt eine Steuernachricht in den Ausgang, BEVOR sie verschickt wird.
  ///
  /// Dieselbe Reihenfolge wie bei [speichereEigene]: erst speichern, dann
  /// senden. Rueckgabe ist die Kennung zum Austragen.
  int legeInAusgang(String chatId, Uint8List nutzlast) {
    db.raw.execute(
        'INSERT INTO ausgang (chat_id, nutzlast, angelegt) VALUES (?,?,?)',
        [chatId, nutzlast, DateTime.now().toUtc().millisecondsSinceEpoch]);
    return db.raw.lastInsertRowId;
  }

  /// Was im Ausgang liegt, aelteste zuerst.
  List<({int seq, String chatId, Uint8List nutzlast, DateTime angelegt})>
      ausgang() => [
        for (final r in db.raw.select(
            'SELECT seq, chat_id, nutzlast, angelegt FROM ausgang ORDER BY seq'))
          (
            seq: r['seq'] as int,
            chatId: r['chat_id'] as String,
            nutzlast: Uint8List.fromList(r['nutzlast'] as List<int>),
            angelegt: DateTime.fromMillisecondsSinceEpoch(r['angelegt'] as int,
                isUtc: true),
          ),
      ];

  void trageAusDemAusgang(int seq) =>
      db.raw.execute('DELETE FROM ausgang WHERE seq = ?', [seq]);

  // ═══════════════════════════════════════════════════════════ Nachzuegler

  /// Merkt sich, welche einzelnen GERAETE eine eigene Nachricht noch nicht
  /// haben, obwohl sie als gesendet gilt (siehe [Nachzuegler]).
  ///
  /// OHNE DEN INHALT, nur mit der Kennung: verfaellt die Nachricht oder
  /// loescht der Nutzer sie, bleibt nirgends eine Kopie liegen. In `meta`
  /// statt in einer eigenen Tabelle, weil es dafuer keine neue Schemastufe
  /// braucht und eine aeltere Fassung die Zeilen einfach nicht ansieht.
  void merkeNachzuegler(Nachzuegler n) => db.transaction((raw) => raw.execute(
      'INSERT INTO meta (key, value) VALUES (?,?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      [n._schluessel, jsonEncode(n._alsJson())]));

  void vergissNachzuegler(Nachzuegler n) => db.transaction((raw) =>
      raw.execute('DELETE FROM meta WHERE key = ?', [n._schluessel]));

  /// Alle, aelteste zuerst.
  List<Nachzuegler> nachzuegler() {
    final aus = <Nachzuegler>[
      for (final r in db.raw.select(
          'SELECT value FROM meta WHERE key >= ? AND key < ?',
          [Nachzuegler._vorsatz, '${Nachzuegler._vorsatz}~']))
        ?Nachzuegler._lies(r['value'] as String),
    ];
    return aus..sort((a, b) => a.seit.compareTo(b.seit));
  }

  // ═══════════════════════════════════════════════════════════════ Gruppen

  Gruppe? gruppe(String id) {
    final r = db.raw.select('SELECT * FROM gruppen WHERE id = ?', [id]);
    return r.isEmpty ? null : _zuGruppe(r.first);
  }

  List<Gruppe> alleGruppen() => db.raw
      .select('SELECT * FROM gruppen ORDER BY angelegt')
      .map(_zuGruppe)
      .toList();

  void speichereGruppe(Gruppe g, {BitdmSignalStore? store}) {
    db.transaction((raw) {
      raw.execute(
          'INSERT INTO gruppen (id, name, admin, mitglieder, version, aktiv, '
          ' angeheftet, archiviert, stumm, frist, angelegt, verlassen, '
          ' aufgenommen) '
          'VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?) '
          // `admin` MIT: er aendert sich, wenn der alte austritt
          // (Gruppe.nachfolger). Fehlte er hier, rueckte der Nachfolger nur im
          // Speicher nach und nach dem naechsten Lesen wieder heraus.
          'ON CONFLICT(id) DO UPDATE SET name = excluded.name, '
          ' admin = excluded.admin, '
          ' mitglieder = excluded.mitglieder, version = excluded.version, '
          ' aktiv = excluded.aktiv, angeheftet = excluded.angeheftet, '
          ' archiviert = excluded.archiviert, stumm = excluded.stumm, '
          ' frist = excluded.frist, verlassen = excluded.verlassen, '
          ' aufgenommen = excluded.aufgenommen',
          [
            g.id, g.name, g.admin, jsonEncode(g.mitglieder), g.version,
            g.aktiv ? 1 : 0, g.angeheftet ? 1 : 0, g.archiviert ? 1 : 0,
            g.stumm ? 1 : 0, g.fristSekunden,
            DateTime.now().toUtc().millisecondsSinceEpoch,
            g.verlassen ? 1 : 0,
            g.aufgenommen.isEmpty ? null : jsonEncode(g.aufgenommen),
          ]);
      if (store != null) SignalStoreRepository.schreibeDelta(raw, store);
    });
    store?.markClean();
  }

  static Gruppe _zuGruppe(Row r) => Gruppe(
        id: r['id'] as String,
        name: r['name'] as String,
        admin: r['admin'] as String,
        mitglieder:
            (jsonDecode(r['mitglieder'] as String) as List).cast<String>(),
        version: r['version'] as int,
        aktiv: (r['aktiv'] as int) != 0,
        angeheftet: (r['angeheftet'] as int) != 0,
        archiviert: (r['archiviert'] as int) != 0,
        stumm: (r['stumm'] as int) != 0,
        fristSekunden: r['frist'] as int?,
        verlassen: ((r['verlassen'] as int?) ?? 0) != 0,
        aufgenommen: _aufgenommenAus(r['aufgenommen'] as String?),
      );

  /// Liest `gruppen.aufgenommen`. Was nicht taugt, gilt als leer — wie bei
  /// einer Zeile vor Stufe 17, also das bisherige Verhalten.
  static Map<String, int> _aufgenommenAus(String? roh) {
    if (roh == null) return const {};
    try {
      final j = jsonDecode(roh);
      if (j is! Map) return const {};
      return {
        for (final e in j.entries)
          if (e.key is String && e.value is int) e.key as String: e.value as int,
      };
    } on FormatException {
      return const {};
    }
  }

  // ═══════════════════════════════════════════════════ Gruppen: Hinweise

  static const _hinweisPraefix = 'gruppen_hinweise:';

  /// Die grauen Zeilen einer Gruppe (lib/core/gruppen_hinweise.dart),
  /// aelteste zuerst.
  ///
  /// IN `meta`, NICHT IN EINER EIGENEN TABELLE — wie die Verteilerlisten. Ein
  /// paar Dutzend Zeilen je Gruppe sind kein Grund fuer eine Schema-Stufe.
  /// Und nicht in der Sicherung: die kennt keine Gruppen (siehe
  /// [sicherungsInhalt]).
  List<GruppenHinweis> gruppenHinweise(String gruppeId) =>
      GruppenHinweis.listeAus(db.meta('$_hinweisPraefix$gruppeId'));

  void speichereGruppenHinweise(String gruppeId, List<GruppenHinweis> liste) {
    db.transaction((raw) => raw.execute(
        'INSERT INTO meta (key, value) VALUES (?,?) '
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        ['$_hinweisPraefix$gruppeId', GruppenHinweis.alsText(liste)]));
  }

  /// Die Kennung der Nachricht, die in [chatId] zuletzt eingetroffen ist
  /// (lokale Reihenfolge, wie [verlauf]) — oder null, wenn es keine gibt.
  String? letzteKennung(String chatId) {
    final r = db.raw.select(
        'SELECT id FROM messages WHERE chat_id = ? ORDER BY seq DESC LIMIT 1',
        [chatId]);
    return r.isEmpty ? null : r.first['id'] as String;
  }

  // ══════════════════════════════════════════════════════════ Sicherung

  /// Die Spalten, die in eine Sicherung gehen — ausdruecklich aufgezaehlt
  /// statt `SELECT *`: eine kuenftige Spalte mit etwas Ortsgebundenem (ein
  /// Pfad, ein Relay-Vermerk) soll nicht unbemerkt in fremde Dateien wandern.
  static const _kontaktSpalten = [
    'address', 'added_at', 'state', 'verified', 'zeigt_anwesenheit',
    'angeheftet', 'archiviert', 'stumm', 'frist',
  ];

  /// Der Spitzname geht MIT in die Sicherung, aber nicht ueber
  /// [_kontaktSpalten] hinein: beim Einspielen wird er erst geglaettet
  /// (Spitzname.bereinigt) und fuellt nur eine leere Stelle — siehe
  /// [spieleSicherungEin]. Eine aeltere App spielt nur die Spalten ein, die
  /// sie kennt, und uebergeht ihn.
  static const _spitznameSpalte = 'display_name';

  static const _nachrichtSpalten = [
    'id', 'chat_id', 'sender_id', 'body', 'kind', 'is_mine', 'sent_at',
    'status', 'expires_at', 'ueber_naehe', 'antwort_auf', 'bearbeitet_zahl',
    'bearbeitet_at', 'widerrufen', 'angeheftet', 'weitergeleitet',
  ];
  // Die ganze Zeile einer Gruppe: es gibt darin nichts Ortsgebundenes. Kein
  // Schluessel — eine Gruppe hat keinen eigenen, sie geht ueber die Sitzungen
  // mit jedem Mitglied, und die entstehen frisch (siehe sicherung.dart).
  static const _gruppenSpalten = [
    'id', 'name', 'admin', 'mitglieder', 'version', 'aktiv', 'angeheftet',
    'archiviert', 'stumm', 'frist', 'angelegt', 'verlassen', 'aufgenommen',
  ];

  /// Alles, was in eine Sicherung gehoert — siehe sicherung.dart, was nicht.
  Map<String, Object?> sicherungsInhalt() {
    List<Map<String, Object?>> zeilen(String sql, [List<Object?> w = const []]) =>
        [for (final r in db.raw.select(sql, w)) Map<String, Object?>.from(r)];
    return {
      'v': Sicherung.fassung,
      'stand': Sicherung.stand,
      // Wann sie entstand: danach richtet sich beim Einspielen, was davor und
      // was danach kam (sicherung_reihenfolge.dart). Eine aeltere App
      // uebergeht das Feld, und ohne es gilt "jetzt".
      'erstellt': DateTime.now().toUtc().millisecondsSinceEpoch,
      // Samt Spitznamen (Paket spitznamen): sie leben nur auf diesem Geraet,
      // und ohne sie stuende nach einem Umzug ueberall wieder die Kurz-ID.
      'kontakte': zeilen('SELECT ${_kontaktSpalten.join(',')}, '
          '$_spitznameSpalte FROM contacts'),
      // Sonst fragte ein neues Geraet jeden noch einmal an, der schon
      // abgelehnt hat ([ruhendeAnfragen]). Aeltere Apps uebergehen es.
      'anfragen_ruhen': ruhendeAnfragen().toList(),
      // DIE GRUPPEN, seit Stand 2 (Dezember 2026). Vorher kamen ihre
      // Nachrichten mit, die Gruppe selbst nicht: nach einem Umzug lagen die
      // Nachrichten in einer Unterhaltung, die es nirgends zu oeffnen gab.
      // AUCH VERLASSENE: ihr Verlauf bleibt lesbar, und `verlassen` haelt sie
      // draussen, wenn ein Admin, der den Austritt noch nicht kennt, einen
      // neuen Stand verkuendet (Gruppe.verlassen).
      'gruppen': zeilen(
          'SELECT ${_gruppenSpalten.join(',')} FROM gruppen ORDER BY angelegt'),
      // NUR WAS BLEIBEN SOLL. Bis 25.09.2026 standen hier auch verschwindende
      // Nachrichten, solange sie noch nicht abgelaufen waren — und in der
      // Sicherungsdatei lebten sie dann weiter, lange nachdem sie auf beiden
      // Telefonen verschwunden waren. Wer "loescht sich nach einer Stunde"
      // einstellt, meint auch: nicht in einer Datei auf dem Rechner.
      'nachrichten': [
        for (final z in zeilen(
            'SELECT ${_nachrichtSpalten.join(',')} FROM messages '
            'WHERE expires_at IS NULL ORDER BY seq'))
          _zahlungAlsText(z),
      ],
      // Reaktionen und Stimmen nur an Nachrichten, die mitkommen — sonst
      // verriete die Sicherung, dass es die verschwundene gab.
      'reaktionen': zeilen('SELECT * FROM reaktionen r WHERE EXISTS ('
          '  SELECT 1 FROM messages m WHERE m.chat_id = r.chat_id '
          '  AND m.id = r.message_id AND m.expires_at IS NULL)'),
      'stimmen': zeilen('SELECT * FROM stimmen s WHERE EXISTS ('
          '  SELECT 1 FROM messages m WHERE m.chat_id = s.chat_id '
          '  AND m.id = s.umfrage_id AND m.expires_at IS NULL)'),
      // Die Anleitung ja, der Ort auf diesem Telefon nein. EINMAL-ANSICHTEN
      // NICHT: sie liessen sich sonst aus der Sicherung ein zweites Mal holen.
      // Und nicht die Anleitungen verschwindender Nachrichten (siehe oben).
      'anhaenge': zeilen(
          'SELECT a.chat_id, a.sender_id, a.message_id, a.name, a.groesse, '
          '  a.rezept '
          'FROM anhaenge a JOIN messages m ON m.chat_id = a.chat_id '
          '  AND m.sender_id = a.sender_id AND m.id = a.message_id '
          'WHERE a.einmal = 0 AND m.expires_at IS NULL'),
    };
  }

  /// EINE ZAHLUNGSANFRAGE GEHT ALS TEXT IN DIE SICHERUNG, die Daten daneben
  /// unter `zahlung`. Eine aeltere App spielt nur die Spalten ein, die sie
  /// kennt ([_nachrichtSpalten] dort) — und bekaeme sonst eine Art 3, mit
  /// der `MessageKind.values[...]` beim Oeffnen der Unterhaltung scheitert.
  /// So sieht sie die lesbare Fassung; diese App macht beim Einspielen
  /// wieder eine Karte daraus ([spieleSicherungEin]).
  static Map<String, Object?> _zahlungAlsText(Map<String, Object?> z) {
    if (z['kind'] == MessageKind.zahlungsbeleg.index) {
      final b = Zahlungsbeleg.lies(z['body'] as String?);
      return {
        ...z,
        'kind': MessageKind.text.index,
        'body': b?.alsKlartext() ?? z['body'],
        'zahlungsbeleg': ?b?.alsJson(),
      };
    }
    if (z['kind'] != MessageKind.zahlung.index) return z;
    final anfrage = Zahlungsanfrage.lies(z['body'] as String?);
    return {
      ...z,
      'kind': MessageKind.text.index,
      'body': anfrage?.alsKlartext() ?? z['body'],
      'zahlung': ?anfrage?.alsJson(),
    };
  }

  /// Die geholten Anhaenge fuer eine Sicherung mit Dateien — ohne
  /// Einmal-Ansichten, kleinste zuerst, bis [grenze] Bytes. `ohne` sind die, die
  /// nicht mehr hineinpassen: das muss jemand erfahren.
  ({List<AnhangEintrag> dabei, List<AnhangEintrag> ohne}) anhaengeFuerSicherung(int grenze) {
    // Dieselbe Regel wie in [sicherungsInhalt]: nichts, was verschwinden soll.
    final zeilen = db.raw.select(
        'SELECT a.* FROM anhaenge a JOIN messages m ON m.chat_id = a.chat_id '
        '  AND m.sender_id = a.sender_id AND m.id = a.message_id '
        'WHERE a.zustand = ? AND a.pfad IS NOT NULL AND a.einmal = 0 '
        '  AND m.expires_at IS NULL '
        'ORDER BY a.groesse',
        [AnhangZustand.da.index]);
    final dabei = <AnhangEintrag>[], ohne = <AnhangEintrag>[];
    var summe = 0;
    for (final r in zeilen) {
      final a = _zuAnhang(r);
      summe += a.groesse;
      (summe > grenze ? ohne : dabei).add(a);
    }
    return (dabei: dabei, ohne: ohne);
  }

  /// Spielt eine Sicherung ein, OHNE Vorhandenes zu ueberschreiben.
  ///
  /// `INSERT OR IGNORE` ueberall: was schon hier ist, ist neuer als die
  /// Sicherung oder dasselbe. Rueckgabe: wie viele Nachrichten dazukamen.
  ///
  /// BLOCKIERTE BLEIBEN DRAUSSEN: ihr Kontakt, der Verlauf mit ihnen, ihre
  /// Reaktionen, Stimmen und Anhaenge darin. Blockieren hat das alles
  /// geloescht ([entferneKontakt]); eine aeltere Sicherung brachte es bis
  /// 21.12.2026 als aktiven Chat zurueck, waehrend die Blockierung blieb.
  /// Man konnte ihm schreiben, und alles von ihm verwarf das Geraet still.
  /// Die Blockierung gilt weiter, wie sie eingestellt ist; aufheben geht in
  /// den Einstellungen. Gruppen bleiben, wie beim Blockieren selbst.
  ///
  /// [warSchonFreund] nennt jede Adresse, die in der Sicherung ein Freund ist
  /// und hier nur eine offene Anfrage: er schrieb dem neuen Geraet, bevor die
  /// Sicherung drin war. Zugestimmt hat der Mensch laengst.
  int spieleSicherungEin(Map<String, Object?> inhalt,
      {void Function(String adresse)? warSchonFreund}) {
    var neu = 0;
    final offeneAnfragen = {
      for (final k in alleKontakte())
        if (k.state == ContactState.incomingPending) k.id
    };
    final blockiert = {for (final b in blockierte()) b.adresse};
    bool draussen(Object? adresse) => blockiert.contains(adresse);
    List<Map<String, Object?>> liste(String k) =>
        ((inhalt[k] as List?) ?? const [])
            .map((e) => (e as Map).cast<String, Object?>())
            .toList();
    void einfuegen(CommonDatabase raw, String tabelle, List<String> spalten,
        Map<String, Object?> z) {
      raw.execute(
          'INSERT OR IGNORE INTO $tabelle (${spalten.join(',')}) '
          'VALUES (${List.filled(spalten.length, '?').join(',')})',
          [for (final s in spalten) z[s]]);
    }

    final freunde = <String>[];
    db.transaction((raw) {
      final dazu = <Object?>{};
      final letzteVorher =
          raw.select('SELECT COALESCE(MAX(seq), 0) s FROM messages').first['s'] as int;
      for (final z in liste('kontakte')) {
        if (draussen(z['address'])) continue;
        if (z['state'] == ContactState.active.index &&
            offeneAnfragen.contains(z['address'])) {
          freunde.add(z['address'] as String);
          // SAMT DEM, WAS ZU IHM EINGESTELLT WAR — Frist, stumm, geprueft. An
          // einer offenen Anfrage kann hier noch niemand etwas eingestellt
          // haben, und eine verlorene Frist faellt keinem auf.
          final werte = _kontaktSpalten.where((s) => s != 'address' && s != 'state');
          raw.execute(
              'UPDATE contacts SET '
              '${werte.map((s) => '$s = COALESCE(?, $s)').join(', ')} '
              'WHERE address = ?',
              [for (final s in werte) z[s], z['address']]);
        }
        einfuegen(raw, 'contacts', _kontaktSpalten, z);
        if (raw.updatedRows > 0) dazu.add(z['address']);
        // DER SPITZNAME FUELLT NUR EINE LUECKE. Steht hier schon einer, ist
        // er neuer als die Sicherung — dieselbe Regel wie `INSERT OR IGNORE`.
        // Fehlt er hier (der Kontakt kam vor dem Einspielen von selbst
        // wieder), kommt der aus der Sicherung dazu. Geglaettet wie beim
        // Setzen: die Datei kann veraendert sein.
        final name = Spitzname.bereinigt(z[_spitznameSpalte]);
        if (name != null) {
          raw.execute(
              'UPDATE contacts SET $_spitznameSpalte = ? '
              'WHERE address = ? AND $_spitznameSpalte IS NULL',
              [name, z['address']]);
        }
      }
      final ruhen = ((inhalt['anfragen_ruhen'] as List?) ?? const [])
          .whereType<String>()
          .where(dazu.contains)
          .toList();
      if (ruhen.isNotEmpty) {
        _schreibeRuhende(raw, {...ruhendeAnfragen(), ...ruhen});
      }
      for (final z in liste('nachrichten')) {
        if (draussen(z['chat_id'])) continue;
        // EINE EIGENE, DIE NIE HINAUSGING, BLEIBT LIEGEN — als gescheitert,
        // nicht als unterwegs. Sonst schickte ein frisch eingerichtetes
        // Telefon Nachrichten los, die jemand vor Wochen getippt und
        // vielleicht laengst verworfen hat.
        final zeile = Map<String, Object?>.from(z);
        if (zeile['status'] == MessageStatus.sending.index) {
          zeile['status'] = MessageStatus.failed.index;
        }
        // Zurueck zur Karte, wenn die Daten taugen (siehe _zahlungAlsText).
        final zahlung = Zahlungsanfrage.lies(zeile['zahlung'] as String?);
        if (zahlung != null && zeile['kind'] == MessageKind.text.index) {
          zeile['kind'] = MessageKind.zahlung.index;
          zeile['body'] = zahlung.alsJson();
        }
        final beleg = Zahlungsbeleg.lies(zeile['zahlungsbeleg'] as String?);
        if (beleg != null && zeile['kind'] == MessageKind.text.index) {
          zeile['kind'] = MessageKind.zahlungsbeleg.index;
          zeile['body'] = beleg.alsJson();
        }
        // Eine Art, die diese Fassung nicht kennt (aus einer spaeteren),
        // wird Text — sonst scheiterte das Oeffnen der Unterhaltung.
        final art = zeile['kind'];
        if (art is! int || art < 0 || art >= MessageKind.values.length) {
          zeile['kind'] = MessageKind.text.index;
        }
        // EINE SICHERUNG VOR SCHEMA 18 kennt den Vermerk nicht. NULL in einer
        // Spalte NOT NULL liesse `INSERT OR IGNORE` die ganze Nachricht still
        // fallen — deshalb hier immer 0 oder 1.
        zeile['weitergeleitet'] = zeile['weitergeleitet'] == 1 ? 1 : 0;
        einfuegen(raw, 'messages', _nachrichtSpalten, zeile);
        neu += raw.updatedRows;
      }
      // WAS AUS EINER SICHERUNG KOMMT, IST NICHT NEU: sonst zaehlte nach einem
      // Umzug der ganze Verlauf jedes Chats als ungelesen.
      final erstellt = inhalt['erstellt'];
      _ordneEingespielte(raw, letzteVorher,
          erstellt is int ? erstellt : DateTime.now().toUtc().millisecondsSinceEpoch);
      for (final z in liste('reaktionen')) {
        if (draussen(z['chat_id'])) continue;
        einfuegen(raw, 'reaktionen',
            ['chat_id', 'message_id', 'von', 'zeichen', 'at'], z);
      }
      for (final z in liste('stimmen')) {
        if (draussen(z['chat_id'])) continue;
        einfuegen(raw, 'stimmen',
            ['chat_id', 'umfrage_id', 'von', 'auswahl', 'at'], z);
      }
      for (final z in liste('anhaenge')) {
        if (draussen(z['chat_id'])) continue;
        einfuegen(
            raw,
            'anhaenge',
            ['chat_id', 'sender_id', 'message_id', 'name', 'groesse', 'rezept',
             'zustand'],
            {...z, 'zustand': AnhangZustand.angekuendigt.index});
      }
      // GRUPPEN ERST AB STAND 2 (Sicherung.stand). Eine aeltere Sicherung
      // hat keine; ihre Gruppennachrichten kommen trotzdem, und die Gruppe
      // erscheint erst wieder, wenn ihr Admin einen neuen Stand verkuendet
      // und ein Kontakt ist (RealMessengerCore._nimmGruppenStand).
      // Eine Gruppe, die es hier schon gibt, bleibt, wie sie ist: sie ist
      // neuer als die Sicherung oder dieselbe (INSERT OR IGNORE wie ueberall).
      if (Sicherung.standVon(inhalt) >= 2) {
        for (final z in liste('gruppen')) {
          final zeile = _gruppeAusSicherung(z);
          if (zeile != null) einfuegen(raw, 'gruppen', _gruppenSpalten, zeile);
        }
      }
    });
    if (warSchonFreund != null) freunde.forEach(warSchonFreund);
    return neu;
  }

  /// Bringt eingespielte Nachrichten (alle mit `seq` ueber [letzteVorher]) an
  /// ihren Platz und merkt sie als gelesen. Siehe sicherung_reihenfolge.dart.
  static void _ordneEingespielte(
      CommonDatabase raw, int letzteVorher, int gesichertUm) {
    final chats = [
      for (final r in raw.select(
          'SELECT DISTINCT chat_id c FROM messages WHERE seq > ?', [letzteVorher]))
        r['c'] as String
    ];
    for (final chat in chats) {
      final vorhanden = <VerlaufStelle>[];
      final eingespielt = <VerlaufStelle>[];
      for (final r in raw.select(
          'SELECT seq, COALESCE(received_at, sent_at) z FROM messages '
          'WHERE chat_id = ? ORDER BY seq',
          [chat])) {
        final s = (seq: r['seq'] as int, zeit: r['z'] as int);
        (s.seq > letzteVorher ? eingespielt : vorhanden).add(s);
      }
      // WAS HIER SCHON UNGELESEN WAR, BLEIBT ES. Eingespieltes gilt als
      // gelesen: es sind die Nachrichten vom alten Geraet.
      final ungelesen = raw.select(
          'SELECT MIN(m.seq) s FROM messages m '
          'LEFT JOIN gelesen g ON g.chat_id = m.chat_id '
          'WHERE m.chat_id = ? AND m.seq <= ? AND m.is_mine = 0 '
          'AND m.seq > COALESCE(g.bis_seq, 0)',
          [chat, letzteVorher]).first['s'] as int?;
      var bis = eingespielt.last.seq;
      if (vorhanden.isNotEmpty) {
        // Lauter neue Nummern ueber allen vergebenen: so kommt keine einer
        // anderen in die Quere, und `seq` bleibt eindeutig.
        var naechste =
            (raw.select('SELECT MAX(seq) s FROM messages').first['s'] as int) + 1;
        bis = 0;
        for (final alt in mischeVerlauf(vorhanden, eingespielt,
            gesichertUm: gesichertUm)) {
          if (alt == ungelesen) bis = naechste - 1;
          raw.execute(
              'UPDATE messages SET seq = ? WHERE seq = ?', [naechste++, alt]);
        }
        if (ungelesen == null) bis = naechste - 1;
      }
      raw.execute(
          'INSERT INTO gelesen (chat_id, bis_seq) VALUES (?,?) '
          'ON CONFLICT(chat_id) DO UPDATE SET bis_seq = excluded.bis_seq',
          [chat, bis]);
    }
  }

  /// Eine Gruppenzeile aus einer Sicherung, oder null, wenn sie nicht taugt.
  ///
  /// DIE DATEI IST ECHT, ABER NICHT UNBEDINGT VON DIESER FASSUNG. Was hier
  /// steht, liest [_zuGruppe] spaeter mit harten Umwandlungen — eine Zeile mit
  /// einem Text, wo eine Zahl hingehoert, liesse dann die ganze Gruppenliste
  /// scheitern. Deshalb wird jede Spalte vorher geprueft; eine Zeile, die
  /// nicht taugt, faellt weg, der Rest der Sicherung kommt trotzdem.
  static Map<String, Object?>? _gruppeAusSicherung(Map<String, Object?> z) {
    final id = z['id'];
    final name = z['name'];
    final admin = z['admin'];
    final version = z['version'];
    if (id is! String || !Gruppe.istGruppenId(id)) return null;
    if (name is! String || admin is! String) return null;
    if (version is! int || version < 1 || version > Gruppe.maxVersion) {
      return null;
    }
    final mitgliederRoh = z['mitglieder'];
    if (mitgliederRoh is! String) return null;
    try {
      final m = jsonDecode(mitgliederRoh);
      if (m is! List || m.any((x) => x is! String)) return null;
    } on FormatException {
      return null;
    }
    // Ein Schalter, der fehlt oder keine Zahl ist, steht auf dem Wert, den
    // die Tabelle auch sonst hat.
    int schalter(String k, int sonst) {
      final w = z[k];
      return w is int ? (w == 0 ? 0 : 1) : sonst;
    }

    final frist = z['frist'];
    final angelegt = z['angelegt'];
    final aufgenommen = z['aufgenommen'];
    return {
      'id': id,
      'name': name,
      'admin': admin,
      'mitglieder': mitgliederRoh,
      'version': version,
      'aktiv': schalter('aktiv', 1),
      'angeheftet': schalter('angeheftet', 0),
      'archiviert': schalter('archiviert', 0),
      'stumm': schalter('stumm', 0),
      'frist': frist is int ? frist : null,
      'angelegt': angelegt is int
          ? angelegt
          : DateTime.now().toUtc().millisecondsSinceEpoch,
      'verlassen': schalter('verlassen', 0),
      // Was nicht taugt, liest [_aufgenommenAus] ohnehin als leer.
      'aufgenommen': aufgenommen is String ? aufgenommen : null,
    };
  }

  /// Alle eigenen Nachrichten, die noch nicht beim Relay angekommen sind.
  ///
  /// Nach einem Verbindungsabbruch oder App-Neustart die Liste dessen, was
  /// wiederholt werden muss.
  ///
  /// [mitVorlaeufigen]: dazu die, die NUR ueber die Naehe gingen und fuer die
  /// noch keine Empfangsquittung da ist (Status `sent`, `ueber_naehe = 1`).
  /// Ein Leuchtfeuer ist oeffentlich; wer eines aufzeichnet und wieder
  /// aussendet, sieht fuer uns aus wie der Kontakt in Reichweite und bekommt
  /// den Umschlag — lesen kann er ihn nicht, aber verschlucken. Bis
  /// 25.09.2026 stand eine solche Nachricht danach fuer immer auf "gesendet".
  /// Jetzt geht sie zusaetzlich ueber den Relay, sobald er da ist; der
  /// Empfaenger entdoppelt am eindeutigen Index. Siehe real_messenger_core
  /// `_sendeUnversandtes`.
  List<Message> unversandt({bool mitVorlaeufigen = false}) => db.raw
      .select('SELECT * FROM messages WHERE is_mine = 1 '
          'AND (status = ? '
          '${mitVorlaeufigen ? 'OR (status = ? AND ueber_naehe = 1) ' : ''}'
          ') '
          // Eine zurueckgenommene Nachricht wird nicht nachgeschickt. Der
          // Widerruf selbst geht trotzdem hinaus — falls sie beim ersten
          // Versuch doch schon draussen war.
          'AND widerrufen = 0 '
          // Geplante erst, wenn ihre Zeit da ist.
          'AND (faellig IS NULL OR faellig <= ?) '
          'ORDER BY seq', [
        MessageStatus.sending.index,
        if (mitVorlaeufigen) MessageStatus.sent.index,
        DateTime.now().toUtc().millisecondsSinceEpoch,
      ])
      .map(_zuNachricht)
      .toList();

  static Message _zuNachricht(Row r) => Message(
        id: r['id'] as String,
        chatId: r['chat_id'] as String,
        senderId: r['sender_id'] as String,
        text: r['body'] as String,
        kind: MessageKind.values[r['kind'] as int],
        isMine: (r['is_mine'] as int) != 0,
        timestamp: DateTime.fromMillisecondsSinceEpoch(r['sent_at'] as int,
            isUtc: true),
        status: MessageStatus.values[r['status'] as int],
        ueberNaehe: (r['ueber_naehe'] as int) != 0,
        schonInDerNaehe: (r['schon_in_der_naehe'] as int) != 0,
        schonBeimRelay: (r['schon_beim_relay'] as int) != 0,
        // 1 ist der alte Vermerk ohne Zeit (siehe [merkeBeimRelay]).
        beimRelaySeit: (r['schon_beim_relay'] as int) > 1
            ? DateTime.fromMillisecondsSinceEpoch(r['schon_beim_relay'] as int,
                isUtc: true)
            : null,
        antwortAuf: r['antwort_auf'] as String?,
        bearbeitet: (r['bearbeitet_zahl'] as int) > 0,
        widerrufen: (r['widerrufen'] as int) != 0,
        angeheftetAm: ((r['angeheftet'] as int?) ?? 0) > 0
            ? DateTime.fromMillisecondsSinceEpoch(r['angeheftet'] as int,
                isUtc: true)
            : null,
        sternAm: r['stern'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['stern'] as int, isUtc: true),
        geplantFuer: r['faellig'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['faellig'] as int,
                isUtc: true),
        fristSekunden: r['frist'] as int?,
        weitergeleitet: ((r['weitergeleitet'] as int?) ?? 0) != 0,
        verfaelltAm: r['expires_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['expires_at'] as int,
                isUtc: true),
      );
}

/// Eine eigene Nachricht, die bei einzelnen Geraeten noch fehlt.
///
/// ZWEI FAELLE, und beide verschluckte die App bis 22.12.2026 ohne ein Wort:
///   * ein altes Zweitgeraet der Gegenstelle, dessen Platz beim Relay voll ist,
///     waehrend ihr anderes Geraet die Nachricht laengst hat ([an] ist sie),
///   * das eigene Zweitgeraet, dessen Kopie nicht hinausging ([an] ist die
///     eigene Adresse).
/// Der Nachversand schickt sie genau diesen Geraeten nach, hoechstens
/// [RealMessengerCore.nachzueglerFrist] lang.
class Nachzuegler {
  const Nachzuegler({
    required this.chat,
    required this.id,
    required this.an,
    required this.geraete,
    required this.seit,
  });

  /// In welcher Unterhaltung die Nachricht steht.
  final String chat;
  final String id;

  /// An welche Adresse: die Gegenstelle, ein Gruppenmitglied oder ich.
  final String an;
  final Set<int> geraete;
  final DateTime seit;

  Nachzuegler mitGeraeten(Set<int> g) =>
      Nachzuegler(chat: chat, id: id, an: an, geraete: g, seit: seit);

  static const _vorsatz = 'nachzuegler:';
  String get _schluessel => '$_vorsatz$an:$chat:$id';

  Map<String, Object?> _alsJson() => {
        'chat': chat,
        'id': id,
        'an': an,
        'g': geraete.toList()..sort(),
        'seit': seit.toUtc().millisecondsSinceEpoch,
      };

  static Nachzuegler? _lies(String roh) {
    try {
      final j = (jsonDecode(roh) as Map).cast<String, Object?>();
      return Nachzuegler(
        chat: j['chat']! as String,
        id: j['id']! as String,
        an: j['an']! as String,
        geraete: {...(j['g']! as List).cast<int>()},
        seit: DateTime.fromMillisecondsSinceEpoch(j['seit']! as int, isUtc: true),
      );
    } catch (_) {
      return null;
    }
  }
}
