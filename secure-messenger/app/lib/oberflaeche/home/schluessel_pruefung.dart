// schluessel_pruefung.dart — die Pruefnummer bestaetigen, zuruecknehmen und
// per QR abgleichen.
//
// Teil von home.dart (part). Die Felder (_pruefQrZeigen, _qrAbgleich) stehen
// in _HomeState, und _raeumeOberflaecheAuf vergisst sie beim Sperren.
//
// WARUM ES DAS GIBT. `setVerified` stand seit jeher im Kern, und nichts in der
// Oberflaeche rief es (Erstnutzer-Bewertung vom 20.12.2026). Man konnte die 60
// Ziffern vergleichen, aber das Ergebnis nirgends festhalten — beim naechsten
// Oeffnen sah ein geprueftes Gegenueber genauso aus wie ein ungeprueftes.
//
// KEINE WARNUNG "DER SCHLUESSEL HAT SICH GEAENDERT", wie Signal sie kennt. Bei
// BitDM IST die Adresse der Schluessel; zu einer Adresse gibt es genau einen,
// und die Pruefnummer eines Kontakts kann sich nie aendern (siehe
// RealMessengerCore.setVerified). Ein anderer Schluessel waere eine andere
// Adresse, also ein neuer Kontakt — und der ist ungeprueft.
part of '../home.dart';

extension _SchluesselPruefung on _HomeState {
  /// Vergisst Aufklappen und Scan-Ergebnis — beim Oeffnen des Blatts, damit
  /// ein "passt" von gestern nicht an einem anderen Kontakt stehen bleibt.
  void _vergissPruefAbgleich() {
    _pruefQrZeigen = false;
    _qrAbgleich = null;
  }

