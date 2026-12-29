// models.dart — shared data models + enums for the BitDM messenger core.
//
// PURE DART (no Flutter imports) so it runs in unit tests and background
// isolates. FROZEN v1 contract: change only by agreement between
// Person A (UI) and Person B (core).

import 'dart:convert';

/// Delivery lifecycle of a single message.
enum MessageStatus {
  sending, // created locally, not yet handed to the network
  sent, // accepted by the relay server
  delivered, // delivered to the recipient device
  read, // recipient opened the chat (only if read receipts are on)
  failed; // permanently failed (encryption / network / no session)

  /// Ob die Nachricht dieses Geraet verlassen hat. Erst damit beginnt die Zeit
  /// einer verschwindenden Nachricht ([Message.mitStatus]).
  bool get istDraussen => this == sent || this == delivered || this == read;
}

/// Was eine Nachricht ist.
///
/// Die Reihenfolge ist Teil des Datenbankformats — sie wird als Zahl
/// gespeichert. Neues kommt HINTEN dazu, nie dazwischen.
enum MessageKind {
  text,

  /// Ein Anhang. Im `text` steht der angezeigte Name, nicht die Anleitung —
  /// die liegt in der Tabelle `anhaenge` und ist bei einer grossen Datei rund
  /// 23 KB. Sie beim Anzeigen einer Unterhaltung mitzuschleppen waere Arbeit
  /// fuer nichts.
  anhang,

  /// Eine Umfrage. Im `text` steht [Umfrage.alsText] — Frage, Antworten und
  /// ob mehrere gewaehlt werden duerfen. Die Stimmen stehen daneben.
  umfrage,

  /// Eine Zahlungsanfrage. Im `text` steht Zahlungsanfrage.alsJson
  /// (lib/core/zahlung/zahlungsanfrage.dart), geprueft beim Empfang.
  ///
  /// KEIN NEUES SCHEMA: die Art steht als Zahl in einer Spalte, die es schon
  /// gibt. Eine aeltere App, die eine Sicherung mit dieser Zahl einspielte,
  /// kaeme mit `MessageKind.values[3]` nicht zurecht — deshalb schreibt die
  /// Sicherung sie als Text mit der lesbaren Fassung (ChatRepository
  /// sicherungsInhalt) und legt die Daten daneben.
  zahlung,

  /// Ein Zahlungsbeleg (Zahlungsbeleg.alsJson). Dieselben Regeln wie bei
  /// [zahlung]: kein neues Schema, in der Sicherung als Text.
  zahlungsbeleg,
}

/// Eine Umfrage: Frage, zwei bis zehn Antworten, Einzel- oder Mehrfachwahl.
///
/// UNVERAENDERLICH NACH DEM ABSENDEN. Die Stimmen beziehen sich auf die
/// Stellen der Antworten; eine nachtraeglich umsortierte oder umbenannte
/// Antwort liesse jede abgegebene Stimme etwas anderes bedeuten.
class Umfrage {
  const Umfrage(this.frage, this.optionen,
      {this.mehrfach = false, this.beendetAm});

  final String frage;
  final List<String> optionen;
  final bool mehrfach;

  /// Seit wann keine Stimme mehr zaehlt — null, solange sie laeuft. Setzt nur,
  /// wer sie gestellt hat (MessengerCore.beendeUmfrage). Aeltere Fassungen
  /// ueberlesen das Feld: dort laesst sich weiter tippen, gezaehlt wird es
  /// hier nicht.
  final DateTime? beendetAm;

  /// Dieselbe Umfrage, beendet zum Zeitpunkt [am].
  Umfrage beendet(DateTime am) =>
      Umfrage(frage, optionen, mehrfach: mehrfach, beendetAm: am.toUtc());

  static const int minOptionen = 2;
  static const int maxOptionen = 10;
  static const int maxFrage = 300;
  static const int maxOption = 120;

  String alsText() => jsonEncode({
        'f': frage,
        'o': optionen,
        if (mehrfach) 'm': true,
        if (beendetAm != null) 'z': beendetAm!.toUtc().millisecondsSinceEpoch,
      });

  /// Liest eine Umfrage — oder null, wenn der Text keine taugliche ist. Er
  /// kommt von draussen: Laengen und Anzahl werden hier begrenzt, nicht erst
  /// in der Anzeige.
  static Umfrage? lies(String text) {
    final Object? j;
    try {
      j = jsonDecode(text);
    } on FormatException {
      return null;
    }
    if (j is! Map) return null;
    final f = j['f'];
    final o = j['o'];
    final m = j['m'];
    if (f is! String || f.trim().isEmpty || f.length > maxFrage) return null;
    if (o is! List || o.length < minOptionen || o.length > maxOptionen) {
      return null;
    }
    final optionen = <String>[];
    for (final x in o) {
      if (x is! String || x.trim().isEmpty || x.length > maxOption) return null;
      optionen.add(x);
    }
    if (m != null && m is! bool) return null;
    final z = j['z'];
    return Umfrage(f, optionen,
        mehrfach: m == true,
        // Ausserhalb dessen, was DateTime annimmt, gilt es als nicht da.
        beendetAm: z is int && z > 0 && z < 8640000000000000
            ? DateTime.fromMillisecondsSinceEpoch(z, isUtc: true)
            : null);
  }

  /// Ob [auswahl] eine erlaubte Stimme ist. Leer heisst "zurueckgezogen".
  bool gueltig(List<int> auswahl) =>
      auswahl.toSet().length == auswahl.length &&
      auswahl.every((i) => i >= 0 && i < optionen.length) &&
      (mehrfach || auswahl.length <= 1);
}

/// Eine Gruppe: ein Name, ein Admin, bis zu [maxMitglieder] Mitglieder.
///
/// ═══════════════════════════════════════════════════ WIE GRUPPEN REISEN
///
/// OHNE GRUPPENSCHLUESSEL. Eine Gruppennachricht ist die gewoehnliche
/// Nutzlast, eingepackt mit der Gruppenkennung, und geht einzeln ueber die
/// Zweiersitzung an jedes Mitglied — so machten es Signals erste Gruppen und
/// Sessions "Closed Groups". Es gibt dafuer keine neue Kryptografie und
/// keinen Server, der die Mitglieder kennt: der Relay sieht nur Einzelpost.
///
/// DER PREIS ist ein Umschlag je Mitglied und Geraet. Der Relay bremst bei
/// 180 im Schub und 6 je Sekunde (relay_server.py MSG_CAPACITY/REFILL); bei
/// 20 Mitgliedern mit im Schnitt anderthalb Geraeten sind das rund 30 je
/// Nachricht — sechs schnell hintereinander, danach eine alle fuenf Sekunden.
/// Deshalb 20 und nicht 1000. Groessere Gruppen braeuchten Sender-Keys wie bei
/// Signal heute; das ist ein eigenes Vorhaben.
///
/// NUR DER ADMIN aendert die Mitgliederliste, jede Aenderung mit einer
/// hoeheren [version]. Austreten darf jeder selbst. Tritt der Admin aus,
/// wird das naechste Mitglied der Liste Admin ([nachfolger]).
/// FERNLOESCHUNG DURCH VERTRAUENSKONTAKTE (k von n).
///
/// Wofuer: das Telefon ist weg oder beschlagnahmt, und der Besitzer kommt
/// nicht mehr heran. Dann koennen Menschen, denen er vertraut, es loeschen
/// lassen — aber nur gemeinsam.
///
/// DIE BREMSEN gegen Missbrauch, alle zugleich:
///   * nur Kontakte, die der Besitzer ausdruecklich eingetragen hat;
///   * mindestens [schwelle] (>= 2) VERSCHIEDENE von ihnen, binnen 24 Stunden;
///   * danach [verzug] Countdown mit dauerhafter Benachrichtigung, in dem
///     der Besitzer (nach dem Entsperren) abbrechen kann.
class Fernloeschung {
  const Fernloeschung({
    this.an = false,
    this.schwelle = 2,
    this.vertraute = const [],
    this.anfragen = const {},
    this.faellig,
  });

