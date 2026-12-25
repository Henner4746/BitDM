// links_oeffnen.dart — was passiert, wenn man einen Link in einer Nachricht
// antippt.
//
// Teil von home.dart (part). Welche Adressen es gibt und woran sich eine
// getarnte verraet, steht in lib/core/links.dart.
part of '../home.dart';

extension _LinksOeffnen on _HomeState {
  /// Die Adressen in [m] fuer das Menue, jede einmal und hoechstens drei:
  /// mehr machten es laenger als den Bildschirm.
  List<({String text, String anzeige})> _linksIn(Message m) {
    if (m.widerrufen || m.kind != MessageKind.text) return const [];
    // Unter einem Spoiler steht nichts, was das Menue verraten duerfte.
    final adressen = {
      for (final a in Formatierung.zerlege(m.text))
        if (a.link && !a.spoiler) a.text,
    };
    return [
      for (final text in adressen.take(3))
        if (liesLink(text) case final ziel?)
          (text: text, anzeige: ziel.einladung ? t('n_verlauf.linkEinladung') : ziel.seite),
    ];
  }

  /// Ein Tipp auf eine Adresse.
  ///
  /// EINE EINLADUNG geht gleich in "Kontakt hinzufuegen" auf. Dort steht nur
  /// die ID im Feld; hinaus geht erst etwas mit "Anfrage senden".
  ///
  /// ALLES ANDERE FRAGT ERST und zeigt dabei, wohin es wirklich geht. Der
  /// Browser verraet der Seite die IP-Adresse — das soll niemand aus Versehen
  /// ausloesen, und erst recht nicht auf einer getarnten Seite.
  void _linkAngetippt(String link) {
    final ziel = liesLink(link);
    if (ziel == null) return;
    if (ziel.einladung && _einladungen.nimmLink(ziel.geschrieben)) return;
    unawaited(_frageLink(ziel));
  }

  Future<void> _frageLink(Linkziel z) async {
    Widget klein(String s) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(s, style: mono(size: 12, color: p.muted, height: 1.5)),
        );
    Widget warnung(String s) => Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.fromLTRB(11, 8, 11, 8),
          decoration: BoxDecoration(
              color: p.tint,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: p.tintLine)),
          child: Text(s, style: mono(size: 12, color: p.tintInk, height: 1.5)),
        );
    final wahl = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('link-frage'),
        backgroundColor: p.surf,
        scrollable: true,
        title: Text(t('n_verlauf.linkFrage'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              klein(t('n_verlauf.linkFuehrtZu')),
              Text(z.seite,
                  key: const ValueKey('link-seite'),
                  style: mono(size: 15, weight: FontWeight.w700, color: p.ink, height: 1.4)),
              const SizedBox(height: 14),
              if (z.benutzername) warnung(t('n_verlauf.linkName')),
              if (z.fremdeZeichen) warnung(t('n_verlauf.linkZeichen')),
              if (z.offen) warnung(t('n_verlauf.linkOffen')),
              klein(t('n_verlauf.linkGanz')),
              Text(z.geschrieben,
                  key: const ValueKey('link-ganz'),
                  style: mono(size: 12, color: p.ink, height: 1.5)),
            ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('link-kopieren'),
              onPressed: () => Navigator.pop(ctx, 'kopieren'),
              child: Text(t('n_verlauf.linkKopieren'))),
          TextButton(
              key: const ValueKey('link-oeffnen'),
              onPressed: () => Navigator.pop(ctx, 'oeffnen'),
              child: Text(t('n_verlauf.linkBrowser'))),
        ],
      ),
    );
    if (!mounted || wahl == null) return;
    if (wahl == 'kopieren') {
      // Die Schreibweise, die wirklich gilt — nicht die getarnte.
      await Clipboard.setData(ClipboardData(text: z.uri.toString()));
      _hinweis(t('n_verlauf.linkKopiert'));
    } else if (!await Webseite.oeffne(z.uri)) {
      _hinweis(t('n_verlauf.linkFehler'), dauer: const Duration(seconds: 4));
    }
  }
}
