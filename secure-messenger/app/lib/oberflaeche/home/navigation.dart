// navigation.dart — Bildschirmwechsel (go), Zurueck-Ziele, Reiter, buildScreen und buildNav.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

/// Die drei Reiter der unteren Leiste, in ihrer Reihenfolge.
///
/// Steht hier und nicht nur in buildNav, weil das Wischen dieselbe
/// Reihenfolge braucht. Zwei Listen waeren zwei Gelegenheiten, sie
/// auseinanderlaufen zu lassen.
const List<String> reiter = ['chats', 'id', 'set'];

/// Diese drei gehoeren zu den Einstellungen und kehren dorthin zurueck, wo man war.
const _unterEinst = {'hilfe', 'test', 'nahHilfe'};

/// Wie tief ein Bildschirm liegt: die Reiter oben, alles andere darunter.
int _tiefe(String s) => switch (s) {
      _ when reiter.contains(s) => 0,
      _ when _unterEinst.contains(s) => 2,
      _ => 1,
    };

/// Laesst eine Seite einmal hereinkommen, statt sie hinzustellen.
///
/// BIS 25.12.2026 SPRANGEN SIE. In einer Aufnahme mit 120 Bildern je Sekunde wechselten Chat,
/// "Kontakt hinzufuegen", Hilfe und Verbindungstest in EINEM Bild, waehrend jedes Blatt weich
/// einfaehrt; man sah nicht, ob es tiefer hinein oder zurueck ging. Hinein kommt eine Seite von
/// rechts, zurueck von links.
///
/// NUR DIE NEUE BEWEGT SICH, die alte ist gleich weg: der Chat haengt an einem GlobalKey, und
/// zweimal zugleich gibt es ihn nicht (siehe [_Rahmen._unterhaltungsFlaeche]).
class _Auftritt extends StatefulWidget {
  const _Auftritt(
      {super.key, required this.richtung, required this.steht, required this.child});

  final int richtung;

  /// Ohne Bewegung: der erste Bildschirm nach dem Start.
  final bool steht;
  final Widget child;

  @override
  State<_Auftritt> createState() => _AuftrittState();
}

class _AuftrittState extends State<_Auftritt> with SingleTickerProviderStateMixin {
  late final AnimationController _da;
  late final _weich = CurvedAnimation(parent: _da, curve: Curves.easeOutCubic);
  late final double _von = .05 * widget.richtung;

  @override
  void initState() {
    super.initState();
    _da = AnimationController(vsync: this, duration: Bewegung.wechsel, value: widget.steht ? 1 : 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_da.value == 1 || _da.isAnimating) return;
    Bewegung.aus(context) ? _da.value = 1 : _da.forward();
  }

  @override
  void dispose() {
    _weich.dispose();
    _da.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        // Nicht von null: ein ganz leeres Bild dazwischen saehe aus wie ein Flackern.
        opacity: Tween(begin: .5, end: 1.0).animate(_weich),
        child: SlideTransition(
            position: Tween(begin: Offset(_von, 0), end: Offset.zero).animate(_weich),
            child: widget.child),
      );
}