  final bool an;
  final int schwelle;
  final List<String> vertraute;

  /// Wer wann gebeten hat (ms seit Epoche).
  final Map<String, int> anfragen;

  /// Wann geloescht wird, oder null, solange nichts ausgeloest ist.
  final DateTime? faellig;

  static const verzug = Duration(minutes: 10);
  static const fenster = Duration(hours: 24);

  /// Wie weit die Uhr eines Vertrauenskontakts VORgehen darf. Eine Anfrage,
  /// die angeblich weiter aus der Zukunft kommt, zaehlt nicht — sonst liesse
  /// sie sich "vorausdatieren" und galte laenger als 24 Stunden.
  static const uhrVorlauf = Duration(minutes: 10);

  Fernloeschung copyWith({bool? an, int? schwelle, List<String>? vertraute,
          Map<String, int>? anfragen, DateTime? faellig, bool ohneFaellig = false}) =>
      Fernloeschung(
        an: an ?? this.an,
        schwelle: schwelle ?? this.schwelle,
        vertraute: vertraute ?? this.vertraute,
        anfragen: anfragen ?? this.anfragen,
        faellig: ohneFaellig ? null : (faellig ?? this.faellig),
      );

  Map<String, Object?> alsJson() => {
        'an': an,
        'k': schwelle,
        'v': vertraute,
        'a': anfragen,
        if (faellig != null) 'f': faellig!.millisecondsSinceEpoch,
      };

  static Fernloeschung ausJson(Map<String, Object?> j) => Fernloeschung(
        an: j['an'] == true,
        schwelle: (j['k'] as int?) ?? 2,
        vertraute: ((j['v'] as List?) ?? const []).cast<String>(),
        anfragen: ((j['a'] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, v as int)),
        faellig: j['f'] == null ? null : DateTime.fromMillisecondsSinceEpoch(j['f'] as int, isUtc: true),
      );

  /// Nimmt die Anfrage von [von] auf. Gibt den neuen Stand zurueck — mit
  /// [faellig], wenn damit genug zusammenkommen. Anfragen von Fremden, bei
  /// ausgeschaltetem Schutz oder nach der Ausloesung aendern nichts.
  ///
  /// [gesendet] ist der Zeitstempel des ABSENDERS (Payload.sentAt). Das
  /// 24-Stunden-Fenster zaehlt ab dort und nicht ab der Ankunft: bis
  /// 25.09.2026 zaehlte die Ankunft, und eine Anfrage, die zwei Wochen beim
  /// Relay lag (oder die jemand so lange zurueckhielt), galt beim Eintreffen
  /// als frisch — zwei solche zusammen loesten die Loeschung aus, obwohl die
  /// Bitten Tage auseinanderlagen. Zu alt oder zu weit in der Zukunft
  /// ([uhrVorlauf]) zaehlt nicht. Fehlt er, gilt [jetzt] (fruehere Aufrufer).
  Fernloeschung nimmAnfrage(String von, DateTime jetzt, {DateTime? gesendet}) {
    if (!an || !vertraute.contains(von) || faellig != null) return this;
    final wann = (gesendet ?? jetzt).toUtc();
    if (wann.isAfter(jetzt.add(uhrVorlauf)) ||
        wann.isBefore(jetzt.subtract(fenster))) {
      return this;
    }
    final grenze = jetzt.subtract(fenster).millisecondsSinceEpoch;
    // Eine Uhr, die im Rahmen vorgeht, wird auf "jetzt" gekappt — sonst hielte
    // sich ihre Anfrage bis zu zehn Minuten laenger im Fenster.
    final gezaehlt = wann.isAfter(jetzt) ? jetzt : wann;
    final neu = {
      for (final e in anfragen.entries)
        if (e.value >= grenze && vertraute.contains(e.key)) e.key: e.value,
      von: gezaehlt.millisecondsSinceEpoch,
    };
    final genug = neu.length >= schwelle && schwelle >= 2;
    return copyWith(anfragen: neu, faellig: genug ? jetzt.add(verzug) : null);
  }
}

/// Eine blockierte Adresse (seit Dezember 2026, Paket "blockieren",
/// winget-Richtlinie 2.12).
///
/// NUR AUF DIESEM GERAET. Die Liste liegt in der verschluesselten Datenbank;
/// weder der Relay noch die Gegenstelle noch die eigenen anderen Geraete
/// erfahren davon. Was von der Adresse kommt, verwirft der Kern still: nichts
/// wird gespeichert, nichts gemeldet, und es geht keine Quittung zurueck.
class BlockierteAdresse {
  const BlockierteAdresse(
      {required this.adresse, required this.seit, this.name});

  /// Die Adresse in Normalform.
  final String adresse;

  /// Wann blockiert wurde (UTC).
  final DateTime seit;

  /// Der lokale Name, den der Kontakt beim Blockieren hatte. Der Kontakt
  /// selbst ist danach weg — ohne diesen Namen stuende in der Liste nur
  /// noch eine Adresse.
  final String? name;

  Map<String, Object?> alsJson() => {
        'a': adresse,
        't': seit.toUtc().millisecondsSinceEpoch,
        'n': ?name,
      };

  static BlockierteAdresse ausJson(Map<String, Object?> j) => BlockierteAdresse(
      adresse: j['a']! as String,
      seit: DateTime.fromMillisecondsSinceEpoch(j['t']! as int, isUtc: true),
      name: j['n'] as String?);
}

/// Eine Verteilerliste: EINE Nachricht an mehrere Kontakte, verschickt als
/// einzelne Nachrichten. Die Empfaenger erfahren nichts voneinander — fuer sie
/// ist es eine gewoehnliche Nachricht im Einzelchat. Nur auf diesem Geraet.
class Verteiler {
  const Verteiler({required this.id, required this.name, required this.mitglieder});

  final String id;
  final String name;
  final List<String> mitglieder;

  static const maxMitglieder = 50;

  Map<String, Object?> alsJson() => {'id': id, 'n': name, 'm': mitglieder};

  static Verteiler ausJson(Map<String, Object?> j) => Verteiler(
      id: j['id']! as String,
      name: j['n']! as String,
      mitglieder: (j['m']! as List).cast<String>());
}

class Gruppe {
  const Gruppe({
    required this.id,
    required this.name,
    required this.admin,
    required this.mitglieder,
    this.version = 1,
    this.aktiv = true,
    this.angeheftet = false,
    this.archiviert = false,
    this.stumm = false,
    this.fristSekunden,
    this.verlassen = false,
    this.aufgenommen = const {},
  });

  final String id;
  final String name;
  final String admin;
  final List<String> mitglieder;
  final int version;

  /// Falsch, sobald man ausgetreten ist oder entfernt wurde. Der Verlauf
  /// bleibt lesbar; schreiben laesst sich nicht mehr.
  final bool aktiv;
  final bool angeheftet;
  final bool archiviert;
  final bool stumm;
  final int? fristSekunden;

  /// ICH bin ausgetreten (oder mein Zweitgeraet) — nicht bloss entfernt.
  ///
  /// Dann holt mich kein verkuendeter Stand zurueck, auch keiner, in dem ich
  /// noch stehe: der Admin kann den Austritt schlicht noch nicht kennen, und
  /// sein naechster Stand (etwa eine Umbenennung) fuehrte mich weiter als
  /// Mitglied. Bis 25.09.2026 machte mich genau das wieder aktiv. Eine
  /// Einladungsnachricht gibt es im Protokoll nicht; wer nach einem Austritt
  /// wieder dabei sein will, nimmt der Admin ihn ausdruecklich wieder auf
  /// ([aufgenommen]).
  final bool verlassen;