  /// Das Abzeichen "geprueft". Ruhig gesetzt, nicht im Akzent: der Akzent ist
  /// dem vorbehalten, was Aufmerksamkeit braucht (siehe [_hinweisKasten]).
  Widget _gepruefAbzeichen({Key? key, bool kurz = false}) => Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: _deko(
            color: p.surf2,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: p.line)),
        child: Text(kurz ? '✓' : '✓ ${gross(t('schluessel_pruefung.abzeichen'))}',
            // Vorgelesen wird nur das Wort, und immer das ganze.
            semanticsLabel: t('schluessel_pruefung.abzeichen'),
            style: mono(size: 9.5, weight: FontWeight.w600, color: p.accLight, spacing: 1.2)),
      );

  /// Was unter den 60 Ziffern steht: Zustand, Knopf, QR-Abgleich.
  List<Widget> _pruefBereich(String id) {
    final n = pruefnummer;
    // NUR FUER DIE GELADENE NUMMER DIESES KONTAKTS. Ohne Nummer gibt es nichts
    // zu vergleichen, und ein "Als geprueft markieren" daneben waere eine
    // Bestaetigung von etwas, das man nicht gesehen hat.
    final nummerDa = n != null && n.contactId == id && pruefnummerFehler == null;
    final geprueft = st.istGeprueft(id);
    if (!nummerDa && !geprueft) return const [];
    return [
      const SizedBox(height: 12),
      if (geprueft)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _gepruefAbzeichen(key: const ValueKey('blatt-geprueft')),
          const SizedBox(width: 10),
          Expanded(
            child: Text(t('schluessel_pruefung.istGeprueft'),
                style: mono(size: 11, color: p.muted, height: 1.5)),
          ),
        ])
      else
        Text(t('schluessel_pruefung.soPruefen'),
            style: mono(size: 11, color: p.muted, height: 1.5)),
      const SizedBox(height: 10),
      // ZURUECKNEHMEN GEHT IMMER, auch ohne geladene Nummer: wer sich vertippt
      // hat, soll das nicht erst nach einer Sitzung loswerden koennen.
      if (geprueft)
        outlineBtn(t('schluessel_pruefung.zuruecknehmen'), () => _setzeGeprueft(id, false),
            accent: false, padding: const EdgeInsets.all(11))
      else
        outlineBtn(t('schluessel_pruefung.markieren'), () => _setzeGeprueft(id, true),
            padding: const EdgeInsets.all(11)),
      if (nummerDa) ...[
        const SizedBox(height: 10),
        // Wrap statt Row: zwei Knoepfe in Grossbuchstaben passen auf einem
        // schmalen Telefon nicht nebeneinander.
        Wrap(spacing: 8, runSpacing: 8, children: [
          smallBtn(
              _pruefQrZeigen ? t('schluessel_pruefung.qrVerbergen') : t('schluessel_pruefung.qrZeigen'),
              () => setState(() => _pruefQrZeigen = !_pruefQrZeigen)),
          // SCANNEN NUR AUF ANDROID UND IPHONE — dieselbe Begruendung wie beim Scannen
          // einer Adresse (kontakt_neu.dart): anderswo gibt es keine Kamera,
          // die der Leser bedienen kann. ZEIGEN geht ueberall, denn das Telefon
          // der anderen Person kann den Code am Rechner abscannen.
          if (_scannerGehtHier)
            smallBtn(t('schluessel_pruefung.qrScannen'), () => _scannePruefQr(id)),
        ]),
        if (_pruefQrZeigen) ...[
          const SizedBox(height: 12),
          // SONST ZEIGTE MAN EINEN HALBEN CODE: er erscheint unter dem Knopf, und im
          // niedrigen Fenster lag er zur Haelfte ausserhalb des Blatts (AP-036).
          _RolltInsBild(
            key: const ValueKey('pruef-qr-platz'),
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(8),
                color: Colors.white,
                child: QrBild(n.qrPayload,
                    key: const ValueKey('pruef-qr'),
                    vordergrund: Colors.black,
                    hintergrund: Colors.white,
                    ansage: t('n_vorlesen.qrPruefnummer'),
                    kante: 200),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(t('schluessel_pruefung.qrHinweis'),
              style: mono(size: 10.5, color: p.dim, height: 1.45)),
        ],
        if (_qrAbgleich case final passt?) ...[
          const SizedBox(height: 10),
          KeyedSubtree(
            key: ValueKey(passt ? 'qr-passt' : 'qr-passt-nicht'),
            child: _hinweisKasten(
                t(passt ? 'schluessel_pruefung.qrPasst' : 'schluessel_pruefung.qrPasstNicht'),
                warnend: !passt),
          ),
        ],
      ],
    ];
  }

  Future<void> _setzeGeprueft(String id, bool geprueft) async {
    try {
      await st.setzeGeprueft(id, geprueft);
    } on MessengerException {
      // Den Kontakt gibt es nicht mehr — dann gibt es auch nichts zu markieren.
    }
    if (!mounted) return;
    // Ein Scan-Ergebnis gehoert zu dem Zustand, in dem gescannt wurde. Wer
    // danach von Hand zuruecknimmt, soll nicht weiter "passt" lesen.
    setState(() => _qrAbgleich = null);
  }

  /// Scannt den Pruef-QR der Gegenseite und zeigt, ob er passt.
  ///
  /// PASST ER, gilt der Kontakt als geprueft: der Abgleich der Schluessel ist
  /// genau das, was der Nutzer sonst Ziffer fuer Ziffer taete. PASST ER
  /// NICHT, bleibt die Markierung, wie sie war — der haeufigste Grund ist,
  /// dass das andere Telefon gerade einen anderen Chat zeigt, und dafuer soll
  /// niemand eine Pruefung verlieren, die er frueher richtig gemacht hat.
  Future<void> _scannePruefQr(String id) async {
    final n = pruefnummer;
    if (n == null || n.contactId != id) return;
    final gelesen = _amMac
        ? await _qrAmMac(
            titel: t('schluessel_pruefung.scanTitel'),
            hinweis: t('schluessel_pruefung.scanHinweis'),
            // Kein anderer Satz: der Leser sucht einfach weiter.
            fremderCode: t('schluessel_pruefung.scanHinweis'),
            passt: SafetyNumber.istPruefQr)
        : await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => QrScanScreen(
          titel: t('schluessel_pruefung.scanTitel'),
          hinweis: t('schluessel_pruefung.scanHinweis'),
          keineKamera: t('scanNoCamera'),
          keinZugriff: t('n_einladen.scanKeinZugriff'),
          stattdessen: t('n_einladen.pruefStattdessen'),
          abbrechen: t('cancel'),
          // Jeder andere QR-Code wird uebergangen, der Leser sucht weiter.
          istGueltig: SafetyNumber.istPruefQr,
        ),
      ),
    );
    if (gelesen == null || !mounted) return;
    // Waehrend die Kamera offen war, kann das Blatt zu- oder ein anderer Chat
    // aufgegangen sein. Dann gehoert das Ergebnis nirgendwo hin.
    if (!identical(pruefnummer, n)) return;
    final passt = n.passtZuQr(gelesen);
    if (passt) {
      try {
        await st.setzeGeprueft(id, true);
      } on MessengerException {
        return;
      }
      if (!mounted) return;
    }
    setState(() => _qrAbgleich = passt);
  }
}
