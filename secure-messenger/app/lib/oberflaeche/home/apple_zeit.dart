// apple_zeit.dart — das Thema "Liquid Glass": wann. Fuer "Später senden" und die Ruhezeiten.
//
// AUF DEM IPHONE EIN HALBES BLATT MIT DEM DREHRAD, Tag und Uhrzeit in einem. Darueber zwei
// Zeilen fuer das, was man meistens will; ein Tipp darauf genuegt. AM MAC EIN KLEINES FENSTER
// mit zwei Feldern zum Tippen, Pfeiltasten und Pfeilknoepfen. In jedem anderen Thema bleibt es
// bei Kalender und Uhr von Material (geplant.dart, einstellungen.dart).
//
// Teil von home.dart (part).
part of '../home.dart';

extension _AppleZeit on _HomeState {
  /// Tag und Uhrzeit, vorbelegt mit [vorher]. Null: abgebrochen. Ob es noch in der Zukunft
  /// liegt, prueft der Aufrufer.
  Future<DateTime?> _appleZeitpunkt(DateTime vorher) {
    final jetzt = DateTime.now();
    return appleHand
        ? _blattMitRad(
            titel: t('scheduleTitle'),
            fertig: t('n_apple.planen'),
            vorschlaege: _vorschlaege(jetzt),
            art: CupertinoDatePickerMode.dateAndTime,
            start: vorher,
            // AUF DIE MINUTE: das Rad kennt keine Sekunden. Mit ihnen galt die Minute, auf die es
            // aus der Vergangenheit zurueckrollt, als vorbei, und es meldete sie nie.
            ab: DateTime(jetzt.year, jetzt.month, jetzt.day, jetzt.hour, jetzt.minute),
            bis: jetzt.add(const Duration(days: 365)))
        : showDialog<DateTime>(
            context: context,
            builder: (_) => _ZeitFenster(
                t: t,
                lang: lang,
                titel: t('scheduleTitle'),
                fertig: t('n_apple.planen'),
                vorschlaege: _vorschlaege(jetzt),
                start: vorher));
  }

  /// Nur die Uhrzeit, in Minuten seit Mitternacht.
  Future<int?> _appleUhrzeit(String titel, int minuten) async {
    final start = DateTime(2026, 1, 1, minuten ~/ 60, minuten % 60);
    final um = appleHand
        ? await _blattMitRad(
            titel: titel,
            fertig: t('n_meldungen.uhrFertig'),
            art: CupertinoDatePickerMode.time,
            start: start)
        : await showDialog<DateTime>(
            context: context,
            builder: (_) => _ZeitFenster(
                t: t,
                lang: lang,
                titel: titel,
                fertig: t('n_meldungen.uhrFertig'),
                nurUhrzeit: true,
                start: start));
    return um == null ? null : um.hour * 60 + um.minute;
  }

  List<({String name, String zeit, DateTime um})> _vorschlaege(DateTime jetzt) => [
        for (final v in planVorschlaege(jetzt))
          (name: t(v.text), zeit: zeitVon(v.um.toUtc()), um: v.um),
      ];

