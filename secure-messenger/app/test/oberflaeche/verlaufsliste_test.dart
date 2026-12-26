// verlaufsliste_test.dart — die umgedrehte Liste mit Anker fuer sich allein:
// unten oeffnen, unten bleiben, den Lesenden in Ruhe lassen, springen.
//
// DIE HOEHEN SIND ABSICHTLICH VERSCHIEDEN und aendern sich zum Teil spaeter:
// genau daran scheiterte die alte Liste (Bilder, deren Hoehe erst nach dem
// Oeffnen feststeht).

import 'package:bitdm/oberflaeche/verlaufsliste.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Zeile {
  _Zeile(this.id, {this.hoehe = 60, this.fremd = true});
  final String id;
  double hoehe;
  final bool fremd;
}

/// Zaehlt mit, wie oft eine Zeile NEU entstand — ein aufgedeckter Spoiler
/// ueberlebt nur, wenn das nicht passiert.
class _Inhalt extends StatefulWidget {
  const _Inhalt(this.z);
  final _Zeile z;
  static final Map<String, int> entstanden = {};
  @override
  State<_Inhalt> createState() => _InhaltState();
}

class _InhaltState extends State<_Inhalt> {
  @override
  void initState() {
    super.initState();
    _Inhalt.entstanden.update(widget.z.id, (n) => n + 1, ifAbsent: () => 1);
  }

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: widget.z.hoehe, child: Text(widget.z.id));
}

class _Buehne extends StatefulWidget {
  const _Buehne(this.zeilen, {this.mitlaufen = true});
  final List<_Zeile> zeilen;
  final bool mitlaufen;
  @override
  State<_Buehne> createState() => _BuehneState();
}

class _BuehneState extends State<_Buehne> {
  double hoehe = 600;
  bool eigene = false;
  bool hatAeltere = false;
  int geholt = 0;
  ({String nachrichtId, int nr})? sprung;
  int genommen = 0;

  void aendere(VoidCallback f) => setState(f);

  @override
  Widget build(BuildContext context) => MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              height: hoehe,
              child: Verlaufsliste(
                eintraege: [
                  for (final z in widget.zeilen)
                    Verlaufseintrag(
                        schluessel: z.id,
                        nachrichtId: z.id,
                        fremd: z.fremd,
                        baue: (_) => _Inhalt(z)),
                ],
                kopf: const SizedBox(height: 40, child: Text('KOPF')),
                knopf: (neue, nachUnten) => TextButton(
                    key: const ValueKey('runter'),
                    onPressed: nachUnten,
                    child: Text('runter $neue')),
                leuchtfarbe: const Color(0xFFFF0000),
                mitlaufen: widget.mitlaufen,
                eigene: eigene,
                eigeneGezeigt: () => eigene = false,
                hatAeltere: hatAeltere,
                holeAeltere: () => geholt++,
                sprung: sprung,
                sprungGenommen: (_) {
                  genommen++;
                  sprung = null;
                },
              ),
            ),
          ),
        ),
      );
}

/// [n] Zeilen mit Hoehen zwischen 40 und 120.
List<_Zeile> _zeilen(int n) => [
      for (var i = 0; i < n; i++)
        _Zeile('m$i', hoehe: 40 + (i * 37) % 81, fremd: i.isEven),
    ];

