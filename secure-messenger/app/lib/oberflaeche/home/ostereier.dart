// ostereier.dart — drei kleine Antworten in der Suche und ein Spiel mit der Versionszeile.
//
// Teil von home.dart (part).
//
// NUR WER SUCHT, FINDET ETWAS: nichts geht von selbst los, nichts wird gemerkt, und nichts davon
// steht bei Sperre, Panik-Wort, Loeschen oder Schluesseln. Ein Spruch kommt nur, wo sonst "nichts
// gefunden" stuende, und nie vor der Hilfe in einer Notlage ([_Beistand._stattTreffer]).
part of '../home.dart';

const _eier = <(Set<String>, String, String)>[
  ({'suppe', 'soup'}, 'Steht auf dem Tisch. Mara wartet schon.', 'It’s on the table. Mara is waiting.'),
  ({'42'}, 'Die Antwort. Aber wie war noch mal die Frage?', 'The answer. But what was the question again?'),
  ({'katze', 'miau', 'meow'}, 'Miau. Verschlüsselt: Zvnh.', 'Meow. Encrypted: Zrbj.'),
];

extension _Ostereier on _HomeState {
  /// Was statt "nichts gefunden" dasteht, oder null.
  String? _ei(String frage) {
    final wort = frage.trim().toLowerCase();
    for (final (worte, de, en) in _eier) {
      if (worte.contains(wort)) return lang == 'de' ? de : en;
    }
    return null;
  }
}

/// Die Versionszeile. FUENFMAL GETIPPT, zerfaellt sie zu Buchstabensalat und entschluesselt sich
/// wieder, wie eine neue Nachricht. Mit "Bewegung verringern" bleibt sie stehen.
class _VersionsZeile extends StatefulWidget {
  const _VersionsZeile(this.text, this.stil);
  final String text;
  final TextStyle stil;

  @override
  State<_VersionsZeile> createState() => _VersionsZeileState();
}

class _VersionsZeileState extends State<_VersionsZeile> {
  int _getippt = 0;
  DateTime? _zuletzt, _seit;

  void _tipp() {
    final jetzt = DateTime.now();
    final flott = _zuletzt != null && jetzt.difference(_zuletzt!) < const Duration(seconds: 1);
    _getippt = flott ? _getippt + 1 : 1;
    _zuletzt = jetzt;
    if (_getippt < 5 || Bewegung.aus(context)) return;
    _getippt = 0;
    setState(() => _seit = jetzt);
  }

  @override
  Widget build(BuildContext context) {
    final text = Text(widget.text, style: widget.stil);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _tipp,
      child: _seit == null
          ? text
          : EntschluesselnderText(
              key: ValueKey(_seit),
              text: widget.text,
              stil: widget.stil,
              seit: _seit!,
              chiffre: '',
              fertig: text,
              inGroesse: true),
    );
  }
}