extension _Navigation on _HomeState {
  // ---- actions ----
  void go(String s) {
    // NACH DEM WIEDERHERSTELLEN FUEHRT DER SCHUTZ-SCHRITT ZUR CHATLISTE. Dort
    // liegen die Karten, die jetzt zaehlen: "Sicherung einspielen", und dass
    // ein anderes Geraet dieses hier noch aufnehmen muss.
    if (screen == 'secure') {
      if (s == 'id' && _schutzNachUmzug) s = 'chats';
      _schutzNachUmzug = false;
      // Ein halb getipptes Passwort bleibt nicht im Feld stehen.
      pwCtl.clear();
      pwCtl2.clear();
    }
    // "Kontakt hinzufuegen" nimmt seine Auskunft mit.
    if (screen == 'add' && s != 'add') {
      reqErgebnis = null;
      st.vergissAdressFehler();
    }
    // Das Mikrofon laeuft nicht weiter, wenn man es nicht mehr sieht.
    if (_aufnahmeSeit != null && s != 'chat') unawaited(_haltAufnahmeAn());
    // Eine Unterseite fuehrt an dieselbe Stelle zurueck; wer ueber die Reiter
    // geht, faengt beim naechsten Mal oben an.
    if (s == 'chats' || s == 'id') {
      _einstellungenStelle = 0;
      _einstStellen.clear();
      einstSuchCtl.clear();
    }
    // Wer eine Gruppe neu oeffnet, faengt dort oben an.
    if (screen == 'set' && istEinstellung(s)) _einstStellen.clear();
    if (_unterEinst.contains(s)) _einstVon = istEinstellung(screen) ? screen : 'set';
    if (s != 'hilfe') _hilfeOffen = null;
    // JETZT, nicht erst nach der Tipp-Pause: die Liste, die gleich erscheint,
    // zeigt den Entwurf an.
    if (screen == 'chat' && s != 'chat') _sichereEntwurf();
    setState(() { screen = s; sheet = false; panic = false; empfangFehler = null; });
    // JEDES MAL neu fragen, nicht einmal beim Start. Bluetooth laesst sich
    // ausserhalb der App umschalten; eine gemerkte Antwort waere spaetestens
    // beim zweiten Hinsehen falsch, und der Nutzer saehe "Bluetooth ist aus",
    // waehrend es laengst an ist.
    if (istEinstellung(s)) unawaited(st.pruefeFunk());
  }

  /// Wohin die Zurueck-Geste als Naechstes fuehrt — oder null, wenn es hier
  /// nichts mehr zu schliessen gibt und die App sich beenden darf.
  ///
  /// Getrennt von [_gehZurueck], weil `PopScope.canPop` die Antwort BEIM BAUEN
  /// braucht, das Handeln aber erst danach kommt. Eine Methode, die beides
  /// taete, muesste beim Bauen schon etwas veraendern.
  ///
  /// Die Rueckgabe ist entweder ein Bildschirmcode oder eine der '#'-Marken
  /// fuer die Ueberlagerungen — die haben keinen eigenen Bildschirm, muessen
  /// aber zuerst weg.
  String? _zurueckZiel() {
    // Ueberlagerungen zuerst, in der Reihenfolge, in der sie uebereinander
    // liegen: was oben liegt, geht zuerst.
    if (enroll != null) return '#enroll';
    // Die Frage "an wen?" beim Teilen liegt ueber allem anderen.
    if (_teilenSichtbar) return '#teilen';
    if (_panikOffen) return '#panic';
    if (sheet && screen == 'chat') return '#sheet';
    // ANTWORT ODER BEARBEITEN ist die naechste Ebene im Chat: zurueck nimmt
    // erst die Leiste ueber dem Feld weg, dann den Chat. Bis 2.2.0 schloss
    // Escape den ganzen Chat, obwohl man nur die Antwort loswerden wollte.
    if (screen == 'chat' &&
        !st.gesperrt &&
        (_antwortZiel != null || _bearbeitungsZiel != null)) {
      return '#bezug';
    }
    // MITTEN IN DER KONTROLLE DER ZWOELF WOERTER: zurueck zur Liste, nicht
    // aus der App. Die Liste selbst bleibt ohne Zurueck (siehe unten).
    if (screen == 'phrase' && _probe != null) return '#probe';

    // Gesperrt: die Geste darf die Sperre nicht umgehen. Sie beendet die App,
    // und das ist richtig so — die Identitaet bleibt verschlossen. Nur aus
    // dem Ausweg (home/sperre.dart) fuehrt sie zum Sperrbildschirm zurueck.
    if (st.gesperrt) return _sperrHilfe ? '#sperrhilfe' : null;

    // IN DER CHATLISTE ERST DIE SUCHE, DANN DAS ARCHIV SCHLIESSEN. Bis
    // Dezember 2026 beendete Zurueck dort die App. Am Schreibtisch steht die
    // Liste neben dem offenen Chat; Escape im Suchfeld meint die Suche.
    if (_sucht && (screen == 'chats' || (screen == 'chat' && _amSchreibtisch))) {
      return '#suche';
    }
    if (screen == 'chats' && _zeigeArchiv) return '#archiv';
    // Und den Filter: aus "★" heraus beendete Zurueck sonst die App.
    if (screen == 'chats' && _filter != 'alle') return '#filter';
    // In den Einstellungen ebenso: erst die Suche, dann die Seite.
    if (screen == 'set' && einstSuchCtl.text.isNotEmpty) return '#einstsuche';

    return switch (screen) {
      // Unterbildschirme, zurueck zu ihrem Ausgangspunkt. Dieselben Ziele wie
      // die ‹-Knoepfe in den jeweiligen Kopfzeilen.
      'chat' || 'add' => 'chats',
      'test' || 'nahHilfe' || 'hilfe' => _einstVon,
      'secure' => 'id',
      // Mit Identitaet: "Woerter neu eingeben" aus der Chatliste.
      'restore' => st.hatIdentitaet ? 'chats' : 'onboard',

      // Die Reiter: zurueck heisst zum ersten Reiter, wie ueberall unter
      // Android.
      'id' || 'set' => 'chats',
      // Eine Gruppe der Einstellungen: zurueck zur Uebersicht.
      final s when istEinstellung(s) => 'set',

      // 'chats' ist die Wurzel, 'onboard' der Anfang — dort beendet die Geste
      // die App. 'creating' und 'phrase' ebenfalls, und zwar mit Absicht: die
      // Wiederherstellungswoerter stehen nur einmal da. Ein Zurueck mitten
      // hinein waere ein Weg, sie zu verlieren.
      _ => null,
    };
  }

