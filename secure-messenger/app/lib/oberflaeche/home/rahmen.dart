// rahmen.dart — Fenster, Telefonbreite, Schreibtischgeruest mit zwei Spalten.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

/// Breiteste Darstellung des Inhalts. Darueber wird der Rest Rand.
///
/// Ein Desktop-Fenster ist leicht 1400 Pixel breit. Ein Eingabefeld dieser
/// Breite ist keins mehr, und eine Textzeile, die man von einem Bildrand zum
/// anderen lesen muss, liest niemand. Diese App ist fuer eine Hand
/// entworfen — in einem grossen Fenster bleibt sie das.
///
/// Genau das stand als Absicht schon in der README ("am Desktop im
/// Handy-Rahmen, am Handy im Vollbild"), war aber nie gebaut. Am 30.07.2026
/// im ersten Windows-Bau nachgemessen: das Feld auf dem Anmeldebildschirm
/// war 1430 Pixel breit.
///
const _telefonbreite = 460.0;

/// Laeuft die App in einem FENSTER, dessen Groesse jemand zieht?
///
/// AN DER PLATTFORM UND NICHT AN DER BREITE, und das war ein Fehler, den ich
/// erst gemessen habe. Zuerst hiess die Regel "ab 460 Pixel begrenzen". Die
/// trifft aber auch den 800x600-Bildschirm der Widget-Tests: der Inhalt
/// wurde dort schmaler und damit hoeher, und 16 Tests fielen mit
/// "RenderFlex overflowed by 22 pixels on the bottom" — 791 statt 807 gruen,
/// am 30.07.2026.
///
/// Auf einem echten Telefon passiert das nicht, weil ein Telefon hoch ist.
/// 800x600 ist weder Telefon noch Desktop, und eine Regel, die daran
/// haengenblieb, war am falschen Merkmal aufgehaengt.
///
/// So laesst sie Android vollstaendig unberuehrt, Tests eingeschlossen, und
/// sagt genauer, was gemeint ist: der Rahmen ist fuer Fenster da, nicht fuer
/// breite Telefone. Das Web ist mitgezaehlt — dort greift zusaetzlich die
/// Breitenpruefung, ein Telefonbrowser bleibt also im Vollbild.
bool get _imFenster =>
    imBrowser ||
    defaultTargetPlatform == TargetPlatform.windows ||
    defaultTargetPlatform == TargetPlatform.linux ||
    defaultTargetPlatform == TargetPlatform.macOS;

/// Ob hier eine richtige Tastatur zu erwarten ist: am Rechner, auch in dessen
/// Browser — nicht im Browser eines Handys. Dort schickt die Eingabetaste ab,
/// und das Schreibfeld darf den Fokus von selbst nehmen, ohne dass eine
/// Bildschirmtastatur aufspringt.
bool get _amRechner =>
    _imFenster &&
    defaultTargetPlatform != TargetPlatform.android &&
    defaultTargetPlatform != TargetPlatform.iOS;

/// Breite der Spalte in einem Fenster.
///
/// 460 war die Telefonbreite und im Fenster zu schmal: die Abfolgen —
/// Anmeldung, Phrase, Wiederherstellen — standen als duenner Streifen in
/// einer leeren Flaeche. 560 nimmt der Zeile die Enge, ohne sie so lang zu
/// machen, dass das Auge am Zeilenende den Anfang verliert.
const _fensterspalte = 560.0;

/// Genau die Bildschirme, die eine Abfolge sind — und keinen weiteren.
///
/// Die vier Schreibtisch-Bildschirme ('chats', 'chat', 'id', 'set') stehen
/// bewusst NICHT hier: die haben ihr eigenes Geruest und sind fertig. Der
/// Sperrbildschirm auch nicht, der ist ein eigener Fall.
const _abfolgeSchirme = {
  'onboard', 'creating', 'phrase', 'erstkontakt', 'secure', 'restore', 'test',
  'add', 'hilfe',
};

