// eingabe_dialog.dart — ein Fenster zum Ausfuellen: Umfrage, Verteilerliste,
// Name eines Kontakts, Gruppe und Zahlungsanfrage.
//
// ZWEI DINGE MACHTE DER GEWOEHNLICHE AlertDialog FALSCH (Testlauf t05,
// Fund 8 und 9): im Querformat blieben neben der Tastatur nur Titel und
// Knoepfe uebrig, man tippte blind. Und ein Tipp daneben warf alles weg, was
// schon dastand, ohne zu fragen.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _EingabeDialog on _HomeState {
  /// Zeigt [inhalt] unter [titel], mit "Abbrechen" und [tun].
  ///
  /// EIN AUFBAU FUER ALLE GROESSEN. Der Titel rollt mit, nur die Knoepfe
  /// stehen fest; wird es eng, faellt der Rand weg. Zwei verschiedene
  /// Aufbauten waeren schoener, aber beim Aufgehen der Tastatur wechselte
  /// einer in den anderen, und das Feld verloere den Fokus.
  ///
  /// [gefuellt]: steht etwas da, das verloren ginge? Dann fragen Danebentippen,
  /// Zurueck und Escape erst nach. "Abbrechen" ist deutlich genug.
  ///
  /// [tunKey] nennt den Knopf, wo ihn schon jemand unter einem eigenen Namen
  /// kennt. [ausserdem] ist ein dritter Knopf ganz links, etwa "Name löschen".
  /// [frage] ersetzt die allgemeine Rueckfrage "Eingaben verwerfen?".
  ///
  /// [bereit]: auf dem iPhone bleibt der Haken grau, bis alles da ist, was es
  /// braucht. Er haengt an [felder] und an allem, was [inhalt] neu baut.
  /// Anderswo bleibt der Knopf bedienbar und sagt, was fehlt.
  ///
  /// [fehler]: was an den Eingaben nicht stimmt. ES STEHT BEI DEN KNOEPFEN, nicht im
  /// Inhalt: der rollt, und unter zwanzig Kontakten sah es niemand (Funktionstest vom
  /// 25.12.2026, B-019). [stand] steht immer dort, etwa "3 von höchstens 19 ausgewählt";
  /// auf dem iPhone gehoert er in den Inhalt.
  ///
  /// [voll]: eine Liste oder ein Formular. In "Material" am Telefon eine ganze Seite.
  Future<void> _zeigeEingabe({
    required String titel,
    required bool Function() gefuellt,
    required List<Widget> Function(StateSetter neu) inhalt,
    required String tun,
    required FutureOr<void> Function(BuildContext ctx, StateSetter neu) beiTun,
    Key tunKey = const ValueKey('eingabe-tun'),
    ({Key key, String text, void Function(BuildContext ctx) tu})? ausserdem,
    ({String titel, String text})? frage,
    bool Function()? bereit,
    List<TextEditingController> Function()? felder,
    String? Function()? fehler,
    String? Function()? stand,
    bool voll = false,
  }) {
    var versuch = 0;
    // Das Fenster bleibt offen, bis es ging. Ein zweiter Tipp in dieser Zeit
    // schickte sonst eine zweite Umfrage.
    var laeuft = false;
    /// Tut es, und nur einmal.
    VoidCallback? los(BuildContext ctx, StateSetter neu) => laeuft
        ? null
        : () async {
            // Der Knopf wird erst mit dem naechsten Bild grau. Zwei Klicks davor schickten
            // zweimal und schlossen zweimal: das Fenster und die App dahinter, der Bildschirm
            // blieb schwarz (Nachpruefung vom 22.12.2026).
            if (laeuft) return;
            neu(() {
              laeuft = true;
              versuch++;
            });
            try {
              await beiTun(ctx, neu);
            } finally {
              // NUR, WENN ES NOCH OFFEN IST. War das Senden sofort fertig ("Notiz an mich"),
              // blendete das Fenster gerade erst aus, und der zweite Klick schickte noch
              // einmal.
              if (ctx.mounted && (ModalRoute.of(ctx)?.isActive ?? false)) {
                neu(() => laeuft = false);
              }
            }
          };
    Widget fragtNach(BuildContext ctx, Widget kind) => PopScope(
          canPop: false,
          onPopInvokedWithResult: (weg, _) async {
            if (weg) return;
            if (gefuellt() && !await _sollVerwerfen(ctx, frage)) return;
            if (ctx.mounted) _schliesse(ctx);
          },
          child: kind,
        );
    // AUF DEM iPHONE EIN BLATT UEBER DIE GANZE HOEHE, mit den Knoepfen oben: dort bleiben sie
    // neben der Tastatur stehen, hochkant wie quer.
    if (_apple != null && appleHand) {
      return zeigeBogen<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, neu) => fragtNach(
            ctx,
            HandBogen(
              key: const ValueKey('eingabe-dialog'),
              titel: titel,
              schliessen: t('cancel'),
              zu: () => unawaited(Navigator.maybePop(ctx)),
              haken: (name: tun, tun: los(ctx, neu), key: tunKey),
              hakenWartet: bereit == null
                  ? null
                  : (auf: Listenable.merge(felder?.call() ?? const []), bis: bereit),
              kinder: [
                // Der Haken steht oben, also auch das. Und damit man es sieht, wenn
                // unten gerade gerollt ist, faehrt die Liste dorthin.
                if (fehler?.call() case final f?) _InsBild(key: ValueKey('eingabe-fehler-$versuch'), child: _eingabeFehler(f)),
                ...inhalt(neu),
                if (ausserdem != null) ...[
                  const SizedBox(height: 20),
                  AppleKapsel(ausserdem.text, () => ausserdem.tu(ctx),
                      key: ausserdem.key, breit: true, warnend: true),
                ],
              ],
            ),
          ),
        ),
      );
    }
    return showDialog<void>(
        context: context,
        // Eine ganze Seite reicht bis unter die Uhr und haelt selbst Abstand ([_m3Eingabe]).
        useSafeArea: _m3 == null || !voll || MediaQuery.sizeOf(context).width >= 600,
        builder: (ctx) => StatefulBuilder(builder: (ctx, neu) {
          final mq = MediaQuery.of(ctx);
          final eng = mq.size.height - mq.viewInsets.bottom < 480;
          return fragtNach(
            ctx,
            _m3 != null
                ? _m3Eingabe(ctx,
                    voll: voll,
                    titel: titel,
                    inhalt: inhalt(neu),
                    tun: tun,
                    tunKey: tunKey,
                    los: los(ctx, neu),
                    ausserdem: ausserdem,
                    fehler: fehler?.call(),
                    stand: stand?.call())
                : Tafel(
              key: const ValueKey('eingabe-dialog'),
              backgroundColor: p.surf,
              insetPadding: EdgeInsets.symmetric(
                  horizontal: mq.size.width < 480 || eng ? 12 : 40, vertical: eng ? 4 : 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: SingleChildScrollView(
                      padding: _m3 != null
                          ? EdgeInsets.fromLTRB(24, eng ? 10 : 24, 24, 4)
                          : EdgeInsets.fromLTRB(20, eng ? 10 : 20, 20, 4),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        // DAS FENSTER NENNT SEINEN TITEL, wenn es aufgeht. Beim
                        // AlertDialog geht das von selbst, bei [Dialog] nicht.
                        Semantics(
                          namesRoute: true,
                          container: true,
                          child: _m3 != null
                              ? M3Worte(titel, stil: M3Schrift.kopfKlein(_m3!.s.onSurface))
                              : Text(titel,
                                  style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
                        ),
                        SizedBox(height: _m3 != null ? 16 : _apple == null ? 6 : 12),
                        ...inhalt(neu),
                      ]),
                    ),
                  ),
                  if (stand?.call() case final s?)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      child: Align(
                          alignment: Alignment.centerLeft,
                          // FUER SICH, wie der Fehler: sonst geht beides im Fenster selbst
                          // auf, und im Browser liest das niemand vor.
                          child: Semantics(
                              container: true,
                              child: Text(s,
                                  key: const ValueKey('eingabe-stand'),
                                  style: mono(size: 11, color: p.dim)))),
                    ),
                  if (fehler?.call() case final f?)
                    Padding(
                      key: const ValueKey('eingabe-fehler'),
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                      child: Align(
                          alignment: Alignment.centerLeft,
                          child: Semantics(container: true, child: _eingabeFehler(f))),
                    ),
                  Padding(
                    padding: _apple != null
                        ? const EdgeInsets.fromLTRB(20, 10, 20, 20)
                        : EdgeInsets.fromLTRB(12, 0, 12, eng ? 2 : 10),
                    child: OverflowBar(
                        alignment: MainAxisAlignment.end,
                        overflowAlignment: _m3 != null ? OverflowBarAlignment.end : OverflowBarAlignment.start,
                        spacing: _apple == null ? 0 : 8,
                        children: [
                      if (ausserdem != null)
                        _fensterKnopf(ausserdem.text, () => ausserdem.tu(ctx),
                            key: ausserdem.key, stil: mono(size: 12.5, color: p.muted)),
                      _fensterKnopf(t('cancel'), () => Navigator.pop(ctx)),
                      _fensterKnopf(
                          tun,
                          key: tunKey,
                          haupt: true,
                          los(ctx, neu)),
                    ]),
                  ),
                ]),
              ),
            ),
          );
        }),
      );
  }

  /// Ein Knopf unter einem Fenster. [haupt] ist der, um den es geht.
  Widget _fensterKnopf(String text, VoidCallback? tun, {Key? key, bool haupt = false, TextStyle? stil}) =>
      _apple != null
          ? AppleKapsel(text, tun, key: key, haupt: haupt, hoehe: 32)
          : TextButton(key: key, onPressed: tun, child: Text(text, style: stil));

  /// Schliesst das Fenster von [ctx], aber nur, wenn es noch das oberste ist.
  ///
  /// Nach einem `await` immer hiermit: hat inzwischen "Abbrechen" oder ein
  /// zweiter Klick geschlossen, lebt [ctx] noch, bis das Fenster ausgeblendet
  /// ist, und `Navigator.pop` naehme dann die App dahinter weg.
  void _schliesse(BuildContext ctx) {
    if (ctx.mounted && (ModalRoute.of(ctx)?.isCurrent ?? false)) Navigator.pop(ctx);
  }

  Future<bool> _sollVerwerfen(BuildContext ctx, ({String titel, String text})? frage) async =>
      await showDialog<bool>(
        context: ctx,
        builder: (c) => Rueckfrage(
          warnend: true,
          backgroundColor: p.surf,
          scrollable: true,
          title: Text(frage?.titel ?? t('n_zeit.verwerfenFrage'),
              style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
          content: frage == null
              ? null
              : Text(frage.text, style: mono(size: 12.5, color: p.muted, height: 1.5)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false), child: Text(t('n_zeit.verwerfenNein'))),
            TextButton(
                key: const ValueKey('eingabe-verwerfen'),
                onPressed: () => Navigator.pop(c, true),
                child: Text(t('n_zeit.verwerfenJa'))),
          ],
        ),
      ) ??
      false;

  /// Ein Feld darin. DER NAME STEHT ALS BESCHRIFTUNG, nicht nur als Hinweis:
  /// der verschwindet mit dem ersten Buchstaben, und die Vorleseschrift las
  /// dann ein Feld ohne Namen vor. "Weiter" springt ins naechste Feld.
  ///
  /// [beiFertig]: am Rechner die Eingabetaste in diesem Feld. Die Schreibmarke
  /// bleibt dabei stehen, falls noch etwas fehlt. Am Handy, auch in dessen
  /// Browser, schliesst "Fertig" weiter nur die Tastatur.
  Widget _eingabeFeld(TextEditingController feld, String name,
          {Key? key, required int max, FocusNode? fokus, bool zuerst = false, bool zuletzt = false,
          VoidCallback? beiFertig}) =>
      Padding(
        // Die runden Felder brauchen Luft untereinander.
        padding: EdgeInsets.only(bottom: _m3 != null ? 12 : _apple == null ? 0 : 8),
        child: Builder(builder: (ctx) => mitFeldnamen(ctx, name, TextField(
        autofillHints: ausfuellen,
        key: key,
        controller: feld,
        focusNode: fokus,
        autofocus: zuerst,
        maxLength: max,
        textCapitalization: TextCapitalization.sentences,
        enableIMEPersonalizedLearning: false,
        textInputAction: zuletzt
            ? (beiFertig == null || !_amRechner
                ? TextInputAction.done
                : eingabeAktion(TextInputAction.done))
            : TextInputAction.next,
        onEditingComplete: beiFertig == null || !_amRechner ? null : () {},
        onSubmitted: beiFertig == null || !_amRechner ? null : (_) => beiFertig(),
        style: mono(size: 13, color: p.ink),
        decoration: feldName(ctx, name, mono(size: 13, color: p.dim), counterText: ''),
      ))),
      );

  /// Was an den Eingaben nicht stimmt. Wird von selbst vorgelesen, UND ROLLT INS
  /// BILD: unter zwei Feldern und vor der Tastatur lag der Satz sonst ausserhalb,
  /// und "Speichern" tat scheinbar nichts (Funktionstest vom 25.12.2026).
  Widget _eingabeFehler(String text) => _InsBild(
        wovon: text,
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Semantics(
              liveRegion: true,
              child: Text(text, style: mono(size: 11.5, color: p.tintInk, height: 1.45))),
        ),
      );
}

/// Rollt [child] ins Bild, wenn es kommt und wenn sich [wovon] aendert. Mit [wovon] nur so
/// weit wie noetig, ohne in die Mitte: so kommt es auch hinter der Kopfzeile hervor.
class _InsBild extends StatefulWidget {
  const _InsBild({super.key, this.wovon, required this.child});

  final Object? wovon;
  final Widget child;

  @override
  State<_InsBild> createState() => _InsBildState();
}

class _InsBildState extends State<_InsBild> {
  @override
  void initState() {
    super.initState();
    _rolle();
  }

  @override
  void didUpdateWidget(_InsBild alt) {
    super.didUpdateWidget(alt);
    if (alt.wovon != widget.wovon) _rolle();
  }

  void _rolle() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(Scrollable.ensureVisible(context,
            alignment: 0.5,
            alignmentPolicy: widget.wovon == null
                ? ScrollPositionAlignmentPolicy.explicit
                : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            duration: Bewegung.aus(context) ? Duration.zero : const Duration(milliseconds: 180)));
      });

  @override
  Widget build(BuildContext context) => widget.child;
}
