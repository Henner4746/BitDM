// zugriff.dart — Faktoren einrichten und entfernen, Sperrfrist, Zugriffsbildschirm.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
// SICHERHEITSRELEVANT: wer die Sperre prueft, liest home.dart, sperre.dart
// und zugriff.dart und sucht in den uebrigen Teilen nach frischBestaetigt.
part of '../home.dart';

/// Die Zeilen im Zugriffs-Bildschirm, in dieser Reihenfolge.
///
/// ALLE VIER SIND ECHT. Vorher standen hier zwei weitere, die nichts
/// einrichteten und nur erklaerten, warum es sie nicht gibt — Passkey und
/// Zwei-Faktor-Code. Sie sind raus: eine Liste, in der die Haelfte der
/// Eintraege nichts tut, laesst den Nutzer bei jedem der anderen zweifeln,
/// ob der wohl auch nur so tut.
const List<String> zugriffsZeilen = ['bio', 'devpin', 'hw', 'pw'];

/// Welche Faktorart hinter welcher Zeile steckt.
///
/// DIESE ZUORDNUNG WAR DER FEHLER, DER AM 25.07.2026 GEMELDET WURDE: vorher
/// wurde alles ausser 'hw' auf die Biometrie abgebildet. Ein Druck auf
/// "Passkey" fand damit das Fingerabdruck-Fach und ENTFERNTE es — mit einer
/// Zeile, die davon nichts sagte.
///
/// Steht auf oberster Ebene, damit ein Test sie sehen kann. Eine Zuordnung,
/// bei der zwei Zeilen auf dieselbe Art zeigen, ist genau der Fehler von
/// damals — und ohne Test faellt er erst am Geraet auf.
const Map<String, UnlockFactorKind> zeilenArt = {
  'bio': UnlockFactorKind.biometric,
  'devpin': UnlockFactorKind.deviceCredential,
  'hw': UnlockFactorKind.hardwareKey,
  'pw': UnlockFactorKind.passphrase,
};

/// Was die App sagt und anbietet, wenn der Schluessel einer Anmeldeart im
/// Geraet ungueltig wurde ([FachschluesselUngueltig]). Alles Textschluessel,
/// ausser [zeile] (siehe [zugriffsZeilen]).
typedef NeuEinrichten = ({
  String zeile,
  String grund,
  String anderer,
  String woerter,
  String offen,
  String knopf,
  String fertig,
});

const Map<UnlockFactorKind, NeuEinrichten> neuEinrichten = {
  UnlockFactorKind.biometric: (
    zeile: 'bio',
    grund: 'n_sperre.bioUngueltig',
    anderer: 'n_sperre.bioAnderer',
    woerter: 'n_sperre.bioWoerter',
    offen: 'n_sperre.neuNachFinger',
    knopf: 'n_sperre.neuBio',
    fertig: 'n_sperre.bioFertig',
  ),
  UnlockFactorKind.deviceCredential: (
    zeile: 'devpin',
    grund: 'n_sperre.geraetUngueltig',
    anderer: 'n_sperre.geraetAnderer',
    woerter: 'n_sperre.geraetWoerter',
    offen: 'n_sperre.neuNachGeraet',
    knopf: 'n_sperre.neuGeraet',
    fertig: 'n_sperre.geraetFertig',
  ),
};

// EHEMALS STATISCHE MITGLIEDER VON _HomeState (Aufteilung, Schritt 5).
//
// Eine `extension on _HomeState` erreicht statische Mitglieder der Klasse
// nicht ohne Klassennamen. Als Top-Level-Deklarationen dieser Bibliothek
// sind sie fuer die Klasse und jeden Teil (home/*.dart) unter demselben
// Namen sichtbar; jede zieht mit ihrem Modul um.

/// Laeuft die App dort, wo die Kotlin-Kanaele ueberhaupt existieren?
///
/// Drei Dinge in dieser App stecken vollstaendig in Kotlin und haben auf
/// keiner anderen Plattform eine Gegenseite:
///
///   * `bitdm/schluesselfach` — Biometrie und Geraetesperre
///   * `bitdm/usb_hid` und NFC — der Sicherheitsschluessel
///   * `bitdm/nahfunk` — der ganze Nahbereich
///
/// Dazu UnifiedPush, ein Android-Plugin. Ein Aufruf ohne Gegenseite endet in
/// einer MissingPluginException — sichtbar als Bedienelement, das auf Tippen
/// mit einem Fehler antwortet statt mit einer Wirkung.
///
/// `imBrowser` MUSS mitgeprueft werden: im Browser auf einem Android-Telefon
/// meldet `defaultTargetPlatform` android, Kanaele gibt es dort aber keine.
///
/// Im Widget-Test meldet Flutter android, dort bleibt also alles sichtbar
/// und keiner der vorhandenen Tests aendert sein Verhalten.
bool get _nurAufAndroid =>
    !imBrowser && defaultTargetPlatform == TargetPlatform.android;

/// Wo das System einen Teilen-Dialog hat, den BitDM oeffnen kann: Android
/// (MainActivity.kt) und iPhone (FensterKanal.swift).
bool get _teilenDialogDa =>
    !imBrowser &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

bool get _aufIphone => !imBrowser && defaultTargetPlatform == TargetPlatform.iOS;
bool get _amMac => !imBrowser && defaultTargetPlatform == TargetPlatform.macOS;

/// Wo es "Liquid Glass" geben kann. Ob, sagt das System ([GlasStand.moeglich]).
bool get _glasHier => _amMac || _aufIphone;

/// Wo BitDM das Glas selbst zeichnet: Android, Windows, Linux, Browser (Thema "Glas").
bool get _glasEigen => !_glasHier && eigenesGlas;

