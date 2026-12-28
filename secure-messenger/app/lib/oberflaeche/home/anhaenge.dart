// anhaenge.dart — Anhaenge, Bilder, Einmal-Ansicht, Sprachaufnahme.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

final _bildEndung = RegExp(r'\.(jpe?g|png|webp|gif|heic|heif|avif)$', caseSensitive: false);

/// Aus Bytes eine Zahl, die man vorlesen kann.
///
/// Tausenderschritte und nicht 1024er: die Zahl steht neben einem
/// Dateinamen, nicht in einem Speichermonitor, und "1,2 GB" ist das, was
/// auch auf der Rechnung des Mobilfunkanbieters steht.
///
/// Deutsch ([lang] 'de') mit Komma, sonst mit Punkt.
String groesseText(int bytes, String lang) {
  String z(double n, int stellen) {
    final s = n.toStringAsFixed(stellen);
    return lang == 'de' ? s.replaceFirst('.', ',') : s;
  }


  if (bytes < 1000) return '$bytes B';
  if (bytes < 1000 * 1000) return '${(bytes / 1000).toStringAsFixed(0)} KB';
  if (bytes < 1000 * 1000 * 1000) {
    return '${z(bytes / 1000000, 1)} MB';
  }
  return '${z(bytes / 1000000000, 2)} GB';
}

extension _Anhaenge on _HomeState {
  String _aufnahmeDauer() =>
      dauerText(DateTime.now().difference(_aufnahmeSeit ?? DateTime.now()));