  /// In welcher Fassung der Admin ein Mitglied (zuletzt) aufgenommen hat —
  /// nur fuer die, die NACH der Gruendung dazukamen; wer fehlt, war von
  /// Anfang an dabei.
  ///
  /// DAS UNTERSCHEIDET EIN WIEDERAUFNEHMEN VON EINEM VERALTETEN STAND. Wer
  /// selbst gegangen ist ([verlassen]), steht in jedem Stand weiter als
  /// Mitglied, den ein Admin verkuendet, der den Austritt noch nicht kennt —
  /// mit der Aufnahmefassung von damals, die nicht hoeher ist als die
  /// Fassung, bei der er ging. Nimmt der Admin ihn nach dem Austritt wieder
  /// auf, steht hier die neue Fassung, und die ist hoeher. Bis 22.11.2026 gab
  /// es diese Angabe nicht: ein wieder Aufgenommener hielt sich fuer immer fuer
  /// draussen, und alle Nachrichten an ihn blieben auf einem Haken (QA-Bericht
  /// vom 18.11.2026, T1-GRP-003). Aeltere Fassungen ueberlesen das Feld; mit
  /// einem alten Admin bleibt es beim bisherigen Verhalten.
  final Map<String, int> aufgenommen;

  /// Die hoechste Fassung, die angenommen wird. Darueber waere es entweder
  /// ein Fehler oder der Versuch, die Gruppe mit einem Sprung ans Ende der
  /// Zahlen einzufrieren — danach liesse sich keine Aenderung mehr
  /// verkuenden, weil keine hoehere Fassung mehr moeglich ist.
  static const int maxVersion = 1 << 31;

  static const int maxMitglieder = 20;

  /// Wer Admin wird, wenn [admin] austritt: das Mitglied, das in der Liste
  /// nach ihm steht (am Ende wieder von vorn).
  ///
  /// OHNE NACHRICHT UND OHNE ABSTIMMUNG. Alle Mitglieder haben dieselbe Liste
  /// in derselben Reihenfolge — sie kam als ein verkuendeter Stand — und
  /// rechnen deshalb denselben Nachfolger aus. Vorher fror eine Gruppe ein,
  /// deren Admin ging: niemand konnte mehr jemanden hinzufuegen.
  static String? nachfolger(List<String> mitglieder, String admin) {
    final i = mitglieder.indexOf(admin);
    final rest = [...mitglieder]..remove(admin);
    if (rest.isEmpty) return null;
    if (i < 0) return rest.first;
    return rest[i % rest.length];
  }
  static const int maxName = 64;

  static final RegExp _kennung = RegExp(r'^g-[A-Za-z0-9_-]{22}$');

  /// Ob eine Chatkennung eine Gruppe meint. Adressen sind 56 Zeichen base32
  /// ohne Bindestrich; eine Verwechslung ist ausgeschlossen.
  static bool istGruppenId(String id) => _kennung.hasMatch(id);

  /// Was der Admin an alle Mitglieder verkuendet.
  ///
  /// `j` nur, wenn es etwas zu sagen gibt — dann sieht der Stand einer Gruppe
  /// ohne spaeter Aufgenommene Zeichen fuer Zeichen aus wie bisher.
  String standText() => jsonEncode({
        'n': name,
        'a': admin,
        'm': mitglieder,
        'v': version,
        if (aufgenommen.isNotEmpty) 'j': aufgenommen,
      });

  /// Liest einen verkuendeten Stand — oder null, wenn er nicht taugt. Kommt
  /// von draussen: jede Adresse wird geprueft, der Admin muss Mitglied sein.
  ///
  /// NUR DIE NORMALFORM (klein, ohne Leerzeichen und Bindestriche).
  /// [adresseTaugt] ist nachsichtig wie `BitdmAddress.decode`, das
  /// Formatierung fuer abgetippte Adressen hinnimmt. Hier kaeme dieselbe
  /// Person unter zwei Schreibweisen in die Liste: "ABC.." haette mit dem
  /// Absender "abc.." nichts zu tun, stuende aber als Mitglied da — und die
  /// Pruefung `mitglieder.contains(von)` ginge fuer den echten ins Leere.
  static Gruppe? lies(String id, String text,
      {required bool Function(String) adresseTaugt}) {
    if (!istGruppenId(id)) return null;
    final Object? j;
    try {
      j = jsonDecode(text);
    } on FormatException {
      return null;
    }
    if (j is! Map) return null;
    final n = j['n'];
    final a = j['a'];
    final m = j['m'];
    final v = j['v'];
    if (n is! String || n.trim().isEmpty || n.length > maxName) return null;
    if (a is! String || !_normal(a) || !adresseTaugt(a)) return null;
    if (v is! int || v < 1 || v > maxVersion) return null;
    if (m is! List || m.length < 2 || m.length > maxMitglieder) return null;
    final mitglieder = <String>[];
    for (final x in m) {
      if (x is! String ||
          !_normal(x) ||
          !adresseTaugt(x) ||
          mitglieder.contains(x)) {
        return null;
      }
      mitglieder.add(x);
    }
    if (!mitglieder.contains(a)) return null;
    // DIE AUFNAHMEFASSUNGEN, wenn es welche gibt. Nur fuer Mitglieder, nur
    // ganze Zahlen von 1 bis zur Fassung dieses Stands — eine Aufnahme in
    // einer Fassung, die es noch nicht gibt, kann kein ehrlicher Admin
    // verkuenden.
    final roh = j['j'];
    final aufgenommen = <String, int>{};
    if (roh != null) {
      if (roh is! Map) return null;
      for (final e in roh.entries) {
        final k = e.key;
        final w = e.value;
        if (k is! String || !mitglieder.contains(k)) return null;
        if (w is! int || w < 1 || w > v) return null;
        aufgenommen[k] = w;
      }
    }
    return Gruppe(
        id: id,
        name: n,
        admin: a,
        mitglieder: mitglieder,
        version: v,
        aufgenommen: aufgenommen);
  }

  /// Die Fassung, in der [mitglied] aufgenommen wurde; 1 fuer die Gruender.
  int aufgenommenIn(String mitglied) => aufgenommen[mitglied] ?? 1;

  /// [aufgenommen] ohne Eintraege fuer Adressen, die nicht in [liste] stehen.
  static Map<String, int> nurFuer(Map<String, int> aufgenommen, List<String> liste) =>
      {for (final e in aufgenommen.entries) if (liste.contains(e.key)) e.key: e.value};

  /// Dieselbe Regel wie `BitdmAddress.normalize`, nur als Frage: steht die
  /// Adresse schon so da, wie sie nach dem Normalisieren aussaehe?
  static bool _normal(String adresse) =>
      adresse == adresse.toLowerCase() && !adresse.contains(RegExp(r'[\s\-]'));

  Gruppe copyWith({
    String? name,
    String? admin,
    List<String>? mitglieder,
    int? version,
    bool? aktiv,
    bool? angeheftet,
    bool? archiviert,
    bool? stumm,
    Object? fristSekunden = _unveraendert,
    bool? verlassen,
    Map<String, int>? aufgenommen,
  }) =>
      Gruppe(
        id: id,
        name: name ?? this.name,
        admin: admin ?? this.admin,
        mitglieder: mitglieder ?? this.mitglieder,
        version: version ?? this.version,
        aktiv: aktiv ?? this.aktiv,
        angeheftet: angeheftet ?? this.angeheftet,
        archiviert: archiviert ?? this.archiviert,
        stumm: stumm ?? this.stumm,
        fristSekunden: identical(fristSekunden, _unveraendert)
            ? this.fristSekunden
            : fristSekunden as int?,
        verlassen: verlassen ?? this.verlassen,
        aufgenommen: aufgenommen ?? this.aufgenommen,
      );
}

/// Wer in einer Umfrage was gewaehlt hat: Adresse → Stellen der Antworten.
typedef Stimmen = Map<String, List<int>>;

/// Was auf DIESEM Telefon von einem Anhang vorliegt.
///
/// Ortsgebunden: der Zustand reist nie mit. Auf einem wiederhergestellten
/// Geraet steht wieder [angekuendigt], und das ist richtig — die Datei liegt
/// dort ja auch nicht.
enum AnhangZustand {
  /// Die Anleitung ist da, geholt wurde noch nichts.
  angekuendigt,

  /// Wird gerade geholt.
  laedt,

  /// Liegt lokal, unter [AnhangEintrag.pfad].
  da,

  /// Ein Versuch ist gescheitert. Wiederholen kann helfen.
  gescheitert,

