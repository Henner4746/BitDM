// verlaufsliste.dart — die Liste der Nachrichten in einer Unterhaltung.
//
// WAS SIE KANN MUSS, und woran die alte scheiterte (Testlauf 22.12.2026):
//
//   Beim Oeffnen steht die NEUESTE Nachricht da. Die alte Liste begann oben
//   und sprang nach dem ersten Bild ans Ende — nur stand die Hoehe der Bilder
//   da noch nicht fest. Danach wuchsen sie, und das Ende lag wieder unter dem
//   Rand.
//
//   Geht die Tastatur auf, bleibt die neueste Nachricht zu sehen.
//
//   Wer hochgescrollt hat, liest in Ruhe: weder eine neue Nachricht noch die
//   nachgeladenen aelteren verschieben, was er gerade ansieht.
//
//   Man kann zu EINER BESTIMMTEN Nachricht springen, egal wie weit oben.
//
// DIE LOESUNG IST EINE UMGEDREHTE LISTE MIT ANKER. "Umgedreht" heisst: gemessen
// wird von unten. Stelle 0 IST das Ende, also braucht es zum Oeffnen gar keinen
// Sprung, und was darueber waechst, waechst nach oben weg.
//
// Umdrehen allein reicht nicht: kommt unten etwas dazu, ruecken alle anderen
// hoch, und dem Lesenden rutscht der Text weg. Deshalb der Anker. Alles bis zu
// ihm liegt oberhalb der Stelle 0, alles Neuere darunter (CustomScrollView mit
// `center`). Eine neue Nachricht verlaengert dann nur das untere Stueck. Steht
// man ohnehin am Ende, wandert der Anker mit auf die neueste.
//
// Zum Springen wird der Anker auf die gesuchte Nachricht gesetzt. Das trifft
// genau, ohne die Hoehe von hundert Blasen dazwischen schaetzen zu muessen.
//
// DER ANKER BLEIBT SONST, WO ER IST. Wandert er, baut Flutter die Zeilen
// dazwischen neu — ein aufgedeckter Spoiler ginge wieder zu. Dass man am Ende
// auch am Ende bleibt, wenn unter dem Anker etwas dazukommt oder ein Bild
// waechst, macht [_HaeltDasEnde].

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderSliver;
import 'package:flutter/scheduler.dart';

import '../bewegung.dart';

/// Eine Zeile der Liste: meist eine Nachricht mit allem, was darueber gehoert
/// (Tageszeile, graue Hinweise).
class Verlaufseintrag {
  const Verlaufseintrag({
    required this.schluessel,
    required this.baue,
    this.nachrichtId,
    this.fremd = false,
  });

  /// Eindeutig in der Unterhaltung. NICHT die blosse Kennung der Nachricht:
  /// die vergibt der Absender, und zwei koennen dieselbe waehlen.
  final String schluessel;

  final String? nachrichtId;

  /// Von jemand anderem. Nur solche zaehlt der Knopf "nach unten".
  final bool fremd;

  final WidgetBuilder baue;
}

class Verlaufsliste extends StatefulWidget {
  const Verlaufsliste({
    super.key,
    required this.eintraege,
    required this.kopf,
    required this.knopf,
    required this.leuchtfarbe,
    this.mitlaufen = true,
    this.eigene = false,
    this.eigeneGezeigt,
    this.ansEnde = 0,
    this.hatAeltere = false,
    this.holeAeltere,
    this.sprung,
    this.zumNeuen = false,
    this.sprungGenommen,
    this.rand = const EdgeInsets.all(17),
    this.knopfRand = const EdgeInsets.all(12),
  });

  /// Aelteste zuerst.
  final List<Verlaufseintrag> eintraege;

  /// Was ueber der aeltesten steht.
  final Widget kopf;

  /// Der Knopf "nach unten". [neue]: wie viele fremde Nachrichten seit dem
  /// Hochscrollen dazugekommen sind.
  final Widget Function(int neue, VoidCallback nachUnten) knopf;

