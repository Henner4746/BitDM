// spitznamen.dart — Namen fuer Kontakte, die nur man selbst sieht.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
//
// WARUM ES SIE GIBT: Zehn Erstnutzer-Tests im Dezember 2026, und sechs davon
// scheiterten an "UBLF…5DR5" statt "Enkel Max" — mit Screenreader klangen
// alle Kontakte gleich. Der Name bleibt auf diesem Geraet (core/spitzname.dart).
//
// DIE KURZ-ID BLEIBT SICHTBAR, als zweite Zeile unter dem Namen. Sie ist der
// Schluessel; der Name ist nur ein Merkzettel daneben. Wer zwei Geraete
// vergleicht oder eine Adresse prueft, braucht sie weiter, und ein Name, den
// man sich vertippt hat, darf niemanden verstecken.
part of '../home.dart';

extension _Spitznamen on _HomeState {
  /// Die Kurz-ID in derselben Schreibweise wie ueberall sonst.
  String kurzId(String adresse) => shortId(adresseFormatiert(adresse));

  /// Wie ein Gegenueber oben in einer Zeile heisst: der Spitzname, sonst die
  /// Kurz-ID. Auch die Vorlesefunktion liest dann den Namen.
  String kontaktTitel(String adresse) =>
      st.spitznameVon(adresse) ?? kurzId(adresse);

  /// Fuer Stellen mit nur einer Zeile: "Name · Kurz-ID", ohne Namen nur die
  /// Kurz-ID.
  String kontaktEinzeilig(String adresse) {
    final name = st.spitznameVon(adresse);
    return name == null ? kurzId(adresse) : '$name · ${kurzId(adresse)}';
  }

  /// Die zweite Zeile unter einem Spitznamen: die Kurz-ID. Ohne Spitznamen
  /// nichts — dann steht die Kurz-ID ja schon oben.
  List<Widget> kurzIdUnterName(String adresse, {double size = 10.5}) {
    if (st.spitznameVon(adresse) == null) return const [];
    return [
      const SizedBox(height: 2),
      Text(kurzId(adresse),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: doto(size: size, weight: FontWeight.w600, color: p.dim, spacing: 0.8)),
    ];
  }

  /// Dasselbe als Untertitel einer Auswahlzeile ([CheckboxListTile]).
  Widget? kurzIdUntertitel(String adresse) => st.spitznameVon(adresse) == null
      ? null
      : Text(kurzId(adresse), style: mono(size: 10.5, color: p.dim));

  /// Wer in einer Gruppe geschrieben hat, ueber der Blase: der Name, und die
  /// Kurz-ID gedaempft dahinter.
  Widget absenderZeile(String adresse) {
    final name = st.spitznameVon(adresse);
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: name ?? kurzId(adresse)),
        if (name != null)
          TextSpan(
              text: '  ${kurzId(adresse)}',
              style: mono(size: 9, weight: FontWeight.w500, color: p.dim)),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: mono(size: 9.5, weight: FontWeight.w600, color: p.accLight),
    );
  }

  /// "Name fuer dich" im Blatt eines Kontakts: der Name (oder dass es keinen
  /// gibt), ein Knopf zum Setzen oder Aendern, und was mit ihm geschieht.
  Widget spitznamenBereich(String adresse) {
    final name = st.spitznameVon(adresse);
    return Column(
      key: const ValueKey('spitzname-bereich'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label6(t('spitznamen.titel')),
        Row(children: [
          Expanded(
            child: Text(name ?? t('spitznamen.keiner'),
                key: const ValueKey('spitzname-anzeige'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: name == null
                    ? mono(size: 12.5, color: p.dim)
                    : doto(size: 15, weight: FontWeight.w600, color: p.ink, spacing: 0.6)),
          ),
          const SizedBox(width: 10),
          smallBtn(name == null ? t('spitznamen.geben') : t('spitznamen.aendern'),
              () => _spitznamenDialog(adresse)),
        ]),
        const SizedBox(height: 6),
        Text(spitznamenHinweis(adresse),
            style: mono(size: 10.5, color: p.dim, height: 1.45)),
      ],
    );
  }

  /// Name setzen, aendern oder loeschen.
  Future<void> _spitznamenDialog(String adresse) async {
    final alt = st.spitznameVon(adresse);
    final feld = TextEditingController(text: alt ?? '');
    // null heisst abgebrochen, '' heisst loeschen.
    final neu = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text(t('spitznamen.titel'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: SizedBox(
          width: 320,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              key: const ValueKey('spitzname-feld'),
              controller: feld,
              autofocus: true,
              maxLength: Spitzname.maxLaenge,
              // DIE TASTATUR LERNT IHN NICHT. Sonst schluege sie den Namen
              // spaeter in anderen Apps vor — und er haette das Geraet doch
              // verlassen, nur eben ins Woerterbuch der Tastatur.
              enableIMEPersonalizedLearning: false,
              textCapitalization: TextCapitalization.words,
              onSubmitted: (v) => Navigator.of(ctx).pop(v),
              style: mono(size: 13, color: p.ink),
              decoration: InputDecoration(
                  hintText: t('spitznamen.feld'),
                  counterText: '',
                  hintStyle: mono(size: 13, color: p.dim)),
            ),
            const SizedBox(height: 8),
            Text(spitznamenHinweis(adresse),
                style: mono(size: 11, color: p.dim, height: 1.45)),
          ]),
        ),
        actions: [
          if (alt != null)
            TextButton(
              key: const ValueKey('spitzname-loeschen'),
              onPressed: () => Navigator.of(ctx).pop(''),
              child: Text(t('spitznamen.loeschen'),
                  style: mono(size: 12.5, color: p.muted)),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(t('cancel'), style: mono(size: 12.5, color: p.muted)),
          ),
          TextButton(
            key: const ValueKey('spitzname-speichern'),
            onPressed: () => Navigator.of(ctx).pop(feld.text),
            child: Text(t('actSave'),
                style: mono(size: 12.5, weight: FontWeight.w500, color: p.accLight)),
          ),
        ],
      ),
    );
    _entsorgeNachDemSchliessen([feld]);
    if (neu == null || !mounted) return;
    try {
      await st.setzeSpitzname(adresse, neu.trim().isEmpty ? null : neu);
    } on MessengerException {
      // Den Kontakt gibt es inzwischen nicht mehr — dann gibt es auch nichts
      // mehr zu benennen, und das Blatt schliesst sich ohnehin.
    }
  }
}