  /// Im Lager nicht mehr da — abgelaufen (14 Tage) oder schon weggeworfen.
  ///
  /// EIGENER ZUSTAND und nicht [gescheitert]: die Oberflaeche muss darauf
  /// etwas anderes sagen. "Noch einmal versuchen" waere hier eine Luege.
  weg,

  /// Eine Einmal-Ansicht, die angesehen wurde. Die Datei ist geloescht; es
  /// bleibt nur die Blase, die sagt, dass hier etwas war.
  verbraucht,
}

/// Was die Oberflaeche ueber einen Anhang wissen muss, ohne die Anleitung zu
/// lesen.
class AnhangEintrag {
  const AnhangEintrag({
    required this.messageId,
    required this.chatId,
    required this.senderId,
    required this.name,
    required this.groesse,
    required this.zustand,
    this.pfad,
    this.einmal = false,
  });

  /// Einmal-Ansicht: einmal oeffnen, danach weg — auch nicht in der Sicherung.
  final bool einmal;

  final String messageId;
  final String chatId;
  final String senderId;

  /// Schon gesaeubert (siehe AnhangEmpfang.sichererName) — er kam von der
  /// Gegenstelle.
  final String name;

  /// Groesse der Datei im Klartext.
  final int groesse;

  final AnhangZustand zustand;

  /// Nur bei [AnhangZustand.da] gesetzt.
  final String? pfad;

  AnhangEintrag copyWith({AnhangZustand? zustand, String? pfad}) =>
      AnhangEintrag(
        messageId: messageId,
        chatId: chatId,
        senderId: senderId,
        name: name,
        groesse: groesse,
        zustand: zustand ?? this.zustand,
        pfad: pfad ?? this.pfad,
        einmal: einmal,
      );
}

/// Fortschritt beim Holen oder Schicken eines Anhangs.
class AnhangFortschritt {
  const AnhangFortschritt({
    required this.messageId,
    required this.chatId,
    required this.fertigeBytes,
    required this.gesamtBytes,
  });

  final String messageId;
  final String chatId;
  final int fertigeBytes;
  final int gesamtBytes;

  double get anteil => gesamtBytes == 0 ? 0 : fertigeBytes / gesamtBytes;
}

/// State of the link to the relay/key server.
enum ConnectionState { disconnected, connecting, online, error }

/// Where a contact sits in the request/accept handshake.
enum ContactState {
  outgoingPending, // we sent a request, waiting for them
  incomingPending, // they sent us a request, waiting for our accept
  active, // both sides confirmed; messaging allowed
}

/// Kinds of asynchronous contact events pushed to the UI.
/// `needsUpdateChanged`: [Contact.brauchtNeuereApp] ist umgesprungen, in
/// eine der beiden Richtungen. Nur bei einem echten Wechsel, nicht bei jedem
/// Sendeversuch.
enum ContactEventType {
  incomingRequest,
  requestAccepted,
  requestDeclined,
  removed,
  needsUpdateChanged,

  /// Von dieser Adresse gibt es zwei verschiedene Fassungen der Geraeteliste
  /// mit derselben Epoche (docs/GERAETEABMELDUNG.md §12.3 Regel 5). Ein
  /// ehrlicher Relay kann das nicht erzeugen; der Chat zeigt einen Hinweis.
  deviceListConflict,
}

class Message {
  final String id; // client-generated, stable, unique (e.g. UUID v4)
  final String chatId; // conversation id == the peer contact's address
  final String senderId; // author's address (== myId when isMine)
  final String text; // plaintext (already decrypted); '' for non-text kinds
  final MessageKind kind;
  final bool isMine;
  final DateTime timestamp; // UTC, authored time
  final MessageStatus status;

  /// Diese Nachricht ging direkt von Geraet zu Geraet, ohne Server.
  ///
  /// Sie bekommt dafuer ein Zeichen in der Unterhaltung. Das ist die EINZIGE
  /// Stelle, an der die Naehe sichtbar wird — es gibt bewusst keine Anzeige,
  /// wer gerade in Reichweite ist (siehe docs/NAHBEREICH.md). Der Unterschied
  /// ist wichtig: hier steht, wie eine Nachricht gegangen IST; eine
  /// Anwesenheitsanzeige verriete, wo jemand gerade IST.
  final bool ueberNaehe;

  /// Dieser Umschlag war schon einmal beim Relay — und ist trotzdem
  /// liegengeblieben.
  ///
  /// NICHT dasselbe wie "zugestellt": RelayClient.send schreibt erst in die
  /// Leitung und wartet dann auf die Bestaetigung. Laeuft die Wartezeit ab,
  /// ist der Umschlag draussen und nur der Ack fehlt. Deshalb darf dieselbe
  /// Nachricht danach nicht mehr ueber die Naehe — sie kaeme sonst
  /// moeglicherweise zweimal an, und sie truege das Zeichen [ueberNaehe],
  /// dessen Zusage "kein Server war beteiligt" dann nicht mehr stimmte.
  ///
  /// Das Gegenstueck zu [ueberNaehe]: dort steht, welchen Weg sie GENOMMEN
  /// hat, hier, welcher ihr verschlossen ist.
  final bool schonBeimRelay;

  /// Wann der Relay diese eigene Nachricht von DIESEM Geraet angenommen hat —
  /// oder null: noch nicht, ueber die Naehe, auf einem anderen Geraet
  /// geschrieben, aus einer Sicherung, oder vor dem 22.12.2026 gesendet.
  /// Davon haengt ab, ob [nichtAngekommen] etwas behaupten darf.
  final DateTime? beimRelaySeit;

  /// So lange hebt der Relay eine Nachricht auf (relay_server.py MESSAGE_TTL),
  /// plus die Stunde, die bis zum naechsten Aufraeumen vergeht.
  static const Duration relayHebtAuf = Duration(days: 14, hours: 1);

  /// Der Relay hat sie weggeworfen, und eine Quittung kam nie: sie ist nicht
  /// angekommen. Bis 22.12.2026 blieb sie fuer immer auf "gesendet" stehen.
  ///
  /// NUR WO ES SICHER IST ([beimRelaySeit]). Eine Kopie vom anderen eigenen
  /// Geraet oder aus einer Sicherung steht auch auf "gesendet", ihre Quittung
  /// ging aber woandershin — da "nicht angekommen" zu sagen, waere gelogen.
  bool nichtAngekommen(DateTime jetzt) =>
      isMine &&
      status == MessageStatus.sent &&
      !widerrufen &&
      beimRelaySeit != null &&
      jetzt.difference(beimRelaySeit!) > relayHebtAuf;

  /// Und dasselbe fuer den anderen Weg.
  ///
  /// Zwei Felder statt eines, obwohl sie dieselbe Sache in zwei Richtungen
  /// sagen: welcher Weg VERSCHLOSSEN ist, haengt daran, welcher schon
  /// benutzt wurde, und beide koennen mehrdeutig scheitern. Ein einzelnes
  /// "schon versucht" wuesste nicht, WELCHER — und liesse dann beide zu oder
  /// keinen.
  final bool schonInDerNaehe;

  /// Die Kennung der Nachricht, auf die diese antwortet — oder null.
  ///
  /// Nur die Kennung: was dort stand, schlaegt die Oberflaeche im EIGENEN
  /// Verlauf nach (siehe Payload.antwortAuf, warum kein Zitat mitreist).
  final String? antwortAuf;

  /// Der Text wurde nach dem Absenden geaendert. Die Blase sagt es dazu —
  /// eine stille Aenderung waere ein umgeschriebener Verlauf.
  final bool bearbeitet;

  /// "Fuer alle geloescht": der Inhalt ist weg, die Stelle bleibt.
  ///
  /// EINE LEERSTELLE STATT EINES LOCHS, wie bei Signal: verschwaende die
  /// Blase ganz, stuenden die Antworten darauf ohne Bezug da, und niemand
  /// saehe, dass hier etwas war.
  final bool widerrufen;

  /// Seit wann oben angeheftet — oder null. Hoechstens drei je Unterhaltung.
  final DateTime? angeheftetAm;

