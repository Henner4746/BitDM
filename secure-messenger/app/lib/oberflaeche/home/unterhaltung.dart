// unterhaltung.dart — Chatbildschirm: Eingabe, Senden, Planen, Bildlauf.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

/// Ein Befehl der Schreibzeile (/shrug) sollte etwas schicken, und es wurde
/// nicht angenommen. Den Grund hat AppState.letzterFehler schon.
class SendenAbgelehnt implements Exception {
  const SendenAbgelehnt();
}

extension _Unterhaltung on _HomeState {
  /// Haelt die Unterhaltung am unteren Ende.
  ///
  /// Wird beim Bauen des Chatbildschirms gerufen und tut in zwei Faellen
  /// etwas — die sich absichtlich unterschiedlich verhalten:
  ///
  ///   BEIM OEFFNEN springt sie immer ans Ende, ohne Ruecksicht auf den
  ///   Schalter. Eine Unterhaltung, die bei der aeltesten Nachricht aufgeht,
  ///   ist kein Merkmal, das man abschalten koennen muss. (Genau das tat sie
  ///   bisher: die Liste hatte keine Steuerung und begann oben.)
  ///
  ///   BEI EINER NEUEN NACHRICHT nur, wenn [AppPreferences.autoScroll] an ist
  ///   — und selbst dann nicht, wenn der Leser gerade weiter oben steht. Wer
  ///   Alteres liest, soll nicht mitten im Satz weggerissen werden. Eigene
  ///   Nachrichten nehmen ihn trotzdem mit: wer schreibt, will sehen, was er
  ///   geschrieben hat.
  void _haltUnten(String cid, int anzahl) {
    final gewechselt = cid != _scrollChat;
    final eigene = _selbstGeschrieben;
    if (!gewechselt && anzahl == _scrollAnzahl) return;
    _scrollChat = cid;
    _scrollAnzahl = anzahl;
    _selbstGeschrieben = false;
    if (!gewechselt && !st.einstellungen.autoScroll) return;

    // NACH dem Bau, nicht waehrend: vorher steht die Hoehe der Liste noch
    // nicht fest, und maxScrollExtent waere der Wert von gestern.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_chatScroll.hasClients) return;
      final unten = _chatScroll.position.maxScrollExtent;
      if (gewechselt) {
        _chatScroll.jumpTo(unten);
        return;
      }
      // Etwa eine Nachrichtenhoehe Spielraum: wer so nah am Ende steht, hat
      // die Liste nicht verlassen, sondern nur einen Rest Schwung uebrig.
      if (!eigene && unten - _chatScroll.offset > 140) return;
      _chatScroll.animateTo(unten,
          duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    });
  }

  /// Tauscht beim Wechsel der Unterhaltung den Entwurf aus.
  ///
  /// EIN FELD FUER ALLE CHATS. Bis 20.12.2026 blieb der halbe Satz beim
  /// Wechsel einfach stehen — und landete im FALSCHEN Chat, bereit zum
  /// Abschicken an jemand anderen. Jetzt merkt sich jeder Chat seinen Text
  /// und worauf er antwortet, wie bei Signal und WhatsApp.
  ///
  /// NUR IM SPEICHER, nie auf der Platte — dann muss dort auch nichts
  /// verschluesselt werden, und nichts bleibt liegen. Nach einem Neustart ist
  /// der Entwurf weg; das ist der Preis. Beim Sperren bleibt er, wie das
  /// Eingabefeld selbst (siehe _raeumeOberflaecheAuf).
  ///
  /// Eine laufende BEARBEITUNG endet beim Wechsel, wie mit dem Kreuz: ihr Text
  /// gehoert zur alten Nachricht und waere als Entwurf eine neue.
  ///
  /// [neu] null heisst: diesen Chat gibt es nicht mehr (Kontakt entfernt,
  /// Identitaet geloescht). Dann geht sein Entwurf mit.
  void _wechsleEntwurf(String? alt, String? neu) {
    if (alt != null) {
      final text = _bearbeitungsZiel == null ? draftCtl.text : '';
      final antwort = _antwortZiel?.id;
      if (neu == null || (text.trim().isEmpty && antwort == null)) {
        _entwuerfe.remove(alt);
      } else {
        _entwuerfe[alt] = (text: text, antwortAuf: antwort);
      }
    }
    final e = neu == null ? null : _entwuerfe.remove(neu);
    // Den Bezug ueber die Kennung zurueckholen, nicht als gemerkte Nachricht:
    // ist sie inzwischen weg, faellt er still weg, statt auf etwas zu zeigen,
    // das es nicht mehr gibt.
    final bezug = e?.antwortAuf;
    _antwortZiel = bezug == null || neu == null
        ? null
        : st.verlaufVon(neu).where((m) => m.id == bezug && !m.widerrufen).firstOrNull;
    _bearbeitungsZiel = null;
    final text = e?.text ?? '';
    draftCtl.value = TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: text.length));
    // Damit die Leisten ueber dem Feld (Befehle, Erwaehnungen) beim naechsten
    // Tastendruck sicher neu gezeichnet werden.
    _warBefehl = true;
  }

  /// Setzt an der Schreibmarke einen Zeilenumbruch ein (Umschalt+Eingabe).
  void _neueZeile() {
    final v = draftCtl.value;
    final sel = v.selection.isValid
        ? v.selection
        : TextSelection.collapsed(offset: v.text.length);
    draftCtl.value = TextEditingValue(
      text: v.text.replaceRange(sel.start, sel.end, '\n'),
      selection: TextSelection.collapsed(offset: sel.start + 1),
    );
  }

  /// Holt die Schreibmarke ins Feld (zurueck) — nach dem Senden, nach einem
  /// Befehl, beim Antworten und Bearbeiten.
  ///
  /// NACH DEM BAU: das Blatt, aus dem der Aufruf oft kommt, gibt seinen Fokus
  /// erst beim Schliessen ab, und eine neue Leiste ueber dem Feld steht noch
  /// nicht.
  void _fokusInsFeld() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || screen != 'chat' || _entwurfFokus.context == null) return;
      if (_entwurfFokus.hasFocus) {
        // Schon da, aber die Tastatur ist womoeglich zu (Zurueck-Taste).
        if (!_amRechner) {
          unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.show'));
        }
        return;
      }
      _entwurfFokus.requestFocus();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Nimmt den Text aus dem Feld, wenn er WIRKLICH angenommen ist.
  ///
  /// [roh] ist, was beim Abschicken dastand. Hat jemand inzwischen
  /// weitergetippt, bleibt das Neue stehen; hat er den Chat gewechselt, liegt
  /// der Text als Entwurf bei [cid] und geht dort weg.
  void _entwurfAngenommen(String cid, String roh) {
    if (chat != cid) {
      if (_entwuerfe[cid]?.text == roh) _entwuerfe.remove(cid);
      return;
    }
    final jetzt = draftCtl.text;
    final rest = jetzt.startsWith(roh) ? jetzt.substring(roh.length) : jetzt;
    draftCtl.value = TextEditingValue(
        text: rest, selection: TextSelection.collapsed(offset: rest.length));
    setState(() {
      _antwortZiel = null;
      _bearbeitungsZiel = null;
    });
  }

  Future<void> send() async {
    final d = draftCtl.text.trim();
    if (d.isEmpty || chat == null) return;
    await _schicke(d);
  }

  /// Schickt, was im Feld steht: eine Nachricht (mit [um] geplant), eine
  /// Bearbeitung oder einen Befehl.
  ///
  /// ERST SENDEN, DANN LEEREN. Umgekehrt war der Text weg, wenn das Senden
  /// scheiterte — bei "zu lang" 4097 Zeichen auf einmal, und bei einer
  /// Ablage, die ein zweites Fenster weitergeschrieben hatte, ohne jede
  /// Meldung (Testlauf vom 22.12.2026).
  Future<void> _schicke(String d, {DateTime? um}) async {
    final cid = chat;
    if (cid == null || _sendetGerade) return;
    final roh = draftCtl.text;
    final bearbeitet = _bearbeitungsZiel;
    final antwort = _antwortZiel;
    _sendetGerade = true;
    var ging = false;
    try {
      if (um == null && d.startsWith('/') && bearbeitet == null && await _fuehreBefehlAus(d)) {
        ging = true;
      } else {
        _vergissPlanFehler();
        if (bearbeitet != null) {
          ging = await st.bearbeite(cid, bearbeitet.id, d);
        } else {
          // VOR dem Senden setzen, nicht danach: `senden` meldet die Aenderung
          // selbst, der Neubau laeuft also noch waehrend dieses `await`.
          // Danach waere die Marke zu spaet.
          _selbstGeschrieben = true;
          ging = await st.senden(cid, d, antwortAuf: antwort?.id, um: um);
        }
      }
    } on SendenAbgelehnt {
      ging = false;
    } catch (_) {
      // WAS AUCH IMMER ES WAR: der Text bleibt stehen, und es steht da. Der
      // technische Grund liegt in AppState.letzteTechnischeMeldung.
      ging = false;
      st.setzeFehler('nichtGesendet');
    } finally {
      _sendetGerade = false;
      if (!ging) _selbstGeschrieben = false;
    }
    if (!mounted) return;
    if (ging) {
      _entwurfAngenommen(cid, roh);
      // Eine Meldung von vorhin gilt nicht mehr, wenn es jetzt ging.
      if (const {'zuLang', 'nichtGesendet'}.contains(st.letzterFehler)) {
        st.vergissFehler();
      }
    }
    // Am Handy bleibt der Fokus von selbst, dort tippt niemand daneben.
    if (_amRechner) _fokusInsFeld();
  }

  /// Was die Schreibzeile selbst zu melden hat. Null: dann gilt
  /// [chatFehlerText].
  String? _schreibFehlerText() {
    final f = st.letzterFehler;
    if (f == 'nichtGesendet') return t('n_verlauf.nichtGesendet');
    if (f != 'zuLang') return null;
    final n = zuVieleZeichen(draftCtl.text);
    // Ohne Text im Feld kam es von anderswo (Weiterleiten, Umfrage).
    return n == 0 ? null : t('n_verlauf.zuLang').replaceFirst('{n}', '$n');
  }

  /// Um wie viele Zeichen [text] zu lang ist; 0 heisst, er passt.
  ///
  /// DIE GRENZE ZAEHLT BYTES, nicht Zeichen: ein Umlaut braucht zwei, ein
  /// Emoji vier und mehr. "Bis zu 4096 Zeichen" stimmte deshalb nur fuer
  /// englischen Text. Gerechnet wird von hinten, denn dort wird gekuerzt.
  int zuVieleZeichen(String text) {
    final sauber = text.trim();
    var zuViel = utf8.encode(sauber).length - kMaxTextBytes;
    if (zuViel <= 0) return 0;
    var n = 0;
    for (final z in sauber.characters.toList().reversed) {
      if (zuViel <= 0) break;
      zuViel -= utf8.encode(z).length;
      n++;
    }
    return n;
  }

  /// Fragt nach Tag und Uhrzeit und plant die Nachricht im Eingabefeld.
  /// "Die Zeit ist schon vorbei" gilt fuer EINEN Versuch. Stehen blieb sie
  /// sonst auch dann noch, als der naechste Versuch laengst geplant war
  /// (Emulatorlauf 25.09.2026).
  void _vergissPlanFehler() {
    if (st.letzterFehler == 'geplantVorbei') st.vergissFehler();
  }

  Future<void> _planeSenden() async {
    final d = draftCtl.text.trim();
    if (d.isEmpty || chat == null || _bearbeitungsZiel != null) return;
    _vergissPlanFehler();
    final jetzt = DateTime.now();
    final tag = await showDatePicker(
        context: context,
        initialDate: jetzt,
        firstDate: jetzt,
        lastDate: jetzt.add(const Duration(days: 365)),
        helpText: t('scheduleTitle'));
    if (tag == null || !mounted) return;
    final zeit = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(jetzt.add(const Duration(hours: 1))));
    if (zeit == null) return;
    final um = DateTime(tag.year, tag.month, tag.day, zeit.hour, zeit.minute);
    if (!um.isAfter(DateTime.now())) {
      st.setzeFehler('geplantVorbei');
      return;
    }
    if (!mounted) return;
    await _schicke(d, um: um);
  }

  /// Ein kurzer Auszug einer Nachricht — fuer Zitat, Antwortleiste und Liste.
  String auszug(Message m) {
    if (m.widerrufen) return t('deletedMsg');
    if (m.kind == MessageKind.anhang && sprachName.hasMatch(m.text)) {
      return t('voice');
    }
    if (m.kind == MessageKind.anhang) return '${t('attachment')}: ${m.text}';
    if (m.kind == MessageKind.umfrage) {
      return '${t('poll')}: ${Umfrage.lies(m.text)?.frage ?? ''}';
    }
    if (m.kind == MessageKind.zahlung) {
      final z = Zahlungsanfrage.lies(m.text);
      return [t('payReq'), ?z?.waehrung.anzeigename, ?z?.betragText].join(' · ');
    }
    if (m.kind == MessageKind.zahlungsbeleg) {
      return [t('paySent'), ?Zahlungsbeleg.lies(m.text)?.betragText].join(' · ');
    }
    return Formatierung.schlicht(m.text);
  }

  // ═══════════════════════════════════════════════ Befehle der Schreibzeile
  //
  // "/timer 1h", "/verify", "/poll", "/theme aurora", "/shrug". Wie in einem
  // Terminal — und nur die bekannten: alles andere mit "/" am Anfang geht als
  // gewoehnliche Nachricht hinaus, wer "/s" schreibt, meint Ironie.

  /// Die Zeile, die zeigt, worauf die naechste Nachricht antwortet oder dass
  /// gerade bearbeitet wird. Das Kreuz bricht ab.
  Widget eingabeBezug() {
    final ziel = _bearbeitungsZiel ?? _antwortZiel;
    if (ziel == null) return const SizedBox.shrink();
    final bearbeitung = _bearbeitungsZiel != null;
    return Container(
      margin: const EdgeInsets.fromLTRB(17, 0, 17, 8),
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
      decoration: BoxDecoration(
          color: p.surf2,
          borderRadius: BorderRadius.circular(8),
          border: Border(left: BorderSide(color: p.accent, width: 3))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((bearbeitung ? t('editing') : t('replyTo')).toUpperCase(),
                style: mono(size: 9.5, weight: FontWeight.w600, color: p.accLight, spacing: 1)),
            const SizedBox(height: 2),
            Text(auszug(ziel), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: mono(size: 12, color: p.muted)),
          ]),
        ),
        Semantics(
          container: true,
          button: true,
          label: t('cancel'),
          child: Masse.trefferflaeche(
            onTap: _verwirfBezug,
            child: Padding(
              padding: const EdgeInsets.all(8),
              // Der Name steht oben; das Zeichen wuerde als "mal" mitgelesen.
              child: ExcludeSemantics(
                  child: Text('×', style: TextStyle(color: p.muted, fontSize: 16, height: 1))),
            ),
          ),
        ),
      ]),
    );
  }

  /// Bricht Antwort oder Bearbeiten ab: das Kreuz und die Zurueck-Geste. Der
  /// Text einer Bearbeitung geht mit — als Entwurf waere er eine neue
  /// Nachricht. Eine angefangene Antwort behaelt ihren Text.
  void _verwirfBezug() => setState(() {
        if (_bearbeitungsZiel != null) draftCtl.clear();
        _antwortZiel = null;
        _bearbeitungsZiel = null;
      });

  /// Die Leiste unter der Kopfzeile: die angeheftete Nachricht, bei mehreren
  /// schaltet Antippen zur naechsten weiter.
  Widget angeheftetLeiste(String cid) {
    final liste = st.angeheftete(cid);
    if (liste.isEmpty) return const SizedBox.shrink();
    final i = _angeheftetStelle % liste.length;
    return Semantics(
      button: liste.length > 1,
      label: t('pinnedTitle'),
      child: GestureDetector(
        onTap: liste.length > 1 ? () => setState(() => _angeheftetStelle++) : null,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(17, 7, 17, 7),
          decoration: BoxDecoration(
              color: p.surf2, border: Border(bottom: BorderSide(color: p.lineSoft))),
          child: Row(children: [
            marke(t('pinnedTag')),
            const SizedBox(width: 8),
            Expanded(
              child: Text(auszug(liste[i]), maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: mono(size: 12, color: p.muted)),
            ),
            if (liste.length > 1)
              Text('${i + 1}/${liste.length}', style: mono(size: 10.5, color: p.dim)),
          ]),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════ Selbstloeschen im Chatkopf
  //
  // BIS 20.12.2026 NUR UEBER "/timer" ODER DAS SCHLOSS-BLATT. Wer weder den
  // Befehl kannte noch auf das "i" tippte, fand die Frist nicht — und sah
  // auch nicht, ob gerade eine galt. Jetzt steht eine Uhr im Kopf: leer, wenn
  // nichts verfaellt, gefaerbt mit der Frist, wenn doch. Antippen waehlt.

  /// Nur wo man schreiben kann und es eine Frist gibt: nicht in den Notizen
  /// (kein Gegenueber, kein Kontakt, an dem sie haengt), nicht in einer
  /// Gruppe, aus der man ausgetreten ist.
  bool _fristWaehlbar(String cid) =>
      !st.istNotizen(cid) &&
      !(Gruppe.istGruppenId(cid) && !(st.gruppeZu(cid)?.aktiv ?? false));

  /// Was fuer diesen Chat eingestellt ist — 'std' folgt den Einstellungen.
  /// Wie [_chatFristSchluessel], aber auch fuer Gruppen.
  String _fristWahl(String cid) {
    final s = Gruppe.istGruppenId(cid)
        ? st.gruppeZu(cid)?.fristSekunden
        : st.kontakte.where((k) => k.id == cid).firstOrNull?.fristSekunden;
    if (s == null) return 'std';
    if (s == 0) return 'off';
    if (s <= 3600) return '1h';
    if (s <= 86400) return '24h';
    return '7d';
  }

  Widget _fristKnopf(String cid) {
    final frist = st.fristFuer(cid);
    final an = frist != null;
    return Semantics(
      // Ein eigener Knoten: sonst haengt die Vorleseschrift das Etikett an
      // den Namen des Gegenuebers daneben.
      container: true,
      button: true,
      label: '${t('selfDestruct')}: ${fristText(frist)}',
      // Mit eigenem onTap: excludeSemantics nimmt auch das Antippen des
      // GestureDetector darunter aus dem Baum der Vorleseschrift.
      onTap: () => _waehleFrist(cid),
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('frist-knopf'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _waehleFrist(cid),
        child: Container(
          height: 30,
          constraints: const BoxConstraints(minWidth: 30),
          padding: EdgeInsets.symmetric(horizontal: an ? 8 : 0),
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: an ? p.tint : null,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: an ? p.tintLine : p.line)),
          // Dasselbe Zeichen wie "wird gesendet" an einer Blase: es ist in
          // der Schrift der App gezeichnet und braucht keinen Emoji-Satz.
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('◷', style: TextStyle(color: an ? p.tintInk : p.muted, fontSize: 14, height: 1)),
            if (an) ...[
              const SizedBox(width: 5),
              Text(fristText(frist),
                  style: mono(size: 10.5, weight: FontWeight.w600, color: p.tintInk)),
            ],
          ]),
        ),
      ),
    );
  }

  /// Die Auswahl hinter der Uhr: dieselben fuenf Werte wie im Schloss-Blatt
  /// und bei "/timer".
  void _waehleFrist(String cid) {
    final jetzt = _fristWahl(cid);
    final werte = <String, String>{
      // "Standard" sagt dazu, was der Standard GERADE ist — sonst muesste man
      // dafuer in die Einstellungen.
      'std': '${t('chatFristStd')} (${fristText(st.einstellungen.messageLifetime)})',
      'off': t('off'),
      '1h': t('h1'),
      '24h': t('h24'),
      '7d': t('d7'),
    };
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surf,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: Text(t('selfDestruct'),
                      style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(t('chat_bedienung.frist_erklaerung'),
                      style: mono(size: 11.5, color: p.muted, height: 1.5)),
                ),
                for (final MapEntry(key: k, value: text) in werte.entries)
                  Semantics(
                    button: true,
                    selected: k == jetzt,
                    child: InkWell(
                      key: ValueKey('frist-$k'),
                      onTap: () async {
                        Navigator.pop(ctx);
                        try {
                          await st.setzeChatFrist(
                              cid, k == 'std' ? null : (_fristen[k] ?? Duration.zero));
                        } on MessengerException {
                          // Etwa: den Chat gibt es inzwischen nicht mehr.
                          // Nicht still schlucken — sonst sieht es aus, als
                          // waere die Frist gesetzt.
                          _hinweis(t('chat_bedienung.frist_fehler'));
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        child: Row(children: [
                          Expanded(
                            child: Text(text,
                                style: mono(
                                    size: 13.5,
                                    weight: k == jetzt ? FontWeight.w600 : FontWeight.w400,
                                    color: k == jetzt ? p.accLight : p.ink)),
                          ),
                          if (k == jetzt) Text('✓', style: mono(size: 13.5, color: p.accLight)),
                        ]),
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
              ]),
        ),
      ),
    );
  }

  // ---- CHAT ----
  Widget chatScreen() {
    final cid = chat ?? c1;
    final hints = <String>[];
    // NICHT IM BROWSER: dort gibt es keinen Screenshot-Schutz (der Kanal
    // bitdm/fenster fehlt, und eine Webseite kann das Abfotografieren
    // grundsaetzlich nicht verhindern). "Screenshot-Schutz aktiv" stand dort
    // bis 25.09.2026 trotzdem ueber jedem Chat.
    // UND NUR, WENN DIE PLATTFORM "GESETZT" GEMELDET HAT — nicht schon, weil
    // der Schalter an ist. Am Rechner ohne Gegenseite stand der Hinweis sonst
    // ueber jedem Chat und versprach etwas, das nicht galt.
    if (st.screenshotSchutzAktiv && !kIsWeb) hints.add(t("hintShot"));
    hints.add(t("hintEnc"));
    // ZUERST in der Zeile, weil es das Wichtigste ist: was hier geschrieben
    // wird, geht gerade nirgendwo hin. Wer das nicht sieht, haelt eine
    // liegengebliebene Nachricht fuer zugestellt.
    if (st.einstellungen.nurNahbereich) hints.insert(0, t("nearOnlyWaiting"));
    if (st.fristFuer(cid) != null) {
      hints.add(t("hintEph") + fristText(st.fristFuer(cid)));
    }
    final list = st.verlaufVon(cid);
    // GRAUE ZEILEN IN GRUPPEN: wer dazukam, ging, entfernt wurde. Sie zaehlen
    // fuer den Bildlauf mit — eine neue Zeile soll man sehen, denn wer
    // dazukommt, liest jede weitere Nachricht mit.
    final hinweise = gruppenHinweiseFuer(cid, list);
    _haltUnten(cid, list.length + hinweise.fold<int>(0, (n, l) => n + l.length));
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(17, 8, 17, 8),
        child: Row(children: [
          // KEIN ZURUECK BEI ZWEI SPALTEN. Die Liste steht dann links und ist
          // nie verlassen worden — ein Pfeil, der "zurueck zur Liste" heisst,
          // zeigt dort auf etwas, das schon sichtbar ist.
          if (!_zweiSpalten) ...[
            iconBtn('‹', () => go('chats')),
            const SizedBox(width: 11),
          ],
          Expanded(
            child: GestureDetector(
              // Die Notizen haben kein Gegenueber — keine Pruefnummer, kein
              // Kontakt zum Entfernen. Das Blatt waere leer oder falsch.
              onTap: Gruppe.istGruppenId(cid)
                  ? () => gruppenBlatt(cid)
                  : st.istNotizen(cid) ? null : () { setState(() => sheet = true); _ladePruefnummer(cid); },
              child: Row(children: [
                Identicon(cid, 32, avp, 8),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // DIESELBE SCHREIBWEISE WIE UEBERALL SONST.
                    //
                    // Hier stand `shortId(cid)` — die ROHE Kennung, ohne
                    // `adresseFormatiert`. Die Liste zeigte dieselbe Adresse
                    // als "BITD...2L-X", diese Kopfzeile als "bitd...q2lx":
                    // andere Gruppierung, andere Schreibweise, dasselbe
                    // Gegenueber. Wer zwei Geraete vergleichen will — und
                    // genau das tut man bei einer Adresse, die der Schluessel
                    // IST —, muss die beiden erst ineinander umrechnen.
                    Text(st.gruppeZu(cid)?.name ?? (st.istNotizen(cid) ? t('notes') : kontaktTitel(cid)), maxLines: 1, overflow: TextOverflow.ellipsis, style: doto(size: 14, weight: FontWeight.w600, color: p.ink, spacing: 0.8)),
                    // Mit Spitznamen steht die Kurz-ID als eigene Zeile
                    // darunter, damit die Adresse sichtbar bleibt.
                    if (!Gruppe.istGruppenId(cid) && !st.istNotizen(cid))
                      ...kurzIdUnterName(cid, size: 10),
                    // "TIPPT ..." an der Stelle der Unterzeile, nicht als
                    // eigene Zeile: sonst sprang die ganze Unterhaltung um eine
                    // Zeile, jedes Mal, wenn die Gegenseite zu tippen anfaengt.
                    Text(st.tipptGerade(cid) ? t('typing').toUpperCase() : t('encDetails').toUpperCase(),
                        style: mono(size: 10, color: st.tipptGerade(cid) ? p.accLight : p.dim, spacing: 1)),
                  ]),
                ),
              ]),
            ),
          ),
          // GEPRUEFT steht dort, wo man auf das Gegenueber schaut, nicht nur
          // im Blatt dahinter (schluessel_pruefung.dart).
          if (!Gruppe.istGruppenId(cid) && st.istGeprueft(cid)) ...[
            _gepruefAbzeichen(key: const ValueKey('kopf-geprueft')),
            const SizedBox(width: 8),
          ],
          if (_fristWaehlbar(cid)) ...[
            const SizedBox(width: Masse.nah),
            _fristKnopf(cid),
            const SizedBox(width: Masse.nah),
          ],
          // Vorgelesen wurde hier nur der Buchstabe "i".
          if (!st.istNotizen(cid)) _knopfAnsage(
              t(Gruppe.istGruppenId(cid)
                  ? 'barrierefreiheit_semantik.gruppenInfo'
                  : 'barrierefreiheit_semantik.chatInfo'),
              true,
              GestureDetector(
            onTap: Gruppe.istGruppenId(cid)
                ? () => gruppenBlatt(cid)
                : () { setState(() => sheet = true); _ladePruefnummer(cid); },
            child: ExcludeSemantics(child: Container(
              width: 30, height: 30, alignment: Alignment.center,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: p.line)),
              child: Text('i', style: TextStyle(color: p.accLight, fontSize: 12)),
            )),
          )),
        ]),
      ),
      Container(height: 1, color: p.lineSoft),
      angeheftetLeiste(cid),
      Expanded(
        child: ListView(
          controller: _chatScroll,
          padding: const EdgeInsets.all(17),
          children: [
            Center(child: Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(hints.join(' · '), textAlign: TextAlign.center, style: mono(size: 10.5, color: p.dim, height: 1.5)))),
            for (int i = 0; i < list.length; i++) ...[
              for (final h in hinweise[i]) gruppenHinweisZeile(h),
              // Nur die LETZTE Nachricht bewegt sich. Wuerde die ganze Liste
              // beim Oeffnen hereingleiten, waere das eine Vorfuehrung, keine
              // Auskunft — und beim Scrollen zurueck wuerde alles noch einmal
              // tanzen.
              if (i == list.length - 1)
                Hereingleiten(
                  key: ValueKey(list[i].id),
                  vonRechts: list[i].isMine,
                  child: msgBubble(cid, list[i], i),
                )
              else
                msgBubble(cid, list[i], i),
            ],
            for (final h in hinweise[list.length]) gruppenHinweisZeile(h),
            // Ganz unten, weil es die neueste "Nachricht" ist — auch wenn es
            // noch keine gibt.
            if (st.schwebenderChat == cid) schwebenderAnhang(),
          ],
        ),
      ),
      // WAS NICHT RAUSGING, MUSS DASTEHEN. "zuLang" wurde bisher gesetzt und
      // nirgends gezeigt: die Nachricht verschwand aus dem Eingabefeld und kam
      // nie an, ohne dass irgendwo etwas stand.
      befehlsLeiste(),
      erwaehnungsLeiste(),
      // Aus einer anderen App geteilte Bilder, die auf "Senden" warten
      // (home/teilen.dart).
      geteilteLeiste(cid),
      // Gehoert zum Feld: ein Klick auf das Kreuz nimmt ihm nicht den Fokus.
      TextFieldTapRegion(child: eingabeBezug()),
      // DIE GEGENSTELLE HAT NUR EINE APP VOR 2.0.0. Ruhig, nicht als Fehler:
      // hier ist nichts schiefgegangen, und nichts geht verloren — die
      // Nachrichten warten im Nachversand. Ohne diesen Kasten standen sie
      // stumm auf "wird gesendet", und niemand erfuhr, warum.
      if (st.brauchtNeuereApp(cid))
        Padding(
          key: const ValueKey('hinweis-neuere-app'),
          padding: const EdgeInsets.fromLTRB(17, 0, 17, 8),
          child: _hinweisKasten(t('peerNeedsUpdate'), warnend: false),
        ),
      // ZWEI FASSUNGEN DERSELBEN GERAETELISTE (docs/GERAETEABMELDUNG.md
      // §12.3 Regel 5). Warnend: das erzeugt kein ehrlicher Server.
      if (st.geraetelisteWiderspruch(cid))
        Padding(
          key: const ValueKey('hinweis-geraeteliste-widerspruch'),
          padding: const EdgeInsets.fromLTRB(17, 0, 17, 8),
          child: _hinweisKasten(t('geraetelisteWiderspruch')),
        ),
      if (chatFehlerText() != null)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(17, 0, 17, 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: p.tint,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: p.tintLine)),
          child: Text(_schreibFehlerText() ?? chatFehlerText()!,
              style: mono(size: 11.5, color: p.tintInk, height: 1.5)),
        ),
      if (Gruppe.istGruppenId(cid) && !(st.gruppeZu(cid)?.aktiv ?? false))
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(17, 14, 17, 18),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.lineSoft))),
          child: SafeArea(
            top: false,
            child: Text(t('groupNotMember'), textAlign: TextAlign.center,
                style: mono(size: 12, color: p.dim)),
          ),
        )
      else
      Container(
        // MIT SCHLUESSEL. Verschwand der Fehlerkasten darueber, hielt Flutter
        // sonst diesen Kasten fuer jenen (beides Container) und baute das
        // Feld neu: nach "zu lang" kam nur der erste Buchstabe an, dann war
        // der Fokus weg (t04, 22.12.2026).
        key: const ValueKey('eingabezeile'),
        padding: const EdgeInsets.fromLTRB(Masse.block, 10, Masse.block, 12),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: p.lineSoft))),
        // DER ABSTAND GEHOERT NACH INNEN, nicht um das Container herum: so
        // laeuft die Trennlinie und der Hintergrund bis an den Rand durch, und
        // nur der Inhalt bleibt ueber der Systemleiste. Genauso macht es die
        // Reiterleiste in buildNav().
        //
        // Bei offener Tastatur ist padding.bottom von sich aus 0 — Flutter
        // zieht die Tastaturhoehe ab. Es entsteht also kein doppelter Abstand.
        child: SafeArea(
          top: false,
          // Knoepfe dieser Zeile gehoeren zum Feld: am Rechner nahm ihm ein
          // Klick auf "Senden" sonst den Fokus.
          child: TextFieldTapRegion(child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          // DIESER KNOPF WAR EIN BILD. Bis zum 26.07.2026 stand hier ein
          // Container ohne GestureDetector: er sah aus wie ein Knopf, liess
          // sich druecken und tat nichts. Jetzt haengt die Dateiauswahl daran.
          //
          // Waehrend ein Versand laeuft, ist er stumm — einer nach dem
          // anderen. Dass er das ist, sieht man ihm an (p.dim statt p.muted),
          // statt dass ein Tippen ins Leere geht.
          //
          // Fuer die Vorlesefunktion hiess er nur "plus"; jetzt sagt er, was
          // hinter ihm liegt, und waehrend eines Versands, dass er gerade
          // nicht geht.
          _knopfAnsage(t('barrierefreiheit_semantik.mehrAnhaengen'), st.schwebendeKennung == null, Masse.trefferflaeche(
            // DATEI ODER UMFRAGE. Ein Menue statt zweier Knoepfe: die
            // Eingabezeile ist am Telefon schon voll.
            onTap: st.schwebendeKennung == null ? () => plusMenue(cid) : null,
            // So hoch wie die Trefferflaeche: sonst stuende das Plus mittig in
            // ihr und damit hoeher als Feld und Senden (siehe Masse).
            child: ExcludeSemantics(child: Container(
              width: Masse.eingabeHoehe, height: Masse.eingabeHoehe, alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: p.surf2,
                  borderRadius: BorderRadius.circular(Masse.eingabeRund),
                  border: Border.all(
                      color: st.schwebendeKennung == null ? p.line : p.lineSoft)),
              child: Text('+',
                  style: TextStyle(
                      color: st.schwebendeKennung == null ? p.muted : p.dim,
                      fontSize: 22,
                      fontWeight: FontWeight.w300,
                      height: 1)),
            )),
          )),
          const SizedBox(width: Masse.nah),
          Expanded(
            child: Container(
              // Mindesthoehe statt fester Hoehe, mittig: eine Zeile steht in
              // der Mitte, und das Feld fluchtet mit den Knoepfen daneben.
              constraints: const BoxConstraints(minHeight: Masse.eingabeHoehe),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(color: p.surf2, borderRadius: BorderRadius.circular(Masse.eingabeRund), border: Border.all(color: p.line)),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: CallbackShortcuts(
                // AM RECHNER schickt die blanke Eingabe, UMSCHALT+EINGABE
                // MACHT EINE NEUE ZEILE. Bis 22.11.2026 war das Feld einzeilig:
                // ein Zeilenumbruch liess sich nicht tippen, eingefuegte
                // Umbrueche verschwanden, und Umschalt+Eingabe schickte ab
                // (QA-Bericht vom 18.11.2026).
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.enter, shift: true):
                      _neueZeile,
                  const SingleActivator(LogicalKeyboardKey.numpadEnter, shift: true):
                      _neueZeile,
                },
                child: TextField(
                key: const ValueKey('schreibfeld'),
                controller: draftCtl,
                focusNode: _entwurfFokus,
                minLines: 1,
                maxLines: 5,
                // AM HANDY MACHT DIE EINGABETASTE EINE NEUE ZEILE, wie bei
                // WhatsApp und Signal; gesendet wird mit dem Knopf. Bis
                // 22.12.2026 schickte sie ab, und eine neue Zeile liess sich
                // dort gar nicht tippen (t04, Fund 12).
                keyboardType: _amRechner ? TextInputType.text : TextInputType.multiline,
                // INKOGNITO-TASTATUR, wie bei Signal und Threema — hier immer:
                // die Tastatur soll aus verschluesselten Unterhaltungen keine
                // Woerter lernen und sie spaeter anderswo vorschlagen. Das
                // Woerterbuch der Tastatur ist eine Kopie, die niemand
                // verschluesselt.
                enableIMEPersonalizedLearning: false,
                onChanged: (text) {
                  // Der Hinweis zaehlt mit, bis es passt.
                  if (st.letzterFehler == 'zuLang') {
                    if (zuVieleZeichen(text) == 0) {
                      st.vergissFehler();
                    } else {
                      setState(() {});
                    }
                  }
                  if (st.letzterFehler == 'nichtGesendet') st.vergissFehler();
                  // Ein Befehl ist kein Tippen fuer die Gegenseite: wer
                  // "/timer" schreibt, schreibt niemandem.
                  st.eingabeGeaendert(cid, text.startsWith('/') ? '' : text);
                  // Neu zeichnen, solange ein Befehl dasteht — und EINMAL
                  // danach, damit die Leiste auch wieder verschwindet.
                  // "/" am Anfang oder ein "@" in einer Gruppe: die Leisten
                  // darueber haengen am Text.
                  final befehl = text.startsWith('/') ||
                      (text.contains('@') && st.gruppeZu(cid) != null);
                  if (befehl || _warBefehl) setState(() {});
                  _warBefehl = befehl;
                },
                style: mono(size: 14, color: p.ink),
                cursorColor: p.accent,
                textInputAction:
                    _amRechner ? TextInputAction.send : TextInputAction.newline,
                // Leer mit Absicht: ohne sie gibt das Feld beim Abschicken den
                // Fokus ab, und der naechste Satz ging ins Leere.
                onEditingComplete: () {},
                onSubmitted: (_) => send(),
                decoration: InputDecoration.collapsed(hintText: t('message'), hintStyle: mono(size: 14, color: p.dim)),
              ),
              ),
            ),
          ),
          const SizedBox(width: Masse.nah),
          // SPRACHNACHRICHT: nur, wo es den Kanal gibt (Android). Einmal
          // tippen nimmt auf, noch einmal tippen schickt; das Kreuz daneben
          // verwirft. Kein "gedrueckt halten": das verlangt eine ruhige Hand,
          // und ein verrutschter Daumen schickte eine halbe Nachricht.
          if (st.spracheMoeglich && _bearbeitungsZiel == null) ...[
            if (_aufnahmeSeit != null) ...[
              Semantics(
                button: true,
                toggled: _spracheEinmal,
                label: t('onceToggle'),
                child: GestureDetector(
                  key: const ValueKey('sprache-einmal'),
                  onTap: () => setState(() => _spracheEinmal = !_spracheEinmal),
                  child: Container(
                    width: Masse.eingabeHoehe, height: Masse.eingabeHoehe, alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: _spracheEinmal ? p.tint : p.surf2,
                        borderRadius: BorderRadius.circular(Masse.eingabeRund),
                        border: Border.all(color: _spracheEinmal ? p.tintLine : p.line)),
                    child: ExcludeSemantics(child: Text('1×', style: mono(size: 11, weight: FontWeight.w600,
                        color: _spracheEinmal ? p.tintInk : p.muted))),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Semantics(
                button: true,
                label: t('voiceDiscard'),
                child: GestureDetector(
                  onTap: _verwirfAufnahme,
                  child: Container(
                    width: Masse.eingabeHoehe, height: Masse.eingabeHoehe, alignment: Alignment.center,
                    decoration: BoxDecoration(color: p.surf2, borderRadius: BorderRadius.circular(Masse.eingabeRund), border: Border.all(color: p.line)),
                    child: ExcludeSemantics(child: Text('×', style: TextStyle(color: p.muted, fontSize: 20, height: 1))),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Semantics(
              button: true,
              label: _aufnahmeSeit == null ? t('voice') : t('voiceSend'),
              child: GestureDetector(
                onTap: () => _aufnahmeSeit == null ? _starteAufnahme(cid) : _schickeAufnahme(cid),
                child: Container(
                  key: ValueKey(_aufnahmeSeit == null ? 'mikro-bereit' : 'mikro-laeuft'),
                  height: Masse.eingabeHoehe, alignment: Alignment.center,
                  constraints: const BoxConstraints(minWidth: Masse.eingabeHoehe),
                  padding: EdgeInsets.symmetric(horizontal: _aufnahmeSeit == null ? 0 : 12),
                  decoration: BoxDecoration(
                      color: _aufnahmeSeit == null ? p.surf2 : p.tint,
                      borderRadius: BorderRadius.circular(Masse.eingabeRund),
                      border: Border.all(color: _aufnahmeSeit == null ? p.line : p.tintLine)),
                  // GEZEICHNET, NICHT GESETZT: Punkt = aufnehmen, Quadrat =
                  // anhalten, wie an jedem Rekorder. Als Textzeichen (● ■)
                  // hing ihre Groesse an der Schrift — das ● war in Chivo Mono
                  // ein Stecknadelkopf neben dem vollen "+" (Emulatorlauf
                  // 25.09.2026).
                  child: _aufnahmeSeit == null
                      ? Container(
                          width: 12, height: 12,
                          decoration: BoxDecoration(color: p.muted, shape: BoxShape.circle))
                      : Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(
                              width: 9, height: 9,
                              decoration: BoxDecoration(
                                  color: p.tintInk, borderRadius: BorderRadius.circular(1.5))),
                          const SizedBox(width: 8),
                          Text(_aufnahmeDauer(), style: mono(size: 12, color: p.tintInk)),
                        ]),
                ),
              ),
            ),
            const SizedBox(width: Masse.nah),
          ],
          // AUSGEFUELLT, SOBALD ES ETWAS ZU SENDEN GIBT. Vorher immer nur
          // umrandet, ob das Feld leer war oder nicht; jetzt sieht man der
          // Zeile an, ob ein Tippen auf Senden etwas tut. Antippbar bleibt
          // der Knopf trotzdem: bei leerem Feld sagt er, was er sonst noch
          // kann (siehe unten), und _planeSenden() tut dann ohnehin nichts.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: draftCtl,
            builder: (context, wert, _) {
              final bereit = wert.text.trim().isNotEmpty;
              // DAS PLANEN WAR UNSICHTBAR. Langer Druck und Rechtsklick planen
              // laengst, aber nichts am Knopf sagte das (Erstnutzer-Bewertung
              // vom 20.12.2026). Jetzt steht es im Hinweis daran:
              // am Rechner beim Ueberfahren, am Telefon beim Tippen auf den
              // noch leeren Knopf — dort tut ein Tippen sonst nichts. Die
              // Vorleseschrift liest ihn ohnehin mit.
              //
              // "manual", nicht der Standard: der Hinweis erscheint am Telefon
              // sonst auf langen Druck — und genau der plant.
              return Tooltip(
                message: _imFenster
                    ? t('chat_bedienung.planen_pc')
                    : t('chat_bedienung.planen_halten'),
                triggerMode: TooltipTriggerMode.manual,
                waitDuration: const Duration(milliseconds: 600),
                decoration: BoxDecoration(
                    color: p.surf2,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: p.line)),
                textStyle: mono(size: 11, color: p.ink),
                child: Builder(builder: (innen) => GestureDetector(
                key: const ValueKey('senden-knopf'),
                // Das Feld JETZT fragen, nicht [bereit]: das stammt vom
                // letzten Bauen und kann einen Tastendruck alt sein.
                onTap: () {
                  if (draftCtl.text.trim().isNotEmpty) {
                    unawaited(send());
                  } else {
                    innen.findAncestorStateOfType<TooltipState>()?.ensureTooltipVisible();
                  }
                },
                // LANGER DRUCK PLANT, wie bei Signal. Rechtsklick am Rechner.
                onLongPress: _planeSenden,
                onSecondaryTap: _planeSenden,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: Masse.eingabeHoehe, alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(
                      color: bereit ? p.accent : p.surf2,
                      borderRadius: BorderRadius.circular(Masse.eingabeRund),
                      border: Border.all(color: bereit ? p.accent : p.line)),
                  child: Text(t('send').toUpperCase(),
                      style: mono(size: 11.5, weight: FontWeight.w600,
                          color: bereit ? p.onAcc : p.muted, spacing: 1.2)),
                ),
              )),
              );
            },
          ),
          ])),
        ),
      ),
    ]);
  }

  String? chatFehlerText() {
    final f = st.letzterFehler;
    if (f == null) return null;
    if (f == 'zuLang') return t('tooLong');
    if (f == 'nichtMehrMoeglich') return t('notPossible');
    if (f == 'geplantVorbei') return t('schedulePast');
    if (f == 'mikrofonNein') return t('micDenied');
    if (f == 'mikrofonDauerhaft') return t('micDeniedForever');
    if (f == 'aufnahmeFehler') return t('micFailed');
    if (f == 'lagerVoll') return t('attachFull');
    if (f == 'tagesmenge') return t('attachQuota');
    if (f == 'anhangKaputt') return t('attachBroken');
    if (f == 'anhangNetz' || f == 'anhangFehler') return t('attachNet');
    if (f == 'anhangWeb') return t('attachWeb');
    if (f == 'anhangLaeuft') return t('attachBusy');
    if (f == 'anhangKeineApp') return t('attachNoApp');
    if (f == 'anhangUnlesbar') return t('attachUnreadable');
    if (f == 'anhangFehlt') return t('attachMissing');
    if (f == 'nurNahbereich') return t('nearOnlyNoAttach');
    if (f.startsWith('anhangZuGross:')) return t('attachTooBig');
    if (f == 'metaNichtEntfernt') return t('metaNotRemoved');
    if (f == 'gruppeVoll') return t('groupFull');
    // Schluessel, die anderswo gesetzt werden, aber hier landen koennen —
    // roh stand dann "phraseUngueltig" ueber der Eingabezeile.
    if (f == 'phraseUngueltig') return t('phraseInvalid');
    if (f == 'adresseUngueltig') return t('badAddress');
    if (f == 'pushFremd') return t('pushForeign');
    if (f == 'sicherungPasstNicht') return t('backupWrong');
    // WAS HIER NICHT AUFGEZAEHLT IST, WIRD TROTZDEM GEZEIGT.
    //
    // Vorher stand hier `return null` — jeder Fehler ohne eigenen Satz
    // verschwand also spurlos. Das ist die schlechteste aller Auskuenfte: der
    // Nutzer sieht, dass nichts ankommt, und die App schweigt dazu.
    //
    // Ein unuebersetzter technischer Text ist haesslich, aber er laesst sich
    // abfotografieren und weitergeben. Genau das brauchte ich am 29.07.2026
    // und hatte es nicht.
    return f;
  }
}