extension _Zugriff on _HomeState {
  /// Richtet einen Faktor ein oder entfernt ihn.
  ///
  /// Bis zum 25.07.2026 stand hier eine Attrappe: eine Einrichtungs-Animation,
  /// danach ein Haken, dahinter nichts. Jetzt liegt darunter ein
  /// Schluesselfach — die Entropie ist ohne den Faktor wirklich nicht mehr zu
  /// haben, auch nicht mit Root, auch nicht mit der Datei in der Hand.
  Future<void> methodAct(String key) async {
    final art = zeilenArt[key];
    if (art == null || laeuftZeile != null) return;

    final vorhanden = st.sichtbareFaktoren.where((s) => s.kind == art).toList();
    // ERST AUSWEISEN, in beide Richtungen. Einen Faktor herausnehmen schwaecht
    // die Sperre. Einen HINZUFUEGEN stellt einen neuen Ausweis aus: bis
    // 18.10.2026 ging das ohne Rueckfrage, und wer das entsperrte Telefon kurz
    // in der Hand hatte, legte ein eigenes Passwort an und liess sich damit
    // die zwoelf Woerter zeigen. Ohne Faktor fragt [frischBestaetigt] nicht —
    // dann gibt es nichts, womit man sich ausweisen koennte.
    //
    // NOCH DAVOR DIE FRAGE, WAS GEMEINT IST (notfall.dart): aendern oder
    // entfernen, und was beim Entfernen sonst noch weggeht.
    final aendern = vorhanden.isNotEmpty && !_istUngueltig(art)
        ? await _aendernOderEntfernen(art)
        : false;
    if (aendern == null) return;
    if (!await frischBestaetigt()) return;
    if (aendern) return _richtePasswortEin(ersetzt: true);
    // UNGUELTIG GEWORDEN (neuer Finger am Telefon, Bildschirmsperre einmal
    // aus): ersetzen, nicht entfernen. Das Fach oeffnet nichts mehr, und wer
    // die Zeile antippt, will es zurueck.
    if (vorhanden.isNotEmpty && _istUngueltig(art)) {
      await _richteNeuEin(art);
      return;
    }
    if (vorhanden.isNotEmpty) {
      await _entferneFaktor(key, vorhanden.first.id);
      return;
    }

    switch (art) {
      case UnlockFactorKind.hardwareKey:
        await _richteStickEin();
      case UnlockFactorKind.passphrase:
        await _richtePasswortEin();
      case UnlockFactorKind.biometric:
        await _richteKeystoreEin(key, art, st.fuegeBiometrieHinzu);
      case UnlockFactorKind.deviceCredential:
        await _richteKeystoreEin(key, art, st.fuegeGeraetePinHinzu);
    }
  }

  bool _istUngueltig(UnlockFactorKind? art) =>
      neuEinrichten.containsKey(art) && st.ungueltigeFaktoren.contains(art);

  /// Setzt den Fingerabdruck oder die Geraetesperre neu auf, nachdem der
  /// Schluessel dahinter ungueltig wurde (AppState.ersetzeBiometrie).
  ///
  /// GESAGT WIRD ES NUR, WENN ES GEKLAPPT HAT. Ein Abbruch im Anmeldedialog
  /// setzt keinen Fehler (er ist eine Entscheidung) — daraus "geht wieder" zu
  /// schliessen, war falsch: beim naechsten Mal stuende der Nutzer davor.
  Future<void> _richteNeuEin(UnlockFactorKind art) async {
    final s = neuEinrichten[art]!;
    final geklappt = await _richteKeystoreEin(
        s.zeile,
        art,
        art == UnlockFactorKind.biometric
            ? st.ersetzeBiometrie
            : st.ersetzeGeraetePin);
    if (!mounted) return;
    if (geklappt) {
      _hinweis(t(s.fertig));
    } else if (lockFehler != null && screen != 'set-sperre' && screen != 'secure') {
      // Der Fehlerkasten steht nur auf den beiden Seiten mit den Zeilen.
      _hinweis(lockFehler!);
    }
  }

  /// Richtet ein Fach im gesicherten Bereich des Geraets ein.
  ///
  /// BIS ZUM 25.07.2026 PASSIERTE HIER BEIM ANTIPPEN SICHTBAR NICHTS. Zwei
  /// Gruende kamen zusammen: der Anmeldedialog erschien nicht (dazu
  /// SchluesselfachKanal.kt), und wenn doch ein Fehler kam, landete er in
  /// einer Variablen, die dieser Bildschirm gar nicht anzeigte.
  ///
  /// Deshalb jetzt drei Dinge: vorher fragen, ob es ueberhaupt gehen KANN;
  /// waehrenddessen zeigen, dass etwas laeuft; und jeden Fehler sichtbar
  /// machen. Rueckgabe: ob das Fach jetzt da ist.
  Future<bool> _richteKeystoreEin(
      String zeile, UnlockFactorKind art, Future<void> Function() anlegen) async {
    setState(() {
      lockFehler = null;
      laeuftZeile = zeile;
    });
    try {
      // Erst fragen, dann tippen lassen. Ohne diese Frage wartet der Nutzer
      // auf einen Dialog, den das Geraet gar nicht zeigen kann.
      final stand = await st.geraetestand(art);
      if (!stand.ok) {
        if (mounted) {
          setState(() => lockFehler = t(stand.grund ?? 'lockNoScreenLockBody'));
        }
        return false;
      }
      return await _mitNachweis(anlegen);
    } on AnmeldungFehlgeschlagen catch (e) {
      // Ein Abbruch ist keine Panne, sondern eine Entscheidung — dafuer keine
      // rote Meldung.
      if (mounted && !e.abgebrochen) setState(() => lockFehler = t(e.grund));
    } on GeraetKannNicht catch (e) {
      if (mounted) setState(() => lockFehler = t(e.grund));
    } on LockUnavailableException catch (e) {
      if (mounted) setState(() => lockFehler = e.grund);
    } on UnlockFailedException {
      if (mounted) setState(() => lockFehler = t('unlockFailed'));
    } catch (e) {
      if (mounted) setState(() => lockFehler = _sperrFehler(e));
    } finally {
      if (mounted) setState(() => laeuftZeile = null);
    }
    return false;
  }

