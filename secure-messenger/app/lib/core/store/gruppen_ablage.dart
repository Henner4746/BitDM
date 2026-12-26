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
import '../net/payload.dart';
import '../spitzname.dart';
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

  // ═══════════════════════════════════════════ Stand vor dem Austritt

  static const _zurueckgelegt = 'gruppen_nachfolge';

  /// Der Nachfolger des Admins hat [stand] verkuendet, aber dessen Austritt
  /// ist hier noch nicht da. HOECHSTENS EINER JE GRUPPE, der mit der hoechsten
  /// Fassung; von jemand anderem ersetzt er den alten.
  void legeStandZurueck(Gruppe stand, Payload p) {
    final alle = _karte(_zurueckgelegt);
    if (alle[stand.id] case [final String von, final int version, ...]
        when von == stand.admin && version >= stand.version) {
      return;
    }
    alle[stand.id] = [
      stand.admin,
      stand.version,
      p.messageId,
      p.text,
      p.sentAt.toUtc().millisecondsSinceEpoch,
    ];
    _schreibe(_zurueckgelegt, alle);
  }

  /// Der zurueckgelegte Stand fuer [gid] — und vergisst ihn damit.
  ({String von, Payload stand})? nimmZurueckgelegten(String gid) {
    final alle = _karte(_zurueckgelegt);
    final eintrag = alle.remove(gid);
    if (eintrag == null) return null;
    _schreibe(_zurueckgelegt, alle);
    if (eintrag
        case [final String von, int _, final String id, final String text, final int am]) {
      return (
        von: von,
        stand: Payload.gruppenStand(id, gid, text,
            DateTime.fromMillisecondsSinceEpoch(am, isUtc: true)),
      );
    }
    return null;
  }

  // ═══════════════════════════════════════════════ Wer noch nicht bestaetigt hat

  static const _wartet = 'gruppen_wartet';

  /// Wen dieses Geraet in eine Gruppe aufgenommen hat, ohne dass von ihm
  /// bisher irgendetwas aus dieser Gruppe kam: Gruppe → Adresse → seit wann,
  /// und wann der Stand zuletzt an ihn ging.
  Map<String, Map<String, ({DateTime seit, DateTime zuletzt})>> wartende() {
    DateTime zeit(Object? ms) =>
        DateTime.fromMillisecondsSinceEpoch(ms is int ? ms : 0, isUtc: true);
    return {
      for (final g in _karte(_wartet).entries)
        if (g.value is Map)
          g.key: {
            for (final e in (g.value as Map).entries)
              if (e.value case [final seit, final zuletzt])
                '${e.key}': (seit: zeit(seit), zuletzt: zeit(zuletzt)),
          },
    };
  }

  void _schreibeWartende(
      Map<String, Map<String, ({DateTime seit, DateTime zuletzt})>> alle) {
    _schreibe(_wartet, {
      for (final g in alle.entries)
        if (g.value.isNotEmpty)
          g.key: {
            for (final e in g.value.entries)
              e.key: [
                e.value.seit.millisecondsSinceEpoch,
                e.value.zuletzt.millisecondsSinceEpoch,
              ],
          },
    });
  }

  /// [wer] bekam gerade den Stand von [gid]. Wer schon wartet, behaelt sein
  /// "seit". [neue] false: nur nachfuehren, niemanden neu eintragen.
  void merkeWartende(String gid, Iterable<String> wer, DateTime jetzt,
      {bool neue = true}) {
    final alle = wartende();
    final hier = alle[gid] ??= {};
    var anders = false;
    for (final a in wer) {
      final alt = hier[a];
      if (alt == null && !neue) continue;
      hier[a] = (seit: alt?.seit ?? jetzt, zuletzt: jetzt);
      anders = true;
    }
    if (anders) _schreibeWartende(alle);
  }

  /// [wer] hat die Gruppe — oder ist nicht mehr dabei; ohne [wer] alle.
  /// Rueckgabe: ob sich etwas geaendert hat.
  bool vergissWartende(String gid, [String? wer]) {
    final alle = wartende();
    final hier = alle[gid];
    if (hier == null) return false;
    if (wer == null) {
      alle.remove(gid);
    } else if (hier.remove(wer) == null) {
      return false;
    }
    _schreibeWartende(alle);
    return true;
  }

  // ════════════════════════════════════════════════════════ Geloeschte Gruppen

  static const _geloescht = 'gruppen_geloescht';

  /// Loescht eine Gruppe mit allem, was hier von ihr liegt — nur auf diesem
  /// Geraet. Rueckgabe: die Dateien, die der Aufrufer loeschen muss.
  ///
  /// EIN VERMERK BLEIBT: Kennung, Fassung und ob ich selbst gegangen bin. Der
  /// Verwalter kann meinen Austritt noch nicht kennen und schickt weiter
  /// Staende mit mir darin; ohne den Vermerk stuende die Gruppe nach der
  /// naechsten Umbenennung wieder da.
  List<String> loescheGruppe(String gid) {
    final g = gruppe(gid);
    if (g == null) return const [];
    final alle = _karte(_geloescht)
      ..remove(gid)
      ..[gid] = [g.version, g.verlassen ? 1 : 0];
    while (alle.length > 200) {
      alle.remove(alle.keys.first);
    }
    _schreibe(_geloescht, alle);
    var dateien = const <String>[];
    db.transaction((raw) {
      dateien = [
        for (final r in raw.select(
            'SELECT pfad FROM anhaenge WHERE chat_id = ? AND pfad IS NOT NULL',
            [gid]))
          r['pfad'] as String,
      ];
      for (final tabelle in const [
        'anhaenge', 'messages', 'reaktionen', 'stimmen',
        'gruppen_quittung', 'gelesen', 'ausgang',
      ]) {
        raw.execute('DELETE FROM $tabelle WHERE chat_id = ?', [gid]);
      }
      raw.execute('DELETE FROM meta WHERE key = ?', ['gruppen_hinweise:$gid']);
      raw.execute('DELETE FROM gruppen WHERE id = ?', [gid]);
    });
    vergissWartende(gid);
    nimmZurueckgelegten(gid);
    final gegangen = ausgetretene();
    if (gegangen.remove(gid) != null) speichereAusgetretene(gegangen);
    return dateien;
  }

  bool istGeloescht(String gid) => _karte(_geloescht).containsKey(gid);

  /// Ob [stand] mich in eine geloeschte Gruppe WIRKLICH zurueckholt — und
  /// nicht bloss veraltet ist. Dieselbe Grenze wie bei einer verlassenen, die
  /// noch in der Liste steht (Gruppe.aufgenommen).
  bool holtZurueck(Gruppe stand, String ich) {
    final eintrag = _karte(_geloescht)[stand.id];
    if (eintrag is! List || eintrag.length != 2) return true;
    final [fassung, selbst] = eintrag;
    if (fassung is! int) return true;
    return selbst == 1
        ? stand.aufgenommenIn(ich) > fassung
        : stand.version > fassung;
  }

  void vergissGeloescht(String gid) {
    final alle = _karte(_geloescht);
    if (alle.remove(gid) != null) _schreibe(_geloescht, alle);
  }

  // ═══════════════════════════════════════════ Namen fuer Nicht-Kontakte

  static const _namen = 'gruppen_namen';

  /// Wie der Nutzer Mitglieder nennt, die nicht in seinen Kontakten stehen.
  Map<String, String> mitgliedsNamen() => {
        for (final e in _karte(_namen).entries)
          if (e.value is String) e.key: e.value as String,
      };

  void setzeMitgliedsName(String adresse, String? name) {
    final alle = _karte(_namen);
    final sauber = Spitzname.bereinigt(name);
    if (sauber == null) {
      if (alle.remove(adresse) == null) return;
    } else {
      alle[adresse] = sauber;
    }
    _schreibe(_namen, alle);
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
