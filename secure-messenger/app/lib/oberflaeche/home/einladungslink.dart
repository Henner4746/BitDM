// einladungslink.dart — ein Einladungslink oeffnet "Kontakt hinzufuegen".
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
//
// Woher die Links kommen und warum sie nie von selbst hinzufuegen:
// core/einladung_eingang.dart.
part of '../home.dart';

extension _Einladungslink on _HomeState {
  /// Plant nach dem laufenden Bild einen Blick auf den wartenden Link.
  ///
  /// Aus build() gerufen. Dort darf nichts den Zustand aendern, deshalb erst
  /// danach; und nur einmal je Bild, egal wie oft gebaut wird.
  void _planeEinladung() {
    if (_einladungen.wartend == null || _einladungGeplant) return;
    _einladungGeplant = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _einladungGeplant = false;
      if (mounted) _zeigeWartendeEinladung();
    });
  }

  /// Oeffnet "Kontakt hinzufuegen" mit der wartenden ID im Feld — wenn die
  /// App offen ist und nichts laeuft, das vorgeht. Sonst wartet sie weiter.
  ///
  /// Gesendet wird hier NICHTS. Die Anfrage geht erst mit "Anfrage senden"
  /// hinaus ([sendReq]), wie bei einer eingetippten ID.
  void _zeigeWartendeEinladung() {
    final id = _einladungen.abholen(
      darf: einladungDarfAufgehen(
        bereit: st.bereit,
        hatIdentitaet: st.hatIdentitaet,
        gesperrt: st.gesperrt,
        bildschirm: screen,
        // Ein Faktor wird eingerichtet, die Frage zur Notfall-Loeschung steht
        // offen, oder ein Dialog liegt obendrauf: das geht vor. Schliesst es,
        // wird neu gebaut, und dann geht die Einladung auf.
        beschaeftigt: enroll != null ||
            panic ||
            !(ModalRoute.of(context)?.isCurrent ?? true),
      ),
    );
    if (id == null) return;
    // SCHON VERBUNDEN: dann gibt es nichts hinzuzufuegen, der Link meint den
    // Chat. So kommt er auch an, wenn ihn ein anderer Tab laengst erledigt hat.
    final da = st.aktiveKontakte
        .where((k) => BitdmAddress.normalize(k.id) == id)
        .firstOrNull;
    if (da != null && !st.istBlockiert(da.id)) {
      unawaited(oeffneChat(da.id));
      return;
    }
    addCtl.text = adresseFormatiert(id);
    // Ein Name, der hier noch steht, gehoert zu der ID davor. Bliebe er, hiesse
    // der Mensch hinter dem Link so wie jemand anderes.
    nameCtl.clear();
    _einladungsId = id;
    reqErgebnis = null;
    go('add');
  }

  /// Der Hinweis unter dem Feld, solange darin die ID aus dem Link steht.
  ///
  /// Er sagt, dass noch nichts passiert ist — oder, wenn die ID die
  /// Pruefsumme nicht besteht, dass der Link kaputt ist, bevor jemand
  /// vergeblich "Anfrage senden" drueckt.
  ///
  /// AM FELD SELBST HORCHEN: Tippen baut Home auf dem Telefon nicht neu. Ohne
  /// das stuende "die ID kommt aus einem Einladungslink" auch dann noch da,
  /// wenn im Feld laengst eine andere steht.
  Widget _einladungsHinweis() => ValueListenableBuilder<TextEditingValue>(
        valueListenable: addCtl,
        builder: (_, wert, _) {
          final id = _einladungsId;
          if (id == null ||
              reqErgebnis != null ||
              BitdmAddress.normalize(wert.text) != id) {
            return const SizedBox.shrink();
          }
          final gueltig = st.adresseGueltig(id);
          // EINE BLOCKIERTE ID SAGT ES GLEICH HIER. Den Link kann die
          // blockierte Person selbst geschickt haben; "Anfrage senden" fragt
          // dann noch einmal nach (blockieren.dart, _darfBlockierteAnfragen).
          final blockiert = gueltig && st.istBlockiert(id);
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _hinweisKasten(
                t(!gueltig
                    ? 'einladungslink_app.linkKaputt'
                    : blockiert
                        ? 'blockieren.einladungBlockiert'
                        : 'einladungslink_app.vorausgefuellt'),
                warnend: !gueltig || blockiert),
          );
        },
      );

  /// "Ein Link wartet" fuer Sperr- und Startbildschirm, oder nichts.
  ///
  /// OHNE DIE ID. Vor der Sperre steht nichts darueber, mit wem jemand
  /// gerade Kontakt aufnehmen will.
  List<Widget> _einladungWartet(String schluessel) =>
      _einladungen.wartend == null
          ? const []
          : [
              const SizedBox(height: 12),
              _hinweisKasten(t(schluessel), warnend: false),
            ];

  /// "Ich habe eine Einladung" auf dem Startbildschirm, solange keine wartet.
  ///
  /// FUER ALLE, BEI DENEN KEIN LINK ANKOMMT. Auf dem iPhone kennt das BitDM vom
  /// Home-Bildschirm die Einladung aus Safari nicht (eigener Speicher), am PC
  /// oeffnet ein Link nur die Webseite, und unter Android findet nicht jeder
  /// nach dem Installieren zur Einladungsseite zurueck. Kopiert haben sie den
  /// Link alle schon; bis dahin mussten sie sich nach dem Einrichten selbst
  /// zu "Kontakt hinzufuegen" durchfragen.
  ///
  /// Leise und ganz unten: der erste Weg bleibt "Identitaet erstellen".
  List<Widget> _einladungAusAblage() => _einladungen.wartend != null
      ? const []
      : [
          const SizedBox(height: 8),
          _textVerweis(t('n_einladen.habeEinladung'), _nimmEinladungAusAblage,
              key: const ValueKey('onboard-einladung')),
        ];

  /// Liest die Zwischenablage — NUR AUF DIESEN TIPP, nie von selbst — und
  /// merkt sich die ID wie bei einem angetippten Link.
  Future<void> _nimmEinladungAusAblage() async {
    final text = await _ablageText();
    if (!mounted) return;
    if (text == null) return _qrHinweis('n_apple.einsetzenNeinLink');
    final id = findeId(text, gueltig: st.adresseGueltig);
    _einladungen.nimmId(id);
    _qrHinweis(id == null
        ? 'n_einladen.keineEinladungInAblage'
        : 'n_einladen.einladungGenommen');
  }

  /// Der Text der Zwischenablage, oder ''. Im Browser darf der Mensch das
  /// Lesen ablehnen, und mancher kann es gar nicht: beides wirft. Bis
  /// 22.12.2026 tat "Einfügen" dann einfach nichts.
  ///
  /// NULL AUF DEM iPHONE, WENN DORT ETWAS LIEGT, iOS ES ABER NICHT HERGAB: es fragt bei jedem
  /// Lesen, und nach "Nicht erlauben" stand hier "keine BitDM-ID in der Zwischenablage". Ob
  /// etwas da ist, sagt es ohne Frage.
  Future<String?> _ablageText() async {
    try {
      final d = await Clipboard.getData(Clipboard.kTextPlain);
      final text = d?.text?.trim() ?? '';
      if (text.isEmpty && _aufIphone && await Clipboard.hasStrings()) return null;
      return text;
    } on Object {
      return '';
    }
  }
}