  /// Womit die angesprungene Nachricht kurz hinterlegt wird.
  final Color leuchtfarbe;

  /// Ob die Liste einer neuen Nachricht folgt, wenn man am Ende steht
  /// (Einstellung "automatisch scrollen").
  final bool mitlaufen;

  /// Ob man gerade selbst etwas abgeschickt hat — dann folgt sie auch von
  /// weit oben: wer schreibt, will sehen, was er geschrieben hat.
  final bool eigene;

  /// Gerufen, sobald [eigene] seinen Dienst getan hat.
  final VoidCallback? eigeneGezeigt;

  /// Zaehlt hoch, wenn die Liste ans Ende soll, ohne dass eine Nachricht
  /// dazukam: gleich steht dort die Karte "Wird geschickt".
  final int ansEnde;

  final bool hatAeltere;
  final VoidCallback? holeAeltere;

  /// Wohin gesprungen werden soll. Jeder Sprung hat seine eigene Nummer, sonst
  /// waere der zweite zur selben Nachricht keiner.
  final ({String nachrichtId, int nr})? sprung;

  /// Der Sprung gilt der ersten neuen Nachricht: sie kommt an den oberen Rand,
  /// leuchtet nicht, und was darunter steht, zaehlt als neu. Passt alles Neue
  /// aufs Bild, bleibt die Liste am Ende.
  final bool zumNeuen;

  /// Gerufen, sobald der Sprung angenommen ist. Bliebe er stehen, spraenge die
  /// Liste beim naechsten Oeffnen noch einmal.
  final void Function(int nr)? sprungGenommen;

  /// Der Rand um die Nachrichten. Laeuft die Liste unter Leisten durch, steht hier,
  /// wie viel sie verdecken.
  final EdgeInsets rand;

  /// Abstand des Knopfs "nach unten" von der Ecke.
  final EdgeInsets knopfRand;

  @override
  State<Verlaufsliste> createState() => _VerlaufslisteState();
}

class _VerlaufslisteState extends State<Verlaufsliste> {
  /// Der Rand unter der letzten Nachricht.
  double get _rand => widget.rand.bottom;

  /// Bis zu diesem Abstand gilt "steht am Ende": etwa eine Nachricht. Wer so
  /// nah dran ist, hat die Liste nicht verlassen, sondern nur einen Rest
  /// Schwung uebrig.
  static const double _nahAmEnde = 140;

  /// Eine eigene Steuerung, die sich NICHTS merkt: beim Oeffnen gilt immer
  /// das Ende, nicht die Stelle vom letzten Mal.
  final _lauf = ScrollController(keepScrollOffset: false);

  /// Der Teil ab dem Anker aufwaerts — die Mitte der Ansicht.
  final _mitte = GlobalKey();

  /// Schluessel → Stelle in [Verlaufsliste.eintraege].
  Map<String, int> _stellen = const {};
  List<String> _reihe = const [];

  String? _anker;

  /// Die neueste Nachricht, die der Nutzer schon vor sich hatte.
  String? _gesehenBis;

  /// Die eine, die gerade hereingleitet. Nur, was waehrend des Hinsehens
  /// dazukommt — beim Oeffnen bewegt sich nichts.
  String? _gleitet;

  String? _leuchtet;
  Timer? _leuchtZeit;

  /// Fuer das naechste Legen: true bringt die Ansicht ans Ende, false laesst
  /// sie, wo sie ist. Null: es gilt, was [_HaeltDasEnde] selbst sieht.
  bool? _ansEnde;

  /// Wohin [_HaeltDasEnde] die Ansicht zuletzt gestellt hat.
  double? _gehalten;

  /// Eine neue Zahl wirft alle gebauten Zeilen weg. Bei einem weiten Satz ans
  /// Ende: sonst baute Flutter erst alle Zeilen dazwischen, Stueck fuer Stueck.
  int _frisch = 0;

  /// Ein Sprung oder das Schliessen einer Luecke braucht mehrere Bilder.
  /// Finge dazwischen ein zweites Schliessen an, rechneten beide mit halb
  /// alten Massen, und das Ziel laege daneben.
  bool _richtetAus = false;

