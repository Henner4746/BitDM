// restzeit.dart — die kleine Uhr an einer Nachricht, die verschwindet.
//
// BIS 22.12.2026 SAH MAN EINER BLASE NICHTS AN. Im Kopf stand die Einstellung
// des Chats, aber ob DIESE Nachricht verschwindet und wann, wusste niemand,
// und der Empfaenger erfuhr es gar nicht (Testlauf t05, Fund 6).
//
// Teil von home.dart (part).
part of '../home.dart';

/// Der Rest bis [verfaellt] in EINER Einheit: ab zwei Tagen in Tagen, ab einer
/// Stunde in Stunden, sonst in Minuten. [bis]: wann sich der Text aendert,
/// null in der letzten Minute.
///
/// Minuten werden AUFGERUNDET: gleich nach dem Senden stuende sonst "59 Min."
/// an einer Nachricht mit einer Stunde.
({String art, int n, Duration? bis}) restzeit(Duration rest) {
  final minuten = (rest.inSeconds / 60).ceil();
  if (minuten <= 1) return (art: 'gleich', n: 0, bis: null);
  final (art, n, einheit) = switch (minuten) {
    >= 2 * 24 * 60 => ('tage', minuten ~/ (24 * 60), 24 * 60),
    >= 60 => ('stunden', minuten ~/ 60, 60),
    _ => ('minuten', minuten, 1),
  };
  return (art: art, n: n, bis: rest - Duration(minutes: n * einheit - 1));
}

/// Uhr und Restzeit neben der Uhrzeit einer Blase. Zaehlt selbst weiter, ohne
/// die Unterhaltung neu zu bauen.
class Restzeituhr extends StatefulWidget {
  const Restzeituhr(this.m, {super.key, required this.text, required this.stil});

  final Message m;

  /// Die uebersetzten Texte, von der Seite.
  final String Function(String schluessel) text;
  final TextStyle stil;

  @override
  State<Restzeituhr> createState() => _RestzeituhrState();
}

class _RestzeituhrState extends State<Restzeituhr> {
  Timer? _weiter;

  @override
  void dispose() {
    _weiter?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _weiter?.cancel();
    final m = widget.m;
    final verfaellt = m.verfaelltAm;
    if (verfaellt == null) return const SizedBox.shrink();
    // SOLANGE SIE NICHT DRAUSSEN IST, LAEUFT NICHTS (Message.wartetAufVersand):
    // dann steht die ganze Frist da.
    final wartet = m.wartetAufVersand;
    final s = m.fristSekunden ?? 0;
    final rest = !wartet
        ? verfaellt.difference(DateTime.now().toUtc())
        : (s > 0 ? Duration(seconds: s) : verfaellt.difference(m.timestamp));
    final (:art, :n, :bis) = restzeit(rest);
    if (!wartet && bis != null) {
      _weiter = Timer(bis + const Duration(seconds: 1), () {
        if (mounted) setState(() {});
      });
    }
    final t = widget.text;
    final kurz = t('n_zeit.$art').replaceFirst('{n}', '$n');
    final gesprochen = switch (art) {
      'gleich' => t('n_zeit.gleichAnsage'),
      // "in 3 Tagen", aber "3 Tage nach dem Senden".
      'tage' when !wartet => t('n_zeit.tageAnsage').replaceFirst('{n}', '$n'),
      _ => kurz,
    };
    return Semantics(
      label: t(wartet ? 'n_zeit.wartetAnsage' : 'n_zeit.restAnsage')
          .replaceFirst('{t}', gesprochen),
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        CustomPaint(
            size: Size.square(widget.stil.fontSize!),
            painter: _Stoppuhr(widget.stil.color!)),
        const SizedBox(width: 3),
        Text(kurz, style: widget.stil),
      ]),
    );
  }
}

/// Eine Stoppuhr, gezeichnet: ◷ heisst an einer Blase schon "wird gesendet".
class _Stoppuhr extends CustomPainter {
  const _Stoppuhr(this.farbe);
  final Color farbe;

  @override
  void paint(Canvas canvas, Size g) {
    final stift = Paint()
      ..color = farbe
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = g.width / 9;
    final mitte = Offset(g.width / 2, g.height * 0.57);
    final r = g.width * 0.37;
    canvas
      ..drawCircle(mitte, r, stift)
      ..drawLine(Offset(mitte.dx - r * 0.4, stift.strokeWidth / 2),
          Offset(mitte.dx + r * 0.4, stift.strokeWidth / 2), stift)
      ..drawLine(mitte, mitte.translate(0, -r * 0.6), stift);
  }

  @override
  bool shouldRepaint(_Stoppuhr alt) => alt.farbe != farbe;
}
