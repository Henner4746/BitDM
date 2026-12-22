// gruppen_kern.dart — damit in Gruppen nichts still verloren geht (Teil des
// Kerns, Paket "gruppen", 22.12.2026).
//
// DER BEFUND (T08): wer einen Kontakt entfernte, bekam dessen Nachrichten in
// der gemeinsamen Gruppe nicht mehr — ohne Hinweis, auf beiden Seiten. Mit dem
// Kontakt war die Sitzung weg, und der andere verschluesselte weiter mit ihr.
//
// DREI DINGE HELFEN DAGEGEN:
//   1. Die Sitzung bleibt, solange man eine Gruppe teilt (removeContact).
//   2. Fehlt sie trotzdem (frueher entfernt, dann von einem Dritten in eine
//      Gruppe geholt; oder vor dieser Fassung geloescht), sagt dieses Geraet
//      es: die NACHFORDERUNG. Schon sie baut eine neue Sitzung.
//   3. Der andere schickt darauf nach, was an dieses Mitglied ging und nie
//      bestaetigt wurde.
//
// DIE NACHFORDERUNG IST EINE LEERE GRUPPENQUITTUNG: Zustellquittung mit
// Gruppe, ohne Kennungen. Fassungen bis 2.2.0 nehmen sie als "nichts
// bestaetigt" und tun nichts — aber die neue Sitzung haben sie damit, und ab
// da kommt ihre Post wieder an.

part of 'real_messenger_core.dart';

/// Wie oft der Stand an jemanden wiederholt wird, der ihn nie bestaetigt hat.
/// Ein kleiner Umschlag am Tag; er heilt, was auf dem Weg verlorenging.
const Duration _standWiederholung = Duration(days: 1);

/// Wie weit zurueck nachgereicht wird — so lange haette auch der Relay einen
/// Umschlag aufgehoben.
const Duration _nachreichFrist = Duration(days: 14);

extension Gruppenkern on RealMessengerCore {
  /// Ob die Sache [was] jetzt (wieder) dran ist — hoechstens einmal je
  /// [gruppenTakt]. Zehn unlesbare Umschlaege auf einmal sollen EINE
  /// Nachforderung ergeben, und niemand soll das Nachreichen als Pumpe
  /// benutzen koennen.
  bool _gruppeDran(String was, {int takte = 1}) {
    final jetzt = DateTime.now();
    final zuletzt = _gruppeZuletzt[was];
    if (zuletzt != null && jetzt.difference(zuletzt) < gruppenTakt * takte) {
      return false;
    }
    _gruppeZuletzt[was] = jetzt;
    return true;
  }

  /// Ein Umschlag von [von] war nicht zu oeffnen, weil es hier keine Sitzung
  /// gibt. Teilen wir eine Gruppe, geht dort seine Post verloren — siehe oben.
  ///
  /// NICHT BEI BLOCKIERTEN: fuer sie waere es ein Lebenszeichen.
  void _fordereGruppenpostNach(String von) {
    final chats = _chats;
    if (chats == null || von == myId || chats.istBlockiert(von)) return;
    for (final g in chats.alleGruppen()) {
      if (g.aktiv && g.mitglieder.contains(von)) _fordereNach(von, g.id);
    }
  }

  /// Eine Sitzung ist da, aber der Umschlag passt nicht zu ihr: ZWEI
  /// NACHRICHTEN HABEN SICH GEKREUZT. Ich habe nach dem Verlust der alten eine
  /// neue gebaut (weil ich zuerst schrieb), seine war noch mit der alten
  /// verschluesselt.
  ///
  /// DAS BAUT KEINE SITZUNG NEU (die Grenze in signal_errors.dart gilt
  /// weiter): die Nachforderung geht mit der hinaus, die es gibt, und er
  /// antwortet darauf mit derselben. Hoechstens einmal in der Stunde: sind die
  /// Sitzungen auf beiden Seiten kaputt, ist auch die Nachforderung drueben
  /// unlesbar, und beide forderten sonst reihum nach.
  void _fordereNachKreuzung(String von) {
    if (_gruppeDran('kreuz:$von', takte: 60)) _fordereGruppenpostNach(von);
  }

  void _fordereNach(String von, String gid) {
    if (!_gruppeDran('fordere:$gid:$von')) return;
    unawaited(_sendeSteuerung(
        von,
        Payload(
            kind: PayloadKind.deliveryReceipt,
            messageId: _neueId(),
            sentAt: DateTime.now().toUtc(),
            gruppe: gid)));
  }

