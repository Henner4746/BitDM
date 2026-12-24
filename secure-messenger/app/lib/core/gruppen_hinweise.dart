// gruppen_hinweise.dart — die grauen Zeilen im Gruppenverlauf: wer dazukam,
// wer ging, wer entfernt wurde, wie die Gruppe jetzt heisst.
//
// WARUM. Ein neues Mitglied liest jede kuenftige Nachricht mit. Bis Dezember
// 2026 stand das nur in der Mitgliederliste, die man erst aufmachen muss; im
// Verlauf merkte es niemand (Erstnutzer-Bewertung vom 20.12.2026).
//
// NUR AUS DEM, WAS DER KERN OHNEHIN ERFAEHRT: den verkuendeten Staenden des
// Admins, den Austritten und den eigenen Aenderungen. Kein neues Feld auf der
// Leitung, keine zusaetzliche Nachricht, kein Server, der davon weiss.
//
// NUR AUF DIESEM GERAET, in der verschluesselten Datenbank (`meta`), und nicht
// in der Sicherung — wie die Gruppen selbst. Gespeichert wird die Adresse,
// nicht ein Name: die Zeile zeigt den Spitznamen, den der Nutzer HEUTE
// vergeben hat, und die Sprache, die HEUTE eingestellt ist.
//
// PURE DART wie models.dart: laeuft im Test ohne Flutter.

import 'dart:convert';
import 'dart:math' as math;

import 'models.dart';

/// Was in der Zeile steht. Gespeichert wird der Name ([Enum.name]), nicht
/// die Stelle — die Reihenfolge darf sich also aendern.
enum GruppenHinweisArt {
  hinzugefuegt,
  verlassen,
  entfernt,
  umbenannt,

  /// Jemand fehlt, und warum, laesst sich nicht sagen: etwa nach einem
  /// Wiederaufnehmen, wenn sich die Gruppe veraendert hat, waehrend man
  /// draussen war. "Entfernt" waere dann geraten.
  nichtMehrDabei,

  /// [GruppenHinweis.wer] hat die Gruppe angelegt und mich dabei aufgenommen
  /// (seit 22.12.2026). Bis dahin stand eine neue Gruppe einfach in der
  /// Liste, ohne ein Wort, woher sie kam.
  angelegt,

  /// [GruppenHinweis.wer] verwaltet die Gruppe jetzt, weil der bisherige
  /// Verwalter gegangen ist (Gruppe.nachfolger).
  uebernommen,

  /// [GruppenHinweis.wer] gibt sich als Verwalter aus, obwohl hier jemand
  /// anderes die Gruppe verwaltet. An der Gruppe hat sich nichts geaendert.
  zweiterVerwalter,
}

class GruppenHinweis {
  const GruppenHinweis(this.art, this.zeit,
      {this.wer, this.name, this.nach, this.von});

  final GruppenHinweisArt art;

  /// Wann DIESES Geraet es erfahren hat (UTC) — nicht die Uhr des Admins.
  /// Die kann falsch gehen oder vorausdatiert sein; und ein Stand, der zwei
  /// Wochen beim Relay lag, gehoert ans Ende des Verlaufs, wo man ihn sieht,
  /// nicht zwei Wochen zurueck zwischen alte Nachrichten.
  final DateTime zeit;

  /// Wen es betrifft (Adresse). Bei [GruppenHinweisArt.umbenannt] null.
  final String? wer;

  /// Der neue Name, nur bei [GruppenHinweisArt.umbenannt].
  final String? name;

  /// Wer es getan hat (Adresse), nur bei [GruppenHinweisArt.hinzugefuegt] —
  /// das kann nur der Verwalter. null bei Zeilen von vor dem 22.12.2026.
  final String? von;

  /// Die Kennung der Nachricht, die in diesem Moment zuletzt im Verlauf
  /// stand — dahinter gehoert die Zeile. null: es gab noch keine.
  ///
  /// DIE LOKALE REIHENFOLGE, nicht die Uhrzeit. Der Verlauf steht in der
  /// Reihenfolge des Eintreffens (`seq`); nach der Uhr einsortiert stuende
  /// die erste Nachricht eines neuen Mitglieds, dessen Uhr eine Minute
  /// nachgeht, VOR der Zeile, die sagt, dass es dazugekommen ist.
  final String? nach;

  /// Mehr behaelt eine Gruppe nicht. Jede Aenderung des Admins bringt
  /// Zeilen; ohne Deckel wuechse die Liste mit jedem Stand, den er schickt.
  static const int maxJeGruppe = 200;