  void _gehZurueck() {
    final ziel = _zurueckZiel();
    if (ziel == null) return;
    switch (ziel) {
      case '#enroll':
        _schliesseBlatt();
      case '#teilen':
        // Zurueck heisst hier "Abbrechen", wie der Knopf im Blatt.
        unawaited(_teilen.verwirfWartendes());
      case '#panic':
        _schliessePanik();
      case '#sheet':
        setState(() => sheet = false);
      case '#bezug':
        _verwirfBezug();
      case '#probe':
        _probeZurListe();
      case '#sperrhilfe':
        _schliesseSperrHilfe();
      case '#suche':
        _sucheLeeren();
      case '#einstsuche':
        setState(einstSuchCtl.clear);
      case '#archiv':
        setState(() => _zeigeArchiv = false);
      case '#filter':
        setState(() => _filter = 'alle');
      case 'onboard' || 'chats' when screen == 'restore':
        _verlasseWiederherstellung();
      case 'id' when screen == 'secure':
        // Zurueck vom Absicherungs-Bildschirm ist "ohne Schutz weiter" —
        // mit derselben Rueckfrage wie die Knoepfe (SEC-H1).
        unawaited(_weiterNachSchutz());
      default:
        go(ziel);
    }
  }

  /// Wechselt zum Nachbarreiter, wenn es einen gibt.
  ///
  /// NUR VON DEN DREI REITERN AUS. Aus einem Chat oder dem Hinzufuegen-
  /// Bildschirm heraus zu wischen waere ein Weg, den niemand sucht und den
  /// jeder versehentlich findet — dort wischt man, um zu scrollen.
  void _wischeZuReiter(int schritte) {
    final jetzt = reiter.indexOf(screen);
    if (jetzt < 0) return;
    final ziel = jetzt + schritte;
    if (ziel < 0 || ziel >= reiter.length) return;
    setState(() {
      screen = reiter[ziel];
      sheet = false;
      panic = false;
    });
  }