/// Um diesen Faktor waechst die Schrift der Abfolgen im Fenster.
///
/// EIN FAKTOR AN EINER STELLE statt vierzig geaenderter Zahlen: die
/// Proportionen des Entwurfs bleiben damit erhalten, und die naechste
/// Aenderung muss nicht vierzig Stellen finden. Er greift in [_font], also
/// ueberall, wo diese App Text setzt.
///
/// 1.15 ist gemessen, nicht geraten: die kleinste Schrift der Abfolgen ist
/// `label6` mit 10 pt, und 10 pt sind auf 60 cm Abstand an der Grenze. 11.5
/// liest sich dort wie 10 pt in der Hand; mehr liess die Zeilen in der
/// Spalte umbrechen, die vorher in eine Zeile passten (30.07.2026, 984 px
/// Fenster, 24-Zoll-Schirm).
const _schriftFaktor = 1.15;

/// Hoechstbreite eines Knopfes im Fenster.
///
/// In der 560er Spalte bleiben 516 px Innenbreite. Ein Knopf darueber ist
/// ein Banner — er sieht aus wie eine Kopfzeile mit Rahmen. 320 ist an den
/// laengsten Knopfbeschriftungen gemessen (
/// 'WIEDERHERSTELLEN', 'ANFRAGE SENDEN' bei 13 pt mal 1.15): sie passen
/// ohne Umbruch hinein, und der Knopf sieht noch wie einer aus (30.07.2026).
const _knopfBreiteMax = 320.0;

/// Ab dieser Fensterbreite lohnen zwei Spalten.
///
/// Darunter ist die Telefonanordnung die bessere: 300 Pixel Liste plus einen
/// brauchbaren Unterhaltungsbereich gehen sich unter 900 nicht aus, und ein
/// gequetschtes Nebeneinander liest schlechter als ein klares Nacheinander.
const _zweiSpaltenAb = 900.0;

/// Breite der linken Spalte: Chatliste und Reiter.
const _listenbreite = 300.0;

/// Nur diese Bildschirme haben zwei Spalten. Die Einrichtung nicht.
///
/// Anmeldung, Wiederherstellen und die Phrase sind Abfolgen — Schritt fuer
/// Schritt, ein Gedanke je Bild. Die gehoeren auch auf dem Desktop in eine
/// Spalte, sonst steht rechts eine leere Flaeche und fragt, was man dort
/// verpasst hat.
const _schreibtischSchirme = {'chats', 'chat', 'id', 'set'};

extension _Rahmen on _HomeState {
  /// Begrenzt [kind] auf [_telefonbreite], sobald mehr Platz da ist.
  ///
  /// Bewusst NUR um den Inhalt und nicht um das Scaffold: dessen Hintergrund
  /// soll das Fenster weiter ausfuellen. Die Ueberlagerungen daneben im Stack
  /// (Anmeldung, Bogen, Notfall) bleiben ebenfalls voll — sie bringen eigene
  /// Verdunkelung mit, und die muss bis an den Fensterrand reichen.
  Widget _aufTelefonbreite(Widget kind) => !_imFenster
      ? kind
      : LayoutBuilder(
          builder: (_, con) => con.maxWidth <= _telefonbreite
              ? kind
              : _radInDieSpalte(_fensterspalte, Center(
                  child: Container(
                    width: _fensterspalte,
                    // SEITENLINIEN, KEIN KASTEN. Ohne sie schwebt der Text im
                    // Fenster und sieht aus wie ein Fehler im Layout; mit einem
                    // ganzen Rahmen sieht er aus wie ein Dialog, der auf eine
                    // Antwort wartet. Zwei Linien sagen "hier ist die Spalte"
                    // und sonst nichts.
                    decoration: _deko(
                      border: Border.symmetric(
                        vertical: BorderSide(color: p.lineSoft),
                      ),
                    ),
                    child: kind,
                  ),
                )),
        );