void main() {
  setUp(_Inhalt.entstanden.clear);

  _BuehneState b(WidgetTester tester) => tester.state(find.byType(_Buehne));
  ScrollPosition ort(WidgetTester tester) => tester
      .widget<CustomScrollView>(find.byKey(const ValueKey('verlaufsliste')))
      .controller!
      .position;
  Rect rahmen(WidgetTester tester, String id) =>
      tester.getRect(find.ancestor(of: find.text(id), matching: find.byType(_Inhalt)));

  /// Der untere Rand der neuesten Zeile, wenn die Liste ganz unten steht.
  double ende(WidgetTester tester) => b(tester).hoehe - 17;

  /// Welche der ersten [n] Zeilen gerade gebaut sind.
  List<String> gebaut(int n) =>
      [for (var i = 0; i < n; i++) if (find.text('m$i').evaluate().isNotEmpty) 'm$i'];

  testWidgets('GEHT UNTEN AUF, AUCH WENN DIE LETZTEN ERST SPAETER WACHSEN',
      (tester) async {
    final z = _zeilen(60);
    await tester.pumpWidget(_Buehne(z));
    // Schon im ersten Bild, ohne Sprung danach.
    expect(rahmen(tester, 'm59').bottom, ende(tester));
    expect(find.text('m0'), findsNothing, reason: 'es wird alles auf einmal gebaut');

    // Drei Bilder bekommen jetzt erst ihre Hoehe.
    b(tester).aendere(() {
      z[59].hoehe = 300;
      z[57].hoehe = 260;
      z[52].hoehe = 220;
    });
    await tester.pump();
    expect(rahmen(tester, 'm59').bottom, ende(tester),
        reason: 'die neueste Nachricht rutschte unter den Rand');
  });

  testWidgets('DIE TASTATUR SCHIEBT DIE LISTE MIT HOCH', (tester) async {
    await tester.pumpWidget(_Buehne(_zeilen(60)));
    b(tester).aendere(() => b(tester).hoehe = 300);
    await tester.pump();
    expect(rahmen(tester, 'm59').bottom, 283);
    b(tester).aendere(() => b(tester).hoehe = 600);
    await tester.pump();
    expect(rahmen(tester, 'm59').bottom, 583);

    // Hochgescrollt: was ueber dem Schreibfeld stand, steht dort weiter.
    ort(tester).jumpTo(1000);
    await tester.pump();
    final stelle = gebaut(60).lastWhere((s) => rahmen(tester, s).bottom <= 600);
    final vorher = b(tester).hoehe - rahmen(tester, stelle).bottom;
    b(tester).aendere(() => b(tester).hoehe = 300);
    await tester.pump();
    expect(b(tester).hoehe - rahmen(tester, stelle).bottom, closeTo(vorher, 0.01));
  });

  testWidgets('AM ENDE FOLGT SIE EINER NEUEN, UND NICHTS WIRD NEU GEBAUT',
      (tester) async {
    final z = _zeilen(60);
    await tester.pumpWidget(_Buehne(z));
    for (var i = 60; i < 64; i++) {
      b(tester).aendere(() => z.add(_Zeile('m$i')));
      await tester.pump();
      expect(ort(tester).pixels, ort(tester).minScrollExtent);
      await tester.pump(const Duration(milliseconds: 400));
      expect(rahmen(tester, 'm$i').bottom, ende(tester));
    }
    expect(_Inhalt.entstanden['m59'], 1,
        reason: 'die Blase entstand neu — ein aufgedeckter Spoiler ginge zu');
    expect(_Inhalt.entstanden['m62'], 1);
    expect(find.byKey(const ValueKey('runter')), findsNothing);
  });

  testWidgets('WER HOCHGESCROLLT HAT, WIRD NICHT GESTOERT — DER KNOPF ZAEHLT',
      (tester) async {
    final z = _zeilen(60);
    await tester.pumpWidget(_Buehne(z));
    ort(tester).jumpTo(900);
    await tester.pump();
    final stelle = gebaut(60)[5];
    final vorher = rahmen(tester, stelle);

    for (var i = 60; i < 65; i++) {
      b(tester).aendere(() => z.add(_Zeile('m$i', hoehe: 90, fremd: i != 62)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(rahmen(tester, stelle).top, closeTo(vorher.top, 0.01),
          reason: 'die neue Nachricht m$i schob den Text weg');
    }
    await tester.pump();
    // Vier von fuenf sind fremd; eigene (vom anderen Geraet) zaehlen nicht.
    expect(find.text('runter 4'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('runter')));
    await tester.pumpAndSettle();
    expect(rahmen(tester, 'm64').bottom, closeTo(ende(tester), 0.01));
    expect(find.byKey(const ValueKey('runter')), findsNothing);

    // Jetzt steht man am Ende, aber der Anker ist noch der alte. Waechst
    // darunter ein Bild, bleibt das Ende trotzdem das Ende.
    b(tester).aendere(() => z[63].hoehe = 250);
    await tester.pump();
    expect(rahmen(tester, 'm64').bottom, closeTo(ende(tester), 0.01));
    // Und die naechste kommt ohne Knopf.
    b(tester).aendere(() => z.add(_Zeile('m65')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(rahmen(tester, 'm65').bottom, closeTo(ende(tester), 0.01));
    expect(find.byKey(const ValueKey('runter')), findsNothing);
  });

  testWidgets('EIN DREH AM MAUSRAD VOM ENDE WEG WIRD NICHT ZURUECKGEHOLT', (tester) async {
    final z = _zeilen(60);
    await tester.pumpWidget(_Buehne(z));
    final mitte = tester.getCenter(find.byType(Verlaufsliste));
    final maus = TestPointer(1, PointerDeviceKind.mouse)..hover(mitte);
    for (var i = 0; i < 3; i++) {
      await tester.sendEventToBinding(maus.scroll(const Offset(0, -120)));
      await tester.pump();
    }
    expect(ort(tester).pixels, 360);
    // Und wieder ganz hinunter.
    for (var i = 0; i < 4; i++) {
      await tester.sendEventToBinding(maus.scroll(const Offset(0, 120)));
      await tester.pump();
    }
    expect(rahmen(tester, 'm59').bottom, closeTo(ende(tester), 0.01));
  });

  testWidgets('VON WEIT OBEN GEHT DER KNOPF OHNE UMWEG NACH UNTEN', (tester) async {
    final z = _zeilen(400);
    await tester.pumpWidget(_Buehne(z));
    ort(tester).jumpTo(12000);
    await tester.pump();
    await tester.pump();
    expect(find.text('runter 0'), findsOneWidget);
    _Inhalt.entstanden.clear();
    await tester.tap(find.byKey(const ValueKey('runter')));
    await tester.pump();
    await tester.pump();
    expect(rahmen(tester, 'm399').bottom, ende(tester));
    expect(_Inhalt.entstanden.length, lessThan(40),
        reason: 'alles dazwischen wurde gebaut');
  });

  testWidgets('WER SELBST SCHREIBT, SIEHT ES — AUCH VON WEIT OBEN', (tester) async {
    final z = _zeilen(60);
    await tester.pumpWidget(_Buehne(z));
    ort(tester).jumpTo(1500);
    await tester.pump();
    // Das Gegenueber antwortet im selben Augenblick: die letzte ist fremd.
    b(tester).aendere(() {
      b(tester).eigene = true;
      z.addAll([_Zeile('meine', fremd: false), _Zeile('antwort')]);
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(rahmen(tester, 'antwort').bottom, ende(tester));
    expect(b(tester).eigene, isFalse, reason: 'sonst folgte sie auch der naechsten fremden');
  });

  testWidgets('OHNE MITLAUFEN BLEIBT SIE STEHEN, AUCH AM ENDE', (tester) async {
    final z = _zeilen(60);
    await tester.pumpWidget(_Buehne(z, mitlaufen: false));
    final vorher = rahmen(tester, 'm59');
    b(tester).aendere(() => z.add(_Zeile('neu', fremd: true)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(rahmen(tester, 'm59'), vorher);

    // ABER NICHT BEI DER EIGENEN: sie lag sonst unter dem Rand, und man wusste
    // nicht, ob sie hinaus ist (Funktionstest vom 25.12.2026, B-015).
    b(tester).aendere(() {
      b(tester).eigene = true;
      z.add(_Zeile('meine', fremd: false));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(rahmen(tester, 'meine').bottom, closeTo(ende(tester), 0.01));
  });

  testWidgets('IN EINEM KURZEN CHAT IST DIE NEUE IMMER ZU SEHEN, AUCH OHNE MITLAUFEN',
      (tester) async {
    final z = _zeilen(3);
    await tester.pumpWidget(_Buehne(z, mitlaufen: false));
    for (final fremd in const [false, true]) {
      b(tester).aendere(() {
        b(tester).eigene = !fremd;
        z.add(_Zeile('neu $fremd', fremd: fremd));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(rahmen(tester, 'neu $fremd').bottom, closeTo(ende(tester), 0.01),
          reason: 'sie steht unter dem Rand, obwohl oben noch Platz ist');
    }
  });

  testWidgets('WIRD MEHR PLATZ, ALS ALTES DA IST, KOMMT DAS NEUE INS BILD', (tester) async {
    final z = [for (var i = 0; i < 8; i++) _Zeile('m$i')];
    await tester.pumpWidget(_Buehne(z));
    // Die Tastatur ist offen, man liest oben, unten kommt etwas dazu.
    b(tester).aendere(() => b(tester).hoehe = 300);
    await tester.pump();
    ort(tester).jumpTo(200);
    await tester.pump();
    b(tester).aendere(() => z.add(_Zeile('neu')));
    await tester.pump();
    b(tester).aendere(() => b(tester).hoehe = 600);
    await tester.pumpAndSettle();
    expect(rahmen(tester, 'neu').bottom, closeTo(ende(tester), 0.01),
        reason: 'oben klafft eine Luecke, und das Neue steht unter dem Rand');
    expect(find.byKey(const ValueKey('runter')), findsNothing);
  });

  testWidgets('DIE EIGENE KOMMT INS BILD, AUCH WENN DARUNTER UNGEBAUTES LIEGT',
      (tester) async {
    final z = _zeilen(60);
    await tester.pumpWidget(_Buehne(z));
    ort(tester).jumpTo(320);
    await tester.pump();
    // Man liest etwas weiter oben, unten kommt Neues dazu, dann schreibt man.
    b(tester).aendere(() => z.addAll([_Zeile('f1'), _Zeile('f2')]));
    await tester.pump();
    b(tester).aendere(() {
      b(tester).eigene = true;
      z.add(_Zeile('meine', fremd: false));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(rahmen(tester, 'meine').bottom, closeTo(ende(tester), 0.01));
  });

  testWidgets('AELTERE KOMMEN DAZU, OHNE DASS SICH ETWAS BEWEGT', (tester) async {
    final z = _zeilen(50);
    await tester.pumpWidget(_Buehne(z));
    b(tester).aendere(() => b(tester).hatAeltere = true);
    await tester.pump();
    expect(b(tester).geholt, 0, reason: 'gleich beim Oeffnen nachgeladen');
    ort(tester).jumpTo(ort(tester).maxScrollExtent - 300);
    await tester.pump();
    expect(b(tester).geholt, greaterThan(0));

    final stelle = gebaut(50)[2];
    final vorher = rahmen(tester, stelle);
    final wieOft = _Inhalt.entstanden[stelle];
    b(tester).aendere(() {
      z.insertAll(0, [for (var i = 0; i < 50; i++) _Zeile('alt$i', hoehe: 77)]);
      b(tester).hatAeltere = false;
    });
    await tester.pump();
    expect(rahmen(tester, stelle), vorher);
    expect(_Inhalt.entstanden[stelle], wieOft);
    // Die Laenge ist geschaetzt, bis der Anfang wirklich gebaut ist.
    for (var i = 0; i < 15; i++) {
      ort(tester).jumpTo(ort(tester).maxScrollExtent);
      await tester.pump();
    }
    expect(find.text('alt0'), findsOneWidget);
    expect(tester.getTopLeft(find.text('KOPF')).dy, closeTo(17, 0.01));
  });

  group('SPRINGEN', () {
    Future<void> springe(WidgetTester tester, String id, int nr) async {
      b(tester).aendere(() => b(tester).sprung = (nachrichtId: id, nr: nr));
      for (var i = 0; i < 6; i++) {
        await tester.pump();
      }
    }

    bool leuchtet(WidgetTester tester, String id) {
      final w = tester.widget<AnimatedContainer>(find
          .ancestor(of: find.text(id), matching: find.byType(AnimatedContainer))
          .first);
      return (w.decoration! as BoxDecoration).color == const Color(0xFFFF0000);
    }

    testWidgets('mitten hinein: sie steht im Bild und leuchtet kurz', (tester) async {
      await tester.pumpWidget(_Buehne(_zeilen(400)));
      _Inhalt.entstanden.clear();
      await springe(tester, 'm123', 1);
      final r = rahmen(tester, 'm123');
      expect(r.top, greaterThan(100));
      expect(r.bottom, lessThan(450));
      expect(leuchtet(tester, 'm123'), isTrue);
      expect(b(tester).genommen, 1);
      expect(_Inhalt.entstanden.length, lessThan(60),
          reason: 'fuer den Sprung wurde der halbe Verlauf gebaut');
      await tester.pump(const Duration(seconds: 2));
      expect(leuchtet(tester, 'm123'), isFalse);
      expect(rahmen(tester, 'm123'), r, reason: 'danach rutschte sie noch');

      // Weiterlesen in beide Richtungen, und mit dem Knopf wieder zurueck.
      ort(tester).jumpTo(ort(tester).pixels - 700);
      await tester.pump();
      expect(find.text('m135'), findsOneWidget);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('runter')));
      await tester.pumpAndSettle();
      expect(rahmen(tester, 'm399').bottom, closeTo(ende(tester), 0.01));
    });

    testWidgets('zur aeltesten: darueber klafft keine Luecke', (tester) async {
      await tester.pumpWidget(_Buehne(_zeilen(200)));
      await springe(tester, 'm1', 1);
      expect(tester.getTopLeft(find.text('KOPF')).dy, closeTo(17, 0.01));
      expect(leuchtet(tester, 'm1'), isTrue);
      // Und man kann nicht ins Leere weiterschieben.
      await tester.pump(const Duration(seconds: 2));
      await tester.drag(find.byKey(const ValueKey('verlaufsliste')), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('KOPF')).dy, closeTo(17, 0.01));
    });

    testWidgets('zur neuesten: einfach das Ende', (tester) async {
      await tester.pumpWidget(_Buehne(_zeilen(60)));
      ort(tester).jumpTo(1500);
      await tester.pump();
      await springe(tester, 'm59', 1);
      expect(rahmen(tester, 'm59').bottom, closeTo(ende(tester), 0.01));
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('in einem kurzen Chat bewegt sich nichts', (tester) async {
      await tester.pumpWidget(_Buehne(_zeilen(4)));
      final vorher = rahmen(tester, 'm1');
      await springe(tester, 'm1', 1);
      expect(rahmen(tester, 'm1'), vorher);
      expect(leuchtet(tester, 'm1'), isTrue);
      await tester.pump(const Duration(seconds: 2));
      await tester.drag(find.byKey(const ValueKey('verlaufsliste')), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(rahmen(tester, 'm1'), vorher);
    });

    testWidgets('zweimal zur selben geht auch', (tester) async {
      await tester.pumpWidget(_Buehne(_zeilen(200)));
      await springe(tester, 'm50', 1);
      ort(tester).jumpTo(ort(tester).minScrollExtent);
      await tester.pump(const Duration(seconds: 2));
      await springe(tester, 'm50', 2);
      expect(leuchtet(tester, 'm50'), isTrue);
      expect(b(tester).genommen, 2);
      await tester.pump(const Duration(seconds: 2));
    });
  });

  testWidgets('ZWEI MIT DERSELBEN KENNUNG BRINGEN DIE LISTE NICHT ZU FALL',
      (tester) async {
    final z = [..._zeilen(20), _Zeile('doppelt'), _Zeile('doppelt')];
    await tester.pumpWidget(_Buehne(z));
    expect(tester.takeException(), isNull);
    expect(find.text('doppelt'), findsNWidgets(2));
  });

  testWidgets('DIE NEUESTE WIRD GELOESCHT, DANN ALLE', (tester) async {
    final z = _zeilen(60);
    await tester.pumpWidget(_Buehne(z));
    b(tester).aendere(z.removeLast);
    await tester.pumpAndSettle();
    expect(rahmen(tester, 'm58').bottom, closeTo(ende(tester), 0.01));
    b(tester).aendere(z.clear);
    await tester.pumpAndSettle();
    expect(find.text('KOPF'), findsOneWidget);
    b(tester).aendere(() => z.add(_Zeile('erste')));
    await tester.pumpAndSettle();
    expect(rahmen(tester, 'erste').bottom, closeTo(ende(tester), 0.01));
    expect(tester.takeException(), isNull);
  });
}
