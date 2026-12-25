// app_state_gruppen.dart — was der Zustand ueber Gruppen zusaetzlich weiss:
// wer eine eigene Gruppe noch nicht bestaetigt hat, wie der Nutzer
// Gruppenmitglieder ausserhalb seiner Kontakte nennt, und die Meldungen dazu.
//
// Teil von app_state.dart (part); das eine Feld dafuer ([GruppenExtra]) steht
// dort bei den Gruppen.
part of 'app_state.dart';

/// Aus der Datenbank geholt und beim Sperren vergessen, wie die Verlaeufe.
class GruppenExtra {
  /// Gruppe → Adresse → seit wann sie nicht bestaetigt hat
  /// (MessengerCore.getGruppenWartende). Nur fuer Gruppen, die man verwaltet.
  Map<String, Map<String, DateTime>> wartende = const {};

  /// Adresse → Name, fuer Mitglieder, die kein Kontakt sind.
  Map<String, String> namen = const {};

  /// Weggetippte Hinweise auf Wartende, je Gruppe: um wen es ging, und wann.
  ///
  /// UEBER DEN NEUSTART HINAUS (seit 25.12.2026). Vorher nur bis zum naechsten
  /// Start, damit man es wieder erfaehrt, solange jemand fehlt. Im Browser ist
  /// aber jedes Neuladen ein Start (Funktionstest, B-011). Wieder zu sehen ist er
  /// jetzt, wenn jemand Neues wartet, und sonst nach [GruppenZustand.hinweisRuht].
  final Map<String, ({Set<String> wer, DateTime am})> hinweisWeg = {};

  void leere() {
    wartende = const {};
    namen = const {};
    hinweisWeg.clear();
  }
}

extension GruppenZustand on AppState {
  /// Holt beides, ohne es schon einzutragen — das tut der Aufrufer, wenn er
  /// weiss, dass inzwischen nicht gesperrt wurde.
  Future<(Map<String, Map<String, DateTime>>, Map<String, String>)>
      _holeGruppenExtra() async =>
          (await core.getGruppenWartende(), await core.getMitgliedsNamen());

  void _nimmGruppenExtra(
      (Map<String, Map<String, DateTime>>, Map<String, String>) neu) {
    gruppenExtra
      ..wartende = neu.$1
      ..namen = neu.$2;
    if (gruppenExtra.hinweisWeg.isEmpty) _ladeHinweisWeg();
  }

  static const String _hinweisWegVermerk = 'gruppen_hinweis_weg';

  /// So lange bleibt ein weggetippter Hinweis weg.
  static const Duration hinweisRuht = Duration(days: 7);

  void _ladeHinweisWeg() {
    final roh = liesVermerk(_hinweisWegVermerk);
    if (roh == null) return;
    try {
      for (final MapEntry(key: gid, value: e) in (jsonDecode(roh) as Map).entries) {
        gruppenExtra.hinweisWeg['$gid'] = (
          wer: {...((e as Map)['wer'] as List).cast<String>()},
          am: DateTime.fromMillisecondsSinceEpoch(e['am'] as int),
        );
      }
    } catch (_) {
      // Unleserlich: dann steht der Hinweis eben noch einmal da.
    }
  }

  /// Wer die Gruppe [gid] noch nicht bestaetigt hat, und seit wann. Leer,
  /// wenn man sie nicht verwaltet.
  Map<String, DateTime> wartendeIn(String gid) {
    final g = gruppeZu(gid);
    if (g == null || !g.aktiv || g.admin != meineAdresse) return const {};
    return {
      for (final e in (gruppenExtra.wartende[gid] ?? const <String, DateTime>{}).entries)
        if (g.mitglieder.contains(e.key)) e.key: e.value,
    };
  }

  /// Erst nach dieser Zeit steht im Chat ein Hinweis. Vorher ist es meist nur
  /// ein Geraet, das gerade nicht am Netz ist.
  static const Duration wartenBisHinweis = Duration(minutes: 10);