  /// Seit wann mit einem Stern markiert — oder null. NUR AUF DIESEM GERAET:
  /// die Gegenstelle erfaehrt nichts davon, und in die Sicherung geht es
  /// auch nicht.
  final DateTime? sternAm;

  /// Wann diese eigene Nachricht hinausgehen soll, wenn sie geplant ist. Nach
  /// dem Zeitpunkt ist es nur noch ein Vermerk — der Status sagt, ob sie
  /// draussen ist.
  final DateTime? geplantFuer;

  /// Mit welcher Lebensdauer diese EIGENE Nachricht verfasst wurde, in
  /// Sekunden: 0 = ohne Frist, null = unbekannt (vor Schema 14 gespeichert).
  ///
  /// Fuer den Nachversand: er schickt die Frist, die beim Verfassen galt, und
  /// nicht die, die gerade eingestellt ist.
  final int? fristSekunden;

  /// Diese Nachricht wurde aus einer anderen Unterhaltung weitergeleitet. Die
  /// Blase sagt es dazu (siehe Payload.weitergeleitet, warum nur der Vermerk
  /// reist und nicht, wer sie urspruenglich schrieb).
  final bool weitergeleitet;

  /// Wann diese Nachricht von selbst verschwindet (Loeschfrist) — oder null,
  /// wenn sie bleibt.
  ///
  /// Gilt fuer eigene WIE empfangene: aus der Datenbank (`expires_at`), und
  /// der Kern setzt es auch an der Text- oder Anhangnachricht, die er gerade
  /// verschickt oder empfangen hat. Eine solche Nachricht darf nicht
  /// weitergeleitet werden — die Kopie lebte sonst nach der Frist weiter.
  final DateTime? verfaelltAm;

  const Message({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.text,
    required this.isMine,
    required this.timestamp,
    this.kind = MessageKind.text,
    this.status = MessageStatus.sent,
    this.ueberNaehe = false,
    this.schonBeimRelay = false,
    this.beimRelaySeit,
    this.schonInDerNaehe = false,
    this.antwortAuf,
    this.bearbeitet = false,
    this.widerrufen = false,
    this.angeheftetAm,
    this.geplantFuer,
    this.sternAm,
    this.fristSekunden,
    this.weitergeleitet = false,
    this.verfaelltAm,
  });

  Message copyWith(
          {MessageStatus? status,
          String? text,
          bool? ueberNaehe,
          bool? bearbeitet,
          bool? widerrufen,
          DateTime? sternAm,
          bool ohneStern = false,
          int? fristSekunden,
          DateTime? verfaelltAm}) =>
      Message(
        id: id,
        chatId: chatId,
        senderId: senderId,
        text: text ?? this.text,
        kind: kind,
        isMine: isMine,
        timestamp: timestamp,
        status: status ?? this.status,
        ueberNaehe: ueberNaehe ?? this.ueberNaehe,
        schonBeimRelay: schonBeimRelay,
        // "Wird gesendet" faengt von vorn an (sendeNochmal).
        beimRelaySeit: status == MessageStatus.sending ? null : beimRelaySeit,
        schonInDerNaehe: schonInDerNaehe,
        antwortAuf: antwortAuf,
        bearbeitet: bearbeitet ?? this.bearbeitet,
        widerrufen: widerrufen ?? this.widerrufen,
        angeheftetAm: angeheftetAm,
        geplantFuer: geplantFuer,
        sternAm: ohneStern ? null : (sternAm ?? this.sternAm),
        fristSekunden: fristSekunden ?? this.fristSekunden,
        weitergeleitet: weitergeleitet,
        verfaelltAm: verfaelltAm ?? this.verfaelltAm,
      );

  /// Eine eigene, die dieses Geraet noch nicht verlassen hat: geplant, im
  /// Funkloch oder gescheitert. IHRE FRIST LAEUFT NOCH NICHT, sie verfaellt
  /// also nie — [verfaelltAm] ist bis dahin nur vorlaeufig.
  bool get wartetAufVersand => isMine && !widerrufen && !status.istDraussen;

  /// Ob ihre Zeit am [jetzt] um ist. Dieselbe Regel wie in der Abfrage
  /// (ChatRepository._abgelaufen).
  bool abgelaufen(DateTime jetzt) {
    final v = verfaelltAm;
    return v != null && !v.isAfter(jetzt) && !wartetAufVersand;
  }

  /// Dieselbe Nachricht mit neuem Status. Geht sie damit hinaus, beginnt ihre
  /// Frist — wie in der Ablage (ChatRepository.setzeStatus).
  Message mitStatus(MessageStatus neu) {
    final v = verfaelltAm;
    if (!wartetAufVersand || !neu.istDraussen || v == null) {
      return copyWith(status: neu);
    }
    final f = fristSekunden;
    return copyWith(
        status: neu,
        verfaelltAm: DateTime.now().toUtc().add(
            f != null && f > 0 ? Duration(seconds: f) : v.difference(timestamp)));
  }
}

/// Eine angefangene Nachricht: der Text und worauf sie antwortet.
typedef Entwurf = ({String text, String? antwortAuf});

/// "Tippt gerade" in einer Unterhaltung, oder "hat aufgehoert".
class TippMeldung {
  const TippMeldung(this.chatId, this.tippt);
  final String chatId;
  final bool tippt;
}

/// Wer auf eine Nachricht wie reagiert hat: Adresse → Zeichen.
typedef Reaktionen = Map<String, String>;

class Contact {
  final String id; // address (derived from the peer identity public key)
  /// Spitzname, nur auf den eigenen Geraeten (siehe spitzname.dart). Kein
  /// Relay und keine Gegenstelle bekommt ihn je zu sehen.
  final String? displayName;
  final DateTime addedAt;
  final ContactState state;
  final bool verified; // true once the user compared the SafetyNumber

  /// Ob diesem Kontakt gegenueber die eigene Anwesenheit gezeigt wird.
  ///
  /// Standard an, je Kontakt abschaltbar. Der Grund ist konkret: wer jemanden
  /// in den Kontakten hat, dem er nicht mehr begegnen will, verriete ihm sonst
  /// jedes Mal seine Anwesenheit, wenn beide im selben Cafe sitzen. Ein
  /// Messenger ohne Telefonnummer, der stattdessen Anwesenheit verraet, haette
  /// an der falschen Stelle gespart.
  ///
  /// Praktisch heisst "aus": fuer diesen Kontakt wird KEIN Leuchtfeuer
  /// ausgesendet und keines von ihm erwartet. Beides zusammen — sonst
  /// wuerde man ihn zwar nicht mehr finden, ihm aber weiter zeigen, wo man
  /// ist. Nachrichten an ihn nehmen dann immer den Relay.
  final bool zeigtAnwesenheit;

  /// Oben in der Liste festgehalten, unabhaengig von der letzten Nachricht.
  ///
  /// Wie der Name nur fuer mich, auf allen eigenen Geraeten: der Relay erfaehrt
  /// nichts, und die Gegenstelle auch nicht.
  final bool angeheftet;

  /// Aus der Hauptliste genommen, ohne etwas zu loeschen. Eine neue Nachricht
  /// holt die Unterhaltung NICHT von selbst zurueck — wer archiviert, will
  /// Ruhe, und Signal macht es genauso, sobald die Unterhaltung stumm ist.
  final bool archiviert;

  /// Keine Benachrichtigung fuer diese Unterhaltung. Die Nachrichten kommen
  /// trotzdem an und werden gezaehlt; nur das Telefon schweigt.
  final bool stumm;

  /// Eigene Loeschfrist fuer DIESE Unterhaltung, in Sekunden.
  ///
  /// null folgt der Grundeinstellung, 0 heisst "hier nie", alles andere ist
  /// die Frist. Sie gilt fuer das, was ICH hier schreibe — die Frist reist
  /// mit jeder Nachricht mit, und die Gegenstelle richtet sich danach (siehe
  /// Payload.ttlSeconds). Was sie schreibt, loescht sich nach IHRER Wahl.
  final int? fristSekunden;