  /// Das Mausrad bewegt die Spalte auch dann, wenn der Zeiger daneben steht.
  ///
  /// Die Spalte ist schmaler als das Fenster, und auf den leeren Raendern tat
  /// das Rad nichts. Dort gibt es nichts anderes zu bewegen; die Drehung geht
  /// deshalb an die Stelle in der Mitte, auf gleicher Hoehe.
  Widget _radInDieSpalte(double breite, Widget kind) => LayoutBuilder(
        builder: (_, con) => Listener(
          behavior: HitTestBehavior.translucent,
          onPointerSignal: (e) {
            final zurMitte = con.maxWidth / 2 - e.localPosition.dx;
            if (e is! PointerScrollEvent || zurMitte.abs() <= breite / 2) return;
            GestureBinding.instance.handlePointerEvent(
                e.copyWith(position: e.position + Offset(zurMitte, 0)));
          },
          child: kind,
        ),
      );

  // ── Abfolgen im Fenster ─────────────────────────────────────────────────
  //
  // Die Bildschirme, die Schritt fuer Schritt durch etwas fuehren, sind fuer
  // eine Hand entworfen: senkrecht zentriert, Knoepfe ueber die ganze Breite,
  // Schrift fuer 30 cm Abstand. Am Schreibtisch sitzt man doppelt so weit weg,
  // das Fenster ist hoeher als jeder Inhalt, und ein Knopf ueber die ganze
  // Spalte ist kein Knopf mehr, sondern ein Banner. Henrik hat das am
  // 30.07.2026 an einem 984x1040 grossen Fenster beanstandet.

  bool get _abfolgeImFenster =>
      _imFenster && _abfolgeSchirme.contains(screen);