  Future<DateTime?> _blattMitRad({
    required String titel,
    required String fertig,
    List<({String name, String zeit, DateTime um})> vorschlaege = const [],
    required CupertinoDatePickerMode art,
    required DateTime start,
    DateTime? ab,
    DateTime? bis,
  }) {
    // AUSSERHALB DES BLATTS: jede Meldung von AppState baut es neu, etwa wenn der andere
    // tippt. Das Rad bliebe dabei stehen, die Wahl spraenge auf den Anfang zurueck.
    final rad = _Rad(start);
    return zeigeBlatt<DateTime>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, neu) => _radBlatt(ctx,
            titel: titel,
            fertig: fertig,
            vorschlaege: vorschlaege,
            art: art,
            ab: ab,
            bis: bis,
            rad: rad,
            neu: neu),
      ),
    );
  }

  /// NUR EINE ZEIT, DIE NOCH KOMMT, SCHLIESST DAS BLATT, wie das Fenster am Rechner.
  Future<void> _radFertig(BuildContext ctx, _Rad rad, StateSetter neu, {required bool kuenftig}) async {
    if (rad.wartet) return;
    rad.wartet = true;
    await rad.steht();
    rad.wartet = false;
    if (!ctx.mounted || !(ModalRoute.of(ctx)?.isCurrent ?? false)) return;
    if (kuenftig && !rad.wahl.isAfter(DateTime.now())) return neu(() => rad.vorbei = true);
    Navigator.pop(ctx, rad.wahl);
  }

  Widget _radBlatt(
    BuildContext ctx, {
    required String titel,
    required String fertig,
    required List<({String name, String zeit, DateTime um})> vorschlaege,
    required CupertinoDatePickerMode art,
    required DateTime? ab,
    required DateTime? bis,
    required _Rad rad,
    required StateSetter neu,
  }) {
    final f = _apple!;
    Widget rund(String zeichen, String name, VoidCallback tun, {Key? key, bool haupt = false}) =>
        Semantics(
          container: true,
          button: true,
          label: name,
          child: AppleDruck(
            key: key,
            onTap: tun,
            bau: (_, druck, _) => ExcludeSemantics(
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                    color: haupt
                        ? f.blase.withValues(alpha: druck ? .8 : 1)
                        : druck
                            ? f.fuellWahl
                            : f.fuell,
                    shape: const CircleBorder()),
                child: Zeichen(zeichen,
                    groesse: 17,
                    genau: true,
                    gewicht: Gewicht.halbfett,
                    farbe: haupt ? f.aufTon : f.glasText),
              ),
            ),
          ),
        );
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              rund('xmark', t('cancel'), () => Navigator.pop(ctx), key: const ValueKey('zeit-zu')),
              Expanded(
                child: Semantics(
                  container: true,
                  header: true,
                  namesRoute: true,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.35,
                    child: Text(titel,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: systemschrift(17, genau: true, gewicht: FontWeight.w600, farbe: f.glasText)),
                  ),
                ),
              ),
              rund('checkmark', fertig,
                  () => unawaited(_radFertig(ctx, rad, neu, kuenftig: ab != null)),
                  key: const ValueKey('zeit-fertig'), haupt: true),
            ]),
            if (rad.vorbei)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Semantics(
                  liveRegion: true,
                  child: Text(t('schedulePast'),
                      textAlign: TextAlign.center,
                      style: systemschrift(15, genau: true, farbe: f.rotText, hoehe: 1.3)),
                ),
              ),
            if (vorschlaege.isNotEmpty) ...[
              const SizedBox(height: 14),
              ..._gruppiert([
                for (final v in vorschlaege)
                  settingCard(
                    onTap: () => Navigator.pop(ctx, v.um),
                    child: Row(children: [
                      Expanded(child: Text(v.name, style: _zeilenTitel)),
                      const SizedBox(width: 12),
                      Text(v.zeit, style: systemschrift(13, farbe: p.muted, hoehe: 1.25)),
                    ]),
                  ),
              ]),
            ],
            SizedBox(
              height: 200,
              child: CupertinoTheme(
                data: CupertinoThemeData(
                  brightness: f.dunkel ? Brightness.dark : Brightness.light,
                  textTheme: CupertinoTextThemeData(
                      dateTimePickerTextStyle: systemschrift(21, genau: true, farbe: f.glasText)),
                ),
                // DAS RAD WAECHST NICHT MIT: seine Zeilen sind fest hoch, wie bei Apple.
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.15,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: rad.merke,
                    child: CupertinoDatePicker(
                      key: const ValueKey('zeit-rad'),
                      mode: art,
                      initialDateTime: rad.wahl,
                      minimumDate: ab,
                      maximumDate: bis,
                      use24hFormat: lang == 'de' || MediaQuery.alwaysUse24HourFormatOf(ctx),
                      onDateTimeChanged: (d) {
                        if (d != rad.wahl) AppleHaptik.walze();
                        rad.wahl = d;
                        if (rad.vorbei) neu(() => rad.vorbei = false);
                      },
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Was am Drehrad steht.
class _Rad {
  _Rad(this.wahl);

  /// Zuletzt gemeldet. WAEHREND EINE WALZE LAEUFT, IST DAS VON VORHIN: ueber die Vergangenheit
  /// sagt das Rad nichts, es rollt nur von selbst zurueck.
  DateTime wahl;

  /// Fertig getippt, aber die Zeit war schon vorbei.
  bool vorbei = false;
  bool wartet = false;

  int _laufen = 0;
  bool _beruehrt = false;

  bool merke(ScrollNotification n) {
    if (n is ScrollStartNotification) {
      _laufen++;
      _beruehrt = true;
    } else if (n is ScrollEndNotification) {
      _laufen--;
    }
    return false;
  }

  /// Bis alle Walzen stehen. DREI BILDER LANG: zwischen dem Loslassen und dem Zurueckrollen
  /// liegt eins, in dem sich nichts bewegt.
  Future<void> steht() async {
    if (!_beruehrt) return;
    for (var still = 0; still < 3; still = _laufen > 0 ? 0 : still + 1) {
      await WidgetsBinding.instance.endOfFrame;
    }
  }
}

/// Mac: das kleine Fenster dafuer.
class _ZeitFenster extends StatefulWidget {
  const _ZeitFenster({
    required this.t,
    required this.lang,
    required this.titel,
    required this.fertig,
    required this.start,
    this.vorschlaege = const [],
    this.nurUhrzeit = false,
  });

  final String Function(String) t;
  final String lang, titel, fertig;
  final DateTime start;
  final List<({String name, String zeit, DateTime um})> vorschlaege;
  final bool nurUhrzeit;

  @override
  State<_ZeitFenster> createState() => _ZeitFensterState();
}

class _ZeitFensterState extends State<_ZeitFenster> {
  late final _tag = TextEditingController(text: tagText(widget.start, widget.lang));
  late final _uhr = TextEditingController(text: uhrText(widget.start));

  /// Was an der Eingabe nicht stimmt, als Textschluessel.
  String? _fehler;

  @override
  void dispose() {
    _tag.dispose();
    _uhr.dispose();
    super.dispose();
  }

  /// Was in den Feldern steht, oder null.
  DateTime? get _wert {
    final tag = widget.nurUhrzeit ? widget.start : liesTag(_tag.text), uhr = liesUhr(_uhr.text);
    return tag == null || uhr == null
        ? null
        : DateTime(tag.year, tag.month, tag.day, uhr ~/ 60, uhr % 60);
  }

  void _setze(DateTime d) => setState(() {
        _fehler = null;
        _tag.text = tagText(d, widget.lang);
        _uhr.text = uhrText(d);
      });

  void _ruecke({int tage = 0, int minuten = 0}) {
    final w = _wert ?? widget.start;
    // Mit den Pfeilen auf ganze fuenf Minuten.
    final m = minuten == 0
        ? w.minute
        : minuten > 0
            ? w.minute ~/ 5 * 5 + 5
            : (w.minute + 4) ~/ 5 * 5 - 5;
    final neu = DateTime(w.year, w.month, w.day + tage, w.hour, m);
    _setze(widget.nurUhrzeit
        ? DateTime(widget.start.year, widget.start.month, widget.start.day, neu.hour, neu.minute)
        : neu);
  }

  /// NUR EINE BRAUCHBARE ZEIT SCHLIESST DAS FENSTER, sonst waere die Eingabe weg.
  void _fertig() {
    final w = _wert;
    final fehler = w == null
        ? (widget.nurUhrzeit ? 'n_apple.planUhrFalsch' : 'n_apple.planFalsch')
        : !widget.nurUhrzeit && !w.isAfter(DateTime.now())
            ? 'schedulePast'
            : null;
    if (fehler != null) return setState(() => _fehler = fehler);
    Navigator.pop(context, w);
  }

  Widget _feld(TextEditingController ctl, String name, Key key, void Function(int) rueck,
      {bool zuerst = false}) {
    final f = AppleStil.fest(context);
    Widget pfeil(String zeichen, String was, int um) => Semantics(
          container: true,
          button: true,
          label: '$name, $was',
          child: AppleDruck(
            onTap: () => rueck(um),
            bau: (ueber, druck, _) => ExcludeSemantics(
              child: Container(
                width: 20,
                height: 13,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                    color: druck ? f.fuellWahl : ueber ? f.fuell : null,
                    shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(5))),
                child: Zeichen(zeichen, groesse: 8, gewicht: Gewicht.halbfett, farbe: f.glasText),
              ),
            ),
          ),
        );
    return Row(children: [
      SizedBox(
          width: 76,
          child: ExcludeSemantics(child: Text(name, style: systemschrift(13, farbe: f.glasText)))),
      Expanded(
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowUp): () => rueck(1),
            const SingleActivator(LogicalKeyboardKey.arrowDown): () => rueck(-1),
          },
          child: Semantics(
            label: name,
            child: TextField(
              autofillHints: ausfuellen,
              key: key,
              controller: ctl,
              autofocus: zuerst,
              onChanged: (_) {
                if (_fehler != null) setState(() => _fehler = null);
              },
              onSubmitted: (_) => _fertig(),
              style: systemschrift(13, farbe: f.glasText),
              decoration: const InputDecoration(isDense: true),
            ),
          ),
        ),
      ),
      const SizedBox(width: 6),
      // NICHT MIT TAB: an diesen kleinen Pfeilen sah man den Fokus nicht, und die Eingabetaste
      // verstellte den Tag. Im Feld gibt es dafuer Pfeil hoch und runter.
      ExcludeFocusTraversal(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          pfeil('chevron.up', widget.t('n_apple.planSpaeter'), 1),
          pfeil('chevron.down', widget.t('n_apple.planFrueher'), -1),
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final f = AppleStil.fest(context), t = widget.t;
    return Rueckfrage(
      key: const ValueKey('zeit-fenster'),
      title: Text(widget.titel),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 6),
        if (widget.vorschlaege.isNotEmpty) ...[
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final v in widget.vorschlaege)
              AppleKapsel('${v.name}, ${v.zeit}', () => Navigator.pop(context, v.um),
                  hoehe: 28),
          ]),
          const SizedBox(height: 14),
        ],
        if (!widget.nurUhrzeit) ...[
          _feld(_tag, t('n_apple.planTag'), const ValueKey('zeit-tag'), (n) => _ruecke(tage: n),
              zuerst: true),
          const SizedBox(height: 8),
        ],
        _feld(_uhr, t('n_apple.planUhr'), const ValueKey('zeit-uhr'), (n) => _ruecke(minuten: n),
            zuerst: widget.nurUhrzeit),
        if (_fehler case final fehler?) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(t(fehler),
                style: systemschrift(11.5, farbe: f.rotText, hoehe: 1.35)),
          ),
        ],
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t('cancel'))),
        TextButton(
            key: const ValueKey('zeit-fertig'), onPressed: _fertig, child: Text(widget.fertig)),
      ],
    );
  }
}

