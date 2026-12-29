// notfall.dart — Panik-Passwort, Alles loeschen, Fernloeschung, Codewort.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
// SICHERHEITSRELEVANT: wer die Sperre prueft, liest home.dart, sperre.dart
// und zugriff.dart und sucht in den uebrigen Teilen nach frischBestaetigt.
part of '../home.dart';

/// Wann der Balken der Fernloeschung neu gezeichnet wird: kurz NACH der vollen
/// Minute, in der letzten Minute jede Sekunde. Er rundet auf — einen Augenblick
/// davor geweckt, stand fast eine Minute lang eine zu viel da.
@visibleForTesting
Duration naechsteFernAnzeige(Duration rest) => rest.inMilliseconds <= 61000
    ? const Duration(seconds: 1)
    : Duration(milliseconds: rest.inMilliseconds % 60000 + 20);

extension _Notfall on _HomeState {
  /// Stellt den Balken einer laufenden Fernloeschung ueber [kind] — auf JEDEM
  /// Bildschirm, an dieser einen Stelle.
  ///
  /// Bis 22.12.2026 stand er nur ueber der Chatliste. Wer gerade schrieb oder
  /// auf "Meine ID" war, sah zehn Minuten lang nichts, und dann war alles weg.
  /// Nicht auf dem Sperrbildschirm: dort liest ihn, wer das Geraet gefunden
  /// hat, und abbrechen kann ohnehin nur, wer entsperrt.
  ///
  /// IMMER DIESELBE SPALTE, auch ohne Balken: sonst baute sein Erscheinen den
  /// Inhalt darunter neu, und Bildlauf und Eingabefeld fingen von vorn an.
  Widget mitFernBanner(Widget kind) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (st.fernloeschung.faellig != null && st.hatIdentitaet && !st.gesperrt)
            fernBanner(),
          Expanded(child: kind),
        ],
      );

  /// Der rote Balken selbst.
  ///
  /// Die Zeit ist die ECHTE: bis zur Faelligkeit oder, wenn sie schon vorbei
  /// war, bis zum Ende der Nachfrist ([AppState.fernFrist]). In der letzten
  /// Minute in Sekunden.
  Widget fernBanner() {
    final f = st.fernFrist ?? st.fernloeschung.faellig!;
    // Aufgerundet: "noch 0 s", solange es noch nicht passiert ist, waere
    // falsch. Die Nachfrist (genau 60 s) steht damit sofort in Sekunden da.
    final sek = (f.difference(DateTime.now().toUtc()).inMilliseconds / 1000).ceil();
    // KLEIN, WENN DIE TASTATUR OFFEN IST: mit grosser Schrift bliebe vom Chat
    // sonst nur der Balken uebrig, und schreiben ginge nicht mehr.
    final bild = MediaQuery.of(context);
    final knapp = bild.viewInsets.bottom > 0 || bild.size.height < 460;
    final text = (sek <= 60
            ? t(knapp ? 'n_notfall.fernKurzSek' : 'wipeBannerSec')
            : t(knapp ? 'n_notfall.fernKurz' : 'wipeBanner'))
        .replaceFirst('{s}', '${sek < 0 ? 0 : sek}')
        .replaceFirst('{m}', '${(sek / 60).ceil()}');
    Future<void> stoppe() async {
      // NUR MIT FRISCHER ANMELDUNG. Sonst haelt jeder, der das entsperrte
      // Telefon gerade hat, die Loeschung auf, die wegen ihm laeuft.
      if (!await frischBestaetigt(
          frage: t('wipeCancelAsk'),
          // "Abbrechen" hiesse hier zweierlei: die Loeschung oder die Frage.
          ja: t('n_notfall.fernStoppen'),
          nein: t('n_notfall.fernWeiter'))) {
        return;
      }
      await st.brichFernloeschungAb();
      _hinweis(t('wipeCancelled'));
    }

    if (_apple case final f?) {
      return Container(
        key: const ValueKey('fern-banner'),
        padding: const EdgeInsets.fromLTRB(14, 7, 8, 7),
        // Rot genug, dass man es nicht uebersieht, und die Schrift bleibt lesbar.
        decoration: ShapeDecoration(
            color: f.rot.withValues(alpha: f.dunkel ? 0.3 : 0.16),
            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(18))),
        child: Row(children: [
          Zeichen('exclamationmark.triangle.fill', groesse: 14, farbe: f.rotText),
          const SizedBox(width: 9),
          Expanded(
              child: Text(text,
                  style: systemschrift(12, gewicht: FontWeight.w600, farbe: f.glasText, hoehe: 1.3))),
          const SizedBox(width: 10),
          _appleKapsel(t('cancel'), stoppe, haupt: true, klein: true),
        ]),
      );
    }
    if (_m3 != null) return _m3FernBalken(text, stoppe, knapp: knapp);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: knapp ? 1.2 : 2,
      child: Container(
      key: const ValueKey('fern-banner'),
      margin: EdgeInsets.fromLTRB(17, knapp ? 2 : 8, 17, 0),
      padding: EdgeInsets.all(knapp ? 4 : 11),
      decoration: _deko(color: p.tint, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.tintLine)),
      child: Row(children: [
        Expanded(child: Text(text,
            style: mono(size: 12, weight: FontWeight.w600, color: p.tintInk, height: 1.4))),
        const SizedBox(width: 8),
        outlineBtn(t('cancel'), stoppe, padding: EdgeInsets.all(knapp ? 5 : 8)),
      ]),
      ),
    );
  }

  void _planeFernAnzeige() {
    final f = st.fernFrist ?? st.fernloeschung.faellig;
    if (f == null) {
      _fernAnzeigeTakt?.cancel();
      _fernAnzeigeTakt = null;
      return;
    }
    if (_fernAnzeigeTakt != null) return;
    final rest = f.difference(DateTime.now().toUtc());
    _fernAnzeigeTakt = Timer(naechsteFernAnzeige(rest), () {
      _fernAnzeigeTakt = null;
      if (!mounted) return;
      setState(() {});
      _planeFernAnzeige();
    });
  }

  Future<void> _richteFernloeschungEin() async {
    final kandidaten = st.aktiveKontakte.where((k) => !st.istNotizen(k.id)).toList();
    final gewaehlt = st.fernloeschung.vertraute.toSet();
    var an = st.fernloeschung.an;
    var k = st.fernloeschung.schwelle;
    String? fehler;
    final ok = await showDialog<bool>(
      context: context,
      useSafeArea: _m3 == null,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, neu) => Rueckfrage(
          key: const ValueKey('fern-einrichten'),
          vollbild: true,
          title: Text(t('wipeTitle')),
          content: _m3 != null
              ? _m3FernWahl(
                  an: an,
                  schwelle: k,
                  gewaehlt: gewaehlt,
                  kandidaten: kandidaten,
                  fehler: fehler,
                  beiAn: (v) => neu(() { an = v; fehler = null; }),
                  beiSchwelle: (v) => neu(() { k = v; fehler = null; }),
                  beiWahl: (id) => neu(() {
                        if (!gewaehlt.remove(id)) gewaehlt.add(id);
                        fehler = null;
                      }),
                  mehr: _mehrDazuImFenster(ctx, 'fern'))
              : SizedBox(
            width: 320,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                _hinweisKasten(t('n_notfall.fernGrenze')),
                const SizedBox(height: 10),
                SwitchListTile(
                  dense: true, contentPadding: EdgeInsets.zero,
                  value: an, onChanged: (v) => neu(() { an = v; fehler = null; }),
                  title: Text(t('wipeEnable'), style: mono(size: 12.5, color: p.ink)),
                ),
                Text(t('wipeThreshold'), style: mono(size: 11, color: p.muted)),
                const SizedBox(height: 4),
                segmented(['2', '3', '4'], ['2', '3', '4'], '$k', (v) => neu(() { k = int.parse(v); fehler = null; })),
                const SizedBox(height: 6),
                if (kandidaten.isEmpty)
                  Text(t('trustNoContacts'), style: mono(size: 12, color: p.muted)),
                for (final kontakt in kandidaten)
                  CheckboxListTile(
                    dense: true, contentPadding: EdgeInsets.zero,
                    value: gewaehlt.contains(kontakt.id),
                    onChanged: (v) => neu(() {
                      v == true ? gewaehlt.add(kontakt.id) : gewaehlt.remove(kontakt.id);
                      fehler = null;
                    }),
                    title: Text(kontaktTitel(kontakt.id), style: mono(size: 12, color: p.ink)),
                    subtitle: kurzIdUntertitel(kontakt.id),
                  ),
                const SizedBox(height: 10),
                _mehrDazuImFenster(ctx, 'fern'),
              ]))),
              // UNTER DER LISTE UND NICHT IN IHR: dort stand die Meldung am
              // Ende des Rollbereichs, und "Speichern" tat scheinbar nichts.
              if (fehler != null) ...[
                const SizedBox(height: 10),
                _hinweisKasten(fehler!),
              ],
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
            TextButton(
              onPressed: () {
                if (an && gewaehlt.length < k) {
                  neu(() => fehler = t('wipeTooFew').replaceFirst('{k}', '$k'));
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: Text(t('actSave')),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    // ABSCHALTEN ODER UMSTELLEN NUR MIT FRISCHER ANMELDUNG. Wer die Liste der
    // Vertrauten oder die Schwelle aendert, kann die Fernloeschung genauso
    // aushebeln wie jemand, der sie abschaltet. Das erste Einschalten
    // schwaecht nichts und braucht es nicht.
    final vorher = st.fernloeschung;
    final geaendert = !an ||
        k != vorher.schwelle ||
        gewaehlt.length != vorher.vertraute.length ||
        !gewaehlt.containsAll(vorher.vertraute);
    // NICHTS GEAENDERT HEISST NICHTS SPEICHERN: sonst vergaesse "Sichern" ohne
    // jede Anmeldung die Anfragen, die schon da sind.
    if (vorher.an && !geaendert) return;
    if (vorher.an && !await frischBestaetigt(frage: t('wipeChangeAsk'))) {
      return;
    }
    // Ein laufender Countdown gehoert zur alten Einstellung und endet hier —
    // siehe AppState.setzeFernloeschung. Das sagen, wie beim Abbrechen.
    final lief = st.fernloeschung.faellig != null;
    await st.setzeFernloeschung(st.fernloeschung.copyWith(
        an: an, schwelle: k, vertraute: gewaehlt.toList(), anfragen: const {}));
    if (lief && st.fernloeschung.faellig == null) _hinweis(t('wipeCancelled'));
    // WAR SIE AUS UND BLEIBT AUS: wer Kontakte ankreuzt und den Schalter
    // uebersieht, hielt sich sonst fuer geschuetzt.
    if (!vorher.an && !an) _hinweisLang(t('n_notfall.fernBleibtAus'));
  }

  /// Setzt oder aendert das Fernloesch-Codewort.
  ///
  /// ERST DAS WORT, DANN DIE ANMELDUNG: der Beleg der frischen Anmeldung
  /// gilt nur zwei Minuten (VaultSecretStore.nachweisGueltigkeit), und wer
  /// sich beim Tippen Zeit laesst, soll nicht an einem abgelaufenen Beleg
  /// scheitern.
  Future<void> _richteCodewortEin() async {
    final eins = TextEditingController();
    final zwei = TextEditingController();
    final fokusZwei = FocusNode();
    String? fehler;
    String? wort;
        void speichere(BuildContext ctx, StateSetter neu) {
          // Verglichen wird in derselben Form, in der spaeter geprueft
          // wird — "Rote Katze" und "rote  katze" sind dasselbe Wort.
          if (FernCodewort.normalisiere(eins.text) != FernCodewort.normalisiere(zwei.text)) {
            neu(() => fehler = t('pwMismatch'));
            return;
          }
          if (!FernCodewort.taugt(eins.text)) {
            neu(() => fehler = t('wipeCodeShort'));
            return;
          }
          wort = eins.text;
          Navigator.pop(ctx);
        }

    // DIESELBE HUELLE WIE UEBERALL (eingabe_dialog.dart): mit grosser Schrift
    // und Tastatur waren die Felder sonst nicht zu sehen (Nachttest r10).
    await _zeigeEingabe(
      titel: t('wipeCodeTitle'),
      gefuellt: () => eins.text.isNotEmpty || zwei.text.isNotEmpty,
      tun: t('actSave'),
      tunKey: const ValueKey('codewort-speichern'),
      beiTun: speichere,
      inhalt: (neu) {
        void vergissFehler() {
          if (fehler != null) neu(() => fehler = null);
        }

        return [
              Text(t('wipeCodeBody'), style: mono(size: 12, color: p.muted, height: 1.5)),
              const SizedBox(height: 10),
              _nacktesGeheimFeld(eins, t('wipeCodeHint'),
                  feldKey: const ValueKey('codewort-eins'),
                  autofokus: true,
                  weiter: TextInputAction.next,
                  beiFertig: fokusZwei.requestFocus,
                  beiAenderung: vergissFehler),
              if (_eigeneForm) const SizedBox(height: 8),
              Builder(
                builder: (ctx) => _nacktesGeheimFeld(zwei, t('wipeCodeAgain'),
                    feldKey: const ValueKey('codewort-zwei'),
                    fokus: fokusZwei,
                    weiter: TextInputAction.done,
                    beiFertig: () => speichere(ctx, neu),
                    beiAenderung: vergissFehler),
              ),
              if (fehler != null) _eingabeFehler(fehler!),
              const SizedBox(height: 10),
              _mehrDazuImFenster(context, 'fern'),
        ];
      },
    );
    eins.clear();
    zwei.clear();
    _entsorgeNachDemSchliessen([eins, zwei, fokusZwei]);
    final neues = wort;
    if (neues == null || !mounted) return;
    if (!await frischBestaetigt(frage: t('wipeCodeAsk'))) return;
    try {
      await st.setzeFernCodewort(neues);
      _hinweis(t('wipeCodeSaved'));
    } on NachweisNoetigException {
      _hinweis(t('unlockFailed'));
    }
  }

  /// Nimmt das Codewort weg — wie das Setzen nur mit frischer Anmeldung.
  Future<void> _entferneCodewort() async {
    if (!await frischBestaetigt(frage: t('wipeCodeRemoveAsk'))) return;
    try {
      await st.setzeFernCodewort(null);
      _hinweis(t('wipeCodeRemoved'));
    } on NachweisNoetigException {
      _hinweis(t('unlockFailed'));
    }
  }

  /// Loescht Identitaet, Schluessel und alle Nachrichten — wirklich.
  ///
  /// Bis zum 25.07.2026 setzte diese Funktion nur Anzeigewerte zurueck. Bei
  /// einem Entwurf war das folgenlos; jetzt liegen echte Nachrichten und eine
  /// echte Identitaet dahinter, und ein Knopf, der "alles geloescht" behauptet
  /// und es nicht tut, waere in dieser App der schlimmste denkbare Fehler.
  ///
  /// BRICHT ES AB, geht die Rueckfrage wieder auf und sagt es — von dort geht
  /// es noch einmal. Bis 21.12.2026 blieb die Ansicht dann bei "Identität wird
  /// angelegt" stehen, ohne ein Wort. Der zweite Klick eines Doppelklicks
  /// findet [panic] schon geschlossen und tut nichts.
  Future<void> doWipe() async {
    if (!panic) return;
    // Bis 22.12.2026 stand waehrenddessen "Identität wird angelegt" da.
    setState(() { panic = false; _loeschenGescheitert = false; _loescht = true; screen = 'creating'; });
    try {
      await _loescheInRuhe(abmelden: true);
    } on Object {
      if (mounted) _zeigeLoeschenGescheitert();
      return;
    }
    _loescht = false;
    if (!mounted) return;
    _zeigeGeloescht();
    _sagObRestBlieb();
  }

  /// "Alles loeschen", von Hand angestossen. WIRFT AUCH, WENN DER BROWSER ETWAS BEHIELT:
  /// bis 25.12.2026 stand dann "Alle BitDM-Daten wurden gelöscht" da, und die ganze
  /// verschluesselte Datenbank lag noch hier.
  Future<void> _loescheInRuhe({bool abmelden = false}) async {
    await st.allesLoeschen(abmelden: abmelden);
    if (st.dateienNochDa) throw StateError('im Browser liegt noch etwas');
  }

  /// ES GING NICHT ALLES WEG, meist weil der Schluesselspeicher nein sagte. Chats
  /// und Schluessel sind da schon vergessen, deshalb steht die Rueckfrage jetzt
  /// ueber dem ersten Start. Wer sie wegtippt und eine Identitaet anlegt, loescht
  /// den Rest vorher noch einmal mit (RealMessengerCore).
  void _zeigeLoeschenGescheitert() => setState(() {
        panic = true;
        _loeschenGescheitert = true;
        _loescht = false;
        screen = st.hatIdentitaet ? 'set' : 'onboard';
      });

  void _schliessePanik() => setState(() => panic = _loeschenGescheitert = false);

  /// Ob die Rueckfrage zum Loeschen zu sehen ist.
  bool get _panikOffen =>
      panic && (istEinstellung(screen) || _loeschenGescheitert && screen == 'onboard');

  /// Nur, wo der Nutzer in Ruhe selbst loescht. Nach dem Panik-Wort verriete
  /// der Satz, dass hier etwas war.
  void _sagObRestBlieb() {
    if (st.restBlieb) _hinweisLang(t('n_notfall.restBlieb'));
  }

  /// Panik-Wort oder Fernloeschung: ab jetzt sieht die App aus wie frisch
  /// installiert — GLEICH, WELCHER BILDSCHIRM OFFEN WAR.
  ///
  /// Bis 22.12.2026 ging es nur von der Chatliste, dem Chat, "Meine ID" und
  /// den Einstellungen an den Anfang. Wer auf "Kontakt hinzufuegen", der Hilfe
  /// oder den zwoelf Woertern stand, blieb dort, mit einer App ohne Identitaet
  /// dahinter — und genau das faellt auf.
  ///
  /// Kein Satz, dass etwas geloescht wurde ([_zeigeGeloescht]): der gehoert zu
  /// dem, der in Ruhe selbst loescht.
  void _wieFrischInstalliert() {
    screen = 'onboard';
    chat = null;
    wiped = false;
    copied = false;
    woerterKopiert = null;
    restoreFehler = null;
    _anlegenGescheitert = false;
    _loeschenGescheitert = false;
    // Das Panik-Wort haengt vielleicht noch am Schluesselbund.
    _oeffnetGerade = false;
    _pmErgebnis = null;
    _woerterKarteZu = false;
    _ebenEingerichtet = false;
    _erstGeteilt = false;
    _addVonErstkontakt = false;
    draftCtl.clear();
    // Auch die Sprache ist wieder die des Geraets, wie nach dem Einrichten.
    // Das Thema folgt den Einstellungen und ist damit schon zurueck. NICHT
    // nach einer Abmeldung: dort steht ein Satz, den man lesen koennen muss.
    if (!st.abgemeldetHinweis) {
      lang = _HomeState._systemSprache;
      _setzeMeldetexte();
    }
  }

  /// Der erste Start nach dem Loeschen, mit dem Satz, dass alles weg ist.
  void _zeigeGeloescht() {
    setState(() {
      final l = lang;
      screen = 'onboard'; chat = null; reqErgebnis = null; sheet = false;
      wiped = true; copied = false;
      enroll = null;
      lang = l;
      // Auch Filter und Suche: "ungelesen" oder ein Suchwort der alten
      // Identitaet stuenden sonst ueber der leeren Liste der neuen.
      _filter = 'alle';
      _zeigeArchiv = false;
      suchCtl.clear();
      draftCtl.clear(); addCtl.clear(); nameCtl.clear(); codeCtl.clear();
    });
  }

  /// Eine eingerichtete Methode wurde angetippt: aendern (true), entfernen
  /// (false) oder doch nichts (null)?
  ///
  /// BIS 22.12.2026 WAR EIN NEUES PASSWORT NUR UEBER DEN UMWEG zu haben: das
  /// alte entfernen, dann ein neues anlegen. War es die letzte Methode, stand
  /// die App dazwischen offen, und das Panik-Wort war danach weg, ohne dass
  /// es irgendwo stand.
  Future<bool?> _aendernOderEntfernen(UnlockFactorKind art) async {
    final istPasswort = art == UnlockFactorKind.passphrase;
    final letzte = st.sichtbareFaktoren.length == 1;
    if (!istPasswort && !letzte) return false;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        key: const ValueKey('methode-frage'),
        backgroundColor: p.surf,
        title: Text(t(istPasswort ? 'pw' : 'n_notfall.letzteTitel'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: SingleChildScrollView(
          child: Text(
              [
                if (istPasswort) t('n_notfall.pwFrage'),
                if (letzte) t('n_notfall.letzteText'),
                if (letzte && st.hatPanikPasswort) t('n_notfall.panikGehtMit'),
              ].join('\n\n'),
              style: mono(size: 12.5, color: p.muted, height: 1.5)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('methode-entfernen'),
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('remove'), style: TextStyle(color: p.tintInk))),
          if (istPasswort)
            TextButton(
                key: const ValueKey('passwort-aendern'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(t('n_notfall.pwAendern'))),
        ],
      ),
    );
  }

  Future<void> _richtePanikPasswortEin() async {
    final eins = TextEditingController();
    final zwei = TextEditingController();
    final fokusZwei = FocusNode();
    String? fehler;
    // Die Eingabetaste speichert auch; ein zweiter Druck, waehrend die
    // Anmeldung laeuft, soll nicht noch einmal fragen.
    var speichert = false;
        Future<void> speichere(BuildContext ctx, StateSetter neu) async {
          if (speichert) return;
          if (eins.text != zwei.text) {
            neu(() => fehler = t('pwMismatch'));
            return;
          }
          speichert = true;
          try {
            // Den Nachweis holte der Schalter vor diesem Dialog; ist er
            // beim Tippen verfallen, wird noch einmal gefragt.
            if (!await _mitNachweis(
                () => st.setzePanikPasswort(eins.text))) {
              return;
            }
            if (ctx.mounted) _schliesse(ctx);
          } on PanikWortUngueltigException catch (e) {
            if (ctx.mounted) {
              neu(() => fehler = t(e.grund == PanikWortFehler.zuKurz
                  ? 'panicPwShort'
                  : 'panicPwEdge'));
            }
          } on PanikGleichException {
            if (ctx.mounted) neu(() => fehler = t('panicPwSame'));
          } finally {
            speichert = false;
          }
        }

    await _zeigeEingabe(
      titel: t('panicPw'),
      gefuellt: () => eins.text.isNotEmpty || zwei.text.isNotEmpty,
      tun: t('actSave'),
      tunKey: const ValueKey('panik-speichern'),
      beiTun: speichere,
      inhalt: (neu) {
        void vergissFehler() {
          if (fehler != null) neu(() => fehler = null);
        }

        return [
              Text(t('panicPwBody'), style: mono(size: 12, color: p.muted, height: 1.5)),
              // OHNE APP-PASSWORT: wo tippt man es dann ein? Im Passwortfeld,
              // das der Sperrbildschirm trotzdem anbietet (AppState
              // sperreBietetPasswort).
              if (!st.hatFaktor(UnlockFactorKind.passphrase)) ...[
                const SizedBox(height: 8),
                Text(t('panicPwNoPw'), key: const ValueKey('panik-ohne-passwort'),
                    style: mono(size: 12, color: p.ink, height: 1.5)),
              ],
              const SizedBox(height: 10),
              // KEIN trim, nirgends: was hier steht, muss am Sperrbildschirm
              // Zeichen fuer Zeichen wieder so eingetippt werden (siehe
              // AppState.setzePanikPasswort).
              _nacktesGeheimFeld(eins, t('panicPwHint'),
                  feldKey: const ValueKey('panik-eins'),
                  autofokus: true,
                  weiter: TextInputAction.next,
                  beiFertig: fokusZwei.requestFocus,
                  beiAenderung: vergissFehler),
              if (_eigeneForm) const SizedBox(height: 8),
              Builder(
                builder: (ctx) => _nacktesGeheimFeld(zwei, t('panicPwAgain'),
                    feldKey: const ValueKey('panik-zwei'),
                    fokus: fokusZwei,
                    weiter: TextInputAction.done,
                    beiFertig: () => unawaited(speichere(ctx, neu)),
                    beiAenderung: vergissFehler),
              ),
              if (fehler != null) _eingabeFehler(fehler!),
              const SizedBox(height: 10),
              _mehrDazuImFenster(context, 'panik'),
        ];
      },
    );
    // Das Passwort nicht laenger als noetig im Speicher stehen lassen.
    eins.clear();
    zwei.clear();
    _entsorgeNachDemSchliessen([eins, zwei, fokusZwei]);
  }

  /// Was vor dem Loeschen noch zu wissen ist, und warum es eben nicht ging.
  List<Widget> _panikWarnungen() => [
        // DIE WALLET HAT EIGENE WOERTER. Die zwoelf der Identitaet holen
        // das Geld nicht zurueck, und bis 22.12.2026 stand hier nichts
        // davon, dass sie mitgeht. Auch eine, die sich nicht lesen laesst.
        if (st.wallet != null || st.walletUnlesbar) _hinweisKasten(t('n_notfall.walletGehtMit')),
        if (_loeschenGescheitert)
          _angesagt(_hinweisKasten(t(st.nurSchluesselbundOffen
              ? 'n_notfall.bundZu'
              : st.dateienNochDa
                  ? 'n_browser.dateienNochDa'
                  : 'wipeFailed'))),
      ];

  Widget panicModal() {
    return scrim(
      titel: t('panicTitle'),
      align: Alignment.center,
      _m3 != null ? _m3PanikFenster(_panikWarnungen()) : Container(
        margin: _apple != null && appleHand || _retro != null ? EdgeInsets.zero : const EdgeInsets.all(22),
        padding: const EdgeInsets.all(22),
        // Auf dem iPhone steht es schon auf Glas ([scrim]).
        // In "Retro" im Fenster, das auch die Frage traegt ([_retroUeberlager]).
        decoration: _apple != null && appleHand || _retro != null
            ? null
            : _deko(color: p.surf, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.line)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Der Text rollt, die Knoepfe bleiben stehen: mit grosser Schrift
          // ist er laenger als ein kleines Telefon.
          Flexible(child: SingleChildScrollView(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_retro == null) ...[h2(t('panicTitle'), size: 20), const SizedBox(height: 11)],
            Text(t('panicBody'), style: mono(size: 12.5, color: p.muted, height: 1.5)),
            for (final w in _panikWarnungen()) ...[const SizedBox(height: 11), w],
          ]))),
          const SizedBox(height: 16),
          // Rot und ueber die ganze Breite, wie jede Rueckfrage nach etwas, das weg ist.
          if (_apple != null && (eigenesGlas || !appleHand))
            _knopfPaar(
                _appleKapsel(t('cancel'), _schliessePanik, breit: true),
                _appleKapsel(t('delete'), doWipe, haupt: true, warnend: true, breit: true))
          else
          _knopfPaar(
              outlineBtn(t('cancel'), _schliessePanik, accent: false, padding: const EdgeInsets.all(11), weight: FontWeight.w400),
              outlineBtn(t('delete'), doWipe, padding: const EdgeInsets.all(11), textColor: p.tintInk)),
        ]),
      ),
    );
  }
}