  /// [von] fordert nach: ihm fehlt Post aus [g].
  ///
  /// WER GEGANGEN IST, SAGT ES NOCH EINMAL — sonst fuehrte er mich weiter als
  /// Mitglied. Der Verwalter schickt den Stand mit; bekannt ist er einfach
  /// eine Wiederholung.
  void _reicheNach(String von, Gruppe g) {
    if (!g.mitglieder.contains(von)) return;
    if (!g.aktiv && !g.verlassen) return;
    if (!_gruppeDran('reiche:${g.id}:$von')) return;
    if (!g.aktiv) {
      unawaited(_sendeSteuerung(von,
          Payload.gruppenAustritt(_neueId(), g.id, DateTime.now().toUtc())));
      return;
    }
    if (g.admin == myId) _schickeStandAn(g, von);
    unawaited(_reicheNachrichtenNach(von, g.id));
  }

  void _schickeStandAn(Gruppe g, String an) => unawaited(_sendeSteuerung(
      an,
      Payload.gruppenStand(
          _neueId(), g.id, g.standText(), DateTime.now().toUtc())));

  /// Die eigenen Nachrichten, die an [an] gingen und die er nie bestaetigt
  /// hat. Ueber den Ausgang wie eine Reaktion: einzeln an ihn, und wer eine
  /// schon hat, verwirft sie am eindeutigen Index.
  Future<void> _reicheNachrichtenNach(String an, String gid) async {
    final offen = _chats?.nichtBestaetigtVon(
        gid, an, myId, DateTime.now().toUtc().subtract(_nachreichFrist));
    if (offen == null) return;
    for (final m in offen) {
      final chats = _chats;
      // Gesperrt oder geloescht, waehrend es lief.
      if (chats == null) return;
      // Was selbst noch wartet, holt der gewoehnliche Nachversand — ABER NUR,
      // WENN SIE AN IHN NOCH NICHT HINAUS IST. In einer grossen Gruppe fordert
      // er nach, waehrend sie noch an die anderen geht; und liegt sie wegen
      // eines anderen Mitglieds, ueberspringt der Nachversand ihn, weil der
      // Relay seine (unlesbare) schon angenommen hat ([_gruppeDraussen]).
      final anIhn = _gruppeDraussen['$gid:${m.id}']?.contains(an) ?? false;
      if (m.status == MessageStatus.failed ||
          (m.status == MessageStatus.sending && !anIhn)) {
        continue;
      }
      final Payload p;
      try {
        p = RealMessengerCore.nachversand(m, _fristFuer(gid),
            rezept: m.kind == MessageKind.anhang
                ? chats.rezeptText(gid, myId, m.id)
                : null);
      } on StateError {
        continue;
      }
      try {
        await _sendeSteuerung(an, Payload.inGruppe(gid, p));
      } catch (_) {
        return;
      }
    }
  }

  /// Die erste graue Zeile einer Gruppe, die gerade bei mir ankam. Nicht fuer
  /// eine, die mein anderes Geraet angelegt hat.
  void _merkeNeuBeiMir(Gruppe g) {
    if (g.admin == myId) return;
    try {
      _chats!.speichereGruppenHinweise(g.id,
          [GruppenHinweis.neuBeiMir(g, myId, DateTime.now().toUtc())]);
    } on Exception {
      // Wie in [_merkeAenderung]: eine fehlende Zeile haelt nichts auf.
    }
  }

  /// WER RAUS IST, REAGIERT UND STIMMT NICHT MEHR AB. Bis 22.12.2026 ging das
  /// noch: es stand auf dem eigenen Bildschirm und kam bei niemandem an
  /// (T08, Fund 8).
  void _fordereMitglied(String chat) {
    if (!_istGruppe(chat) || (_chats!.gruppe(chat)?.aktiv ?? false)) return;
    throw const BearbeitungNichtMoeglichException('nicht mehr Mitglied');
  }