  int _sprungNr = 0;
  bool _zeigeKnopf = false;
  int _neue = 0;

  /// Was gerade gebaut ist — um nach einem Sprung zu messen, was wo steht.
  final Map<String, _ZeileState> _gebaut = {};

  @override
  void initState() {
    super.initState();
    _ordne();
    _anker = _reihe.lastOrNull;
    _gesehenBis = _reihe.lastOrNull;
    _nimmSprung();
  }

  @override
  void dispose() {
    _leuchtZeit?.cancel();
    _lauf.dispose();
    super.dispose();
  }

  void _ordne() {
    final stellen = <String, int>{};
    final reihe = <String>[];
    for (var i = 0; i < widget.eintraege.length; i++) {
      var s = widget.eintraege[i].schluessel;
      // Doppelte darf es nicht geben — zwei gleiche Schluessel sind fuer
      // Flutter ein Absturz, und so einer darf nie von aussen kommen koennen.
      while (stellen.containsKey(s)) {
        s = '$s#';
      }
      stellen[s] = i;
      reihe.add(s);
    }
    _stellen = stellen;
    _reihe = reihe;
  }

  ScrollPosition? get _ort =>
      _lauf.positions.length == 1 && _lauf.position.hasContentDimensions
          ? _lauf.position
          : null;

  /// Wie weit es bis zum Ende ist.
  double get _abstand {
    final o = _ort;
    return o == null || _ansEnde == true ? 0 : o.pixels - o.minScrollExtent;
  }

  @override
  void didUpdateWidget(Verlaufsliste alt) {
    super.didUpdateWidget(alt);
    final alteReihe = _reihe;
    final alteStellen = _stellen;
    final alterAnker = _anker;
    _ordne();
    if (_nimmSprung()) return;

    if (_anker == null || !_stellen.containsKey(_anker)) {
      _anker = _ersatzFuer(alterAnker, alteReihe);
    }
    if (!_stellen.containsKey(_gesehenBis)) {
      _gesehenBis = _ersatzFuer(_gesehenBis, alteReihe);
    }

    if (widget.ansEnde != alt.ansEnde) {
      _ankereUnten();
      _zaehle();
      return;
    }

    final letzte = _reihe.lastOrNull;
    if (letzte == null || letzte == alteReihe.lastOrNull) return;
    // Nur, wenn wirklich hinten etwas DAZUKAM — nicht, wenn die letzte
    // geloescht wurde.
    if (alteStellen.containsKey(letzte)) return;

    // UNTER ALLEN NEUEN SUCHEN, nicht nur die letzte ansehen: antwortet das
    // Gegenueber schnell, ist die letzte schon dessen Antwort.
    var eigene = false;
    for (var i = _reihe.length - 1; i >= 0 && !alteStellen.containsKey(_reihe[i]); i--) {
      if (!widget.eintraege[i].fremd) eigene = widget.eigene;
    }
    if (eigene) widget.eigeneGezeigt?.call();
    final ankerWarUnten = _anker == alteReihe.lastOrNull;
    // PASST BISHER ALLES AUFS BILD, gibt es keine Stelle, die zu halten waere.
    // Ohne diese Ausnahme stand die neue unter dem Rand, obwohl darueber noch
    // Platz war, und bei einer eigenen kam nicht einmal der Knopf.
    final passt = switch (_ort) {
      final o? => o.maxScrollExtent - o.minScrollExtent < 1,
      null => false,
    };
    // DIE EIGENE IMMER, auch ohne "Neuen Nachrichten folgen": der Schalter gilt
    // dem, was andere schreiben (Funktionstest vom 25.12.2026, B-015).
    if (passt || eigene || widget.mitlaufen && _abstand <= _nahAmEnde) {
      if (alteReihe.isNotEmpty) _gleitet = letzte;
      final weitWeg = _abstand > (_ort?.viewportDimension ?? 0);
      ankerWarUnten || weitWeg ? _ankereUnten() : _geheAnsEnde();
    } else if (ankerWarUnten) {
      // Der Anker ist nicht mehr der letzte und verliert den Rand unter sich.
      // Ohne den Ausgleich ruckte alles um diese paar Punkte nach unten.
      _stelleAuf((_ort?.pixels ?? 0) - _rand);
    }
    _zaehle();
  }