  /// Begrenzt einen Knopf im Fenster und schlaegt ihn links an.
  ///
  /// LINKS UND NICHT MITTIG, weil aller Text dieser Bildschirme links
  /// anschlaegt (`CrossAxisAlignment.start`). Ein mittiger Knopf unter linkem
  /// Text sieht aus wie ein Knopf, der zu einem anderen Abschnitt gehoert.
  // Im Browser am Handy, im Thema "Glas", so breit wie auf dem iPhone.
  Widget _knopfBreite(Widget knopf) => !_imFenster || _apple != null && appleHand
      ? knopf
      : Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _knopfBreiteMax),
            child: knopf,
          ),
        );

  /// Ein Gitter mit ZWEI Kaesten je Zeile, gerechnet aus dem Platz, den es HIER
  /// gibt — nicht aus der Fensterbreite.
  ///
  /// EIN BAUSTEIN FUER BEIDE STELLEN: die zwoelf Woerter auf 'phrase' und die
  /// vierzehn Vierergruppen der Adresse auf 'id'. Vorher stand in beiden
  /// `MediaQuery.of(context).size.width`, und behoben wurde nur die erste — die
  /// zweite fiel dem Gegenlesen am 30.07.2026 auf. Mit einer Stelle kann das
  /// nicht mehr passieren.
  ///
  /// WAS DIE FENSTERBREITE FALSCH MACHT: die Spalte, in der diese Bildschirme
  /// stehen, ist begrenzt — die Abfolgen auf [_fensterspalte] (560 minus zwei
  /// Seitenlinien minus 44 px Rand = 514 px innen), die rechte
  /// Schreibtischspalte auf 720 (676 px innen, im Test nachgemessen). Die alte
  /// Rechnung `(Fensterbreite - 44 - 6) / 2` ergab bei 984 px Fenster 467 px je
  /// Kasten: in 514 px passte davon nur EINER je Zeile. Ab 1078 px Fenster
  /// (bzw. 1402 px bei 676 px Innenbreite) ist der Kasten sogar breiter als der
  /// Platz — RenderWrap klemmt ihn dann auf die Spaltenbreite, also wieder
  /// einer je Zeile. Beides fiel genau die Lesehilfe zusammen, deren Zweck das
  /// Vergleichen ist.
  ///
  /// `con.maxWidth` ist der Platz INNERHALB des Randes, die 44 sind darin also
  /// schon abgezogen — auf Android kommt dasselbe heraus wie vorher.
  ///
  /// [mindestBreite]: so breit muss ein Kasten mindestens sein. Reicht der
  /// Platz dafuer nicht (grosse Schrift, schmales Telefon), steht EINER je
  /// Zeile da — besser untereinander als ein Wort, das mitten drin umbricht.
  Widget _zweiSpaltenGitter(int anzahl, Widget Function(int i) bau,
          {double mindestBreite = 0}) =>
      LayoutBuilder(
        builder: (_, con) {
          final halb = (con.maxWidth - 6) / 2;
          return Wrap(spacing: 6, runSpacing: 6, children: [
            for (var i = 0; i < anzahl; i++)
              SizedBox(
                  width: halb < mindestBreite ? con.maxWidth : halb,
                  child: bau(i)),
          ]);
        },
      );

  // ── Schreibtisch ────────────────────────────────────────────────────────
  //
  // WARUM UEBERHAUPT EIN ZWEITES GERUEST. Zuerst habe ich die Telefon-
  // Oberflaeche nur auf 460 Pixel begrenzt und mittig gestellt. Das behob den
  // 1430 Pixel breiten Eingabekasten, sah aber aus wie eine Telefon-App in
  // einem zu grossen Fenster — ein schmaler Streifen mit viel Leere daneben.
  // Henrik hat das am 30.07.2026 genau so beanstandet, und er hatte recht: das
  // war ein Kompromiss, keine Desktop-App.
  //
  // NEU IST NUR DIE ANORDNUNG. Die Bildschirme selbst bleiben, wie sie sind —
  // `chatsScreen()` links, der Rest rechts. Kein zweiter Satz Oberflaeche, der
  // getrennt gepflegt werden muesste, und kein zweiter Ort, an dem ein Fehler
  // behoben werden muss.

  bool get _zweiSpalten => _m3 != null || _retro != null
      // MATERIAL AUF JEDEM GERAET, auch auf dem Tablet (Googles "expanded"). Ein Handy quer ist
      // breit genug, aber zu niedrig.
      ? MediaQuery.sizeOf(context).width >= 840 && MediaQuery.sizeOf(context).height >= 480
      : _imFenster &&
      // Ein Handy quer im Browser ist breit genug, im Thema "Glas" aber ein Handy.
      !(_apple != null && appleHand) &&
      MediaQuery.sizeOf(context).width >= _zweiSpaltenAb;

  bool get _amSchreibtisch =>
      _zweiSpalten &&
      st.bereit &&
      !st.gesperrt &&
      _schreibtischSchirme.contains(schirmArt(screen));

  /// Liste links, Inhalt rechts.
  Widget schreibtischGeruest() => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // TAB GEHT SPALTE FUER SPALTE, nicht Zeile fuer Zeile quer ueber beide.
          SizedBox(
            width: _listenbreite,
            child: FocusTraversalGroup(child: Column(children: [
              Expanded(child: chatsScreen()),
              KeyedSubtree(key: _navSchluessel, child: buildNav()),
            ])),
          ),
          Container(width: 1, color: p.lineSoft),
          Expanded(child: FocusTraversalGroup(child: _rechteSpalte())),
        ],
      );

  /// Steht dieser Chat gerade rechts offen? Nur bei zwei Spalten — am Telefon
  /// sieht man Liste und Chat nie zugleich.
  bool _offenDaneben(String id) =>
      _amSchreibtisch && screen == 'chat' && chat == id;

  /// Der Streifen links an der Zeile des offenen Chats.
  ///
  /// Bis 2.2.0 sahen links alle Zeilen gleich aus: welcher Chat rechts offen
  /// ist, stand nur in dessen Kopf. Gezeichnet wird VOR der Zeile
  /// (`foregroundDecoration`) und nicht als Rand, damit nichts verrutscht,
  /// wenn man weiterklickt.
  BoxDecoration? _offenStreifen(String id) => _offenDaneben(id)
      ? _deko(
          border: Border(left: BorderSide(color: p.accent, width: 3)))
      : null;

  /// Was rechts steht, haengt am gewaehlten Bildschirm.
  ///
  /// 'chats' heisst hier NICHT "die Liste nochmal", sondern "es ist nichts
  /// ausgewaehlt" — links steht sie ja schon.
  Widget _rechteSpalte() {
    final inhalt = switch (screen) {
      'chat' => _unterhaltungsFlaeche(),
      'id' => idScreen(),
      'set' => settingsScreen(),
      final s when istEinstellung(s) => einstSeiteScreen(s),
      _ => _nichtsGewaehlt(),
    };
    // Auch rechts nicht unbegrenzt: eine Textzeile ueber 1200 Pixel liest
    // niemand, und die Einstellungen sind fuer eine Spalte entworfen.
    return _radInDieSpalte(720, Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: inhalt,
      ),
    ));
  }

  /// Die offene Unterhaltung, in beiden Anordnungen DASSELBE Stueck Baum.
  ///
  /// OHNE DEN SCHLUESSEL FING SIE VON VORN AN: beim Ziehen ueber 900 Pixel
  /// wechselt das ganze Geruest, Flutter warf die Unterhaltung weg und baute
  /// sie neu. Danach stand man woanders im Verlauf, und der Fokus war aus dem
  /// Eingabefeld. Mit ihm zieht sie samt Bildlauf und Fokus um; wer unten
  /// stand, bleibt unten (verlaufsliste.dart misst von unten).
  ///
  /// NUR HIER und nicht an der Chatliste: die liegt am Telefon in einem
  /// AnimatedSwitcher, der sie beim schnellen Hin und Her zweimal zugleich
  /// zeigt, und zwei Teile mit demselben Schluessel gibt es nicht.
  Widget _unterhaltungsFlaeche() =>
      KeyedSubtree(key: _chatSchluessel, child: chatScreen());

  // ── Meldungen am unteren Rand ───────────────────────────────────────────

  /// Breiter wird eine Meldung nicht, auch wenn das Fenster es ist.
  static const _meldungMax = 560.0;

  /// Wo eine Meldung ("Kopiert", "Sicherung gespeichert") steht: UEBER der
  /// Reiterleiste und ueber der Schreibzeile, am Rechner in der rechten Spalte.
  ///
  /// Bis 2.2.0 lag sie ueber der ganzen Breite am unteren Rand. Die Reiter
  /// stehen im Inhalt und nicht als `bottomNavigationBar`, Flutter wusste also
  /// nichts von ihnen: zwei bis vier Sekunden lang ging jeder Tipp auf "Chats"
  /// oder "Senden" in die Meldung.
  EdgeInsets get _meldungsRand {
    final mq = MediaQuery.of(context);
    // Vom Systemrand rueckt das Scaffold die Meldung schon selbst ab — bei
    // offener Tastatur gibt es ihn nicht (genau wie dort).
    final tastatur = mq.viewInsets.bottom;
    final system = tastatur > 0 ? 0.0 : mq.viewPadding.bottom;
    final links = _m3 != null && _m3ImInneren && _m3MitSchiene
        ? _m3Schienenbreite +
            (_zweiSpalten && const {'chats', 'chat'}.contains(screen) ? _M3Rahmen._m3Listenbreite + 12 : 0)
        : _amSchreibtisch ? _listenbreite + 1 : 0.0;
    final seite = math.max(15.0, (mq.size.width - links - _meldungMax) / 2);
    double boden;
    if (screen == 'chat') {
      // UEBER DER ZEILE "1 geplante Nachricht", wenn es sie gibt: nach dem
      // Planen lag die Meldung sieben Sekunden genau darauf, und jeder Klick
      // ging ins Leere. Quer mit offener Tastatur ist
      // darueber kein Platz mehr, dann bleibt sie unten.
      final platz = mq.size.height - mq.viewInsets.bottom - system - _geplantOben;
      boden = math.max(
          Masse.eingabeHoehe + 23, platz >= 200 ? _geplantOben : 0.0);
    } else if (!_amSchreibtisch && reiter.contains(screen)) {
      boden = math.max(0.0, _navHoehe - system);
    } else if (const {'onboard', 'phrase', 'erstkontakt'}.contains(screen) &&
        !_einstiegBreit &&
        mq.size.height - system - _fussOben >= 120) {
      // UEBER DEN KNOEPFEN DES EINSTIEGS: "Im Passwortmanager gespeichert" lag
      // sonst acht Sekunden auf "Weiter".
      boden = _fussOben;
    } else {
      boden = 0;
    }
    // NIE OBEN AUS DEM BILD: gleich nach dem Drehen gelten Tastatur und "… geplante Nachricht"
    // noch vom Hochformat, quer blieb fuer die Meldung dann kein Platz.
    boden = math.min(
        boden,
        math.max(
            0.0,
            mq.size.height - tastatur - system - mq.viewPadding.top -
                mq.textScaler.scale(60) - 15));
    if (tastatur > 0 && (_apple != null && appleHand || _m3 != null)) {
      // DORT WEICHT DAS SCAFFOLD DER TASTATUR NICHT AUS (home.dart, resizeToAvoidBottomInset), und
      // die Meldung laege dahinter. Vom Systemrand rueckt es sie trotzdem ab. Die Reiterleiste ist
      // dann selbst verdeckt.
      final ueber = tastatur - mq.viewPadding.bottom + (screen == 'chat' ? boden : 0);
      // Quer ist darueber kaum Platz: dann tiefer, statt oben aus dem Bild zu ragen.
      final hoechstens = mq.size.height - mq.viewPadding.vertical - mq.textScaler.scale(60);
      return EdgeInsets.fromLTRB(
          links + seite, 5, seite, math.max(0, math.min(ueber + 10, hoechstens)));
    }
    return EdgeInsets.fromLTRB(links + seite, 5, seite, boden + 10);
  }

  /// Misst die Reiterleiste und die Zeile "… geplante Nachricht" nach dem Bild.
  /// Gemessen und nicht gerechnet: ihre Lage haengt an der Schriftgroesse, an
  /// der Systemleiste und an dem, was darunter steht.
  void _missNavigation() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final hoehe = _navSchluessel.currentContext?.size?.height ?? _navHoehe;
      final oben = _messeOben(_geplantOrt);
      final fuss = _messeOben(_fussSchluessel.currentContext);
      if (hoehe == _navHoehe &&
          (oben - _geplantOben).abs() < 1 &&
          (fuss - _fussOben).abs() < 1) {
        return;
      }
      setState(() {
        _navHoehe = hoehe;
        _geplantOben = oben;
        _fussOben = fuss;
      });
    });
  }

  /// Wie weit die Oberkante von [ort] ueber dem unteren Rand liegt; 0, wenn es
  /// ihn gerade nicht gibt.
  double _messeOben(BuildContext? ort) {
    if (ort == null || !ort.mounted) return 0;
    final zeile = ort.findRenderObject();
    if (zeile is! RenderBox || !zeile.hasSize) return 0;
    final mq = MediaQuery.of(context);
    final system = mq.viewInsets.bottom > 0 ? 0.0 : mq.viewPadding.bottom;
    return math.max(
        0.0,
        mq.size.height - mq.viewInsets.bottom - system -
            zeile.localToGlobal(Offset.zero).dy);
  }

  /// "Noch keine Chats" nur, wenn es keine gibt. Bis 21.12.2026 stand der
  /// Satz hier immer, auch neben einer Liste mit ungelesenen Nachrichten.
  Widget _nichtsGewaehlt() => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            t(contacts.isEmpty && st.gruppen.isEmpty ? 'noChats' : 'chooseChat'),
            textAlign: TextAlign.center,
            style: mono(size: 12, color: p.dim, height: 1.6),
          ),
        ),
      );
}