  /// Die Gegenstelle hat nur Geraete mit einer App vor 2.0.0 (seit 2.0.0).
  ///
  /// Eine TATSACHE, die der Kern feststellt, keine Entscheidung des Nutzers:
  /// beim Relay (oder ueber Funk) lag kein Buendel mit Kyber, und ohne Kyber
  /// baut die offizielle libsignal keine Sitzung. Nachrichten an diesen
  /// Kontakt bleiben im Nachversand, und die Oberflaeche sagt, warum.
  /// Gesetzt bei `GegenstelleOhneKyberException`, geloescht, sobald mit
  /// einem seiner Geraete eine Sitzung steht.
  final bool brauchtNeuereApp;

  const Contact({
    required this.id,
    required this.addedAt,
    this.displayName,
    this.state = ContactState.active,
    this.verified = false,
    this.zeigtAnwesenheit = true,
    this.angeheftet = false,
    this.archiviert = false,
    this.stumm = false,
    this.fristSekunden,
    this.brauchtNeuereApp = false,
  });

  Contact copyWith({
    // Ein Waechter wie bei [fristSekunden]: null loescht den Spitznamen
    // (Spitzname.bereinigt) und muss sich von "nicht angegeben" unterscheiden.
    Object? displayName = _unveraendert,
    ContactState? state,
    bool? verified,
    bool? zeigtAnwesenheit,
    bool? angeheftet,
    bool? archiviert,
    bool? stumm,
    bool? brauchtNeuereApp,
    // Ein Waechter statt `int?`: null ist hier ein gueltiger neuer Wert
    // ("folgt der Grundeinstellung") und muss sich von "nicht angegeben"
    // unterscheiden lassen.
    Object? fristSekunden = _unveraendert,
  }) =>
      Contact(
        id: id,
        addedAt: addedAt,
        displayName: identical(displayName, _unveraendert)
            ? this.displayName
            : displayName as String?,
        state: state ?? this.state,
        verified: verified ?? this.verified,
        zeigtAnwesenheit: zeigtAnwesenheit ?? this.zeigtAnwesenheit,
        angeheftet: angeheftet ?? this.angeheftet,
        archiviert: archiviert ?? this.archiviert,
        stumm: stumm ?? this.stumm,
        fristSekunden: identical(fristSekunden, _unveraendert)
            ? this.fristSekunden
            : fristSekunden as int?,
        brauchtNeuereApp: brauchtNeuereApp ?? this.brauchtNeuereApp,
      );
}

const Object _unveraendert = Object();

/// Pushed on `MessengerCore.messageStatusUpdates` when a sent message changes.
class MessageStatusUpdate {
  final String messageId;
  final String chatId;
  final MessageStatus status;
  final DateTime at;
  const MessageStatusUpdate({
    required this.messageId,
    required this.chatId,
    required this.status,
    required this.at,
  });
}

/// Pushed on `MessengerCore.contactEvents`.
class ContactEvent {
  final ContactEventType type;
  final String contactId;
  final DateTime at;
  const ContactEvent({required this.type, required this.contactId, required this.at});
}

/// User-visible settings that the CORE actually enforces.
///
/// Added 2026-07-25. Until then these three switches lived only in the UI and
/// changed nothing at all — the app claimed messages would disappear after 24
/// hours, that screenshots were blocked and that read receipts could be turned
/// off, and none of it was true. A promise the software does not keep is worse
/// than a missing feature: someone writes something they otherwise would not.
class AppPreferences {
  /// Send a receipt when the user opens a conversation.
  ///
  /// Off means the peer sees "delivered" but never "read". They cannot tell
  /// the difference between "switched off" and "not opened yet" — which is
  /// exactly the point.
  final bool readReceipts;

  /// How long a message survives, on BOTH devices. `null` = forever.
  ///
  /// The lifetime travels inside the encrypted payload, so the recipient
  /// applies it too. It is not enforceable against a modified client — no
  /// implementation of this anywhere is — but it is honest for every ordinary
  /// one, and the UI says so.
  final Duration? messageLifetime;

  /// Ask Android to keep this app out of screenshots and the recents preview.
  final bool blockScreenshots;

  /// Nur ueber die Naehe. KEIN Server, auch nicht zum Verbinden.
  ///
  /// Was dieser Schalter WIRKLICH TUT, und das ist der ganze Punkt: die App
  /// baut gar keine Verbindung zum Relay auf. Kein Anmelden, kein Abholen,
  /// kein Anstoss-Endpunkt, kein Zwischenlager. Auf der Leitung ist nichts
  /// zu sehen, weil nichts gesendet wird.
  ///
  /// OHNE [naheAn] BLEIBEN NACHRICHTEN LIEGEN. Dieser Schalter verbietet nur
  /// den Server; er baut keinen zweiten Weg. Wer beides will, braucht beide —
  /// und die Oberflaeche sagt das, statt still nichts zuzustellen.
  ///
  /// Ausdruecklich KEIN Flugmodus-Ersatz: andere Apps sind davon unberuehrt.
  /// Dieser Schalter spricht nur fuer BitDM.
  final bool nurNahbereich;

  /// Bluetooth benutzen, um Kontakte in Reichweite zu erreichen.
  ///
  /// ZWEI SCHALTER, NICHT EINER, und der Unterschied ist keine Spitzfindigkeit:
  ///
  ///   [naheAn]         — "nimm auch den Nahweg, wenn der Relay nicht geht".
  ///                      Ausfallsicherung. Der Relay bleibt der Hauptweg.
  ///   [nurNahbereich]  — "nimm NIEMALS einen Server". Eine Einschraenkung,
  ///                      kein Weg.
  ///
  /// Sie liessen sich zu einem zusammenlegen, und dann haette man entweder
  /// eine Ausfallsicherung, die niemand ohne Funk haben kann, oder einen
  /// Spurlos-Modus, den man nicht ohne Bluetooth bekommt. Beides waere falsch.
  ///
  /// STANDARD AUS. Funk kostet Akku und zeigt Anwesenheit — das schaltet man
  /// ein, wenn man es will, nicht ungefragt.
  final bool naheAn;

  /// "Fuer andere weiterreichen": dieses Handy traegt Pakete von Fremden mit
  /// und gibt sie weiter, und seine eigenen Nachrichten duerfen ueber Fremde
  /// gehen (docs/WEITERREICHEN.md). Wirkt nur zusammen mit [naheAn].
  ///
  /// STANDARD AUS. Es kostet Akku und Speicher fuer andere; das entscheidet,
  /// wem das Handy gehoert.
  final bool weiterreichen;

  /// Ob die Frage zu [weiterreichen] beantwortet ist. Sie kommt genau einmal
  /// (home/nahbereich.dart); wer den Schalter selbst umlegt, hat sie auch
  /// beantwortet.
  final bool weiterGefragt;

  /// Bei einer neuen Nachricht ans Ende der Unterhaltung springen.
  ///
  /// STANDARD AN, anders als die beiden Schalter darueber. Die sind aus, weil
  /// sie etwas kosten (Akku, Zustellbarkeit); dieser kostet nichts und ist das,
  /// was jeder von einem Messenger erwartet.
  ///
  /// WAS ER NICHT TUT: den Leser wegreissen. Wer nach oben gescrollt hat und
  /// alte Nachrichten liest, bleibt dort — sonst waere jede eingehende
  /// Nachricht ein Sprung mitten im Satz. Nur wer ohnehin unten steht, wird
  /// mitgenommen. Eigene Nachrichten springen immer, denn wer schreibt, will
  /// sehen, was er geschrieben hat.
  final bool autoScroll;

  /// Ob Fotos und Sprachnachrichten in der offenen Unterhaltung von selbst
  /// geholt werden: 'nie', 'wlan' (ab Werk) oder 'immer'. Was dabei nie von
  /// selbst geschieht, steht in core/anhang/auto_holen.dart.
  final String bilderHolen;

  /// "Tippt gerade" zeigen und senden. Ab Werk AUS: es verraet, wann jemand
  /// die App offen hat. (Die Lesebestaetigungen sind dagegen ab Werk AN, wie
  /// bei Signal — test/core/preferences_test.dart haelt das fest. Die
  /// Einstellungsseite sagte bis 25.09.2026 faelschlich "Standard: aus".)
  final bool tippAnzeige;

