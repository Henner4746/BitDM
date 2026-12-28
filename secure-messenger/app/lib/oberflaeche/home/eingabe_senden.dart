// eingabe_senden.dart — der letzte Platz der Eingabezeile: Aufnahme oder
// Senden.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
//
// EIN PLATZ FUER BEIDES (seit 22.12.2026). Vorher standen Plus, Feld,
// Aufnahme und das Wort SENDEN nebeneinander. Auf 360 Punkten blieb dem Feld
// ein Drittel der Breite, bei grosser Schrift nur ein Streifen: der Hinweis
// "Nachricht" brach mitten im Wort um, und nach "ok bis" war Schluss
// (Nachttest t12-3). Jetzt wie bei WhatsApp und Signal: leeres Feld heisst
// Aufnahme, sobald etwas dasteht, heisst es Senden.
part of '../home.dart';

extension _EingabeSenden on _HomeState {
  /// Ob das Wort "Senden" neben das Feld passt, statt nur der Pfeil. Nur in
  /// einem Fenster: am Handy gehoert die Breite dem Text.
  bool _sendeWortPasst(double zeilenBreite) =>
      _imFenster &&
      zeilenBreite >= 480 &&
      MediaQuery.textScalerOf(context).scale(10) <= 13;

  /// Wie viele Zeilen das Feld hoechstens zeigt, danach rollt es. Bei grosser
  /// Schrift und im Querformat weniger, sonst bleibt vom Verlauf nichts uebrig.
  int get _feldZeilen => _wenigHoehe
      ? 2
      : MediaQuery.textScalerOf(context).scale(10) > 15
          ? 3
          : 5;

  /// Querformat mit offener Tastatur und aehnlich niedrige Faelle: hier zaehlt
  /// jede Zeile fuer den Verlauf (Nachttest t12-9).
  ///
  /// Der Kontext liegt UEBER dem Scaffold, sonst waere die Tastatur hier schon
  /// abgezogen und stuende auf null.
  bool get _wenigHoehe =>
      MediaQuery.sizeOf(context).height - MediaQuery.viewInsetsOf(context).bottom < 320;

  /// SPRACHNACHRICHT: nur, wo es den Kanal gibt (Android). Einmal tippen nimmt
  /// auf; dann steht statt der Zeile [aufnahmeZeile] da, mit "Senden" und
  /// Verwerfen. Kein "gedrueckt halten": das verlangt eine ruhige Hand, und
  /// ein verrutschter Daumen schickte eine halbe Nachricht.
  ///
  /// Beim Bearbeiten steht immer Senden da: eine Aufnahme ersetzt keinen Text.
  Widget sendePlatz(String cid, {required bool mitWort}) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: draftCtl,
        builder: (context, wert, _) {
          final leer = wert.text.trim().isEmpty;
          // GETEILTES LIEGT BEREIT (teilen.dart): dann ist Senden gemeint,
          // auch ohne Text — nicht die Aufnahme und nicht der Hinweis.
          final bilder = _bearbeitungsZiel == null && _teilen.vorbereitetFuer(cid).isNotEmpty;
          if (leer && !bilder && st.spracheMoeglich && _bearbeitungsZiel == null) {
            return Semantics(
              container: true,
              button: true,
              label: t('voice'),
              child: _retro != null
                  ? _retroMikro(cid)
                  : _AufnahmeKnopf(p: p, onTap: () => _starteAufnahme(cid)),
            );
          }
          return _sendeKnopf(bereit: !leer || bilder, mitWort: mitWort);
        },
      );

  /// AUSGEFUELLT, SOBALD ES ETWAS ZU SENDEN GIBT. Vorher immer nur umrandet,
  /// ob das Feld leer war oder nicht; jetzt sieht man der Zeile an, ob ein
  /// Tippen auf Senden etwas tut. Antippbar bleibt der Knopf trotzdem: bei
  /// leerem Feld sagt er, was er sonst noch kann (siehe unten), und
  /// _planeSenden() tut dann ohnehin nichts.
  Widget _sendeKnopf({required bool bereit, required bool mitWort}) {
    // DAS PLANEN WAR UNSICHTBAR. Langer Druck und Rechtsklick planen laengst,
    // aber nichts am Knopf sagte das (Erstnutzer-Bewertung vom 20.12.2026).
    // Jetzt steht es im Hinweis daran: am Rechner beim Ueberfahren, am Telefon
    // beim Tippen auf den noch leeren Knopf — dort tut ein Tippen sonst
    // nichts. Die Vorleseschrift liest ihn ohnehin mit. Wo bei leerem Feld die
    // Aufnahme steht, fuehrt "Spaeter senden" im Plus-Menue dorthin.
    //
    // "manual", nicht der Standard: der Hinweis erscheint am Telefon sonst auf
    // langen Druck — und genau der plant.
    return Tooltip(
      message: _imFenster
          ? t('chat_bedienung.planen_pc')
          : t('chat_bedienung.planen_halten'),
      triggerMode: TooltipTriggerMode.manual,
      waitDuration: const Duration(milliseconds: 600),
      decoration: _deko(
          color: p.surf2,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: p.line)),
      textStyle: mono(size: 11, color: p.ink),
      child: OhneBrowserMenue(
        child: Builder(
          // Der Pfeil hat keinen Text, also sagt es die Ansage.
          builder: (innen) => _knopfAnsage(
            t('send'),
            true,
            _Bedienbar(imFenster: _imFenster, onTap: () => _sendenGedrueckt(innen), bau: (_, fokus) => GestureDetector(
              key: const ValueKey('senden-knopf'),
              onTap: () => _sendenGedrueckt(innen),
              // LANGER DRUCK PLANT, wie bei Signal. Rechtsklick am Rechner.
              onLongPress: _planeSenden,
              onSecondaryTap: _planeSenden,
              child: _sendeFlaeche(bereit: bereit, mitWort: mitWort, fokus: fokus),
            )),
          ),
        ),
      ),
    );
  }

  void _sendenGedrueckt(BuildContext innen) {
    // Das Feld JETZT fragen, nicht [_sendeKnopf.bereit]: das stammt vom letzten Bauen und
    // kann einen Tastendruck alt sein. Beim Bearbeiten sagt [send] auch, warum leer nicht
    // geht.
    if (draftCtl.text.trim().isNotEmpty || _bearbeitungsZiel != null) {
      unawaited(send());
    } else if (chat != null &&
        _bearbeitungsZiel == null &&
        _teilen.vorbereitetFuer(chat!).isNotEmpty) {
      // Laeuft schon ein Versand, zeigt die Leiste es.
      if (!_teilen.sendet && st.versandFrei) unawaited(_sendeGeteilte(chat!));
    } else {
      innen.findAncestorStateOfType<TooltipState>()?.ensureTooltipVisible();
    }
  }

  /// Das Aussehen von Senden: der Pfeil, am Rechner mit Platz das Wort. Auch
  /// fuer eine laufende Aufnahme (sprach_blase.dart).
  Widget _sendeFlaeche({required bool bereit, bool mitWort = false, bool fokus = false}) => _retro != null
      ? _retroSendeFlaeche(bereit: bereit, mitWort: mitWort, fokus: fokus)
      : AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: mitWort ? null : Masse.eingabeHoehe,
        height: Masse.eingabeHoehe,
        alignment: Alignment.center,
        padding: mitWort ? const EdgeInsets.symmetric(horizontal: 18) : null,
        decoration: _deko(
            color: bereit ? p.accent : p.surf2,
            borderRadius: BorderRadius.circular(Masse.eingabeRund),
            border: Border.all(color: fokus ? p.accHover : bereit ? p.accent : p.line)),
        child: ExcludeSemantics(
          child: mitWort
              ? Text(gross(t('send')),
                  style: mono(
                      size: 11.5,
                      weight: FontWeight.w600,
                      color: bereit ? p.onAcc : p.muted,
                      spacing: 1.2))
              : CustomPaint(
                  key: const ValueKey('sende-pfeil'),
                  size: const Size(18, 16),
                  painter: _SendePfeil(bereit ? p.onAcc : p.muted)),
        ),
      );
}