  /// Fuehrt [tun] aus — und holt EINMAL eine neue Bestaetigung, wenn der
  /// Tresor einen frischen Nachweis verlangt.
  ///
  /// Den Nachweis holt [methodAct] schon beim Antippen der Zeile. Er gilt
  /// aber nur zwei Minuten (VaultSecretStore.nachweisGueltigkeit), und wer
  /// ein langes Passwort zweimal tippt oder den Stick erst suchen muss, ist
  /// manchmal laenger. Dann lieber noch einmal fragen als mit einer
  /// Fehlermeldung abbrechen. Rueckgabe: false, wenn der Nutzer abbricht.
  Future<bool> _mitNachweis(Future<void> Function() tun) async {
    final ohneSperre = st.faktoren.isEmpty;
    try {
      await tun();
    } on NachweisNoetigException {
      if (!await frischBestaetigt()) return false;
      await tun();
    }
    // Die erste Sperre: fragen, wann sie zugeht (sperre_frage.dart).
    if (ohneSperre && st.faktoren.isNotEmpty) unawaited(_frageNachFrist());
    return true;
  }

  /// Stellt um, wann die App sich von selbst wieder abschliesst.
  Future<void> _setzeSperrfrist(int sekunden) async {
    if (sekunden == st.sperrfristAlsZahl) return;
    // "Sofort" nimmt dem Hintergrundempfang den Boden — einmal deutlich
    // sagen, bevor es gilt. Vor der Anmeldung, damit Abbrechen nichts kostet.
    // NICHT AUF DEM iPHONE: dort haelt iOS BitDM ohnehin nach Sekunden an, es
    // gibt also keinen Empfang zu verlieren. Bis 25.12.2026 sprach die Frage
    // dort vom Fenster und versprach, mit "Nie" komme immer alles an.
    if (!_aufIphone && sofortSperreWarnen(
        takt: st.empfangsTakt,
        sekunden: sekunden,
        hatFaktor: st.faktoren.isNotEmpty,
        leitungBleibt: !_nurAufAndroid)) {
      final trotzdem = await showDialog<bool>(
        context: context,
        builder: (ctx) => Rueckfrage(
          key: const ValueKey('sofort-warnung'),
          title: Text(t('empfang_hinweise.sofortTitel')),
          content: SingleChildScrollView(
              child: Text(
                  t(_nurAufAndroid
                      ? 'empfang_hinweise.sofortText'
                      : 'n_sperre.sofortText'),
                  style: mono(size: 12, color: p.muted, height: 1.5))),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t('empfang_hinweise.sofortAbbrechen'))),
            TextButton(
                key: const ValueKey('sofort-trotzdem'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(t('empfang_hinweise.sofortTrotzdem'))),
          ],
        ),
      );
      if (trotzdem != true || !mounted) return;
    }
    // Eine laengere Frist ist eine schwaechere Sperre — erst ausweisen.
    if (!await frischBestaetigt()) return;
    try {
      await st.setzeSperrfrist(sekunden);
    } catch (e) {
      if (mounted) setState(() => lockFehler = _sperrFehler(e));
    }
  }

  /// Nimmt einen Faktor wieder heraus.
  ///
  /// Verlangt einen offenen Tresor. Sonst waere die Sperre einen Fingertipp
  /// weit — jemand mit dem entsperrten Telefon koennte sie einfach abschalten.
  Future<void> _entferneFaktor(String zeile, String slotId) async {
    setState(() {
      lockFehler = null;
      laeuftZeile = zeile;
    });
    try {
      await st.entferneFaktor(slotId);
    } on StateError catch (e) {
      // Das letzte Fach: dahinter steckt kein Fehler, sondern die Regel, dass
      // immer ein Weg hinein bleiben muss.
      if (mounted) setState(() => lockFehler = e.message);
    } on AnmeldungFehlgeschlagen catch (e) {
      if (mounted && !e.abgebrochen) setState(() => lockFehler = t(e.grund));
    } catch (e) {
      if (mounted) setState(() => lockFehler = _sperrFehler(e));
    } finally {
      if (mounted) setState(() => laeuftZeile = null);
    }
  }

  /// Oeffnet das Blatt, auf dem ein App-Passwort eingerichtet wird.
  ///
  /// [ersetzt]: das neue tritt an die Stelle des alten (vergessenen).
  Future<void> _richtePasswortEin({bool ersetzt = false}) async {
    pwCtl.clear();
    pwCtl2.clear();
    setState(() {
      enroll = 'pw';
      _pwErsetzt = ersetzt;
      lockFehler = null;
    });
    // NICHT UEBER `autofocus`: im Fenster haelt schon der Tastenfang den
    // Fokus, und dann verwirft Flutter ein `autofocus` still — man tippte am
    // Rechner ins Leere (Webpruefung vom 22.12.2026).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && enroll == 'pw') _pwFokus.requestFocus();
    });
  }

  /// Schliesst das Einrichtungsblatt ohne Ergebnis.
  ///
  /// DIE MELDUNG GEHT MIT, sonst stand "zu schwach" danach auf der Seite
  /// darunter, ohne dass noch ein Passwort zu sehen war. Und ein abgebrochenes
  /// Passwort bleibt nicht im Feld liegen.
  ///
  /// NICHT, SOLANGE ES GERADE ANGELEGT WIRD: das Blatt waere zu, das Passwort
  /// gaelte trotzdem, und der Nutzer haelt es fuer abgebrochen.
  void _schliesseBlatt() {
    if (_pwLaeuft) return;
    pwCtl.clear();
    pwCtl2.clear();
    setState(() {
      enroll = null;
      stickSchritt = null;
      lockFehler = null;
    });
  }

  /// Sobald jemand weitertippt, ist die alte Meldung ueberholt.
  void _vergissPasswortFehler() {
    if (lockFehler != null) setState(() => lockFehler = null);
  }

  /// Legt das Passwort-Fach an.
  ///
  /// NUR EINMAL GLEICHZEITIG. Argon2id rechnet spuerbar lang. Wer in der Zeit
  /// noch einmal tippte oder die Eingabetaste drueckte, liess zwei Laeufe
  /// dieselbe Fachdatei schreiben: je nach Tempo gab es zwei Faecher, oder
  /// unter dem Passwort stand der rohe Fehler des Dateisystems.
  Future<void> _passwortAnlegen() async {
    if (_pwLaeuft) return;
    final pw = pwCtl.text;
    if (pw != pwCtl2.text) {
      setState(() => lockFehler = t('pwMismatch'));
      return;
    }
    setState(() {
      lockFehler = null;
      _pwLaeuft = true;
    });
    try {
      // EIN BILD LANG WARTEN: im Browser rechnet Argon2id auf demselben Faden,
      // der zeichnet. Ohne die Pause staende der alte Knopf ein paar Sekunden
      // unveraendert da, und man drueckt ihn noch einmal.
      if (imBrowser) {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        if (!mounted) return;
      }
      if (!await _mitNachweis(() => _pwErsetzt
          ? st.ersetzePasswort(pw)
          : st.fuegePasswortHinzu(pw))) {
        return;
      }
      pwCtl.clear();
      pwCtl2.clear();
      if (mounted) setState(() => enroll = null);
      if (_pwErsetzt) _hinweis(t('n_notfall.pwGeaendert'));
    } on PanikGleichException {
      if (mounted) setState(() => lockFehler = t('n_notfall.pwIstPanik'));
    } on WeakPassphraseException {
      // Die Bit-Zahl steht nicht mehr in der Meldung (Erstnutzer verstanden
      // sie nicht); die Ablehnung selbst bleibt exakt dieselbe.
      if (mounted) {
        setState(() => lockFehler = t(ablehnungFuerPasswort(pw)));
      }
    } catch (e) {
      if (mounted) setState(() => lockFehler = _sperrFehler(e));
    } finally {
      _pwLaeuft = false;
      if (mounted) setState(() {});
    }
  }

  /// Oeffnet das Blatt, auf dem der Stick eingerichtet wird.
  Future<void> _richteStickEin() async {
    stickPinCtl.clear();
    setState(() {
      enroll = 'hw';
      lockFehler = null;
      stickSchritt = null;
    });
  }

  /// Legt den Zugang auf dem Stick an und verschliesst die Identitaet damit.
  Future<void> _stickAnlegen() async {
    setState(() {
      stickSchritt = t('stickWorking');
      lockFehler = null;
    });
    try {
      final pin = stickPinCtl.text.isEmpty ? null : stickPinCtl.text;
      if (!await _mitNachweis(
          () => st.fuegeStickHinzu(weg: stickWeg, pin: pin))) {
        if (mounted) setState(() => stickSchritt = null);
        return;
      }
      stickPinCtl.clear();
      if (mounted) setState(() { enroll = null; stickSchritt = null; });
    } catch (e) {
      if (mounted) {
        setState(() { lockFehler = _stickMeldung(e); stickSchritt = null; });
      }
    }
  }

  // ---- SECURE ----
  /// Oeffnet den Faehigkeitstest fuer einen Sicherheitsschluessel.
  Future<void> _pruefeStick() async {
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => FidoProbeScreen(
        titel: t('fidoProbe'),
        anhalten: t('fidoHold'),
        keinNfc: t('fidoNoNfc'),
        schliessen: t('close'),
        text: t,
        p: p,
      ),
    ));
  }

  /// Weiter vom Absicherungs-Bildschirm — ohne Faktor erst nach Rueckfrage.
  ///
  /// OHNE FAKTOR LIEGT DIE IDENTITAET IM SCHLUESSELBUND DES SYSTEMS, und die
  /// App oeffnet ohne Frage (main.dart, DeviceSecretStore). Wer an das Geraet
  /// oder an Profilordner und Schluesselbund kommt, liest alles und uebernimmt
  /// die Identitaet. Bis 22.11.2026 fuehrten "Spaeter", "Weiter", die
  /// Eingabetaste und Zurueck kommentarlos daran vorbei, waehrend der Text
  /// darueber von "bevor die App entsperrt" sprach (Sicherheitsbewertung vom
  /// 23.11.2026, SEC-H1). Jetzt sagt die App, was das heisst, und laesst es
  /// ausdruecklich bestaetigen. Ein Zwang ist es nicht — ob ein Faktor Pflicht
  /// wird, ist eine eigene Entscheidung.
  Future<void> _weiterNachSchutz() async {
    // WIRD DAS PASSWORT GERADE FESTGELEGT, gibt es nichts zu fragen: gleich geht es von
    // selbst weiter. "Zurück" des Browsers fragte bis 25.12.2026 trotzdem, und die Frage
    // stand dann ueber der fertigen App.
    if (_pwLaeuft) return;
    if (st.faktoren.isNotEmpty) {
      go('id');
      return;
    }
    final ohne = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        backgroundColor: p.surf,
        title: Text(t('secureSkipAsk'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        // Bei grosser Schrift ist der Text hoeher als ein kleines Telefon.
        content: SingleChildScrollView(
            child: Text(t('secureSkipBody'),
                style: mono(size: 12.5, color: p.muted, height: 1.5))),
        actions: [
          TextButton(
              key: const ValueKey('schutz-zurueck'),
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('secureSkipBack'))),
          TextButton(
              key: const ValueKey('ohne-schutz-weiter'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('secureSkipYes'))),
        ],
      ),
    );
    if (ohne == true && mounted) go('id');
  }

  Widget secureScreen() {
    // Im Browser ist das App-Passwort kein Extra (home/browser_start.dart).
    if (imBrowser) return _browserSchutz();
    // DER SPACER WAR DER AUFFAELLIGSTE EINZELNE GRUND, warum die Abfolgen im
    // Fenster nicht wie eine Desktop-App aussahen: auf dem Desktop bleibt von
    // den vier Zugriffszeilen nur eine uebrig (siehe `_faktorGehtHier` — nur
    // 'pw' hat dort eine Gegenseite), der Bildschirm hat also etwa 260 px
    // Inhalt, und in einem 1040 px hohen Fenster klebten darunter nach ueber
    // 600 px Leere zwei Knoepfe am Boden (30.07.2026).
    //
    // 24 px ist der Abstand zwischen zwei Gruppen (Masse.gruppe ist 22, hier
    // eine Stufe mehr, weil darunter die Handlung folgt).
    //
    // ZWEI KNOEPFE NEBENEINANDER, ABER NICHT MEHR GEDEHNT: die beiden Expanded
    // machten aus ihnen zwei 254 px breite Halbbanner. Im Fenster nehmen sie
    // ihre Textbreite und stehen links, wie alles andere auf diesem Bildschirm.
    // WRAP STATT ROW: bei grosser Schrift passen die beiden nicht mehr
    // nebeneinander in die Spalte, dann stehen sie untereinander.
    final Widget knoepfe = _imFenster
        ? Wrap(spacing: 8, runSpacing: 8, children: [
            outlineBtn(t('secureSkip'), _weiterNachSchutz,
                accent: false,
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                weight: FontWeight.w400),
            outlineBtn(t('secureDone'), _weiterNachSchutz,
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 13)),
          ])
        : _knopfPaar(
            outlineBtn(t('secureSkip'), _weiterNachSchutz, accent: false, padding: const EdgeInsets.all(13), weight: FontWeight.w400),
            outlineBtn(t('secureDone'), _weiterNachSchutz, padding: const EdgeInsets.all(13)));

    final Widget inhalt = Padding(
      padding: EdgeInsets.fromLTRB(22, 17, 22, _imFenster ? 22 : 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        h2(t('secureTitle')),
        const SizedBox(height: 6),
        Text(t('secureSub'), style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
        const SizedBox(height: 16),
        ...zugriffsBlock(statusMode: true),
        const SizedBox(height: 4),
        Text(t('secureFoot'), style: mono(size: 11, color: p.dim, height: 1.5)),
        if (_imFenster) ...[
          const SizedBox(height: 24),
          Align(alignment: Alignment.centerLeft, child: knoepfe),
        ],
      ]),
    );

    // Im Fenster laeuft alles zusammen — sonst ueberlaeuft der Bildschirm,
    // wenn jemand es niedriger zieht als seinen Inhalt.
    if (_imFenster) return SingleChildScrollView(child: inhalt);

    // AM TELEFON SCROLLT NUR DER INHALT, die Knoepfe stehen fest darunter. Bis
    // 22.12.2026 lief hier gar nichts: auf einem kleinen Telefon mit grosser
    // Schrift lagen "Spaeter" und "Weiter" unterhalb des Randes, und die
    // Einrichtung ging nicht weiter — eine Sackgasse, bevor die App ueberhaupt
    // offen war.
    return Column(children: [
      Expanded(
          child: SingleChildScrollView(
              key: const ValueKey('schutz-inhalt'),
              child: SizedBox(width: double.infinity, child: inhalt))),
      Padding(padding: const EdgeInsets.fromLTRB(22, 8, 22, 22), child: knoepfe),
    ]);
  }

  Widget methodRow(String key, {bool statusMode = true}) {
    final art = zeilenArt[key];
    final on = art != null && st.hatFaktor(art);
    final laeuft = laeuftZeile == key;
    // Ein anderer Faktor arbeitet gerade. Zwei Anmeldedialoge gleichzeitig
    // gehen nicht, und der zweite bliebe stumm haengen.
    final blockiert = laeuftZeile != null && !laeuft;

    // Der Haken bleibt nicht stehen, wenn der Schluessel dahinter tot ist.
    final ungueltig = on && _istUngueltig(art);

    final mark = laeuft ? '·' : (ungueltig ? '!' : (on ? '✓' : '·'));
    final right = laeuft
        ? t('waiting')
        : ungueltig
            ? t('n_sperre.neu')
        : statusMode
            ? (on ? t('on2') : t('offMethod'))
            : (on ? t(key == 'pw' ? 'n_notfall.aendern' : 'remove') : t('add'));

    if (_apple != null) {
      return _appleMethode(key,
          an: on, laeuft: laeuft, blockiert: blockiert, ungueltig: ungueltig, rechts: right);
    }

    // ALS KNOPF ANSAGEN, UND OB ER GERADE GEHT.
    //
    // Die ganze Zeile ist das Bedienelement; ein eigenes "SET UP" gibt es
    // nicht. Vorgelesen wurde deshalb nur eine Aneinanderreihung von Texten —
    // "Geraetesperre, Die PIN dieses Telefons, Einrichten" —, ohne dass
    // erkennbar war, dass man sie antippen kann.
    //
    // `enabled` traegt die zweite Haelfte: waehrend ein anderer Faktor
    // arbeitet, ist die Zeile gesperrt. Sichtbar ist das an der Transparenz.
    // Wer sie nicht sieht, tippte bisher ins Leere und bekam keine Auskunft,
    // warum nichts geschieht.
    //
    // Aufgefallen am 29.07.2026: beim Durchgehen der Ablaeufe traf mein
    // eigener Tipp die Zeile nicht, weil sie kein eigener Knoten war.
    // AM ZEIGER WAR VON ALLEM NICHTS ZU SEHEN. Auf 'secure' ist diese Zeile im
    // Fenster die EINZIGE (nur 'pw' ueberlebt `_faktorGehtHier`), also der
    // einzige Weg zu einem App-Passwort — und sie sah aus wie eine
    // Statuszeile. `blockiert` behaelt den Standardzeiger: eine Hand ueber
    // etwas, das gerade nicht geht, verspricht etwas, was nicht kommt.
    return Semantics(
      button: true,
      enabled: !blockiert,
      container: true,
      child: Opacity(
      opacity: blockiert ? 0.4 : 1,
      child: _Bedienbar(
        imFenster: _imFenster,
        onTap: blockiert ? null : () => methodAct(key),
        bau: (ueber, fokus) => GestureDetector(
        onTap: blockiert ? null : () => methodAct(key),
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: _deko(
              color: ueber || fokus ? p.surf : p.surf2,
              borderRadius: BorderRadius.circular(8)),
          child: Builder(builder: (ctx) {
            // BEI GROSSER SCHRIFT DARUNTER: neben "EINRICHTEN" blieben auf
            // einem kleinen Telefon keine 80 Pixel, und "Geraetesperre" brach
            // Buchstabe fuer Buchstabe um (Nachttest vom 22.12.2026).
            // Und auf einem schmalen auch bei gewoehnlicher: da stand
            // "Hardware-Sich / erheitsschlüss / el".
            final darunter = MediaQuery.textScalerOf(ctx).scale(10) > 11 ||
                MediaQuery.sizeOf(ctx).width < 400;
            final schild = Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: _deko(color: on ? p.tint : Colors.transparent, borderRadius: BorderRadius.circular(4), border: Border.all(color: on ? p.tintLine : p.line)),
              child: Text(gross(right), style: mono(size: 10, weight: FontWeight.w500, color: on ? p.tintInk : p.dim, spacing: 1.2)),
            );
            return Row(children: [
            Container(
              width: 26, height: 26, alignment: Alignment.center,
              decoration: _deko(color: on ? p.tint : p.surf, borderRadius: BorderRadius.circular(8), border: Border.all(color: on || laeuft ? p.accent : p.line)),
              child: laeuft
                  // Sichtbar, dass etwas laeuft. Fehlte das, sah ein Antippen
                  // waehrend der Anmeldung aus wie ein Antippen ins Leere.
                  ? SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                          strokeWidth: 1.6, color: p.accLight))
                  // Nur fuers Auge: vorgelesen kam "Mittelpunkt" vor jeder
                  // Zeile. Den Stand sagt das Wort rechts.
                  : ExcludeSemantics(child: Text(mark, style: doto(size: 12, weight: FontWeight.w600, color: on ? p.accLight : p.dim))),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t(key), style: _zeilenTitel),
                Text(t(ungueltig ? 'n_sperre.bioZeile' : '${key}Sub'), style: mono(size: 11, color: p.dim, height: 1.35)),
                if (darunter) ...[const SizedBox(height: 6), schild],
              ]),
            ),
            if (!darunter) ...[const SizedBox(width: 8), schild],
          ]);
          }),
        ),
      ),
      ),
    ),
    );
  }

  /// Kann dieser Faktor auf DIESEM Geraet ueberhaupt etwas einrichten?
  ///
  /// Drei der vier haengen an Android: Biometrie und Geraetesperre am
  /// Schluesselfach (`bitdm/schluesselfach`), der Sicherheitsschluessel an
  /// USB-HID und NFC. Auf Windows gibt es diese Kanaele nicht — ein Druck
  /// darauf endet in einer MissingPluginException. Nur das App-Passwort ist
  /// reines Dart und laeuft ueberall.
  ///
  /// DAS IST DERSELBE FEHLER, DER SCHON UEBER `zugriffsZeilen` STEHT: eine
  /// Liste, in der die Haelfte der Eintraege nichts tut, laesst den Nutzer bei
  /// jedem der anderen zweifeln. Am 30.07.2026 bot der erste Windows-Bau vier
  /// Faktoren an, von denen drei nicht funktionieren konnten — und einer sagte
  /// "the PIN, pattern or password of this phone" auf einem PC.
  ///
  /// Im Test meldet Flutter Android, dort bleiben also alle vier sichtbar.
  /// AUF MAC UND IPHONE DAZU TOUCH ID ODER FACE ID, wenn ein Sensor da ist
  /// (SchluesselfachKanal.swift).
  bool _faktorGehtHier(String k) =>
      k == 'pw' || _nurAufAndroid || (k == 'bio' && _glasHier && _touchIdHier);

  /// Die Blaetter, die ueber dem Zugriffs-Bildschirm liegen.
  Widget enrollModal() {
    final en = enroll!;
    if (en == 'keineSperre') {
      return scrim(
        titel: t('lockNoScreenLock'),
        onTapOutside: () => setState(() => enroll = null),
        sheetCard(children: [
          const SizedBox(height: 8),
          h2(t('lockNoScreenLock'), size: 18),
          const SizedBox(height: 11),
          Text(t('lockNoScreenLockBody'), style: mono(size: 12.5, color: p.muted, height: 1.6)),
          const SizedBox(height: 14),
          outlineBtn(t('close'), () => setState(() => enroll = null), padding: const EdgeInsets.all(11)),
        ]),
      );
    }
    if (en == 'hw') return stickModal();
    if (en == 'pw') return passwortModal();
    if (en == 'pushHilfe') return pushHilfeModal();

    // Alles andere ist ein Fehler im Programm, kein Zustand des Nutzers.
    // Frueher standen hier Passkey und Zwei-Faktor-Code; die Zeilen sind weg.
    return const SizedBox.shrink();
  }

  /// Zwei Knoepfe nebeneinander in einem Fenster. In "Glas" fuellen sie ihre Haelfte: mit weniger
  /// Abstand waeren es kleine Kapseln, die links darin kleben ([_appleKnopfWie]).
  EdgeInsets get _fensterKnopf => EdgeInsets.all(_apple != null && eigenesGlas ? 12 : 11);

  /// Das App-Passwort wird eingerichtet.
  ///
  /// Dieses Fach haengt an NICHTS ausser dem Passwort — kein gesicherter
  /// Bereich, kein Stick. Wer die Fachdatei kopiert, probiert auf eigener
  /// Hardware, so lange er will. Deshalb steht die Anforderung hier deutlich
  /// da und wird nicht erst beim Absenden nachgereicht.
  Widget passwortModal() {
    final titel = t(_pwErsetzt ? 'n_notfall.pwNeuTitel' : 'enrollPw');
    if (_apple != null && appleHand) {
      return scrim(
        titel: t('enrollPw'),
        bogen: true,
        onTapOutside: _pwLaeuft ? null : _schliesseBlatt,
        HandBogen(
          titel: titel,
          schliessen: t('cancel'),
          zu: _pwLaeuft ? null : _schliesseBlatt,
          haken: (
            name: t(_pwLaeuft ? 'n_sperre.pwLaeuft' : _pwErsetzt ? 'actSave' : 'add'),
            tun: _pwLaeuft ? null : _passwortAnlegen,
            key: const ValueKey('passwort-fertig'),
          ),
          kinder: [
            ..._passwortFelder(_passwortAnlegen),
            const SizedBox(height: 20),
            Text(t('pwIntro'), style: mono(size: 11.5, color: p.muted, height: 1.6)),
            const SizedBox(height: 10),
            Text(t('pwLostNote'), style: mono(size: 11.5, color: p.muted, height: 1.5)),
          ],
        ),
      );
    }
    return scrim(
      titel: t('enrollPw'),
      // SOLANGE ES RECHNET, bleibt das Blatt stehen ([_schliesseBlatt]).
      onTapOutside: _pwLaeuft ? null : _schliesseBlatt,
      sheetCard(children: [
        Center(
            child: Container(
                width: 36,
                height: 3,
                decoration: _deko(
                    color: p.line, borderRadius: BorderRadius.circular(99)))),
        const SizedBox(height: 11),
        h2(titel, size: 20),
        const SizedBox(height: 10),
        ..._passwortFelder(_passwortAnlegen),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
              child: outlineBtn(t('cancel'), _pwLaeuft ? null : _schliesseBlatt,
                  accent: false,
                  padding: _fensterKnopf,
                  weight: FontWeight.w400)),
          const SizedBox(width: 8),
          Expanded(
              child: outlineBtn(t(_pwLaeuft
                      ? 'n_sperre.pwLaeuft'
                      : _pwErsetzt ? 'actSave' : 'add'),
                  _pwLaeuft ? null : _passwortAnlegen,
                  padding: _fensterKnopf)),
        ]),
        const SizedBox(height: 12),
        // UNTER DEM FELD. Darueber schob die lange Erklaerung es bei offener
        // Tastatur aus dem Bild (iPhone, 22.12.2026); was man VORHER wissen
        // muss, steht in einem Satz davor ([_passwortFelder]).
        Text(t('pwIntro'), style: mono(size: 11.5, color: p.muted, height: 1.6)),
        const SizedBox(height: 10),
        Text(t('pwLostNote'), style: mono(size: 11, color: p.dim, height: 1.5)),
        // DAS ERSTE FACH STELLT AM MAC FUENF MINUTEN EIN. Wer BitDM in der
        // Menueleiste laufen laesst, erfaehrt hier, was das fuer den Empfang heisst.
        if (_amMac && st.einstellungen.menueleiste && st.faktoren.isEmpty) ...[
          const SizedBox(height: 10),
          Text(
              t('n_apple.pwLeiste').replaceFirst(
                  '{frist}', _fristWort(AppState.sperrfristVorgabeAmRechner)),
              key: const ValueKey('pw-leiste'),
              style: mono(size: 11, color: p.dim, height: 1.5)),
        ],
      ]),
    );
  }

  /// Beide Passwortfelder mit Staerke-Anzeige und Fehlermeldung — fuer das Blatt
  /// ([passwortModal]) und den Schritt im Browser (home/browser_start.dart).
  List<Widget> _passwortFelder(VoidCallback fertig) => [
        Text(t('n_browser.passwortKurz'),
            style: mono(size: 12.5, color: p.muted, height: 1.6)),
        const SizedBox(height: 10),
        _geheimFeld(pwCtl, t('pwHint'),
            feldKey: const ValueKey('passwort-eins'),
            fokus: _pwFokus,
            weiter: TextInputAction.next,
            beiFertig: () => _pwFokus2.requestFocus(),
            beiAenderung: _vergissPasswortFehler),
        _staerkeAnzeige(),
        const SizedBox(height: 8),
        _geheimFeld(pwCtl2, t('pwAgain'),
            feldKey: const ValueKey('passwort-zwei'),
            fokus: _pwFokus2,
            weiter: TextInputAction.done,
            beiFertig: fertig,
            beiAenderung: _vergissPasswortFehler),
        if (lockFehler != null) ...[
          const SizedBox(height: 12),
          _hinweisKasten(lockFehler!),
        ],
      ];

  /// Balken mit drei Stufen unter dem Passwortfeld, mit einem kurzen Tipp.
  ///
  /// Nur Anzeige: angenommen wird ein Passwort weiter allein nach
  /// PassphraseFactor.minimumBitsOhneGeraet (siehe core/lock/passwort_staerke.dart).
  /// Die Stufe steht auch als Wort da, nicht nur als Farbe.
  Widget _staerkeAnzeige() {
    return ListenableBuilder(
      listenable: pwCtl,
      builder: (context, _) {
        if (pwCtl.text.isEmpty) return const SizedBox.shrink();
        final stufe = stufeFuerPasswort(pwCtl.text);
        final voll = stufe.index + 1;
        return Padding(
          key: const ValueKey('passwort-staerke'),
          padding: const EdgeInsets.only(top: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                    child: Container(
                        height: 4,
                        decoration: _deko(
                            color: i < voll ? p.accent : p.line,
                            borderRadius: BorderRadius.circular(2)))),
              ],
            ]),
            const SizedBox(height: 6),
            Text('${t('passwort_staerke.titel')}: ${t(stufenSchluessel(stufe))}',
                style: mono(size: 11.5, weight: FontWeight.w600, color: p.ink)),
            const SizedBox(height: 2),
            Text(t(tippFuerPasswort(pwCtl.text)),
                style: mono(size: 11, color: p.muted, height: 1.5)),
          ]),
        );
      },
    );
  }

  /// Der Stick wird eingerichtet.
  ///
  /// Zwei Dinge stehen hier bewusst DRAUF und nicht im Kleingedruckten:
  /// dass es ZWEI Beruehrungen braucht (sonst haelt man die zweite
  /// Aufforderung fuer einen Fehler), und was passiert, wenn der Stick
  /// verloren geht.
  Widget stickModal() {
    final laeuft = stickSchritt != null;
    return scrim(
      titel: t('enrollHw'),
      onTapOutside: laeuft ? null : _schliesseBlatt,
      sheetCard(children: [
        Center(
            child: Container(
                width: 36,
                height: 3,
                decoration: _deko(
                    color: p.line, borderRadius: BorderRadius.circular(99)))),
        const SizedBox(height: 11),
        h2(t('enrollHw'), size: 20),
        const SizedBox(height: 10),
        Text(t('stickIntro'), style: mono(size: 12.5, color: p.muted, height: 1.6)),
        const SizedBox(height: 14),

        // Der Weg zum Stick.
        if (_apple != null)
          _appleStickWeg()
        else
          Row(children: [
            Expanded(child: _wegKnopf(StickWeg.usb, t('stickUsb'))),
            const SizedBox(width: 8),
            Expanded(child: _wegKnopf(StickWeg.nfc, t('stickNfc'))),
          ]),
        const SizedBox(height: 14),

        Text(gross(t('stickPinLabel')),
            style: mono(size: 10, weight: FontWeight.w600, color: p.dim, spacing: 1.4)),
        const SizedBox(height: 6),
        _geheimFeld(stickPinCtl, '', aktiv: !laeuft, nurZahlen: true),
        const SizedBox(height: 6),
        Text(t('stickPinHint'), style: mono(size: 11, color: p.dim, height: 1.5)),
        const SizedBox(height: 14),

        if (lockFehler != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: _deko(
                color: p.tint,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.tintLine)),
            child: Text(lockFehler!,
                style: mono(size: 11.5, color: p.tintInk, height: 1.5)),
          ),
          const SizedBox(height: 12),
        ],

        if (laeuft) ...[
          Text(stickSchritt!,
              style: mono(size: 12.5, color: p.accLight, height: 1.5)),
          const SizedBox(height: 12),
        ],

        Row(children: [
          Expanded(
              child: outlineBtn(t('cancel'),
                  laeuft ? () {} : _schliesseBlatt,
                  accent: false,
                  padding: const EdgeInsets.all(11),
                  weight: FontWeight.w400)),
          const SizedBox(width: 8),
          Expanded(
              child: outlineBtn(laeuft ? t('waiting') : t('add'),
                  laeuft ? () {} : _stickAnlegen,
                  padding: const EdgeInsets.all(11))),
        ]),
        const SizedBox(height: 10),
        Text(t('stickLostNote'), style: mono(size: 11, color: p.dim, height: 1.5)),
        const SizedBox(height: 10),
        // Ob ein Stick hmac-secret ueberhaupt kann, steht in keiner
        // Produktbeschreibung — die Erweiterung ist optional, und Hersteller
        // werben nicht damit. Deshalb der Weg, ihn vorher selbst zu fragen.
        _knopfAnsage(t('fidoProbe'), !laeuft, GestureDetector(
          onTap: laeuft ? null : _pruefeStick,
          child: ExcludeSemantics(child: Text(gross(t('fidoProbe')),
              style: mono(
                  size: 10,
                  weight: FontWeight.w600,
                  color: p.accLight,
                  spacing: 1.3))),
        )),
      ]),
    );
  }

  /// Was mehrere Methoden heissen, und wann eine einzelne zu wenig ist.
  ///
  /// NUR WO ES EINE AUSWAHL GIBT (Android). Am Rechner und im Browser steht
  /// allein das App-Passwort da, und "jede Methode" waere dort ein Raetsel.
  List<Widget> _methodenHinweis() {
    if (zugriffsZeilen.where(_faktorGehtHier).length < 2) return const [];
    final arten = {for (final s in st.sichtbareFaktoren) s.kind};
    // DIESE DREI KOENNEN WEGFALLEN, ohne dass man es kommen sieht: durch einen
    // neuen Finger, durch eine ausgeschaltete Bildschirmsperre, durch Verlust.
    final allein = arten.length != 1
        ? null
        : switch (arten.single) {
            UnlockFactorKind.biometric => 'n_sperre.nurBio',
            UnlockFactorKind.deviceCredential => 'n_sperre.nurGeraet',
            UnlockFactorKind.hardwareKey => 'n_sperre.nurStick',
            _ => null,
          };
    return [
      const SizedBox(height: 6),
      // In "Liquid Glass" eine Fussnote UNTER der Gruppe: darin stand sie ohne Rand und an
      // der runden Ecke abgeschnitten.
      _ausserhalb(Padding(
        padding: _apple == null || !_appleImInneren
            ? EdgeInsets.zero
            : EdgeInsets.fromLTRB(mass(12, 16), 7, 12, 0),
        child: Text(t('n_sperre.jedeAllein'),
            style: mono(size: 11, color: p.dim, height: 1.5)),
      )),
      if (allein != null) ...[
        const SizedBox(height: 8),
        _ausserhalb(KeyedSubtree(
            key: const ValueKey('zweite-methode'),
            child: _hinweisKasten(t(allein), warnend: false))),
      ],
    ];
  }

  /// Die Zeilen samt Fehlerkasten.
  ///
  /// DER KASTEN IST DER PUNKT: bis zum 25.07.2026 wurden Fehler beim
  /// Einrichten zwar gesetzt, aber auf diesem Bildschirm nie angezeigt. Wer
  /// tippte, sah nichts — weder Dialog noch Grund.
  List<Widget> zugriffsBlock({required bool statusMode}) => [
        for (final k in zugriffsZeilen.where(_faktorGehtHier)) ...[
          methodRow(k, statusMode: statusMode),
          const SizedBox(height: 3),
        ],
        ..._methodenHinweis(),
        // Bei offenem Blatt steht die Meldung schon dort.
        if (lockFehler != null && enroll == null) ...[
          const SizedBox(height: 6),
          // INS BILD GEROLLT: der Kasten steht unter allen Methoden, bei
          // kleiner Anzeige also unter dem Rand. Ohne das sah ein Tippen aus,
          // als haette es nichts getan (Nachtest r4 vom 22.12.2026).
          _ausserhalb(_RolltInsBild(child: _hinweisKasten(lockFehler!))),
        ],
        // WAS DER BROWSER ZUM SPEICHER GESAGT HAT (navigator.storage.persist).
        // Erst mit Passwort von Belang: ohne liegt hier nichts von Dauer.
        if (imBrowser && st.faktoren.isNotEmpty)
          // In "Glas" eine Fussnote, wie [_methodenHinweis].
          _ausserhalb(ValueListenableBuilder<bool?>(
            valueListenable: speicherZusage,
            builder: (_, ja, _) => ja == null
                ? const SizedBox.shrink()
                : Padding(
                    key: const ValueKey('speicher-zusage'),
                    padding: _apple == null || !_appleImInneren
                        ? const EdgeInsets.only(top: 6)
                        : EdgeInsets.fromLTRB(mass(12, 16), 7, 12, 0),
                    child: Text(
                        t(ja ? 'n_browser.speicherJa' : 'n_browser.speicherNein'),
                        style: mono(size: 11, color: p.dim, height: 1.5)),
                  ),
          )),
      ];
}