  /// Die Kennung des PANIK-FACHS in der Fachdatei, oder null.
  ///
  /// STEHT HIER, IN DER VERSCHLUESSELTEN DATENBANK, und nicht in der
  /// Fachdatei: dort saehe jeder, welches der Passwort-Faecher das Panik-Fach
  /// ist. Hier ist es nur lesbar, wenn die App schon offen ist — und dann
  /// braucht die Oberflaeche es, um es aus der Liste der Faktoren zu nehmen.
  final String? panikFach;

  /// UPDATE-HINWEIS: die Fassung, bei der der Nutzer "Spaeter" gesagt hat.
  /// Fuer genau diese Fassung erscheint die Karte nicht mehr; eine noch
  /// neuere zeigt sie wieder.
  final String? fassungSpaeter;

  /// Die Fassung, fuer die schon einmal eine Benachrichtigung kam — damit
  /// es bei jedem Start nicht erneut piept.
  final String? fassungGemeldet;

  /// VON SELBST AKTUALISIEREN: am Rechner laedt BitDM eine neue Fassung, ohne
  /// zu fragen, und bietet dann den Neustart an (core/update/). Ab Werk an.
  /// Eingerichtet wird nie von selbst, und ueber Tor auch nicht geladen.
  final bool updateVonSelbst;

  /// DIE ZWOELF WOERTER SIND NOCH NICHT GESICHERT. Gesetzt gleich beim Anlegen,
  /// geloescht, sobald sie im Passwortmanager liegen, aufgeschrieben oder in
  /// den Einstellungen geprueft sind (lib/core/woerter_probe.dart). Solange es
  /// dasteht, erinnert eine Karte ueber den Chats (home/woerter_sichern.dart).
  /// Ab Werk aus: wer wiederherstellt, hat die Woerter ja schon in der Hand.
  ///
  /// Der Name ist der alte; in der Datenbank heisst es weiter 'woerter_pruefen'.
  final bool woerterPruefen;

  /// Ob BitDM nach dem ersten Austausch mit einem Kontakt schon EINMAL
  /// deutlich nach den Woertern gefragt hat.
  final bool woerterGefragt;

  /// DIE RUHIGE KARTE "APP-PASSWORT" IST NOCH OFFEN. Gesetzt beim Anlegen und
  /// Wiederherstellen, geloescht mit der ersten Sperre oder wenn jemand die
  /// Karte wegtippt. Ab Werk aus: wer BitDM schon vorher benutzt hat, wurde
  /// bei der Einrichtung gefragt.
  final bool schutzAnbieten;

  /// NACH DEM WIEDERHERSTELLEN IST DAS EINSPIELEN EINER SICHERUNG NOCH OFFEN:
  /// die Karte ueber der Chatliste (AppState.sicherungAnbieten) steht da, bis
  /// jemand einspielt, sie wegtippt oder eine Nachricht schreibt. GESPEICHERT,
  /// weil die Datei oft erst geholt werden muss — nach einem Neustart war die
  /// Karte sonst weg.
  final bool sicherungAngebot;

  /// Das gewaehlte Thema (siehe lib/themen.dart), als Kennung.
  final String thema;

  /// Ob das Angebot, "Material" auszuprobieren, hier schon stand und weggetippt wurde. Es kommt
  /// EINMAL, und nur bei jemandem, der BitDM vorher schon hatte (einst_uebersicht.dart).
  final bool materialAngeboten;

  /// Alle wie viele Minuten das Thema von allein weiterwandert. 0 = nie.
  final int themaWandern;

  /// Schriftgroesse der App: 'normal', 'gross' oder 'sehrgross'. Kommt zu der
  /// des Systems HINZU (siehe lib/oberflaeche/lesbar.dart).
  final String schriftGroesse;

  /// "Hoher Kontrast": kraeftigere Schrift und Linien, kein Grau auf Grau.
  final bool hoherKontrast;

  /// Nur am Mac: Fenster zu heisst nicht beendet. BitDM bleibt als Zeichen in
  /// der Menueleiste und empfaengt weiter ([Fenster.menueleiste]).
  final bool menueleiste;

  /// Welche Fassung vom Thema "Glas" dieses Geraet schafft (GlasStufe in
  /// oberflaeche/glas_guete.dart), oder leer: die schoenste. Gemessen, nicht gewaehlt.
  final String glasStufe;

  /// Nur im Browser: Meldungen auch bei geschlossener App, ueber den Push-Dienst
  /// des Browsers (core/web_push.dart). AB WERK AUS.
  final bool webPush;

  /// Die gewaehlte Sprache ('en', 'de') oder null = die des Systems.
  final String? sprache;

  /// Ob neu eintreffende Nachrichten sich sichtbar "entschluesseln".
  final bool entschluesseln;

  /// TOR: alle Verbindungen zu Relay und Zwischenlager ueber einen
  /// SOCKS5-Proxy auf diesem Geraet (Orbot, Standard 127.0.0.1:9050). Der
  /// Relay sieht dann nicht mehr die IP-Adresse des Telefons.
  final bool tor;
  final int torPort;

  /// TARNVERKEHR: solange die App verbunden ist, in zufaelligen Abstaenden
  /// Rahmen, die wie Nachrichten aussehen. Ab Werk aus (kostet Daten).
  final bool tarnverkehr;

  /// RUHEZEITEN: zwischen [ruheVon] und [ruheBis] (Minuten nach Mitternacht,
  /// Ortszeit) meldet sich das Telefon nicht — ausser fuer angeheftete
  /// Unterhaltungen. Die Nachrichten kommen trotzdem an.
  final bool ruheAn;
  final int ruheVon;
  final int ruheBis;

  /// Die Erlaubnis fuer Hinweise: 0 noch nicht gefragt, 1 gefragt, 2 der
  /// Hinweis "Hinweise sind aus" ist in der Liste weggeklickt.
  final int hinweisStand;

  /// Ob [lokal] in die Ruhezeit faellt. Ein Fenster ueber Mitternacht
  /// (22:00 bis 07:00) ist der Normalfall, nicht die Ausnahme.
  bool inRuhezeit(DateTime lokal) {
    if (!ruheAn || ruheVon == ruheBis) return false;
    final m = lokal.hour * 60 + lokal.minute;
    return ruheVon < ruheBis
        ? m >= ruheVon && m < ruheBis
        : m >= ruheVon || m < ruheBis;
  }

  /// ERINNERUNG AN DIE SICHERUNG: nach [sicherungErinnernNach] ohne
  /// Sicherung EINMAL eine Karte ueber der Chatliste. Ab Werk an, in den
  /// Einstellungen unter "Sicherung" abschaltbar. Nur auf diesem Geraet —
  /// es geht nichts hinaus, auch keine Benachrichtigung.
  final bool sicherungErinnern;

  /// Ab wann ohne Sicherung gezaehlt wird: die letzte Sicherung auf diesem
  /// Geraet oder, wenn es noch keine gab, der erste Start mit dieser Angabe.
  /// Null = noch nicht gesetzt; AppState setzt sie beim Oeffnen.
  final DateTime? sicherungSeit;

  /// Wann zuletzt erinnert wurde. Liegt das nicht VOR [sicherungSeit], ist
  /// fuer diese Luecke schon erinnert: "einmal" heisst, bis zur naechsten
  /// Sicherung nicht noch einmal.
  final DateTime? sicherungErinnert;

  static const Duration sicherungErinnernNach = Duration(days: 7);

  /// Ob die Erinnerung an die Sicherung jetzt dran ist.
  bool sicherungFaellig(DateTime jetzt) {
    final seit = sicherungSeit;
    if (!sicherungErinnern || seit == null) return false;
    if (jetzt.difference(seit) < sicherungErinnernNach) return false;
    final erinnert = sicherungErinnert;
    return erinnert == null || erinnert.isBefore(seit);
  }