/// Der naechste Abend und der naechste Morgen, der fruehere zuerst.
///
/// NACHTS IST DER NAECHSTE MORGEN HEUTE: um ein Uhr meint niemand mit "morgen frueh" den
/// uebernaechsten.
@visibleForTesting
List<({String text, DateTime um})> planVorschlaege(DateTime jetzt) {
  DateTime am(int tage, int stunde) =>
      DateTime(jetzt.year, jetzt.month, jetzt.day + tage, stunde);
  final heuteAbend = (text: 'n_apple.planHeuteAbend', um: am(0, 20));
  final morgenFrueh = (text: 'n_apple.planMorgenFrueh', um: am(1, 8));
  if (jetzt.hour < 5) return [(text: 'n_apple.planHeuteFrueh', um: am(0, 8)), heuteAbend];
  return heuteAbend.um.difference(jetzt) > const Duration(minutes: 30)
      ? [heuteAbend, morgenFrueh]
      : [morgenFrueh, (text: 'n_apple.planMorgenAbend', um: am(1, 20))];
}

String _zwei(int n) => n.toString().padLeft(2, '0');

/// Der Tag, wie man ihn in das Feld schreibt. Englisch als Jahr-Monat-Tag: 03/04 liest jeder
/// anders.
@visibleForTesting
String tagText(DateTime d, String lang) => lang == 'de'
    ? '${_zwei(d.day)}.${_zwei(d.month)}.${d.year}'
    : '${d.year}-${_zwei(d.month)}-${_zwei(d.day)}';