  /// Was an die Stelle von [weg] tritt, wenn es die Nachricht nicht mehr gibt:
  /// die naechste neuere, sonst die naechste aeltere.
  String? _ersatzFuer(String? weg, List<String> alteReihe) {
    final i = weg == null ? -1 : alteReihe.indexOf(weg);
    if (i < 0) return _reihe.lastOrNull;
    for (var k = i + 1; k < alteReihe.length; k++) {
      if (_stellen.containsKey(alteReihe[k])) return alteReihe[k];
    }
    for (var k = i - 1; k >= 0; k--) {
      if (_stellen.containsKey(alteReihe[k])) return alteReihe[k];
    }
    return _reihe.lastOrNull;
  }

  /// Stellt die Ansicht auf [pixels]. Darf waehrend des Baus laufen, anders als
  /// `jumpTo`: [ScrollPosition.correctPixels] meldet nichts. Darum muss das
  /// Neulegen hier von Hand angestossen werden — bleibt der Anker derselbe,
  /// aendert sich sonst nichts, und die Ansicht bliebe, wo sie war.
  void _stelleAuf(double pixels) {
    _ort?.correctPixels(pixels);
    _mitte.currentContext?.findRenderObject()?.markNeedsLayout();
  }

  /// Setzt den Anker auf die neueste und die Ansicht ans Ende.
  void _ankereUnten() {
    if (_abstand > 3 * (_ort?.viewportDimension ?? 0)) _frisch++;
    _anker = _reihe.lastOrNull;
    _stelleAuf(0);
    _legeAnsEnde(true);
  }

  /// Stellt die Ansicht ans Ende und laesst den Anker, wo er ist.
  ///
  /// ERST AUF DAS BISHERIGE ENDE: kommt weit unter dem Bild etwas dazu, legt
  /// Flutter dort nicht neu und kennt das neue Ende noch gar nicht. Die eigene
  /// Nachricht blieb dann unsichtbar.
  void _geheAnsEnde() {
    _stelleAuf(_ort?.minScrollExtent ?? 0);
    _legeAnsEnde(true);
  }

  /// Setzt [_ansEnde] fuer das naechste Legen, und nur dafuer.
  void _legeAnsEnde(bool? wert) {
    _ansEnde = wert;
    if (wert == true) _gesehenBis = _reihe.lastOrNull;
    WidgetsBinding.instance.addPostFrameCallback((_) => _ansEnde = null);
  }

