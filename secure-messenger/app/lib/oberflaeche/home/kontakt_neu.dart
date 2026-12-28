// kontakt_neu.dart — Kontakt hinzufuegen, QR-Scan, Anfrage senden.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

extension _KontaktNeu on _HomeState {
  /// Liest eine Adresse per Kamera ein.
  ///
  /// Der sicherste Weg, eine Adresse auszutauschen: ein QR-Code im
  /// persoenlichen Gespraech geht durch keinen Kanal, den jemand veraendern
  /// koennte. Bei 56 Zeichen ist Abtippen ausserdem fehleranfaellig.
  Future<void> _scanneQr() async {
    if (_amMac) {
      final code = await _qrAmMac(
        titel: t('scan'),
        hinweis: t('scanHint'),
        fremderCode: t('n_einladen.scanFremderCode'),
        passt: (s) => findeId(s, gueltig: st.adresseGueltig) != null,
      );
      final id = code == null ? null : findeId(code, gueltig: st.adresseGueltig);
      if (id != null && mounted) setState(() => addCtl.text = adresseFormatiert(id));
      return;
    }
    final adresse = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => QrScanScreen(
          titel: t('scan'),
          hinweis: t('scanHint'),
          keineKamera: t('scanNoCamera'),
          abbrechen: t('cancel'),
          keinZugriff: t('n_einladen.scanKeinZugriff'),
          stattdessen: t('n_einladen.scanStattdessen'),
          fremderCode: t('n_einladen.scanFremderCode'),
          // EINE ROHE ID ODER EIN EINLADUNGSLINK ([findeId]), und an beiden
          // Stellen dieselbe Funktion.
          //
          // Bis 22.12.2026 ging hier nur die rohe ID; einen QR-Code mit
          // Einladungslink uebersah der Leser stumm. Noch frueher stand hier
          // `RegExp(r'[s-]')` — eine Zeichenklasse aus 's' und '-', nicht
          // "Leerraum oder Strich". Aus jeder gescannten Adresse fiel
          // damit der Buchstabe s heraus, und Adressen sind Base32 in
          // Kleinbuchstaben: s kommt in fast jeder vor. Die Pruefsumme
          // scheiterte, der Leser nahm den Code NIE an und suchte weiter. Von
          // aussen sah es aus, als koenne die App keine QR-Codes lesen.
          istGueltig: (s) => findeId(s, gueltig: st.adresseGueltig) != null,
        ),
      ),
    );
    if (adresse == null || !mounted) return;
    final id = findeId(adresse, gueltig: st.adresseGueltig);
    if (id != null) setState(() => addCtl.text = adresseFormatiert(id));
  }

  /// Ob es hier einen Scanner gibt: der von Android und iPhone, oder das
  /// Kamerafenster des Macs ([QrKamera]).
  bool get _scannerGehtHier => _amMac || kameraFotoMoeglich(imBrowser: imBrowser);

  /// Das Kamerafenster am Mac. Null: abgebrochen, oder es ging nicht auf (dann
  /// steht da, warum).
  Future<String?> _qrAmMac({
    required String titel,
    required String hinweis,
    required String fremderCode,
    required bool Function(String) passt,
  }) async {
    final e = await QrKamera.scanne(
        titel: titel,
        hinweis: hinweis,
        abbrechen: t('cancel'),
        fremderCode: fremderCode,
        passt: passt);
    if (e.hindernis != null) {
      _qrHinweis(e.hindernis == QrKameraHindernis.keinZugriff
          ? 'n_apple.kameraMac'
          : 'scanNoCamera');
    }
    return e.code;
  }

  /// Ob "QR-Bild öffnen" hier geht: am Rechner (Windows, Linux, Mac) ueber die
  /// Dateiwahl des Kanals bitdm/dateien, im Browser ueber ein
  /// <input type=file>. Auf Android und dem iPhone gibt es dafuer den
  /// Kamera-Scanner. Ohne Dateiwahl ([DateiWahl.auswahlFehlt]) waere es ein
  /// Knopf, der nichts tut.
  bool get _qrBildGehtHier =>
      !kameraFotoMoeglich(imBrowser: imBrowser) &&
      (kIsWeb || st.dateien.auswahlFehlt == null);

  /// Sagt, warum nichts ins Feld kam. Laenger sichtbar als [_hinweis]: es ist
  /// ein ganzer Satz, und er sagt, was man jetzt tun kann.
  void _qrHinweis(String schluessel) =>
      _hinweis(t(schluessel), dauer: const Duration(seconds: 5));

  /// "Einfügen": holt die ID aus der Zwischenablage — eine rohe ID, einen
  /// Einladungslink oder einen ganzen Einladungstext mit Link darin
  /// ([findeId]).
  ///
  /// BIS DEZEMBER 2026 kam der Text ungeprueft ins Feld. Ein Einladungslink
  /// endete dann beim Senden als "keine gueltige BitDM-ID", obwohl die ID
  /// darin stand. Jetzt kommt nur eine gueltige ID ins Feld, und wenn keine da
  /// ist, steht da, warum.
  Future<void> _fuegeEin() async {
    final text = await _ablageText();
    if (!mounted) return;
    if (text == null) return _qrHinweis('n_apple.einsetzenNein');
    final id = findeId(text, gueltig: st.adresseGueltig);
    if (id == null) {
      _qrHinweis('qr_am_pc.keineIdInAblage');
      return;
    }
    setState(() => addCtl.text = adresseFormatiert(id));
  }

  /// "QR-Bild öffnen": ein Bild waehlen (PNG, JPG) und den QR-Code darin
  /// lesen. Fuer PC und Browser, wo es keinen Kamera-Scanner gibt.
  ///
  /// Das Bild wird nur hier gelesen (qr_aus_bild.dart): nichts wird
  /// gespeichert, nichts gesendet. Und wie beim Scannen fuellt ein Fund nur
  /// das Feld; die Anfrage schickt der Mensch.
  Future<void> _qrAusBild() async {
    final erg = kIsWeb ? await _qrBildImBrowser() : await _qrBildVomGeraet();
    if (erg == null || !mounted) return; // abgebrochen
    final inhalt = erg.inhalt;
    if (inhalt == null) {
      _qrHinweis(switch (erg.fehler) {
        QrBildFehler.zuGross => 'qr_am_pc.bildZuGross',
        QrBildFehler.unlesbar => 'qr_am_pc.bildUnlesbar',
        _ => 'qr_am_pc.keinQrImBild',
      });
      return;
    }
    final id = findeId(inhalt, gueltig: st.adresseGueltig);
    if (id == null) {
      _qrHinweis('qr_am_pc.qrOhneId');
      return;
    }
    setState(() => addCtl.text = adresseFormatiert(id));
  }

  Future<QrBildErgebnis?> _qrBildImBrowser() async {
    final Uint8List? bytes;
    try {
      bytes = await browserDateiLesen(annehmen: 'image/*');
    } catch (_) {
      // Der Browser konnte die gewaehlte Datei nicht lesen.
      return const QrBildErgebnis.fehler(QrBildFehler.unlesbar);
    }
    return bytes == null ? null : qrAusBildDatei(bytes);
  }

  /// Ueber dieselbe Dateiwahl wie "Datei anhaengen". Der Zugang geht IMMER
  /// zurueck, und gleich nach dem Lesen, nicht erst nach dem Suchen — siehe
  /// [anhangWaehlen].
  Future<QrBildErgebnis?> _qrBildVomGeraet() async {
    final g = await st.imSystemDialog(st.dateien.waehlen);
    if (g == null) return null;
    final Uint8List bytes;
    try {
      if (g.groesse > qrBildHoechstens) {
        return const QrBildErgebnis.fehler(QrBildFehler.zuGross);
      }
      bytes = await g.datei.readAsBytes();
    } on Exception {
      return const QrBildErgebnis.fehler(QrBildFehler.unlesbar);
    } finally {
      await st.dateien.gibFrei(g.zettel);
    }
    return qrAusBildDatei(bytes);
  }

  /// Was im Feld steht, als ID zum Senden — oder '' fuer "noch nicht senden".
  ///
  /// Am PC fuegt man mit Strg+V direkt ins Feld ein, an "Einfügen" vorbei —
  /// steht dort ein Einladungslink oder ein ganzer Einladungstext, wird die
  /// ID daraus genommen und das Feld zeigt sie. Eine blosse ID geht genau wie
  /// bisher hinaus.
  ///
  /// EINE AUS TEXT GEZOGENE ID GEHT NICHT IM SELBEN DRUCK HINAUS. Bis
  /// 21.12.2026 ging die Anfrage sofort an die erste gueltige ID im Text —
  /// sichtbar wurde sie erst danach, und bei mehreren IDs war es nicht
  /// unbedingt die gemeinte. Jetzt steht sie zuerst im Feld, und gesendet
  /// wird mit dem naechsten Druck auf "Anfrage senden", wie bei "Einfügen"
  /// (id_finden.dart: ein Fund fuellt nur das Feld).
  String _idAusFeld() {
    final roh = addCtl.text;
    final blank = roh.replaceAll(RegExp(r'[\s\-]'), '');
    if (blank.isEmpty || st.adresseGueltig(blank)) return blank;
    final id = findeId(roh, gueltig: st.adresseGueltig);
    if (id == null) return blank; // der Kern meldet "ungueltig", wie bisher
    addCtl.text = adresseFormatiert(id);
    _qrHinweis('qr_am_pc.idAusText');
    return '';
  }

  Future<void> sendReq() async {
    final eingabe = _idAusFeld();
    if (eingabe.isEmpty) return;
    // Eine blockierte ID: erst fragen. Das Hinzufuegen hebt die Blockierung
    // auf (blockieren.dart, _darfBlockierteAnfragen).
    if (!await _darfBlockierteAnfragen(eingabe)) return;
    final r = await st.kontaktHinzufuegen(eingabe, name: nameCtl.text);
    if (!mounted) return;
    // Er gehoert zu DIESER ID. Bliebe er stehen, bekaeme der naechste Kontakt
    // denselben Namen.
    if (r.art != Hinzugefuegt.ungueltig) nameCtl.clear();
    // HATTE DIE GEGENSEITE SCHON ANGEFRAGT, war das ein Annehmen — und dann
    // geht der Chat auf, genau wie beim Annehmen auf der Karte ([acceptReq]).
    final id = r.id;
    if (r.art == Hinzugefuegt.angenommen && id != null) {
      await _zumNeuenChat(id);
      return;
    }
    setState(() => reqErgebnis = r.art == Hinzugefuegt.ungueltig ? null : r);
    // AUF DEM iPHONE GEHT DIE TASTATUR DANN ZU: sie liegt sonst ueber der Karte mit "Chat
    // öffnen".
    if (_aufIphone && reqErgebnis != null) FocusManager.instance.primaryFocus?.unfocus();
    // JETZT und nicht erst bei der Zusage: die ist es ja, die man sonst
    // verpasst.
    if (r.art != Hinzugefuegt.ungueltig && r.art != Hinzugefuegt.schonKontakt) {
      await _frageHinweise('Anfrage');
    }
  }

  /// Oeffnet den Chat mit einem Kontakt, der gerade erst einer wurde.
  Future<void> _zumNeuenChat(String id) async {
    await st.unterhaltungOeffnen(id);
    if (!mounted) return;
    setState(() { reqErgebnis = null; screen = 'chat'; chat = id; });
    await _frageHinweise('Annahme');
  }

  /// Die Karte unter "Anfrage senden": was aus der Anfrage geworden ist.
  ///
  /// DER STAND KOMMT VOM KONTAKT, nicht vom Senden. Bis 21.12.2026 stand hier
  /// nur, was der Druck auf den Knopf ergeben hatte, und dabei blieb es: die
  /// Gegenseite hatte laengst angenommen und schon geschrieben, und die Karte
  /// sagte weiter "Ausstehend – der Chat öffnet sich, sobald die Gegenseite
  /// bestätigt" (Zweiertest der Web-Fassung). Home horcht am AppState, die
  /// Karte wechselt also in dem Augenblick, in dem die Zusage eintrifft.
  ///
  /// EIN KNOPF STATT EINES SPRUNGS: von selbst aufzugehen risse jemanden aus
  /// dem Feld, der gerade die naechste ID eintippt.
  Widget _anfrageKarte(({Hinzugefuegt art, String? id}) erg) {
    final kontakt = st.kontakte.where((k) => k.id == erg.id).firstOrNull;
    // Zurueckgezogen, entfernt oder blockiert: dann steht nichts mehr aus.
    if (kontakt == null) return const SizedBox.shrink();
    final offen = kontakt.state != ContactState.active;
    final satz = t(switch (erg.art) {
      Hinzugefuegt.schonKontakt => 'reqKnownNote',
      _ when !offen => 'reqAcceptedNote',
      Hinzugefuegt.wartet => 'reqWaitsNote',
      // Kommt die Verbindung, geht sie hinaus — dann stimmt der
      // gewoehnliche Satz.
      Hinzugefuegt.wartetAufNetz when st.verbindung != ConnectionState.online =>
        'n_kontaktweg.wartetAufNetz',
      Hinzugefuegt.wartetAufPlatz when st.speicherKlemmt => 'n_kontaktweg.wartetAufPlatz',
      // Voll wurde er erst mit dieser Anfrage.
      _ when st.anfrageWartetAufPlatz(kontakt) => 'n_kontaktweg.wartetAufPlatz',
      _ when st.serverKenntNicht(kontakt.id) =>
        st.eigenerServer == null ? 'n_leitung.idUnbekannt' : 'n_server.anfrageWartet',
      _ => 'reqSentNote',
    });
    if (_apple != null) return _appleAnfrageGruppe(kontakt.id, satz, erg.art, offen: offen);
    if (_m3 != null) return _m3AnfrageKarte(kontakt.id, satz, erg.art, offen: offen);
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: _deko(color: p.surf, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          // "Ausstehend" nur, wo etwas aussteht, "Angenommen" nur, wo etwas
          // angefragt war.
          if (erg.art != Hinzugefuegt.schonKontakt) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: _deko(color: p.tint, borderRadius: BorderRadius.circular(4)),
              child: Text(gross(t(offen ? 'pending' : 'reqAccepted')), style: mono(size: 10, weight: FontWeight.w500, color: p.tintInk, spacing: 1.2)),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(kontaktEinzeilig(kontakt.id),
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: doto(size: 13, weight: FontWeight.w600, color: p.muted, spacing: 0.8)),
          ),
        ]),
        const SizedBox(height: 6),
        // Vorgelesen, wenn er wechselt: die Zusage kommt, ohne dass jemand
        // etwas gedrueckt hat.
        Semantics(
          liveRegion: true,
          child: Text(satz, style: mono(size: 12, color: p.muted, height: 1.4)),
        ),
        if (!offen) ...[
          const SizedBox(height: 12),
          _knopfBreite(outlineBtn(t('openChat'), () => _zumNeuenChat(kontakt.id),
              padding: const EdgeInsets.all(11))),
        ],
      ]),
    );
  }

  /// Dasselbe in "Liquid Glass": eine Zeile wie ueberall, mit Bild, Name und einem Haken,
  /// und "Chat öffnen" ist der eine grosse Knopf. "Anfrage senden" ist dann weg ([addScreen]).
  Widget _appleAnfrageGruppe(String id, String satz, Hinzugefuegt art, {required bool offen}) {
    final f = _apple!;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        settingCard(
          child: Row(children: [
            _appleBild(id, mass(32, 44)),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(kontaktEinzeilig(id),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _alsKennung(_zeilenTitel, wenn: st.spitznameVon(id) == null)),
                  const SizedBox(height: 2),
                  // Der Stand nur, wo etwas angefragt war.
                  if (art != Hinzugefuegt.schonKontakt)
                    Text(t(offen ? 'pending' : 'reqAccepted'),
                        style: systemschrift(12,
                            gewicht: FontWeight.w500, farbe: p.muted, hoehe: 1.3)),
                ]),
              ),
            ),
            const SizedBox(width: 12),
            ExcludeSemantics(
              child: Zeichen(offen ? 'clock' : 'checkmark.circle.fill',
                  groesse: 18, farbe: offen ? p.muted : f.gruen),
            ),
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(mass(12, 16), 7, 12, 0),
          child: Text(satz, style: systemschrift(11, farbe: p.muted, hoehe: 1.35)),
        ),
        if (!offen) ...[
          const SizedBox(height: 16),
          _knopfBreite(outlineBtn(t('openChat'), () => _zumNeuenChat(id),
              padding: const EdgeInsets.all(13))),
        ],
      ]),
    );
  }

  /// Warum die Anfrage nicht hinausging, oder nichts.
  List<Widget> _adressFehler() {
    if (!st.adressFehler) return const [];
    final text = t(switch (st.letzterFehler) {
      'eigeneId' => 'n_einstieg.eigeneId',
      'anfrageGingNicht' => 'n_einstieg.anfrageGingNicht',
      _ => 'badAddress',
    });
    return [
      const SizedBox(height: 12),
      Semantics(
        liveRegion: true,
        child: _m3 != null
            ? _m3AdressFehler(text)
            : Text(text,
                key: const ValueKey('adress-fehler'),
                style: mono(size: 11.5, color: p.accLight, height: 1.5)),
      ),
    ];
  }

  // ---- ADD ----

  /// Der Kasten um das Feld fuer die ID.
  Widget _idKasten(Widget feld) => _m3 != null
      ? _m3Feldkasten(feld, name: t('idLabel'), fokus: _addFokus)
      : Container(
          decoration: _deko(
              color: p.surf2,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: _imFenster && _addFokus.hasFocus ? p.accent : p.line)),
          padding: const EdgeInsets.all(11),
          child: feld);

  TextStyle _idFeldStil(Color farbe) => _m3 != null
      ? M3Schrift.textGross(farbe).copyWith(letterSpacing: .8)
      : _alsKennung(doto(size: 15, weight: _apple == null ? FontWeight.w600 : FontWeight.w400, color: farbe, spacing: 1.4, height: 1.7));

  Widget addScreen() {
    // IST SIE HINAUS, ist "Anfrage senden" nicht mehr der naechste Schritt. Kommt eine andere
    // ID ins Feld, ist es wieder da ([_addGeaendert]).
    final hinaus = _eigeneForm &&
        st.kontakte.any((k) => k.id == reqErgebnis?.id);
    final knoepfe = [
      _knopfMitZeichen(t('paste'), _fuegeEin, 'doc.on.doc'),
      // KEIN QR-SCANNER AUSSERHALB VON ANDROID UND IPHONE. pubspec.lock
      // bringt nur camera_android_camerax, camera_avfoundation (iPhone)
      // und camera_web mit — auf Windows, Linux und dem Mac wirft `availableCameras()` eine
      // MissingPluginException. Der Druck landete also auf einer Seite mit
      // Fehlermeldung statt auf einem Scanner. Im Web gibt es camera_web,
      // dort ist aber `startImageStream` nicht umgesetzt — dasselbe Ende.
      //
      // Dieselbe Begruendung wie bei den Anmeldefaktoren (`_faktorGehtHier`):
      // ein Bedienelement, das auf Tippen mit einem Fehler antwortet, laesst
      // am Rest der App zweifeln. Im Widget-Test meldet Flutter android,
      // dort bleibt der Knopf sichtbar.
      if (_scannerGehtHier) _knopfMitZeichen(t('scan'), _scanneQr, 'qrcode'),
      // STATT DES SCANNERS AM PC UND IM BROWSER: ein QR-Code als Bild
      // (Bildschirmfoto, Bild aus einer Mail). Begruendung bei
      // [_qrBildGehtHier].
      if (_qrBildGehtHier)
        _knopfMitZeichen(t('qr_am_pc.bildOeffnen'), _qrAusBild, 'photo'),
    ];
    final Widget inhalt = Padding(
      padding: _seitenRand(const EdgeInsets.fromLTRB(22, 17, 22, 22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          iconBtn('‹', _gehZurueck),
          if (!_eigeneForm) const SizedBox(width: 11),
          // FEHLERBEHEBUNG, AUCH FUER ANDROID: ohne Expanded laeuft eine
          // laengere Uebersetzung aus der Row heraus ("Kontakt hinzufügen" auf
          // einem schmalen Telefon). Dass 'restore' und 'test' das
          // Expanded schon hatten, macht es hier nicht zur Angleichung — es war
          // an dieser Stelle schlicht kaputt.
          Expanded(child: h2(t('addTitle'), size: 20, neben: 41 + Masse.antippMass)),
          _mehrDazu('finden'),
        ]),
        if (_m3 == null) ...[
          const SizedBox(height: 16),
          // Der Name steht am Feld selbst.
          ExcludeSemantics(child: Text(gross(t('idLabel')), style: mono(size: 10.5, color: p.dim, spacing: 1.6))),
          const SizedBox(height: 6),
        ],
        // Strg+Eingabe schickt die Anfrage; Begruendung siehe 'restore'. Der
        // Rahmen zeigt den Fokus, damit man das leere Feld am Zug erkennt.
        _mitStrgEingabe(
          sendReq,
          _idKasten(Semantics(
            // "BitDM-ID" STATT DER BEISPIEL-ID: die wurde Zeichen fuer Zeichen
            // vorgelesen und klang, als stuende schon etwas im Feld.
            container: true,
            label: t('idLabel'),
            child: TextField(
            autofillHints: ausfuellen,
            key: const ValueKey('neue-id'),
            controller: addCtl,
            focusNode: _addFokus,
            maxLines: 3,
            // AM RECHNER SCHICKT DIE EINGABETASTE DIE ANFRAGE, wie es unter F1
            // steht. Bis 22.12.2026 machte sie eine leere Zeile, und eine ID
            // hat keine Zeilen. "text", damit der Browser keine einfuegt.
            keyboardType: _amRechner ? TextInputType.text : null,
            textInputAction: _amRechner ? eingabeAktion(TextInputAction.done) : null,
            onEditingComplete: _amRechner ? () {} : null,
            onSubmitted: _amRechner ? (_) => unawaited(sendReq()) : null,
            style: _idFeldStil(p.ink),
            cursorColor: p.accent,
            decoration: InputDecoration.collapsed(
                hintText: null,
                // So viele Zeilen wie das Feld, sonst waechst es mit.
                hint: ExcludeSemantics(
                    child: Padding(
                        // Sonst steht die Schreibmarke auf dem ersten Buchstaben.
                        padding: EdgeInsets.only(left: _apple == null ? 0 : 2),
                        child: Text(beispielAdresse, maxLines: 3, overflow: TextOverflow.ellipsis, style: _idFeldStil(p.dim))))),
          ))),
        ),
        const SizedBox(height: 8),
        // Umbrechen darf sie nur auf dem Glas: ein `smallBtn` fuellte sonst je eine Zeile.
        if (!_eigeneForm && _retro == null) Row(spacing: 8, children: knoepfe) else Wrap(spacing: 8, runSpacing: 8, children: knoepfe),
        // Kam die ID aus einem Einladungslink: sagen, dass noch nichts
        // passiert ist (home/einladungslink.dart).
        if (_einladungsId != null) _einladungsHinweis(),
        if (!hinaus) ...[
          namensFeld(),
          const SizedBox(height: 16),
          _knopfBreite(outlineBtn(t('sendReq'), sendReq, padding: const EdgeInsets.all(13))),
        ],
        if (reqErgebnis case final erg?) _anfrageKarte(erg),
        ..._adressFehler(),
        // WER KEINE ID HAT, WEIL DER ANDERE BITDM NOCH NICHT HAT, stand hier
        // vor einem Feld, das er nicht fuellen kann.
        if (_m3 != null)
          _m3NochNicht()
        else ...[
          const SizedBox(height: 4),
          _textVerweis(t('n_einladen.nochNicht'), freundEinladen,
              key: const ValueKey('add-einladen')),
        ],
      ]),
    );

    if (_imFenster) return SingleChildScrollView(child: inhalt);
    // AUCH AM TELEFON SCROLLBAR, wie 'onboard': mit offener Tastatur ist der
    // Platz auf einem kleinen Telefon kuerzer als der Inhalt, und "Chat
    // öffnen" in der Karte laege unerreichbar dahinter.
    return LayoutBuilder(
      builder: (_, con) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: con.maxHeight),
          child: IntrinsicHeight(child: inhalt),
        ),
      ),
    );
  }
}
