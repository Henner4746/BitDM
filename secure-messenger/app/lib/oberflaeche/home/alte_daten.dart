// alte_daten.dart — wenn hier noch verschluesselte Nachrichten liegen, zu denen
// die Identitaet gerade fehlt, und der Ausweg bei unlesbarem Schluesselspeicher.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState.
//
// WARUM ES DAS GIBT (Nachttest vom 22.12.2026): ein Fehler im
// Schluesselspeicher von Android sah aus wie eine frische Installation, und
// "Identitaet erstellen" loeschte die alte Datenbank ohne ein Wort. Mit den
// zwoelf Woertern waere sie noch aufgegangen. Seitdem loescht hier nichts
// mehr, ohne dass jemand danach gefragt wurde.
part of '../home.dart';

/// Die Antwort auf [_AlteDaten._frageAlteDaten].
enum _AlteDatenWahl { abbrechen, woerter, loeschen }

extension _AlteDaten on _HomeState {
  /// Vor "Identitaet erstellen", wenn hier noch Nachrichten liegen.
  Future<_AlteDatenWahl> _frageAlteDaten() async {
    final text = await _mitWalletWarnung(t('n_sicher.alteDatenFrage'));
    if (!mounted) return _AlteDatenWahl.abbrechen;
    return await showDialog<_AlteDatenWahl>(
        context: context,
        builder: (c) => AlertDialog(
          key: const ValueKey('alte-daten-frage'),
          backgroundColor: p.surf,
          scrollable: true,
          title: Text(t('n_sicher.alteDatenTitel'),
              style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
          content: Text(text,
              style: mono(size: 12.5, color: p.ink, height: 1.5)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, _AlteDatenWahl.abbrechen),
                child: Text(t('cancel'))),
            TextButton(
                key: const ValueKey('alte-daten-loeschen'),
                onPressed: () => Navigator.pop(c, _AlteDatenWahl.loeschen),
                child: Text(t('n_sicher.alteDatenLoeschen'))),
            TextButton(
                key: const ValueKey('alte-daten-woerter'),
                onPressed: () => Navigator.pop(c, _AlteDatenWahl.woerter),
                child: Text(t('n_sicher.mitWoertern'))),
          ],
        ),
      ) ??
      _AlteDatenWahl.abbrechen;
  }

  /// Liegt von frueher noch eine Wallet da, geht sie mit den Nachrichten weg.
  /// Das muss vorher dastehen: sie hat eigene Woerter.
  Future<String> _mitWalletWarnung(String text) async =>
      await st.alteWalletDa() ? '$text\n\n${t('n_notfall.walletGehtMit')}' : text;

  /// Beim Wiederherstellen: die Woerter sind gueltig, oeffnen aber die
  /// Nachrichten auf diesem Geraet nicht. Rueckgabe: ob sie weg duerfen.
  Future<bool> _frageFremdeDaten() async {
    final text = await _mitWalletWarnung(t('n_sicher.fremdeDatenFrage'));
    if (!mounted) return false;
    return _frageLoeschen(
      schluessel: 'fremde-daten-frage',
      titel: t('n_sicher.fremdeDatenTitel'),
      text: text,
      nein: t('n_sicher.woerterPruefen'),
      ja: t('n_sicher.fremdeDatenWeiter'),
    );
  }

  Future<bool> _frageLoeschen({
    required String schluessel,
    required String titel,
    required String text,
    required String nein,
    required String ja,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          key: ValueKey(schluessel),
          backgroundColor: p.surf,
          scrollable: true,
          title: Text(titel, style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
          content: Text(text, style: mono(size: 12.5, color: p.ink, height: 1.5)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(nein)),
            TextButton(
                key: ValueKey('$schluessel-ja'),
                onPressed: () => Navigator.pop(c, true),
                child: Text(ja)),
          ],
        ),
      ) ??
      false;

  /// Unter "Erneut versuchen", wenn der Schluesselspeicher zum wiederholten
  /// Mal nicht zu lesen war (AppState.schluesselspeicherAusweg).
  List<Widget> _speicherAusweg({required bool laeuft}) => [
        const SizedBox(height: 26),
        Text(t('n_sicher.speicherAusweg'),
            style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
        const SizedBox(height: 12),
        KeyedSubtree(
          key: const ValueKey('speicher-mit-woertern'),
          child: outlineBtn(t('n_sicher.mitWoertern'),
              laeuft ? null : _zurWiederherstellung,
              accent: false, textColor: p.ink, padding: const EdgeInsets.all(13)),
        ),
        const SizedBox(height: 6),
        _textVerweis(t('n_sicher.ohneWoerter'), () {
          if (!laeuft) unawaited(_faengtNeuAn());
        }, key: const ValueKey('speicher-ohne-woerter')),
      ];

  Future<void> _faengtNeuAn() async {
    final ja = await _frageLoeschen(
      schluessel: 'speicher-verwerfen',
      titel: t('n_sicher.neuAnfangenTitel'),
      text: t('n_sicher.neuAnfangenFrage'),
      nein: t('cancel'),
      ja: t('n_sicher.neuAnfangenJa'),
    );
    if (!ja || !mounted) return;
    try {
      await st.verwirfUnlesbares();
    } on Object {
      // Auch das Zuruecksetzen scheiterte. Dann hilft nur noch Android
      // selbst — und genau das muss dastehen.
      if (mounted) _hinweis(t('n_sicher.neuAnfangenFehler'));
      return;
    }
    if (mounted) setState(() => screen = 'onboard');
  }
}