  void _nachDemBau(VoidCallback tun) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _ort != null) {
        tun();
      } else {
        _richtetAus = false;
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  // ═══════════════════════════════════════════════════════════ Springen

  /// Nimmt einen neuen Sprung auf. true: es gab einen.
  bool _nimmSprung() {
    final s = widget.sprung;
    if (s == null || s.nr == _sprungNr) return false;
    _sprungNr = s.nr;
    widget.sprungGenommen?.call(s.nr);
    final i = widget.eintraege.indexWhere((e) => e.nachrichtId == s.nachrichtId);
    if (i < 0) return false;
    _anker = _reihe[i];
    _richtetAus = true;
    _stelleAuf(0);
    // Nicht am Ende halten: dafuer muessten alle Zeilen bis dorthin gebaut
    // werden, nur um sie gleich wieder wegzuwerfen.
    _legeAnsEnde(false);
    final zumNeuen = widget.zumNeuen;
    if (zumNeuen) {
      _gesehenBis = i > 0 ? _reihe[i - 1] : null;
    } else {
      _leuchtet = _anker;
      _leuchtZeit?.cancel();
      _leuchtZeit = Timer(const Duration(milliseconds: 1700), () {
        if (mounted) setState(() => _leuchtet = null);
      });
    }
    // Erst in die Mitte. Gemessen werden kann nur, was gelegt ist, deshalb
    // alles Weitere je ein Bild spaeter.
    _nachDemBau(() {
      final o = _ort!;
      final hoehe = zumNeuen ? _gebaut[_anker]?.context.size?.height : null;
      final hoch = hoehe == null
          ? o.viewportDimension * 0.45
          : o.viewportDimension - widget.rand.top - hoehe;
      _lauf.jumpTo(math.max(-hoch, o.minScrollExtent));
      _nachDemBau(_schliesseLuecke);
    });
    return true;
  }

  /// Wie hoch alles vom Anker aufwaerts ist.
  double get _oben =>
      (_mitte.currentContext?.findRenderObject() as RenderSliver?)
          ?.geometry
          ?.scrollExtent ??
      double.infinity;

  /// Nahe am Anfang des Verlaufs: steht ueber der aeltesten Nachricht nichts
  /// mehr, rueckt alles nach oben, bis sie anliegt.
  void _schliesseLuecke() {
    final o = _ort!;
    _richtetAus = _oben < o.viewportDimension;
    if (!_richtetAus) return _pruefe();
    final ziel = math.min(o.pixels, _oben - o.viewportDimension);
    _lauf.jumpTo(math.max(ziel, o.minScrollExtent));
    _nachDemBau(_ankereAmRand);
  }

  /// Legt den Anker auf die Nachricht am unteren Rand der Ansicht, ohne dass
  /// sich etwas bewegt.
  ///
  /// WOZU: oberhalb des Ankers muss mindestens eine Bildschirmhoehe liegen.
  /// Sonst liesse sich die Liste ueber die aelteste Nachricht hinaus ins Leere
  /// schieben — nach einem Sprung zur dritten Nachricht waere genau das so.
  /// Nur dann, denn die Zeilen dazwischen werden dabei neu gebaut.
  void _ankereAmRand() {
    final o = _ort!;
    final flaeche = o.context.notificationContext?.findRenderObject();
    if (flaeche is! RenderBox || !flaeche.hasSize) {
      _richtetAus = false;
      return;
    }
    final rand = flaeche.localToGlobal(Offset(0, flaeche.size.height)).dy;
    String? gewaehlt;
    var darunter = double.infinity;
    for (final MapEntry(key: s, value: z) in _gebaut.entries) {
      final box = z.context.findRenderObject();
      if (!_stellen.containsKey(s) || box is! RenderBox || !box.attached || !box.hasSize) {
        continue;
      }
      final d = box.localToGlobal(Offset(0, box.size.height)).dy - rand;
      if (d >= -0.5 && d < darunter) {
        darunter = d;
        gewaehlt = s;
      }
    }
    setState(() {
      if (gewaehlt == null || gewaehlt == _reihe.lastOrNull) {
        _anker = _reihe.lastOrNull;
        _stelleAuf(gewaehlt == null ? 0 : math.max(0, darunter + _rand));
      } else {
        _anker = gewaehlt;
        _stelleAuf(darunter);
      }
    });
    _nachDemBau(() {
      _richtetAus = false;
      _pruefe();
    });
  }

  // ═══════════════════════════════════════════════════════ Nach unten

  void _zaehle() {
    if (_abstand < 40) _gesehenBis = _reihe.lastOrNull;
    final ab = _stellen[_gesehenBis] ?? _reihe.length;
    var neue = 0;
    for (var i = ab + 1; i < widget.eintraege.length; i++) {
      if (widget.eintraege[i].fremd) neue++;
    }
    _neue = neue;
    _zeigeKnopf = _abstand > 260 || (neue > 0 && _abstand > 40);
  }

  /// Nach jedem Scrollen und jeder Aenderung der Masse: Knopf, Zaehler und
  /// ob aeltere Nachrichten gebraucht werden.
  void _pruefe() {
    // Der Bildlauf meldet sich auch mitten im Legen; dann ein Bild spaeter.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      _nachDemBau(_pruefe);
      return;
    }
    final o = _ort;
    if (!mounted || o == null) return;
    // DIE TASTATUR GEHT ZU, DAS FENSTER WIRD GROESSER, etwas wird geloescht:
    // dann kann ueber dem Anker weniger stehen, als aufs Bild passt. Darueber
    // klaffte eine Luecke, und darunter stand Neues, das keiner sah.
    if (!_richtetAus &&
        o.minScrollExtent < 0 &&
        _oben < o.viewportDimension - 1 &&
        !o.isScrollingNotifier.value) {
      return _schliesseLuecke();
    }
    final vorher = (_zeigeKnopf, _neue);
    _zaehle();
    if (vorher != (_zeigeKnopf, _neue)) setState(() {});
    // Rechtzeitig, damit man beim Hochscrollen nicht anstoesst.
    if (widget.hatAeltere && o.maxScrollExtent - o.pixels < 900) {
      widget.holeAeltere?.call();
    }
  }

  void _nachUnten() {
    final o = _ort;
    if (o == null) return;
    if (Bewegung.aus(context) || _abstand > 3 * o.viewportDimension) {
      setState(_ankereUnten);
      _nachDemBau(_pruefe);
      return;
    }
    unawaited(o
        .animateTo(o.minScrollExtent,
            duration: const Duration(milliseconds: 260), curve: Curves.easeOut)
        .then((_) {
      // Die Laenge unterhalb war geschaetzt, oder unterwegs kam etwas dazu.
      // Nicht, wenn inzwischen ein Finger auf der Liste liegt.
      if (!mounted || (_ort?.isScrollingNotifier.value ?? true)) return;
      _geheAnsEnde();
      _nachDemBau(_pruefe);
    }));
  }

  // ═══════════════════════════════════════════════════════════════ Bau

  Widget _zeile(BuildContext context, int i) {
    final s = _reihe[i];
    return _Zeile(
      key: ValueKey<String>(s),
      liste: this,
      schluessel: s,
      leuchtet: _leuchtet == s,
      farbe: widget.leuchtfarbe,
      vonRechts: !widget.eintraege[i].fremd,
      kind: widget.eintraege[i].baue(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    const kopfSchluessel = ValueKey<String>('~kopf');
    final n = _reihe.length;
    final a = _stellen[_anker] ?? n - 1;
    final unterhalb = n - 1 - a;
    return Stack(fit: StackFit.expand, children: [
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (m) {
          if (m.depth == 0) _pruefe();
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.depth == 0) _pruefe();
            return false;
          },
          child: CustomScrollView(
            key: const ValueKey('verlaufsliste'),
            controller: _lauf,
            physics: _HaeltDasEnde(this),
            reverse: true,
            center: _mitte,
            semanticChildCount: n + 1,
            slivers: [
              SliverPadding(
                padding: widget.rand.copyWith(top: 0, bottom: unterhalb > 0 ? _rand : 0),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (c, i) => _zeile(c, a + 1 + i),
                    childCount: unterhalb,
                    findChildIndexCallback: (k) {
                      final s = _stellen[(k as ValueKey<String>).value];
                      return s == null || s <= a ? null : s - a - 1;
                    },
                    semanticIndexCallback: (_, i) => unterhalb - 1 - i,
                  ),
                ),
              ),
              SliverPadding(
                key: _mitte,
                padding: widget.rand.copyWith(bottom: unterhalb > 0 ? 0 : _rand),
                sliver: SliverList(
                  key: ValueKey<int>(_frisch),
                  delegate: SliverChildBuilderDelegate(
                    (c, i) => i > a
                        ? KeyedSubtree(key: kopfSchluessel, child: widget.kopf)
                        : _zeile(c, a - i),
                    childCount: a + 2,
                    findChildIndexCallback: (k) {
                      if (k == kopfSchluessel) return a + 1;
                      final s = _stellen[(k as ValueKey<String>).value];
                      return s == null || s > a ? null : a - s;
                    },
                    semanticIndexCallback: (_, i) => unterhalb + i,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (_zeigeKnopf)
        Positioned(
            right: widget.knopfRand.right,
            bottom: widget.knopfRand.bottom,
            child: widget.knopf(_neue, _nachUnten)),
    ]);
  }
}

/// Haelt die Ansicht am Ende, wenn sich dort etwas aendert: eine neue
/// Nachricht, ein Bild, das erst jetzt seine Hoehe kennt.
///
/// HIER UND NICHT PER SPRUNG NACH DEM BILD: das wird noch waehrend des Legens
/// gefragt, also gibt es kein Bild, in dem die Liste falsch steht.
class _HaeltDasEnde extends ScrollPhysics {
  const _HaeltDasEnde(this.liste, {super.parent});

  final _VerlaufslisteState liste;

  @override
  _HaeltDasEnde applyTo(ScrollPhysics? ancestor) =>
      _HaeltDasEnde(liste, parent: buildParent(ancestor));

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    // [oldPosition] ist der Stand beim LETZTEN Legen. Hat inzwischen jemand
    // gescrollt (ein Dreh am Mausrad ist sofort vorbei und kein "isScrolling"),
    // steht die Ansicht nicht mehr am Ende — ohne diesen Vergleich schnappte
    // sie dorthin zurueck. Ein Legen kann mehrere Anlaeufe brauchen; was wir
    // selbst im vorigen gestellt haben, zaehlt nicht als Scrollen.
    final unbewegt = newPosition.pixels == oldPosition.pixels ||
        newPosition.pixels == liste._gehalten;
    final amEnde = liste._ansEnde ??
        (liste.widget.mitlaufen &&
            !isScrolling &&
            unbewegt &&
            oldPosition.pixels <= oldPosition.minScrollExtent + 1);
    if (amEnde) return liste._gehalten = newPosition.minScrollExtent;
    return super.adjustPositionForNewDimensions(
        oldPosition: oldPosition,
        newPosition: newPosition,
        isScrolling: isScrolling,
        velocity: velocity);
  }
}

/// Eine gebaute Zeile: meldet sich zum Messen an, gleitet beim ersten Mal
/// herein, wenn sie neu ist, und leuchtet nach einem Sprung kurz auf.
class _Zeile extends StatefulWidget {
  const _Zeile({
    super.key,
    required this.liste,
    required this.schluessel,
    required this.leuchtet,
    required this.farbe,
    required this.vonRechts,
    required this.kind,
  });

  final _VerlaufslisteState liste;
  final String schluessel;
  final bool leuchtet;
  final Color farbe;
  final bool vonRechts;
  final Widget kind;

  @override
  State<_Zeile> createState() => _ZeileState();
}

class _ZeileState extends State<_Zeile> {
  /// Einmal entschieden und dann fest: kaeme die Huelle spaeter weg, baute
  /// Flutter die Blase neu, und ein aufgedeckter Spoiler ginge wieder zu.
  late final bool _gleitet;

  @override
  void initState() {
    super.initState();
    widget.liste._gebaut[widget.schluessel] = this;
    _gleitet = widget.liste._gleitet == widget.schluessel;
    if (_gleitet) widget.liste._gleitet = null;
  }

  @override
  void dispose() {
    if (identical(widget.liste._gebaut[widget.schluessel], this)) {
      widget.liste._gebaut.remove(widget.schluessel);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final zeile = AnimatedContainer(
      duration: Bewegung.aus(context) ? Duration.zero : const Duration(milliseconds: 350),
      decoration: BoxDecoration(
          color: widget.leuchtet ? widget.farbe : widget.farbe.withAlpha(0),
          borderRadius: BorderRadius.circular(8)),
      // AUCH UEBER DIE BLASE: nur dahinter gemalt, leuchtete der leere Platz
      // daneben, und die gesuchte Nachricht blieb grau.
      foregroundDecoration: BoxDecoration(
          color: widget.farbe.withAlpha(widget.leuchtet ? 90 : 0),
          borderRadius: BorderRadius.circular(8)),
      child: widget.kind,
    );
    return _gleitet ? Hereingleiten(vonRechts: widget.vonRechts, child: zeile) : zeile;
  }
}