/// Ein Knopf, der kurz nach dem Erscheinen noch nichts annimmt.
///
/// Am Ende der Eingabezeile wechselt derselbe Platz seine Bedeutung, und der
/// zweite Tipp eines Doppeltipps traefe schon den naechsten Knopf: nach Senden
/// die Aufnahme, das Mikrofon ginge an; nach der Aufnahme das Senden, eine
/// Sprachnachricht von einer Zehntelsekunde ginge hinaus.
class _NichtSofort extends StatefulWidget {
  const _NichtSofort({super.key, required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  State<_NichtSofort> createState() => _NichtSofortState();
}

class _NichtSofortState extends State<_NichtSofort>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anlauf;

  // Hier und nicht am Feld: `late` mit Startwert liefe erst beim ersten Tipp
  // los, oder nie — und dann beim Wegraeumen, wo es knallt.
  @override
  void initState() {
    super.initState();
    _anlauf = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 350),
        // Eine Frist, keine Bewegung: mit "Animationen entfernen" liefe sie
        // sonst zwanzigmal so schnell ab und schuetzte vor nichts.
        animationBehavior: AnimationBehavior.preserve)
      ..forward();
  }

  @override
  void dispose() {
    _anlauf.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        // OPAK: in "Liquid Glass" ist das Kind Luft fuer jeden Druck (der Knopf darunter soll
        // nicht selbst schalten), und ohne das hier kam der Tipp nirgends an. Aufnehmen und
        // Senden gingen dort gar nicht (25.12.2026).
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!_anlauf.isAnimating) widget.onTap();
        },
        child: widget.child,
      );
}

/// Der Aufnahmepunkt an der Stelle von "Senden".
class _AufnahmeKnopf extends StatelessWidget {
  const _AufnahmeKnopf({required this.p, required this.onTap});

  final Pal p;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Bedienbar(imFenster: _imFenster, onTap: onTap, bau: (ueber, fokus) => _NichtSofort(
        onTap: onTap,
        child: Container(
          key: const ValueKey('mikro-bereit'),
          width: Masse.eingabeHoehe,
          height: Masse.eingabeHoehe,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: p.surf2,
              borderRadius: BorderRadius.circular(Masse.eingabeRund),
              border: Border.all(color: ueber || fokus ? p.accHover : p.line)),
          // GEZEICHNET, NICHT GESETZT. Als Textzeichen (●) hing die Groesse an
          // der Schrift — in Chivo Mono ein Stecknadelkopf neben dem vollen "+"
          // (Emulatorlauf 25.09.2026).
          child: Container(
              width: 12, height: 12,
              decoration: BoxDecoration(color: p.muted, shape: BoxShape.circle)),
        ),
      ));
}

/// Ein Pfeil nach rechts, wie ein Papierflieger. Gezeichnet wie der
/// Aufnahmepunkt: gleich gross bei jeder Schrift, und kein Ersatzkaestchen im
/// Browser.
class _SendePfeil extends CustomPainter {
  const _SendePfeil(this.farbe);

  final Color farbe;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width, size.height / 2)
        ..lineTo(0, size.height)
        ..lineTo(size.width * 0.3, size.height / 2)
        ..close(),
      Paint()..color = farbe);

  @override
  bool shouldRepaint(_SendePfeil alt) => alt.farbe != farbe;
}