  Widget buildScreen() {
    if (!st.bereit) {
      if (st.schonOffen) return schonOffenScreen();
      if (!st.schluesselspeicherZu) return const SizedBox.shrink();
      // DER AUSWEG UEBER DIE ZWOELF WOERTER (alte_daten.dart) fuehrt durch
      // dieselben zwei Bildschirme wie sonst auch; alles andere bleibt zu.
      return switch (screen) {
        'restore' => wiederherstellenScreen(),
        'creating' => arbeitetScreen(),
        _ => schluesselspeicherScreen(),
      };
    }
    // Die Sperre kommt VOR allem anderen. Es gibt eine Identitaet, der
    // gesicherte Bereich des Geraets ruecke sie nur noch nicht heraus.
    if (st.gesperrt) return gesperrtScreen();

    final inhalt = switch (screen) {
      'creating' => arbeitetScreen(),
      'phrase' => phraseScreen(),
      'secure' => secureScreen(),
      'id' => idScreen(),
      'add' => addScreen(),
      'restore' => wiederherstellenScreen(),
      'test' => testScreen(),
      'nahHilfe' => nahHilfeScreen(),
      'hilfe' => hilfeScreen(),
      'chats' => chatsScreen(),
      'chat' => _unterhaltungsFlaeche(),
      'set' => settingsScreen(),
      final s when istEinstellung(s) => einstSeiteScreen(s),
      _ => onboardScreen(),
    };

    // Nur auf den drei Reitern gewischt und ueberblendet. Anderswo waere
    // beides falsch: der Chat scrollt, und ein Wechsel dorthin ist kein
    // Nachbarschaftswechsel, sondern ein Sprung.
    //
    // JEDER FAENGT OBEN AN (Schluessel). Ohne ihn stand an derselben Stelle
    // im Baum wieder ein SingleChildScrollView, und der erbte den Bildlauf des
    // vorigen: nach "Habe ich notiert" war die Ueberschrift "Kurz pruefen"
    // abgeschnitten. Auf 'phrase' zaehlt der Stand mit.
    if (!reiter.contains(screen)) {
      final stand = screen != 'phrase'
          ? ''
          : _probe != null
              ? '-probe'
              : _probeGeschafft
                  ? '-geschafft'
                  : '';
      return _Auftritt(
          key: ValueKey('bild-$screen$stand'), richtung: _richtung, steht: _wechselZahl < 2, child: inhalt);
    }

    return _Auftritt(
      key: const ValueKey('bild-reiter'),
      richtung: _richtung,
      steht: _wechselZahl < 2,
      child: GestureDetector(
      // NICHT IM VORLESEBAUM. Mit der Wischgeste bekam die ganze Seite einen
      // Knoten, und der nahm alles auf, was keinen eigenen hatte: in der
      // Chatliste war der erste Halt "Chats, verbunden, Nachrichten
      // durchsuchen", so gross wie der Bildschirm und ein Textfeld (Nachttest
      // t12, Fund 2). Zum Wechseln gibt es dort die Reiter.
      excludeFromSemantics: true,
      // Nur waagerecht. Ohne diese Beschraenkung faengt die Geste jedes
      // Scrollen ab.
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        // Unter 200 Pixeln je Sekunde ist es kein Wischen, sondern ein
        // verrutschter Finger.
        if (v < -200) {
          _wischeZuReiter(1);
        } else if (v > 200) {
          _wischeZuReiter(-1);
        }
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (kind, animation) {
          // Der neue Bildschirm kommt von der Seite herein, in die gewischt
          // wurde. Kaeme er immer von rechts, fuehlte sich das
          // Zurueckwischen falsch an — man sieht die Bewegung und erwartet
          // sie in der eigenen Richtung.
          final hinein = Tween<Offset>(
            begin: Offset(0.06 * _richtung, 0),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: hinein, child: kind),
          );
        },
        // Der Schluessel sagt dem Wechsler, DASS sich etwas geaendert hat.
        // Ohne ihn haelt er zwei verschiedene Bildschirme fuer denselben und
        // blendet nichts ueber.
        child: KeyedSubtree(key: ValueKey(screen), child: inhalt),
      ),
    ));
  }

  // ---- NAV ----
  Widget buildNav() {
    final active = screen == 'chat' ? 'chats' : schirmArt(screen);
    // SONST MERKT ES NIEMAND, der gerade auf "Meine ID" steht: genau dort kommt
    // nach dem Einladen die Anfrage an (Nachttest k1, Fund 6).
    final neu = _neuesInChats;
    final items = [
      ['chats', t('navChats')],
      ['id', t('navId')],
      ['set', t('navSet')],
    ];
    return Container(
      decoration: _deko(color: p.navbg, border: Border(top: BorderSide(color: p.lineSoft))),
      child: SafeArea(
        top: false,
        child: Row(children: [
          for (final it in items)
            Expanded(
              child: _reiterAnsage(it[1], gewaehlt: active == it[0], neu: it[0] == 'chats' ? neu : 0,
                  knopf: _Bedienbar(imFenster: _imFenster, onTap: () => go(it[0]),
                      bau: (ueber, fokus) => GestureDetector(
                onTap: () => go(it[0]),
                child: ExcludeSemantics(child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 11, 4, 15),
                  // Der Balken und die Schriftfarbe wandern mit. Ein Sprung
                  // sagt "es ist etwas anderes", eine Bewegung sagt "du bist
                  // dorthin gegangen" — und genau das ist beim Wischen die
                  // Frage.
                  decoration: _deko(color: ueber || fokus ? p.wash : null, border: Border(top: BorderSide(color: active == it[0] ? p.accent : Colors.transparent, width: 2))),
                  alignment: Alignment.center,
                  child: AnimatedDefaultTextStyle(
                    duration: Bewegung.klein,
                    curve: Curves.easeOut,
                    style: mono(size: 10.5, weight: FontWeight.w500, color: active == it[0] ? p.ink : p.dim, spacing: 1.2),
                    // EINE ZEILE, NOTFALLS KLEINER. "EINSTELLUNGEN" brach auf
                    // 360 dp schon bei Schrift 1,3 zu "EINSTELLUNGE / N" um.
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      // LEER, HAELT ABER DIE ZEILENHOEHE: die Zahl macht die
                      // Zeile breiter und damit bei grosser Schrift kleiner,
                      // und die ganze Leiste ruckte bei jeder neuen Nachricht.
                      const Text(''),
                      Flexible(child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(gross(it[1]),
                              maxLines: 1, softWrap: false),
                          if (it[0] == 'chats' && neu > 0) _reiterZahl(neu),
                        ]),
                      )),
                    ]),
                  ),
                )),
              ))),
            ),
        ]),
      ),
    );
  }

  // ---- DEV JUMP ----
  void showDevJump() {
    final labels = jumpLabels[lang]!;
    const codes = ['onboard', 'secure', 'id', 'add', 'chats', 'chat', 'set'];
    zeigeBlatt(
      context: context,
      backgroundColor: p.surf,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('SCREENS · DEV JUMP', style: mono(size: 10, weight: FontWeight.w600, color: p.dim, spacing: 1.6)),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (int i = 0; i < codes.length; i++)
              GestureDetector(
                onTap: () { Navigator.pop(ctx); setState(() { screen = codes[i]; chat ??= c1; sheet = false; panic = false; }); },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: _deko(borderRadius: BorderRadius.circular(6), border: Border.all(color: screen == codes[i] ? p.accent : p.line)),
                  child: Text(labels[i], style: mono(size: 11, weight: FontWeight.w500, color: screen == codes[i] ? p.accLight : p.muted)),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}
