// app_state_verlauf.dart — was AppState vom Verlauf einer Unterhaltung haelt:
// wie viel geladen ist, das Nachladen der aelteren, wo die neuen anfangen und
// wohin gesprungen werden soll.
//
// BIS 2.2.0 ZEIGTE JEDER CHAT NUR DIE LETZTEN 50 NACHRICHTEN. Alles davor lag
// zwar in der Datenbank, war aber nicht zu erreichen, und die App sagte auch
// nicht, dass da noch mehr ist.
//
// GELADEN WIRD IMMER VOM ENDE HER, und beim Nachladen einfach mehr davon
// (100 statt 50). Stueckweise anzuhaengen spart zwar Lesen, dafuer koennten
// Stuecke und Speicher auseinanderlaufen, wenn dazwischen etwas verfaellt,
// bearbeitet oder geloescht wird. So steht hier immer genau das, was gerade
// in der Datenbank steht.
//
// Ein Mixin in eigener Datei und nicht noch mehr in app_state.dart, damit die
// Regeln an einer Stelle beisammen sind.

import 'dart:math' show max;

import 'package:flutter/foundation.dart';

import 'core/messenger_core.dart';

mixin VerlaufLaden on ChangeNotifier {
  MessengerCore get core;
  Map<String, List<Message>> get verlaeufe;
  bool get gesperrt;
  Map<String, int> get ungelesen;
  String? get offeneUnterhaltung;

  /// So viele Nachrichten kommen beim Oeffnen und bei jedem Nachladen dazu.
  static const int schub = 50;

  /// Mehr holt das Oeffnen nie auf einmal, auch wenn mehr ungelesen ist.
  static const int _hoechstensBeimOeffnen = 500;

  /// Unterhaltungen, vor deren geladenem Teil noch etwas steht.
  final Set<String> _aelteresDa = {};

  /// Wo gerade nachgeladen wird — einmal genuegt.
  final Set<String> _laedtAeltere = {};

  /// Einzelne aeltere Nachrichten, die vor dem geladenen Teil stehen und
  /// trotzdem gezeigt werden: angeheftete und die, auf die jemand antwortet.
  final Map<String, List<Message>> _nachgeholt = {};

  /// Ob es in [id] noch aeltere Nachrichten gibt, als gerade geladen sind.
  bool hatAeltere(String id) => verlaeufe.containsKey(id) && _aelteresDa.contains(id);

  /// So viele holt ein erneutes Lesen: nie weniger, als schon da sind. Sonst
  /// schrumpfte der Verlauf unter dem Lesenden wieder auf 50, sobald jemand
  /// eine Reaktion setzt.
  int geladeneMenge(String id) {
    final n = verlaeufe[id]?.length ?? 0;
    return n > schub ? n : schub;
  }

  /// Wie viele das Oeffnen holt: alles Ungelesene und etwas davor, damit die
  /// Linie "Neue Nachrichten" im geladenen Teil liegt.
  int mengeBeimOeffnen(String id) {
    final n = ((ungelesen[id] ?? 0) + 20).clamp(schub, _hoechstensBeimOeffnen);
    return id == offeneUnterhaltung ? max(n, geladeneMenge(id)) : n;
  }

  /// Liest [id] neu in [verlaeufe]: genau die neuesten [menge], oder ohne
  /// [menge] alles, was schon da war, und [mehr] aeltere davor. Meldet nichts;
  /// das tut, wer es ruft.
  Future<void> holeVerlauf(String id, {int? menge, int mehr = 0}) async {
    final bekannt = {
      if (menge == null)
        for (final m in verlaeufe[id] ?? const <Message>[]) m.id,
    };
    var neue = 0;
    for (var versuch = 0; versuch < 8; versuch++) {
      final vorher = verlaeufe[id];
      // JEDES MAL NEU GERECHNET: lief ein zweites Lesen nebenher, ist
      // inzwischen womoeglich mehr da als vorhin, und das darf nicht wieder
      // herausfallen.
      final wieViele = (menge ?? geladeneMenge(id) + mehr) + neue;
      final liste = List.of(await core.getMessages(id, limit: wieViele));
      // WAS INZWISCHEN DAZUKAM, KOMMT OBENDRAUF. Nach einem Funkloch stroemen
      // schnell hundert Nachrichten herein; mit der Zahl vom Anfang fielen
      // dafuer hundert aeltere hinten heraus, die gerade jemand liest.
      final dazu = bekannt.isEmpty
          ? 0
          : liste.reversed.takeWhile((m) => !bekannt.contains(m.id)).length;
      if (dazu > neue && liste.length >= wieViele && versuch < 7) {
        neue = dazu;
        continue;
      }
      final da = {for (final m in liste) m.id};
      final fehlen = {
        for (final m in liste)
          if (m.antwortAuf != null && !da.contains(m.antwortAuf)) m.antwortAuf!,
      };
      // Reicht die Liste bis zum Anfang, gibt es davor auch nichts zu holen.
      final aelteresDa = liste.length >= wieViele;
      final einzelne = aelteresDa ? await core.getEinzelne(id, fehlen) : const <Message>[];
      // Inzwischen zugesperrt: nichts Entschluesseltes mehr ablegen.
      if (gesperrt) return;
      if (!identical(verlaeufe[id], vorher)) {
        // Inzwischen geloescht — nicht wiederbeleben.
        if (!verlaeufe.containsKey(id)) return;
        // Inzwischen kam etwas dazu, das in [liste] fehlen kann. Nochmal.
        if (versuch < 7) continue;
        // Es stroemt immer weiter: dann das Neue von Hand anhaengen.
        final alt = {for (final m in vorher ?? const <Message>[]) m.id};
        liste.addAll(verlaeufe[id]!
            .where((m) => !alt.contains(m.id) && !da.contains(m.id)));
      }
      verlaeufe[id] = liste;
      _nachgeholt[id] = [for (final m in einzelne) if (!da.contains(m.id)) m];
      aelteresDa ? _aelteresDa.add(id) : _aelteresDa.remove(id);
      return;
    }
  }

  /// Haengt eine eingetroffene Nachricht an. NICHT DOPPELT: sie steht schon in
  /// der Datenbank, bevor sie hier ankommt, und kann dazwischen mitgelesen
  /// worden sein. Eine neue Liste statt `.add`: die alte kann vom Kern stammen
  /// und unveraenderlich sein.
  void haengeAn(Message m) {
    final liste = verlaeufe[m.chatId] ?? const <Message>[];
    if (liste.any((x) => x.id == m.id && x.senderId == m.senderId)) return;
    verlaeufe[m.chatId] = [...liste, m];
  }

  /// Holt die naechsten aelteren Nachrichten dazu — beim Hochscrollen.
  Future<void> ladeAeltere(String id) async {
    if (!hatAeltere(id) || !_laedtAeltere.add(id)) return;
    try {
      await holeVerlauf(id, mehr: schub);
      notifyListeners();
    } on MessengerException {
      // Gerade gesperrt oder die Unterhaltung geloescht: nichts zu holen.
    } finally {
      _laedtAeltere.remove(id);
    }
  }

  /// Vergisst alles, was von [id] geladen ist.
  void vergissVerlauf(String id) {
    verlaeufe.remove(id);
    _aelteresDa.remove(id);
    _nachgeholt.remove(id);
    neuAb.remove(id);
  }

  /// Nimmt aus dem Geladenen heraus, was [um] trifft. true: es war etwas da.
  bool vergissAbgelaufeneVerlaeufe(bool Function(Message) um) {
    var weg = false;
    for (final ablage in [verlaeufe, _nachgeholt]) {
      for (final id in ablage.keys.toList()) {
        if (!ablage[id]!.any(um)) continue;
        ablage[id] = [for (final m in ablage[id]!) if (!um(m)) m];
        weg = true;
      }
    }
    return weg;
  }

  /// Beim Sperren und Loeschen. [_nachgeholt] ist Klartext wie [verlaeufe].
  void vergissVerlaufStand() {
    _aelteresDa.clear();
    _nachgeholt.clear();
    neuAb.clear();
    sprung = null;
  }

  // ═══════════════════════════════════════════════ Zitate und Angeheftetes

  /// Die Nachricht, auf die [m] antwortet — oder null, wenn es sie hier nicht
  /// (mehr) gibt. Auch eine, die vor dem geladenen Teil steht: bis 2.2.0
  /// behauptete die Blase dann, die Nachricht sei nicht mehr da.
  Message? bezugVon(Message m) {
    final ziel = m.antwortAuf;
    if (ziel == null) return null;
    return _finde(verlaeufe[m.chatId], ziel) ?? _finde(_nachgeholt[m.chatId], ziel);
  }

  /// [m], wie sie jetzt dasteht. Wer sie sich vorhin gemerkt hat (Antwortleiste, offenes
  /// Menue), hat den Stand von vorhin.
  Message jetzt(Message m) => [...?_nachgeholt[m.chatId], ...?verlaeufe[m.chatId]]
      .lastWhere((x) => x.id == m.id && x.senderId == m.senderId, orElse: () => m);

  static Message? _finde(List<Message>? liste, String id) {
    for (final m in liste ?? const <Message>[]) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// Eine neue Antwort auf etwas, das vor dem geladenen Teil steht: die
  /// Nachricht dazu nachholen. Tut sonst nichts.
  Future<void> holeFehlendenBezug(Message m) async {
    if (m.antwortAuf == null || bezugVon(m) != null || !hatAeltere(m.chatId)) return;
    try {
      final gefunden = await core.getEinzelne(m.chatId, {m.antwortAuf!});
      if (gesperrt || !verlaeufe.containsKey(m.chatId)) return;
      _nachgeholt[m.chatId] = [
        ...?_nachgeholt[m.chatId],
        ...gefunden.where((x) => x.id == m.antwortAuf),
      ];
      notifyListeners();
    } on MessengerException {
      // Dann sagt die Blase, dass die Nachricht nicht da ist.
    }
  }

  /// Die angehefteten Nachrichten einer Unterhaltung, zuletzt angeheftete
  /// zuerst — auch wenn sie laengst vor dem geladenen Teil stehen.
  List<Message> angeheftete(String chatId) => [
        for (final m in [...?_nachgeholt[chatId], ...?verlaeufe[chatId]])
          if (m.angeheftetAm != null && !m.widerrufen) m,
      ]..sort((a, b) => b.angeheftetAm!.compareTo(a.angeheftetAm!));

  // ═════════════════════════════════════════════ Die Linie "Neue Nachrichten"

  /// Unterhaltung → Kennung der ersten Nachricht, die beim Oeffnen neu war.
  /// Sie bleibt stehen, solange der Chat offen ist, und geht mit der ersten
  /// eigenen Antwort: wer antwortet, hat gelesen.
  final Map<String, String> neuAb = {};

  /// Zu rufen, sobald der Verlauf geladen ist und BEVOR der Zaehler auf null
  /// geht. Rueckgabe: ob es eine neue Linie gibt.
  bool merkeNeuAb(String id) {
    zurueckUm = null;
    var rest = ungelesen[id] ?? 0;
    if (rest == 0) {
      // Dieselbe Unterhaltung noch einmal geoeffnet: die Linie bleibt.
      if (id != offeneUnterhaltung) neuAb.remove(id);
      return false;
    }
    neuAb.remove(id);
    for (final m in (verlaeufe[id] ?? const <Message>[]).reversed) {
      if (m.isMine || --rest > 0) continue;
      neuAb[id] = m.id;
      return true;
    }
    // Mehr Ungelesenes, als geladen ist: lieber keine Linie als eine falsche.
    return false;
  }

  /// Der Chat geht an der ersten neuen Nachricht auf, nicht dahinter. Bis
  /// 25.12.2026 stand man bei vielen neuen ganz unten, sah von der Linie nichts
  /// und uebersah den Anfang (Funktionstest, B-010).
  void springeZumNeuen(String id) => sprung = (
        chatId: id,
        nachrichtId: neuAb[id]!,
        nr: ++_sprungNr,
        zumNeuen: true,
      );

  /// Zu rufen, BEVOR [m] als ungelesen gezaehlt wird: die erste, die kommt,
  /// waehrend niemand hinsieht, bekommt die Linie.
  void merkeErsteNeue(Message m) {
    if ((ungelesen[m.chatId] ?? 0) == 0) neuAb[m.chatId] = m.id;
  }

  /// Seit wann die App wieder vorn ist — bis klar ist, ob in der offenen
  /// Unterhaltung noch etwas nachkommt.
  DateTime? zurueckUm;

  /// Zu rufen fuer eine Nachricht, die in den offenen Chat kommt, waehrend
  /// jemand hinsieht. Android trennt die Leitung im Hintergrund oft; was in der
  /// Zeit geschrieben wurde, kommt dann erst NACH dem Zurueckkommen und galt
  /// sofort als gelesen — ohne Linie (Nachttest r5, 22.12.2026). Die erste
  /// entscheidet: ist sie von jetzt, wartete nichts.
  void merkeNachzuegler(Message m) {
    final um = zurueckUm;
    if (um == null) return;
    zurueckUm = null;
    if (m.timestamp.isBefore(um)) neuAb[m.chatId] = m.id;
  }

  /// Die letzten [wieViele] Nachrichten, ohne sie abzulegen — fuer das
  /// Meldeblatt, das auch ohne geoeffneten Chat aufgeht. Bei einer Anfrage
  /// gibt es noch keinen Verlauf; dann ist die Liste leer.
  Future<List<Message>> letzteNachrichten(String id, int wieViele) async {
    try {
      return await core.getMessages(id, limit: wieViele);
    } on MessengerException {
      return const [];
    }
  }

  // ═══════════════════════════════════════════════ Sprung zu einer Nachricht

  /// Wohin die offene Unterhaltung springen soll. Die Liste nimmt es an sich
  /// und meldet es mit [sprungGenommen].
  /// [zumNeuen]: an den oberen Rand und ohne Leuchten.
  ({String chatId, String nachrichtId, int nr, bool zumNeuen})? sprung;
  int _sprungNr = 0;

  void sprungGenommen(int nr) {
    if (sprung?.nr == nr) sprung = null;
  }

  /// Laedt so weit zurueck, bis [nachrichtId] dabei ist, und noch etwas davor,
  /// damit sie nicht ganz oben klebt. false: die gibt es nicht mehr.
  Future<bool> ladeBisNachricht(String chatId, String nachrichtId) async {
    int stelle() => (verlaeufe[chatId] ?? const <Message>[])
        .indexWhere((m) => m.id == nachrichtId);
    if (stelle() < 0) {
      await holeVerlauf(chatId, menge: mengeBeimOeffnen(chatId));
    }
    // Verdoppeln statt Schritt fuer Schritt: bei zehntausend Nachrichten sind
    // das acht Laeufe und nicht zweihundert.
    while (stelle() < 0 && hatAeltere(chatId)) {
      await holeVerlauf(chatId, mehr: geladeneMenge(chatId));
    }
    if (stelle() < 0) return false;
    if (stelle() < schub && hatAeltere(chatId)) {
      await holeVerlauf(chatId, mehr: schub);
    }
    return true;
  }

  /// Meldet den Sprung an, sobald die Nachricht geladen ist.
  void springeZu(String chatId, String nachrichtId) {
    sprung = (
        chatId: chatId, nachrichtId: nachrichtId, nr: ++_sprungNr, zumNeuen: false);
    notifyListeners();
  }
}