  /// Wie weit die Uhr eines Absenders vorgehen darf (siehe [alsVerlassen]) —
  /// derselbe Spielraum wie bei der Fernloeschung.
  static const Duration uhrVorlauf = Fernloeschung.uhrVorlauf;

  Map<String, Object?> alsJson() => {
        'a': art.name,
        'z': zeit.millisecondsSinceEpoch,
        if (wer != null) 'w': wer,
        if (name != null) 'n': name,
        if (nach != null) 'h': nach,
        if (von != null) 'v': von,
      };

  /// Liest einen Eintrag — oder null, wenn er nicht taugt.
  static GruppenHinweis? ausJson(Object? j) {
    if (j is! Map) return null;
    final art = GruppenHinweisArt.values.where((a) => a.name == j['a']).firstOrNull;
    final z = j['z'];
    final w = j['w'];
    final n = j['n'];
    final h = j['h'];
    final v = j['v'];
    if (art == null || z is! int) return null;
    if (w != null && w is! String) return null;
    if (n != null && n is! String) return null;
    if (h != null && h is! String) return null;
    // Jede Art braucht ihre Angabe: ohne Person kein "wurde hinzugefuegt",
    // ohne Namen kein "umbenannt in".
    if (art == GruppenHinweisArt.umbenannt ? n == null : w == null) return null;
    return GruppenHinweis(art, DateTime.fromMillisecondsSinceEpoch(z, isUtc: true),
        wer: w as String?,
        name: n as String?,
        nach: h as String?,
        von: v is String ? v : null);
  }

  /// Die gespeicherte Liste. Was nicht taugt, faellt weg — eine kaputte
  /// Zeile ist kein Grund, alle anderen zu verlieren.
  static List<GruppenHinweis> listeAus(String? roh) {
    if (roh == null || roh.isEmpty) return const [];
    final Object? j;
    try {
      j = jsonDecode(roh);
    } on FormatException {
      return const [];
    }
    if (j is! List) return const [];
    return [for (final e in j) ?ausJson(e)];
  }

  static String alsText(List<GruppenHinweis> liste) =>
      jsonEncode([for (final h in liste) h.alsJson()]);

  /// Was sich von [alt] zu [neu] geaendert hat, in dieser Reihenfolge: wer
  /// fehlt, wer jetzt verwaltet, wer dazukam, der Name.
  ///
  /// [fehlt]: was ueber die steht, die nicht mehr dabei sind — entfernt,
  /// selbst gegangen oder unbekannt. Das weiss nur der Aufrufer; der Stand
  /// selbst sagt es nicht.
  static List<GruppenHinweis> zwischen(Gruppe alt, Gruppe neu, DateTime zeit,
          {String? nach, GruppenHinweisArt fehlt = GruppenHinweisArt.entfernt}) =>
      [
        for (final m in alt.mitglieder)
          if (!neu.mitglieder.contains(m))
            GruppenHinweis(fehlt, zeit, wer: m, nach: nach),
        if (neu.admin != alt.admin)
          GruppenHinweis(GruppenHinweisArt.uebernommen, zeit, wer: neu.admin, nach: nach),
        for (final m in neu.mitglieder)
          if (!alt.mitglieder.contains(m))
            GruppenHinweis(GruppenHinweisArt.hinzugefuegt, zeit,
                wer: m, nach: nach, von: neu.admin),
        if (neu.name != alt.name)
          GruppenHinweis(GruppenHinweisArt.umbenannt, zeit, name: neu.name, nach: nach),
      ];

  /// Die erste Zeile einer Gruppe, die [ich] gerade erst bekommen hat: wer
  /// sie angelegt oder mich hinzugefuegt hat.
  ///
  /// "ANGELEGT" NUR BEI DER ERSTEN FASSUNG: danach koennte der Verwalter
  /// gewechselt haben, und dann waere es der Falsche.
  static GruppenHinweis neuBeiMir(Gruppe g, String ich, DateTime zeit) =>
      g.version == 1
          ? GruppenHinweis(GruppenHinweisArt.angelegt, zeit, wer: g.admin)
          : GruppenHinweis(GruppenHinweisArt.hinzugefuegt, zeit,
              wer: ich, von: g.admin);

  /// Nur, was juenger ist als [frist] — die Loeschfrist der Unterhaltung.
  /// Wer "loescht sich nach einer Stunde" einstellt, meint auch diese Zeilen.
  /// null oder [Duration.zero]: alles bleibt.
  static List<GruppenHinweis> juengerAls(
      List<GruppenHinweis> liste, Duration? frist, DateTime jetzt) {
    if (frist == null || frist <= Duration.zero) return liste;
    final grenze = jetzt.subtract(frist);
    return [for (final h in liste) if (h.zeit.isAfter(grenze)) h];
  }