@visibleForTesting
String uhrText(DateTime d) => '${_zwei(d.hour)}:${_zwei(d.minute)}';

/// Liest beide Schreibweisen, ohne Jahr den naechsten solchen Tag. Null: kein Tag.
@visibleForTesting
DateTime? liesTag(String s, {DateTime? jetzt}) {
  final z = RegExp(r'\d+').allMatches(s).map((m) => int.parse(m[0]!)).toList();
  final heute = jetzt ?? DateTime.now();
  final (int j, int m, int t) = switch (z) {
    [final j, final m, final t] when j > 31 => (j, m, t),
    [final t, final m, final j] => (j < 100 ? 2000 + j : j, m, t),
    [final t, final m] => (
        DateTime(heute.year, m, t).isBefore(DateTime(heute.year, heute.month, heute.day))
            ? heute.year + 1
            : heute.year,
        m,
        t
      ),
    _ => (0, 0, 0),
  };
  final d = DateTime(j, m, t);
  return j > 0 && d.month == m && d.day == t ? d : null;
}

/// Minuten seit Mitternacht aus "8:30", "8.30", "0830" oder "8". Null: keine Uhrzeit.
@visibleForTesting
int? liesUhr(String s) {
  final m = RegExp(r'^\s*(\d{1,2})(?:\s*[:.]\s*(\d{2})|(\d{2}))?\s*$').firstMatch(s);
  if (m == null) return null;
  final h = int.parse(m[1]!), min = int.parse(m[2] ?? m[3] ?? '0');
  return h < 24 && min < 60 ? h * 60 + min : null;
}