  /// Wer so lange nicht bestaetigt hat, dass es im Chat stehen soll.
  List<String> wartendeFuerHinweis(String gid) {
    final grenze = DateTime.now().subtract(wartenBisHinweis);
    final wer = [
      for (final e in wartendeIn(gid).entries)
        if (e.value.isBefore(grenze)) e.key,
    ];
    final weg = gruppenExtra.hinweisWeg[gid];
    final ruht = weg != null &&
        DateTime.now().difference(weg.am) < hinweisRuht &&
        weg.wer.containsAll(wer);
    return ruht ? const [] : wer;
  }

  void hinweisAufWartendeWeg(String gid) {
    gruppenExtra.hinweisWeg[gid] =
        (wer: {...wartendeIn(gid).keys}, am: DateTime.now());
    setzeVermerk(
        _hinweisWegVermerk,
        jsonEncode({
          for (final MapEntry(key: g, value: e) in gruppenExtra.hinweisWeg.entries)
            if (gruppeZu(g) != null)
              g: {'wer': [...e.wer], 'am': e.am.millisecondsSinceEpoch},
        }));
    notifyListeners();
  }

  /// An wen die eigene Nachricht [m] in [gid] ging — fuer "Zugestellt an".
  ///
  /// DIE MITGLIEDER BEIM SENDEN, nicht die von heute: wer spaeter dazukam,
  /// hat sie nie bekommen und stand trotzdem fuer immer auf einem Haken.
  /// Nachrichten von vor dem 22.12.2026 haben keine Liste. Dann die heutigen,
  /// ohne die, deren "wurde hinzugefuegt" im Verlauf nach der Nachricht steht.
  Future<List<String>> empfaengerVon(String gid, Message m) async {
    final gemerkt = await core.empfaengerVon(gid, m.id);
    if (gemerkt != null) {
      return [for (final a in gemerkt) if (a != meineAdresse) a]..sort();
    }
    final heute = gruppeZu(gid)?.mitglieder ?? const <String>[];
    final spaeter = {
      for (final h in await core.getGruppenHinweise(gid))
        if (h.art == GruppenHinweisArt.hinzugefuegt &&
            h.zeit.isAfter(m.timestamp) &&
            h.wer != null)
          h.wer!,
    };
    final haben = await core.zugestelltAn(gid, m.id);
    return [
      for (final a in heute)
        if (a != meineAdresse && (haben.contains(a) || !spaeter.contains(a))) a,
    ];
  }

  /// Loescht eine Gruppe, in der man nicht mehr ist, von diesem Geraet.
  Future<void> loescheGruppe(String gid) async {
    await _versuche(() => core.loescheGruppe(gid));
    if ((await core.getGruppen()).any((g) => g.id == gid)) return;
    vergissVerlauf(gid);
    gruppenHinweise.remove(gid);
    ungelesen.remove(gid);
    await _ladeGruppenNeu();
  }

  /// Meldet eine neue Gruppe, oder dass man jetzt eine verwaltet — wenn
  /// niemand hinsieht. Ruhezeit und Stumm gelten wie bei Nachrichten.
  void _meldeGruppen(List<Gruppe> vorher) {
    if (_siehtHin || !_einstellungenBekannt) return;
    if (einstellungen.inRuhezeit(DateTime.now())) return;
    final neu = neuAnGruppen(vorher, gruppen, meineAdresse);
    void zeige(List<Gruppe> welche, String text) {
      final laut = welche.where((g) => !g.stumm).toList();
      if (laut.isEmpty) return;
      unawaited(Benachrichtigungen.instanz.zeigeGruppe(
          text: text,
          marke: meldeZiele.merke(laut.length == 1 ? laut.single.id : null)));
    }

    zeige(neu.uebernommen, meldetexte.gruppeUebernommen);
    zeige(neu.neue, meldetexte.neueGruppe);
  }
}