  Future<void> _starteAufnahme(String cid) async {
    final recht = await Sprache.rechte();
    if (recht != 'ja') {
      st.setzeFehler(recht == 'dauerhaft' ? 'mikrofonDauerhaft' : 'mikrofonNein');
      return;
    }
    if (!await Sprache.starte()) {
      st.setzeFehler('aufnahmeFehler');
      return;
    }
    // Waehrend der Rechtefrage kann die Seite verlassen worden sein.
    if (!mounted || (chat ?? c1) != cid || screen != 'chat') {
      unawaited(Sprache.verwirf());
      return;
    }
    setState(() {
      _aufnahmeSeit = DateTime.now();
      _aufnahmeChat = cid;
    });
    // Die Anzeige der Dauer zaehlt sichtbar mit — sonst weiss niemand, ob
    // das Mikrofon wirklich laeuft.
    _aufnahmeTakt = Timer.periodic(
        const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  Future<void> _schickeAufnahme(String cid) async {
    _aufnahmeTakt?.cancel();
    setState(() => _aufnahmeSeit = null);
    final a = await Sprache.stoppe();
    if (a == null) {
      _hinweis(t('n_verlauf.aufnahmeKurz'), dauer: const Duration(seconds: 4));
      return;
    }
    // Erst, wenn das Mikrofon zu ist: sonst waere der Stoss mit in der Nachricht.
    if (_eigeneForm) AppleHaptik.stoss();
    // AUCH EINE SPRACHNACHRICHT IST "SELBST GESCHRIEBEN" — siehe
    // [Verlaufsliste.eigene]. Ohne das galt sie als fremde, und weil ihre Blase hoeher
    // ist als der Spielraum von 140 Punkten, blieb die Liste stehen: die
    // eigene Sprachnachricht war abgeschickt und unsichtbar (Emulatorlauf
    // 25.09.2026). Dasselbe fuer Umfrage und Anhang.
    _selbstGeschrieben = true;
    final einmal = _spracheEinmal;
    setState(() => _spracheEinmal = false);
    _zeigeVersand();
    await st.sendeSprachnachricht(cid, a, einmal: einmal);
  }

  /// Haelt eine laufende Aufnahme an und legt sie als Karte in ihre
  /// Unterhaltung: BitDM ist verdeckt (Anruf, andere App), oder der Nutzer
  /// ist woanders hingegangen.
  ///
  /// NICHT VERWERFEN (bis 22.12.2026 geschah das, still) und NICHT SENDEN:
  /// beides soll der Nutzer entscheiden. Ist BitDM inzwischen gesperrt,
  /// loescht [AppState.hebeAuf] sie.
  Future<void> _haltAufnahmeAn() async {
    final cid = _aufnahmeChat;
    final einmal = _spracheEinmal;
    // OHNE setState: gerufen wird das auch mitten in einem.
    _aufnahmeTakt?.cancel();
    _aufnahmeTakt = null;
    _aufnahmeSeit = null;
    _spracheEinmal = false;
    final Aufnahme? a;
    try {
      a = await Sprache.stoppe();
    } catch (_) {
      return; // es lief keine mehr
    }
    if (mounted) setState(() {});
    if (a == null || cid == null) return;
    await st.hebeAuf(OffenerVersand.aufnahme(cid, a, einmal: einmal));
  }

  bool istBildName(String name) => _bildEndung.hasMatch(name);

  /// Zeigt ein Bild bildschirmfuellend. Bei einer Einmal-Ansicht mit
  /// erzwungener Bildschirmsperre, und beim Schliessen ist die Datei weg.
  ///
  /// IM `finally`: sperrt die App, waehrend das Bild offen ist, schliesst die
  /// Sperre die Route (siehe [_raeumeOberflaecheAuf]) — und die Datei muss
  /// trotzdem weg. [AppState.verbraucheEinmal] kommt mit einem gesperrten
  /// Kern zurecht.
  ///
  /// DIE DATEI IST VERSCHLUESSELT (seit 25.09.2026). Bis 20 MB wird das Bild
  /// im Speicher entschluesselt und von dort gezeigt, ohne Klartextdatei;
  /// darueber ueber eine kurzlebige Kopie, die beim Schliessen wieder geht.
  /// ERST ENTSCHLUESSELN, DANN ZEIGEN: geht das schief, bleibt eine
  /// Einmal-Ansicht unverbraucht, statt ungesehen zu verschwinden.
  ///
  /// UND EINE EINMAL-ANSICHT WIRD VERBRAUCHT, BEVOR SIE ZU SEHEN IST (seit
  /// 22.12.2026). Vorher geschah das beim Schliessen: wer die App stattdessen
  /// aus der Uebersicht wischte, sah dasselbe Bild beim naechsten Start
  /// wieder, beliebig oft. Dafuer muss sie ganz in den Speicher — die Datei
  /// ist dann schon weg.
  ///
  /// UND NUR, WENN SIE SICH ZEIGEN LAESST: ein HEIC-Foto kann nicht jedes
  /// Geraet. Sonst waere sie verbraucht, und gesehen hat man einen Fehler.
  Future<void> zeigeBild(String cid, AnhangEintrag a) async {
    final pfad = a.pfad;
    if (pfad == null) return;
    Uint8List? bytes;
    File? klar;
    if (a.einmal) {
      // Die Einmal-Ansicht NICHT ueber den Vorschauspeicher — ihre Bytes
      // sollen nach dem Ansehen nirgends bleiben.
      bytes = await st.anhangBytes(cid, a.messageId, grenze: AppState.einmalGrenze);
    } else if (a.groesse <= AppState.vorschauGrenze) {
      bytes = await st.anhangVorschau(cid, a);
    }
    if (bytes == null) {
      klar = await st.anhangAlsDatei(cid, a.messageId);
      if (klar == null) return;
    }
    // Der Browser kann kein Bild aus einer Datei laden; dort kommt auch ein
    // grosses aus dem Speicher.
    final bild = fuersVollbild(bytes != null || imBrowser
        ? GeprueftesSpeicherbild(bytes ?? await klar!.readAsBytes())
        : GeprueftesDateibild(klar!));
    if (a.einmal) {
      if (!await _laesstSichZeigen(bild)) {
        if (klar != null) await st.gibAnhangFrei(klar);
        _hinweisLang(t('n_anhang.einmalUnlesbar'));
        return;
      }
      await st.geheimnisSichtbar(true);
      if (klar == null) await st.verbraucheEinmal(cid, a.messageId, pfad: pfad);
    }
    try {
      if (!mounted) return;
      await _zeigeBildRoute(bild, a);
    } finally {
      if (klar != null) await st.gibAnhangFrei(klar);
      if (a.einmal) {
        // Auch aus Flutters Bildspeicher — der hielte es sonst weiter fest.
        unawaited(bild.evict());
        await st.geheimnisSichtbar(false);
        // Nur bei einem riesigen Bild noch offen, siehe oben.
        if (klar != null) await st.verbraucheEinmal(cid, a.messageId, pfad: pfad);
      }
    }
  }

  Future<bool> _laesstSichZeigen(ImageProvider bild) async {
    if (!mounted) return false;
    var geht = true;
    await precacheImage(bild, context, onError: (_, _) => geht = false);
    return geht;
  }

  /// Dunkler Grund unter einem Knopf, der auf dem Foto liegt: auf hellen
  /// Bildern waren "‹" und "Speichern" sonst kaum zu sehen.
  Widget _aufFoto(Widget knopf) => DecoratedBox(
        decoration: _deko(
            color: Colors.black54, borderRadius: BorderRadius.circular(8)),
        child: knopf,
      );

  Future<void> _zeigeBildRoute(ImageProvider bild, AnhangEintrag a) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (ctx) => _BildSeite(zuBeimVerlassen: a.einmal, child: glasHand(ctx)
          ? HandSchwarz(
              schliessen: t('close'),
              zuKey: const ValueKey('bild-schliessen'),
              rechts: a.einmal
                  ? marke(t('onceTag'))
                  : GlasKnopf('square.and.arrow.down', t('n_anhang.speichern'),
                      () => unawaited(anhangWeitergeben(a, imVollbild: true)),
                      key: const ValueKey('bild-speichern'), zeichenGroesse: 17, aufSchwarz: true),
              child: InteractiveViewer(
                maxScale: 6,
                child: Center(child: Image(image: bild,
                    errorBuilder: (_, _, _) => Text(t('imageUnreadable'),
                        style: systemschrift(15, genau: true, farbe: HandSchwarz.schrift)))),
              ),
            )
          : AnnotatedRegion<SystemUiOverlayStyle>(value: SystemUiOverlayStyle.light, child: UnterDemTitel(child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(children: [
            Positioned.fill(
              child: InteractiveViewer(
                maxScale: 6,
                child: Center(child: Image(image: bild,
                    errorBuilder: (_, _, _) => Text(t('imageUnreadable'),
                        style: mono(size: 12, color: Colors.white70)))),
              ),
            ),
            Positioned(
              top: 12, left: 12,
              child: _aufFoto(iconBtn('‹', () => Navigator.of(ctx).pop(), color: Colors.white)),
            ),
            if (a.einmal)
              Positioned(
                top: 20, right: 16,
                child: marke(t('onceTag')),
              )
            else
              Positioned(
                top: 8, right: 8,
                child: _aufFoto(TextButton(
                  key: const ValueKey('bild-speichern'),
                  onPressed: () => unawaited(anhangWeitergeben(a, imVollbild: true)),
                  child: Text(t('n_anhang.speichern'),
                      style: mono(size: 12, color: Colors.white)),
                )),
              ),
          ]),
        ),
      )))),
    ));
  }

  /// Holt (falls noetig) und oeffnet eine empfangene Einmal-Ansicht.
  ///
  /// DOPPELT GETIPPT ZAEHLT EINMAL. Bis das Bild entschluesselt ist, steht der
  /// Knopf noch da; der zweite Tipp legte dasselbe Bild ein zweites Mal
  /// darueber, und nach dem Schliessen war es noch einmal zu sehen.
  Future<void> oeffneEinmal(String cid, Message m) async {
    if (!_einmalGehtAuf.add((cid, m.id))) return;
    try {
      await _oeffneEinmal(cid, m);
    } finally {
      _einmalGehtAuf.remove((cid, m.id));
    }
  }

  Future<void> _oeffneEinmal(String cid, Message m) async {
    var a = st.anhangZu(cid, m.id);
    if (a == null) return;
    final sprache = sprachName.hasMatch(a.name);
    // Ohne eigenen Spieler ginge sie nur ueber ein fremdes Programm, und das
    // behaelt, was es will. Dann gar nicht erst holen (die Blase sagt es).
    if (sprache && !st.spracheMoeglich) return;
    if (a.zustand != AnhangZustand.da) {
      await st.anhangHolen(cid, m.id);
      a = st.anhangZu(cid, m.id);
      if (a == null || a.zustand != AnhangZustand.da) return;
    }
    if (sprache) {
      // Abspielen und sofort verbrauchen: der Spieler haelt die Datei offen
      // (SprachKanal.kt kehrt erst nach prepare() zurueck), das Loeschen nimmt
      // nur den Namen weg. Das gilt fuer die entschluesselte Kopie genauso
      // wie fuer die verschluesselte Ablage.
      final klar = await st.anhangAlsDatei(cid, m.id);
      if (klar == null) return;
      var spielt = false;
      try {
        spielt = await st.spieler.spiele((cid, m.id), klar);
      } finally {
        await st.gibAnhangFrei(klar);
      }
      // NICHT VERBRAUCHT, WAS NIEMAND GEHOERT HAT. Bis 22.12.2026 war sie weg,
      // auch wenn der Spieler sie gar nicht abspielte.
      if (!spielt) {
        st.setzeFehler('sprachFehler');
        return;
      }
      await st.verbraucheEinmal(cid, m.id, pfad: a.pfad);
      return;
    }
    await zeigeBild(cid, a);
  }

  Future<void> _verwirfAufnahme() async {
    _aufnahmeTakt?.cancel();
    _aufnahmeTakt = null;
    if (mounted) {
      setState(() {
        _aufnahmeSeit = null;
        _spracheEinmal = false;
      });
    }
    // Am Rechner gibt es den Kanal nicht — dann laeuft auch nichts.
    try {
      await Sprache.verwirf();
    } on MissingPluginException {
      // nichts zu verwerfen
    } on PlatformException {
      // die Aufnahme war schon zu Ende
    }
  }

  /// Datei aussuchen und schicken.
  ///
  /// Der Zugang wird IMMER freigegeben — sonst bleibt eine Dateikennung
  /// offen, und davon hat ein Prozess nur eine begrenzte Zahl. Ging die Datei
  /// nicht hinaus, geschieht das erst mit der Karte zusammen (gesendet,
  /// verworfen, gesperrt), siehe [AppState.versende].
  Future<void> anhangWaehlen(String cid, {bool einmal = false}) async {
    // SAGEN, WARUM NICHTS PASSIERT, wo es keine Dateiwahl gibt. Ohne diese
    // Zeile kaeme null zurueck, und der Menuepunkt taete einfach nichts.
    if (st.dateien.auswahlFehlt case final f?) {
      st.meldeFehler(f);
      return;
    }
    final gewaehlt = await st.imSystemDialog(st.dateien.waehlen);
    if (gewaehlt == null) return;
    // EINMAL-ANSICHT NUR FUER BILDER: die zeigt die App selbst und loescht
    // sie beim Schliessen. Eine beliebige Datei ginge an eine fremde App, und
    // was die damit tut, laesst sich nicht zuruecknehmen.
    if (einmal && !istBildName(gewaehlt.name)) {
      await st.dateien.gibFrei(gewaehlt.zettel);
      _hinweis(t('onceOnlyImages'));
      return;
    }
    // Doch gesperrt (zu lange im Waehler): nach dem Entsperren senden,
    // statt an der geschlossenen Datenbank zu scheitern.
    if (!await st.wartBisOffen()) {
      await st.dateien.gibFrei(gewaehlt.zettel);
      return;
    }
    // ERST ZEIGEN, DANN SENDEN (datei_vorschau.dart).
    if (!await _dateiVorschau(cid, gewaehlt, einmal: einmal) ||
        !mounted || st.gesperrt) {
      await st.dateien.gibFrei(gewaehlt.zettel);
      return;
    }
    _zeigeVersand();
    await st.versende(OffenerVersand(
      cid,
      [(datei: gewaehlt.datei, name: gewaehlt.name, groesse: gewaehlt.groesse)],
      einmal: einmal,
      freigabe: () => st.dateien.gibFrei(gewaehlt.zettel),
    ));
  }

  Future<void> oeffneAnhang(AnhangEintrag a) async {
    if (a.pfad == null) return;
    // Ueber eine entschluesselte Kopie — die Ablage selbst ist verschluesselt
    // (AppState.anhangOeffnen sagt, wann die Kopie wieder geht). Null heisst:
    // liess sich nicht entschluesseln, die Meldung steht schon da.
    final ging = await st.anhangOeffnen(a);
    if (ging == false && mounted) {
      // Keine App auf dem Geraet kann diese Art Datei oeffnen. Das ist keine
      // Panne, sondern eine Auskunft — und sie gehoert dorthin, wo der Nutzer
      // gerade hinsieht.
      st.setzeFehler('anhangKeineApp');
    }
  }

  /// Die Dateiendung in einem Kaestchen, hoechstens vier Zeichen.
  ///
  /// KEIN SYMBOLZEICHEN. Die App zeichnet ihre Symbole als Text (‹, +, ✓✓),
  /// und Doto hat nicht jedes Zeichen — ein fehlendes waere ein leeres
  /// Rechteck. Die Endung gibt es immer, sie ist in jeder Schrift vorhanden,
  /// und sie sagt mehr als ein allgemeines Dateisymbol.
  Widget endungsKaestchen(String name) {
    final punkt = name.lastIndexOf('.');
    var endung = punkt > 0 && punkt < name.length - 1
        ? name.substring(punkt + 1).toUpperCase()
        : '···';
    if (endung.length > 4) endung = endung.substring(0, 4);
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: _deko(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: p.line),
      ),
      // MIT GROSSER SCHRIFT KLEINER statt abgeschnitten: aus "PDF" wurde "PD".
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(endung,
            maxLines: 1,
            style: mono(
                size: endung.length > 3 ? 7.5 : 9,
                color: p.muted,
                spacing: 0.5)),
      ),
    );
  }

  /// Der Knopf unter einer Anhang-Blase. Schmaler als outlineBtn, damit er in
  /// eine Blase passt, ohne sie zu sprengen.
  Widget anhangKnopf(String text, VoidCallback? tun, {bool betont = false}) =>
      _knopfAnsage(text, tun != null, Masse.trefferflaeche(
        onTap: tun,
        child: ExcludeSemantics(child: Container(
          height: 30,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: _deko(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: betont ? p.accent : p.line),
          ),
          child: Text(gross(text),
              style: mono(
                  size: 10,
                  weight: FontWeight.w600,
                  color: tun == null ? p.dim : p.ink,
                  spacing: 1.1)),
        )),
      ));

  /// Der Kopf jeder Anhang-Blase: Kaestchen, Name, Groesse. [ansage]: was
  /// statt [statt] vorgelesen wird.
  Widget anhangKopf(String name, int groesse, {String? statt, String? ansage}) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Die Endung steht auch im Namen daneben.
          ExcludeSemantics(child: endungsKaestchen(name)),
          const SizedBox(width: Masse.nah),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Der Name kommt von der Gegenstelle. Er ist beim Speichern
                // schon gesaeubert worden; hier wird er nur noch gekuerzt,
                // damit ein 200 Zeichen langer Name die Blase nicht sprengt.
                Text(name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    // Vorgelesen "Anhang: Foto.jpg": sonst hoert man nur einen
                    // Dateinamen und weiss nicht, was das ist.
                    semanticsLabel: name == t('voice') ? name : '${t('attachment')}: $name',
                    style: mono(size: 12, color: p.ink, height: 1.35)),
                const SizedBox(height: 2),
                Text(statt ?? groesseText(groesse, lang),
                    semanticsLabel: ansage ?? statt?.replaceAll(' · ', ', '),
                    style: mono(size: 9.5, color: p.dim)),
              ],
            ),
          ),
        ],
      );

  Widget anhangInhalt(String cid, Message m) {
    final a = st.anhangZu(cid, m.id);
    if (a == null) {
      // Die Nachricht sagt "Anhang", der Eintrag fehlt. Sollte es nicht
      // geben — beides wird in derselben Transaktion geschrieben. Falls doch,
      // lieber der Name als eine leere Blase.
      return _linksBuendig(anhangKopf(m.text, 0, statt: '?'));
    }

    final sprache = sprachName.hasMatch(a.name);
    final f = st.fortschritt[m.id];
    final laeuft = a.zustand == AnhangZustand.laedt ||
        (m.isMine && m.status == MessageStatus.sending);

    // EINMAL-ANSICHT: kein Name, keine Vorschau, kein Oeffnen fuer den
    // Absender — nur, was es ist und ob es schon angesehen wurde.
    if (a.einmal) {
      Widget karte() => _linksBuendig(
        // UMBRECHEN statt ueberlaufen: Marke und Knopf passen schon bei
        // normaler Schrift nicht immer nebeneinander.
        Wrap(spacing: Masse.nah, runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center, children: [
          marke(t('onceTag')),
          // Die eigene vom anderen Geraet sagt weiter "gesendet".
          if (!m.isMine && _dateiNurInDerApp(a))
            _nurInDerApp(m, sprache ? 'n_anhang.einmalNurAndroid' : 'n_lesbar.nurInDerApp')
          else if (a.zustand == AnhangZustand.laedt)
            SizedBox(width: 140, child: _holBalken(cid, m.id, f?.anteil ?? 0, mitZahl: false))
          else if (laeuft)
            SizedBox(width: 120, child: fortschrittsBalken(f?.anteil ?? 0, mitZahl: false))
          else if (m.isMine)
            Text(a.zustand == AnhangZustand.verbraucht ? t('onceViewed') : t('onceSent'),
                style: mono(size: 10.5, color: p.muted))
          else
            switch (a.zustand) {
              AnhangZustand.verbraucht => Text(t('onceViewed'), style: mono(size: 10.5, color: p.muted)),
              AnhangZustand.weg => anhangWegBlock(cid, m, breite: 160),
              _ when sprache && !st.spracheMoeglich => Text(t('n_anhang.einmalNurAndroid'),
                  style: mono(size: 10.5, color: p.muted, height: 1.45)),
              _ => anhangKnopf(sprache ? t('oncePlay') : t('onceView'),
                  () => oeffneEinmal(cid, m), betont: true),
            },
        ]),
      );
      if (!sprache) return karte();
      // DIE FARBEN DER BLASE MITNEHMEN: der Builder laeuft erst spaeter ([_mitPalette]). In
      // "Liquid Glass" stand "gesendet" sonst grau auf Blau, mit 1,6 : 1 (AP-043).
      final farben = p;
      // SOLANGE SIE LAEUFT, laesst sie sich anhalten. Die Datei ist da schon
      // weg; danach steht "Angesehen, weg" da.
      return ListenableBuilder(
        listenable: st.spieler,
        builder: (_, _) => _mitPalette(
            farben,
            () => st.spieler.istDran((cid, m.id))
                ? _linksBuendig(sprachSpielerZeile(cid, a))
                : karte()),
      );
    }

    // EINE SPRACHNACHRICHT, DIE HIER IST, ist ein Spieler und keine Datei
    // (home/sprach_blase.dart).
    if (sprache && !laeuft && a.zustand == AnhangZustand.da && a.pfad != null) {
      return _linksBuendig(st.spracheMoeglich
          ? sprachSpielerZeile(cid, a)
          : sprachOhneSpieler(cid, a));
    }

    // BILDER ZEIGEN, sobald sie da sind. Bis zur Grenze der Vorschau; ein
    // groesseres Bild oeffnet sich beim Antippen des Knopfs.
    final bild = a.zustand == AnhangZustand.da &&
        a.pfad != null &&
        istBildName(a.name) &&
        a.groesse <= AppState.vorschauGrenze;

    return _linksBuendig(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (bild) ...[
            // Das Vorschaubild ist ein Knopf ohne Text: Antippen oeffnet es
            // gross. Ohne Namen hoerte man an dieser Stelle nichts.
            _knopfAnsage(t('barrierefreiheit_semantik.bildOeffnen'), true, GestureDetector(
              key: ValueKey('bild-${m.id}'),
              onTap: () => zeigeBild(cid, a),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                // AUS DEM SPEICHER, nicht aus der Datei: die ist verschluesselt.
                // AppState.anhangVorschau gibt je Anhang dieselbe Zukunft
                // zurueck — ein Neuaufbau der Liste entschluesselt nicht neu.
                //
                // IMMER GLEICH GROSS, auch bevor es entschluesselt ist (seit
                // 22.12.2026): sonst wuchs die Blase nach dem Oeffnen einer
                // Unterhaltung Bild fuer Bild, und die Liste rutschte unter
                // dem Finger weg.
                child: Container(
                  width: 220,
                  height: 200,
                  color: p.surf2,
                  alignment: Alignment.center,
                  child: FutureBuilder<Uint8List?>(
                    future: st.anhangVorschau(cid, a),
                    builder: (_, schnappschuss) {
                      Widget geht() => Padding(
                            padding: const EdgeInsets.all(14),
                            child: Text(t('imageUnreadable'),
                                textAlign: TextAlign.center,
                                style: mono(size: 10.5, color: p.dim, height: 1.45)),
                          );
                      if (schnappschuss.connectionState != flutter.ConnectionState.done) {
                        return const SizedBox.shrink();
                      }
                      final b = schnappschuss.data;
                      if (b == null) return geht();
                      return Image(
                          image: ResizeImage(GeprueftesSpeicherbild(b), width: 440),
                          width: 220, height: 200, fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => geht());
                    },
                  ),
                ),
              ),
            )),
            const SizedBox(height: Masse.nah),
          ],
          if (sprache)
            sprachKopf(a)
          else
            anhangKopf(a.name, a.groesse,
                statt: a.zustand == AnhangZustand.da && a.pfad != null && !laeuft
                    ? '${groesseText(a.groesse, lang)} · ${t('attachHere')}'
                    : null),
          if (_dateiNurInDerApp(a)) ...[
            const SizedBox(height: Masse.nah),
            _nurInDerApp(m, 'n_lesbar.nurInDerApp'),
          ] else if (laeuft) ...[
            const SizedBox(height: Masse.innen),
            // MIT ABBRECHEN beim Holen (seit 22.12.2026): wer unterwegs aus
            // Versehen ein Video von einem Gigabyte antippte, konnte es nur
            // durch Beenden der App aufhalten. Beim eigenen Versand steht der
            // Knopf auf der Karte darunter ([schwebenderAnhang]).
            if (a.zustand == AnhangZustand.laedt)
              SizedBox(width: 220, child: _holBalken(cid, m.id, f?.anteil ?? 0))
            else
              SizedBox(width: 200, child: fortschrittsBalken(f?.anteil ?? 0)),
          ] else ...[
            const SizedBox(height: Masse.nah),
            switch (a.zustand) {
              // Beim eigenen Anhang liegt die Datei ohnehin hier. Ein Knopf
              // "holen" waere Unsinn, ein Knopf "oeffnen" ist es nicht.
              //
              // UMBRECHEND: bei doppelter Schrift passen die zwei Knoepfe
              // nicht nebeneinander in die Blase. IntrinsicWidth, weil die
              // Trefferflaeche sonst jede Zeile ganz fuer sich nimmt.
              // OHNE EIGENE KOPIE (ueber 50 MB, oder es war kein Platz) gibt es
              // hier nichts zu oeffnen. Der Knopf stand trotzdem da und tat
              // nichts (Nachtest r6 vom 22.12.2026).
              AnhangZustand.da when a.pfad == null => ConstrainedBox(
                  key: ValueKey('ohne-kopie-${m.id}'),
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: Text(t(a.groesse > eigeneKopieBis ? 'n_anhang.ohneKopie' : 'n_anhang.ohneKopiePlatz'),
                      style: mono(size: 10.5, color: p.muted, height: 1.45))),
              AnhangZustand.da => Wrap(spacing: Masse.nah, children: [
                  if (st.dateien.oeffnetFremdes)
                    IntrinsicWidth(
                        child: anhangKnopf(t('attachOpen'), () => oeffneAnhang(a))),
                  if (speicherbarerAnhang(cid, m) != null)
                    IntrinsicWidth(
                        child: anhangKnopf(t('n_anhang.speichern'),
                            () => unawaited(anhangWeitergeben(a)))),
                ]),
              AnhangZustand.angekuendigt => anhangKnopf(
                  t('attachGet'), () => st.anhangHolen(cid, m.id),
                  betont: true),
              AnhangZustand.gescheitert => anhangKnopf(
                  t('attachAgain'), () => st.anhangHolen(cid, m.id)),
              // KEIN "NOCHMAL VERSUCHEN". Nach vierzehn Tagen ist der Block
              // weg, das waere eine Luege — deshalb steht da, warum, und ein
              // Weg, den Absender darum zu bitten.
              AnhangZustand.weg => anhangWegBlock(cid, m),
              AnhangZustand.laedt => const SizedBox.shrink(),
              AnhangZustand.verbraucht => Text(t('onceViewed'),
                  style: mono(size: 10.5, color: p.muted)),
            },
          ],
        ],
      ),
    );
  }

  /// ZU GROSS FUER DEN BROWSER steht gleich da ([AppState.browserHoltHoechstens]),
  /// statt nach Minuten zu scheitern. Auch bei eigenen: was man am Handy
  /// verschickt, steht im Browser als zweitem Geraet genauso angekuendigt da.
  bool _dateiNurInDerApp(AnhangEintrag a) =>
      imBrowser &&
      a.groesse > AppState.browserHoltHoechstens &&
      const {AnhangZustand.angekuendigt, AnhangZustand.laedt, AnhangZustand.gescheitert}
          .contains(a.zustand);

  Widget _nurInDerApp(Message m, String text) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 220),
        child: Text(t(text),
            key: ValueKey('nur-in-der-app-${m.id}'),
            style: mono(size: 11, color: p.muted, height: 1.45)),
      );

  /// Der Balken beim Holen, mit einem Knopf zum Abbrechen daneben.
  Widget _holBalken(String cid, String messageId, double anteil, {bool mitZahl = true}) =>
      Row(children: [
        Expanded(child: fortschrittsBalken(anteil, mitZahl: mitZahl)),
        _kreuzKnopf(ValueKey('holen-abbrechen-$messageId'), t('n_anhang.holenAbbrechen'),
            () => unawaited(st.brichHolenAb(cid, messageId))),
      ]);

  /// Das × neben einem Balken. Der Name steht am Zeichen und nicht nur im
  /// Tooltip: den lesen Vorleseprogramme unter Linux nicht als Namen.
  Widget _kreuzKnopf(Key key, String name, VoidCallback? onTap) => Tooltip(
        message: name,
        excludeFromSemantics: true,
        child: IconButton(
          key: key,
          visualDensity: VisualDensity.compact,
          onPressed: onTap,
          icon: Semantics(
              label: name,
              child: ExcludeSemantics(
                  child: _symbol('×', 'xmark', TextStyle(color: p.muted, fontSize: 16)))),
        ),
      );

  /// Die Blase, die es noch nicht gibt.
  ///
  /// Ein Versand entsteht erst als Nachricht, wenn ALLES oben ist — bei drei
  /// Gigabyte also nach Minuten. Bis dahin stuende die Unterhaltung
  /// unveraendert da, und niemand wuesste, ob etwas passiert.
  Widget schwebenderAnhang() {
    final f = st.fortschritt[st.schwebendeKennung];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        Flexible(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 252),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: _deko(
              color: p.tint,
              borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(8),
                  topRight: Radius.circular(8),
                  bottomLeft: Radius.circular(8),
                  bottomRight: Radius.circular(2)),
              border: Border.all(color: p.tintLine),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                anhangKopf(
                    sprachName.hasMatch(st.schwebenderName ?? '')
                        ? t('voice')
                        : st.schwebenderName ?? '…',
                    f?.gesamtBytes ?? 0,
                    statt: st.wirdAbgebrochen
                        ? t('n_anhang.wirdAbgebrochen')
                        : f == null ? t('attachSend') : null),
                // MEHRERE FOTOS: welches gerade dran ist. Der Knopf daneben
                // haelt auch alle folgenden auf (AppState.bilderSenden).
                if (st.stapel case final s?) ...[
                  const SizedBox(height: 3),
                  Text(
                      t('fotos.stapel')
                          .replaceFirst('{n}', '${s.nr}')
                          .replaceFirst('{m}', '${s.zahl}'),
                      key: const ValueKey('anhang-stapel'),
                      style: mono(size: 9.5, color: p.dim)),
                ],
                const SizedBox(height: Masse.innen),
                Row(children: [
                  // Der Balken nimmt, was neben dem Knopf bleibt — fest 200
                  // breit liefe die Zeile in der 252 breiten Karte ueber.
                  Expanded(child: fortschrittsBalken(f?.anteil ?? 0)),
                  // ABBRECHEN. Bis 22.11.2026 hatte die Karte keinen Knopf:
                  // ein Versand von Gigabytes liess sich nur durch Beenden der
                  // App aufhalten (QA-Bericht vom 18.11.2026, T2-5GB).
                  _kreuzKnopf(const ValueKey('anhang-abbrechen'), t('attachCancel'),
                      st.wirdAbgebrochen ? null : st.brichAnhangAb),
                ]),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}