  /// [liste] mit [neue] dahinter: hoechstens [maxJeGruppe], die neuesten,
  /// und nur, was die [frist] noch nicht abgeloest hat.
  static List<GruppenHinweis> dazu(
      List<GruppenHinweis> liste, List<GruppenHinweis> neue,
      {Duration? frist, required DateTime jetzt}) {
    final alle = juengerAls([...liste, ...neue], frist, jetzt);
    return alle.length <= maxJeGruppe
        ? alle
        : alle.sublist(alle.length - maxJeGruppe);
  }

  /// [wer] hat die Gruppe selbst verlassen: sagt der letzte Hinweis ueber ihn
  /// "entfernt" (oder "nicht mehr dabei"), wird daraus "verlassen". Gibt die
  /// neue Liste zurueck, oder null, wenn nichts zu aendern ist.
  ///
  /// WARUM. Wer geht, schickt den Austritt an alle, und der Admin verkuendet
  /// danach einen Stand ohne ihn. Beides kommt von zwei Absendern und damit
  /// in beliebiger Reihenfolge. Kommt der Stand zuerst, sieht er aus wie ein
  /// Entfernen — der Austritt, der danach eintrifft, stellt es richtig.
  ///
  /// NUR EIN AUSTRITT, DER VORHER ABGESCHICKT WURDE ([gesendet], die Uhr des
  /// Absenders, mit [uhrVorlauf] Spielraum). Wer entfernt wurde und danach
  /// noch einen Austritt hinterherschickt, macht aus dem Entfernen kein
  /// freiwilliges Gehen.
  static List<GruppenHinweis>? alsVerlassen(
      List<GruppenHinweis> liste, String wer, {DateTime? gesendet}) {
    for (var i = liste.length - 1; i >= 0; i--) {
      final h = liste[i];
      // Eine Behauptung ueber die Verwaltung sagt nichts ueber Kommen und Gehen.
      if (h.wer != wer || h.art == GruppenHinweisArt.zweiterVerwalter) continue;
      if (h.art != GruppenHinweisArt.entfernt &&
          h.art != GruppenHinweisArt.nichtMehrDabei) {
        return null;
      }
      if (gesendet != null && gesendet.isAfter(h.zeit.add(uhrVorlauf))) {
        return null;
      }
      return [
        ...liste.sublist(0, i),
        GruppenHinweis(GruppenHinweisArt.verlassen, h.zeit, wer: wer, nach: h.nach),
        ...liste.sublist(i + 1),
      ];
    }
    return null;
  }

  /// Ordnet [hinweise] zwischen [nachrichten] ein, beide in der Reihenfolge
  /// der Anzeige. Das Ergebnis hat `nachrichten.length + 1` Eintraege:
  /// Eintrag i steht VOR Nachricht i, der letzte hinter allen.
  ///
  /// HINTER DIE NACHRICHT [nach], wenn sie dasteht. Sonst (fuer mich
  /// geloescht, abgelaufen, nicht geladen) nach der Zeit: vor die erste
  /// Nachricht, die spaeter ist. Die Hinweise behalten dabei ihre
  /// Reihenfolge.
  ///
  /// [gekappt]: vom Verlauf sind nur die neuesten Nachrichten geladen. Was
  /// VOR der ersten geladenen stand, faellt dann weg — oben ueber einem
  /// Verlauf, zu dem es nicht gehoert, waere es eine falsche Auskunft.
  static List<List<GruppenHinweis>> einordnen(
      List<Message> nachrichten, List<GruppenHinweis> hinweise,
      {bool gekappt = false}) {
    final n = nachrichten.length;
    final plaetze = List.generate(n + 1, (_) => <GruppenHinweis>[]);
    if (hinweise.isEmpty) return plaetze;
    final stelle = {for (var i = 0; i < n; i++) nachrichten[i].id: i};
    var vorige = 0;
    for (final h in hinweise) {
      final anker = h.nach == null ? null : stelle[h.nach];
      int platz;
      if (h.nach == null) {
        if (gekappt && n > 0) continue;
        platz = 0;
      } else if (anker != null) {
        platz = anker + 1;
      } else {
        final i = nachrichten.indexWhere((m) => m.timestamp.isAfter(h.zeit));
        platz = i < 0 ? n : i;
        if (gekappt && platz == 0 && n > 0) continue;
      }
      platz = math.max(platz, vorige);
      vorige = platz;
      plaetze[platz].add(h);
    }
    return plaetze;
  }
}