  // ═════════════════════════════════════ Neue Gruppe, die drueben nicht ankam
  //
  // EINE NEUE GRUPPE NIMMT NUR AN, WER DEN VERWALTER ALS KONTAKT HAT
  // ([_nimmGruppenStand]) — sonst koennte jeder jeden in Gruppen stecken. Bis
  // 22.12.2026 fiel der Stand dort still weg: der Verwalter sah ihn als
  // Mitglied, die Haken blieben bei einem, und auch nach dem Annehmen kam
  // nichts mehr (T08, Fund 3).
  //
  // Jetzt bestaetigt der Empfaenger einen neuen Stand mit einer
  // Gruppenquittung. Fehlt sie, sagt es die Oberflaeche; und nimmt er mich an,
  // geht der Stand noch einmal hinaus. An der Regel selbst aendert sich nichts.

  /// Der Empfaenger: "ich habe die Gruppe". Fassungen bis 2.2.0 kennen die
  /// genannte Kennung nicht und uebergehen es.
  void _bestaetigeStand(String an, String gid, String kennung) {
    if (an == myId) return;
    unawaited(_sendeGruppenQuittung(an, gid, kennung));
  }

  /// Aus [gid] kam etwas von [von]: also hat er die Gruppe.
  void _gruppeBestaetigt(String gid, String von) {
    if (_chats!.vergissWartende(gid, von)) _gruppenWechsel.add(gid);
  }

  /// [an] ist (wieder) ein Kontakt auf beiden Seiten: die Gruppen, die ich
  /// verwalte und in denen er steht, noch einmal an ihn. Wer sie hat,
  /// verwirft die Wiederholung an der Fassung.
  void _schickeGruppenAn(String an) {
    final chats = _chats;
    if (chats == null || chats.kontakt(an)?.state != ContactState.active) return;
    final meine = [
      for (final g in chats.alleGruppen())
        if (g.aktiv && g.admin == myId && g.mitglieder.contains(an)) g,
    ];
    if (meine.isEmpty || !_gruppeDran('gruppen:$an')) return;
    for (final g in meine) {
      _schickeStandAn(g, an);
      chats.merkeWartende(g.id, [an], DateTime.now().toUtc(), neue: false);
      // Und was ich inzwischen hineinschrieb. Nachfordern kann er es nicht:
      // ohne Kontakt war hier auch die Sitzung weg, und aus einem Umschlag,
      // den er nicht oeffnen konnte, weiss er nicht einmal, welche Gruppe es
      // war. Kommt es vor dem Stand an, fordert er selbst nach ([_fordereNach]).
      unawaited(_reicheNachrichtenNach(an, g.id));
    }
  }

  /// Beim Verbinden: wer seit einem Tag nichts bestaetigt hat, bekommt den
  /// Stand noch einmal.
  void _erinnereWartende() {
    final chats = _chats;
    if (chats == null) return;
    final jetzt = DateTime.now().toUtc();
    for (final e in chats.wartende().entries) {
      final g = chats.gruppe(e.key);
      if (g == null || !g.aktiv || g.admin != myId) continue;
      for (final w in e.value.entries) {
        if (!g.mitglieder.contains(w.key)) continue;
        if (jetzt.difference(w.value.zuletzt) < _standWiederholung) continue;
        if (chats.kontakt(w.key)?.state != ContactState.active) continue;
        _schickeStandAn(g, w.key);
        chats.merkeWartende(g.id, [w.key], jetzt, neue: false);
      }
    }
  }

  /// Was im Ausgang liegen bleibt, wenn der Kontakt geht: Staende, Austritte
  /// und Nachrichten seiner Gruppen. Sie gehoeren der Gruppe, nicht dem Chat
  /// mit ihm.
  ///
  /// BIS 22.12.2026 LEERTE DAS ENTFERNEN DEN GANZEN AUSGANG DIESER ADRESSE:
  /// wer ohne Netz jemanden aus der Gruppe und danach aus den Kontakten nahm,
  /// dessen "du bist nicht mehr dabei" ging nie hinaus.
  ///
  /// [ohneQuittungen]: beim Blockieren. Quittungen an ihn gehen dann nirgends
  /// mehr hinaus.
  static bool _bleibtImAusgang(Uint8List nutzlast, {bool ohneQuittungen = false}) {
    final Payload p;
    try {
      p = Payload.fromBytes(nutzlast);
    } on PayloadFormatException {
      return false;
    }
    return switch (p.kind) {
      PayloadKind.gruppe ||
      PayloadKind.gruppenStand ||
      PayloadKind.gruppenAustritt =>
        true,
      PayloadKind.deliveryReceipt => !ohneQuittungen && p.gruppe != null,
      _ => false,
    };
  }
}
