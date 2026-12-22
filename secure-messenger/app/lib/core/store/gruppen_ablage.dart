// gruppen_ablage.dart — was die Gruppen ausser Name und Mitgliedern noch
// brauchen (Paket "gruppen", 22.12.2026).
//
// NUR AUF DIESEM GERAET, in der verschluesselten Datenbank: an wen eine eigene
// Nachricht ging, wer die Gruppe noch nicht bestaetigt hat, wessen Post vor
// der Gruppe da war, welche Gruppen geloescht sind und wie der Nutzer ein
// Mitglied nennt, das nicht in seinen Kontakten steht.
//
// OHNE NEUE SCHEMASTUFE. Es sind wenige kleine Listen; sie stehen in `meta`
// wie die Verteiler und die blockierten Adressen. Die Empfaenger stehen in der
// vorhandenen Tabelle `gruppen_quittung`: eine Zeile mit `am = 0` heisst "ging
// an ihn, noch nicht bestaetigt".

import 'dart:convert';

import '../models.dart';
import 'chat_repository.dart';

extension GruppenAblage on ChatRepository {
  // ════════════════════════════════════════════════════ Empfaenger je Nachricht

  /// An wen die eigene Nachricht [messageId] geht — beim ersten Mal die
  /// [mitglieder] von jetzt, danach immer dieselben.
  ///
  /// WARUM. Bis 22.12.2026 fragte jede Stelle die HEUTIGE Mitgliederliste. Wer
  /// spaeter dazukam, stand unter "Zugestellt an" bei alten Nachrichten als
  /// "noch nicht", obwohl er sie nie bekommen sollte, und die zwei Haken
  /// blieben fuer immer aus.
  ///
  /// DIE EIGENE ADRESSE ([ich]) IST DIE MARKE "Liste vollstaendig". Ohne sie
  /// laege bei einer Nachricht von vor dem Update, die schon ein Mitglied
  /// bestaetigt hat, eine Liste aus genau diesem einen da — und die anderen
  /// bekaemen sie nie.
  Set<String> merkeEmpfaenger(
      String gid, String messageId, Iterable<String> mitglieder, String ich) {
    final schon = empfaengerVon(gid, messageId, ich);
    if (schon != null) return schon;
    db.transaction((raw) {
      for (final m in {...mitglieder, ich}) {
        raw.execute(
            'INSERT OR IGNORE INTO gruppen_quittung '
            '(chat_id, message_id, mitglied, am) VALUES (?,?,?,0)',
            [gid, messageId, m]);
      }
    });
    return empfaengerVon(gid, messageId, ich) ?? {...mitglieder}
      ..remove(ich);
  }

  /// Die gemerkten Empfaenger — oder null, wenn die Nachricht aelter ist als
  /// diese Liste.
  Set<String>? empfaengerVon(String gid, String messageId, String ich) {
    final alle = {
      for (final r in db.raw.select(
          'SELECT mitglied FROM gruppen_quittung '
          'WHERE chat_id = ? AND message_id = ?',
          [gid, messageId]))
        r['mitglied'] as String,
    };
    return alle.remove(ich) ? alle : null;
  }

  /// Eigene Nachrichten in [gid], die an [mitglied] gingen und die er nicht
  /// bestaetigt hat — hoechstens [hoechstens], die neuesten, aelteste zuerst.
  List<Message> nichtBestaetigtVon(
      String gid, String mitglied, String ich, DateTime seit,
      {int hoechstens = 50}) {
    final ids = [
      for (final r in db.raw.select(
          'SELECT m.id AS id FROM gruppen_quittung q '
          'JOIN messages m ON m.chat_id = q.chat_id AND m.sender_id = ? '
          '  AND m.id = q.message_id '
          'WHERE q.chat_id = ? AND q.mitglied = ? AND q.am = 0 '
          '  AND m.widerrufen = 0 AND m.sent_at > ? '
          'ORDER BY m.seq DESC LIMIT ?',
          [ich, gid, mitglied, seit.toUtc().millisecondsSinceEpoch, hoechstens]))
        r['id'] as String,
    ];
    return [
      for (final id in ids.reversed) ?nachricht(gid, ich, id),
    ];
  }

  // ═══════════════════════════════════════════════ Post vor der Gruppe

  static const _verpasst = 'gruppen_verpasst';

  /// So viele unbekannte Gruppen merkt sich das Geraet. Jeder kann eine
  /// Nachricht fuer eine erfundene Gruppe schicken; ohne Deckel wuechse die
  /// Liste damit.
  static const int maxVerpasst = 30;

  /// [von] schrieb in eine Gruppe, die es hier (noch) nicht gibt.
  void merkeVerpasst(String gid, String von) {
    final alle = _karte(_verpasst);
    final liste = _texte(alle[gid]);
    if (liste.contains(von) || liste.length >= Gruppe.maxMitglieder) return;
    // Ans Ende: was zuletzt kam, faellt zuletzt heraus.
    alle.remove(gid);
    alle[gid] = [...liste, von];
    while (alle.length > maxVerpasst) {
      alle.remove(alle.keys.first);
    }
    _schreibe(_verpasst, alle);
  }

  /// Wer vor der Gruppe schon hineinschrieb — und vergisst es damit.
  List<String> nimmVerpasst(String gid) {
    final alle = _karte(_verpasst);
    final liste = _texte(alle.remove(gid));
    if (liste.isNotEmpty) _schreibe(_verpasst, alle);
    return liste;
  }

  // ══════════════════════════════════════════════════ JSON-Karten in `meta`

  Map<String, Object?> _karte(String key) {
    final roh = db.meta(key);
    if (roh == null || roh.isEmpty) return {};
    try {
      return (jsonDecode(roh) as Map).cast<String, Object?>();
    } catch (_) {
      return {};
    }
  }

  static List<String> _texte(Object? o) =>
      o is List ? o.whereType<String>().toList() : const [];

  void _schreibe(String key, Map<String, Object?> karte) =>
      db.transaction((raw) => raw.execute(
          'INSERT INTO meta (key, value) VALUES (?,?) '
          'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
          [key, jsonEncode(karte)]));
}