  const AppPreferences({
    this.thema = 'nocturne',
    this.materialAngeboten = false,
    this.themaWandern = 0,
    this.schriftGroesse = 'normal',
    this.hoherKontrast = false,
    this.menueleiste = true,
    this.glasStufe = '',
    this.webPush = false,
    this.sprache,
    this.entschluesseln = true,
    this.tor = false,
    this.tarnverkehr = false,
    this.torPort = 9050,
    this.ruheAn = false,
    this.ruheVon = 22 * 60,
    this.ruheBis = 7 * 60,
    this.hinweisStand = 0,
    this.readReceipts = true,
    this.messageLifetime,
    this.blockScreenshots = true,
    this.nurNahbereich = false,
    this.naheAn = false,
    this.weiterreichen = false,
    this.weiterGefragt = false,
    this.autoScroll = true,
    this.bilderHolen = 'wlan',
    this.tippAnzeige = false,
    this.panikFach,
    this.fassungSpaeter,
    this.fassungGemeldet,
    this.updateVonSelbst = true,
    this.woerterPruefen = false,
    this.woerterGefragt = false,
    this.schutzAnbieten = false,
    this.sicherungAngebot = false,
    this.sicherungErinnern = true,
    this.sicherungSeit,
    this.sicherungErinnert,
  });

  AppPreferences copyWith({
    String? thema,
    bool? materialAngeboten,
    int? themaWandern,
    String? schriftGroesse,
    bool? hoherKontrast,
    bool? menueleiste,
    String? glasStufe,
    bool? webPush,
    String? sprache,
    bool? entschluesseln,
    bool? tor,
    int? torPort,
    bool? tarnverkehr,
    bool? ruheAn,
    int? ruheVon,
    int? ruheBis,
    int? hinweisStand,
    bool? readReceipts,
    Duration? messageLifetime,
    bool loescheLebensdauer = false,
    bool? blockScreenshots,
    bool? nurNahbereich,
    bool? naheAn,
    bool? weiterreichen,
    bool? weiterGefragt,
    bool? autoScroll,
    String? bilderHolen,
    bool? tippAnzeige,
    String? panikFach,
    bool loeschePanikFach = false,
    String? fassungSpaeter,
    String? fassungGemeldet,
    bool? updateVonSelbst,
    bool? woerterPruefen,
    bool? woerterGefragt,
    bool? schutzAnbieten,
    bool? sicherungAngebot,
    bool? sicherungErinnern,
    DateTime? sicherungSeit,
    DateTime? sicherungErinnert,
  }) =>
      AppPreferences(
        thema: thema ?? this.thema,
        materialAngeboten: materialAngeboten ?? this.materialAngeboten,
        themaWandern: themaWandern ?? this.themaWandern,
        schriftGroesse: schriftGroesse ?? this.schriftGroesse,
        hoherKontrast: hoherKontrast ?? this.hoherKontrast,
        menueleiste: menueleiste ?? this.menueleiste,
        glasStufe: glasStufe ?? this.glasStufe,
        webPush: webPush ?? this.webPush,
        sprache: sprache ?? this.sprache,
        entschluesseln: entschluesseln ?? this.entschluesseln,
        tor: tor ?? this.tor,
        tarnverkehr: tarnverkehr ?? this.tarnverkehr,
        torPort: torPort ?? this.torPort,
        ruheAn: ruheAn ?? this.ruheAn,
        ruheVon: ruheVon ?? this.ruheVon,
        ruheBis: ruheBis ?? this.ruheBis,
        hinweisStand: hinweisStand ?? this.hinweisStand,
        readReceipts: readReceipts ?? this.readReceipts,
        messageLifetime:
            loescheLebensdauer ? null : (messageLifetime ?? this.messageLifetime),
        blockScreenshots: blockScreenshots ?? this.blockScreenshots,
        nurNahbereich: nurNahbereich ?? this.nurNahbereich,
        naheAn: naheAn ?? this.naheAn,
        weiterreichen: weiterreichen ?? this.weiterreichen,
        weiterGefragt: weiterGefragt ?? this.weiterGefragt,
        autoScroll: autoScroll ?? this.autoScroll,
        bilderHolen: bilderHolen ?? this.bilderHolen,
        tippAnzeige: tippAnzeige ?? this.tippAnzeige,
        panikFach: loeschePanikFach ? null : (panikFach ?? this.panikFach),
        fassungSpaeter: fassungSpaeter ?? this.fassungSpaeter,
        fassungGemeldet: fassungGemeldet ?? this.fassungGemeldet,
        updateVonSelbst: updateVonSelbst ?? this.updateVonSelbst,
        woerterPruefen: woerterPruefen ?? this.woerterPruefen,
        woerterGefragt: woerterGefragt ?? this.woerterGefragt,
        schutzAnbieten: schutzAnbieten ?? this.schutzAnbieten,
        sicherungAngebot: sicherungAngebot ?? this.sicherungAngebot,
        sicherungErinnern: sicherungErinnern ?? this.sicherungErinnern,
        sicherungSeit: sicherungSeit ?? this.sicherungSeit,
        sicherungErinnert: sicherungErinnert ?? this.sicherungErinnert,
      );
}

/// Out-of-band verification material for a conversation (Signal-style).
class SafetyNumber {
  final String contactId;

  /// 60 decimal digits as one string. Display grouped (see [groups]).
  final String digits;

  /// Opaque payload the UI renders as a QR for scanning the peer in person.
  ///
  /// Seit Dezember 2026 im Format von [pruefQr]: erst der eigene Teil, dann
  /// der der Gegenseite. Verglichen wird er nur mit [passtZuQr].
  final String qrPayload;

  const SafetyNumber({required this.contactId, required this.digits, required this.qrPayload});

  /// Woran ein Pruef-QR von BitDM zu erkennen ist. Die 1 ist die Fassung des
  /// Formats; ein spaeteres bekommt eine neue Zahl, statt dieses umzudeuten.
  static const String pruefQrVorsilbe = 'bitdm-pruef:1:';

  /// Baut den Inhalt des Pruef-QR aus dem eigenen Teil und dem der
  /// Gegenseite (im echten Kern: die beiden oeffentlichen Schluessel).
  ///
  /// ABSICHTLICH NICHT SORTIERT, anders als [digits]. Die Gegenseite traegt
  /// dieselben zwei Teile in umgekehrter Reihenfolge. So passt ein Code, der
  /// nur das eigene Bild zurueckspiegelt (Bildschirmfoto, zweites eigenes
  /// Geraet), gerade NICHT.
  static String pruefQr(String eigen, String fremd) =>
      '$pruefQrVorsilbe$eigen:$fremd';

  /// Ob [text] ueberhaupt ein Pruef-QR von BitDM ist.
  ///
  /// Fuer den Scanner: jeder andere QR-Code (eine Adresse, ein WLAN, eine
  /// Speisekarte) wird uebergangen, statt als "passt nicht" zu erschrecken.
  static bool istPruefQr(String text) => _teile(text) != null;

  /// Ob der gescannte Pruef-QR der Gegenseite zu diesem passt.
  ///
  /// Passt nur, wenn er dieselben zwei Teile in umgekehrter Reihenfolge
  /// traegt: ihr "eigen" ist unser "fremd" und umgekehrt.
  bool passtZuQr(String gescannt) {
    final hier = _teile(qrPayload);
    final dort = _teile(gescannt.trim());
    if (hier == null || dort == null) return false;
    return hier.$1 == dort.$2 && hier.$2 == dort.$1;
  }

  static (String, String)? _teile(String text) {
    if (!text.startsWith(pruefQrVorsilbe)) return null;
    final teile = text.substring(pruefQrVorsilbe.length).split(':');
    if (teile.length != 2 || teile[0].isEmpty || teile[1].isEmpty) return null;
    return (teile[0], teile[1]);
  }

  /// [digits] split into 12 groups of 5 for display.
  List<String> get groups {
    final out = <String>[];
    for (var i = 0; i < digits.length; i += 5) {
      final end = i + 5 > digits.length ? digits.length : i + 5;
      out.add(digits.substring(i, end));
    }
    return out;
  }
}
