// fotos.dart — Fotos schicken: aufnehmen, mehrere auf einmal, mit
// Bildunterschrift, und die Groessengrenze steht vorher da.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
//
// ALLE WEGE ENDEN IN AppState.bilderSenden und damit in anhangSenden: dort
// gehen Ort, Kamera und Aufnahmezeit heraus und das Foto bekommt einen
// neutralen Namen, bevor ein Byte das Geraet verlaesst. Hier wird nur
// ausgewaehlt, gezeigt und gefragt — nichts davon verlaesst das Geraet.
part of '../home.dart';

/// Ein Foto, das auf das Senden wartet — und wie es danach wieder
/// losgelassen wird.
class _FotoWahl {
  _FotoWahl({
    required this.datei,
    required this.name,
    required this.groesse,
    required this.loslassen,
  });

  final File datei;
  final String name;
  final int groesse;

  /// Gibt den Zugang der Dateiwahl frei oder loescht die Aufnahme der
  /// Kamera. Laeuft IMMER, gesendet oder nicht. Wirft nie.
  final Future<void> Function() loslassen;
}

/// Die Obergrenze je Datei, wie sie dasteht: "5 GB".
///
/// Ganze Gigabyte in 1024er-Rechnung, also eher etwas weniger, als das Lager
/// wirklich annimmt (5 GiB sind 5,37 GB): eine Grenze, die man anzeigt, darf
/// nicht mehr versprechen, als sie haelt.
String fotoGrenzeText({int grenze = AppState.anhangHoechstGroesse}) =>
    grenze >= 1024 * 1024 * 1024
        ? '${grenze ~/ (1024 * 1024 * 1024)} GB'
        : '${grenze ~/ (1024 * 1024)} MB';

extension _Fotos on _HomeState {
  /// "Fotos auswaehlen": mehrere Bilder auf einmal. Am PC kennt die
  /// Dateiwahl nur eines je Durchgang (siehe Dateien.waehlenMehrere).
  Future<void> fotosWaehlen(String cid) async {
    if (st.dateien.auswahlFehlt case final f?) {
      st.meldeFehler(f);
      return;
    }
    final wahl = await st.imSystemDialog(() => st.dateien
        .waehlenMehrere(nurBilder: true, hoechstens: AppState.hoechstBilder));
    if (wahl == null) return;
    final fotos = [
      for (final g in wahl.dateien)
        _FotoWahl(
          datei: g.datei,
          name: g.name,
          groesse: g.groesse,
          loslassen: () => st.dateien.gibFrei(g.zettel),
        ),
    ];
    final hinweise = [
      if (wahl.ausgelassen > 0)
        t('fotos.ausgelassen').replaceFirst('{n}', '${wahl.ausgelassen}'),
      if (wahl.zuViele > 0)
        t('fotos.zuViele')
            .replaceFirst('{max}', '${AppState.hoechstBilder}')
            .replaceFirst('{n}', '${wahl.zuViele}'),
    ];
    await _fotosSenden(cid, fotos, hinweise: hinweise);
  }

  /// "Foto aufnehmen": nur auf Android und iPhone ([kameraFotoMoeglich]).
  Future<void> fotoAufnehmen(String cid) async {
    // RESTE EINES FRUEHEREN LAUFS WEG, bevor ein neues Foto entsteht — aber
    // nur, solange nichts hinausgeht und nichts auf ein "Nochmal senden"
    // wartet: so eine Aufnahme saehe genauso aus.
    if (st.schwebendeKennung == null && st.offeneVersande.isEmpty) {
      await raeumeKameraResteAuf();
    }
    if (!mounted) return;
    final pfad = await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => KameraFotoScreen(
        hinweis: t('fotos.kameraHinweis'),
        keineKamera: t('fotos.keineKamera'),
        streikt: t('n_rest.kameraStreikt'),
        abbrechen: t('cancel'),
        ausloesen: t('fotos.kamera'),
        wechseln: t('fotos.kameraWechseln'),
      ),
    ));
    if (pfad == null) return;
    final datei = File(pfad);
    // Die Aufnahme liegt unverschluesselt und mit Metadaten im
    // Zwischenspeicher. Sie geht weg, sobald sie nicht mehr gebraucht wird.
    Future<void> weg() async {
      try {
        await datei.delete();
      } catch (_) {}
    }

    final int groesse;
    try {
      groesse = await datei.length();
    } catch (_) {
      await weg();
      return;
    }
    if (!mounted) {
      await weg();
      return;
    }
    await _fotosSenden(cid, [
      _FotoWahl(datei: datei, name: 'kamera.jpg', groesse: groesse, loslassen: weg),
    ]);
  }

  /// Vorschau, dann senden — fuer beide Wege gleich.
  ///
  /// JEDES Foto wird wieder losgelassen: was in der Vorschau weggelassen
  /// wurde, gleich hier; was hinausgehen soll, mit dem Versand
  /// ([OffenerVersand.gibFrei]) — nach einem Abbruch also erst, wenn der
  /// Nutzer den Rest gesendet oder verworfen hat. Sonst blieben Dateikennungen
  /// offen oder Aufnahmen liegen.
  Future<void> _fotosSenden(String cid, List<_FotoWahl> fotos,
      {List<String> hinweise = const []}) async {
    var unterwegs = const <_FotoWahl>[];
    try {
      // Die Seite ist weg (etwa gesperrt, waehrend der Waehler offen war):
      // dann gibt es keine Vorschau, und losgelassen wird trotzdem.
      if (!mounted) return;
      if (fotos.isEmpty) {
        if (hinweise.isNotEmpty) _hinweis(hinweise.join(' '));
        return;
      }
      final wahl = await _fotoVorschau(fotos, hinweise: hinweise);
      if (wahl == null || !mounted) return;
      final gehen = [
        for (final f in wahl.fotos)
          if (AppState.passtInsLager(f.groesse)) f,
      ];
      if (gehen.isEmpty) return;
      // Doch gesperrt (zu lange im Waehler): nach dem Entsperren senden,
      // statt an der geschlossenen Datenbank zu scheitern.
      if (!await st.wartBisOffen()) return;
      unterwegs = gehen;
      _zeigeVersand();
      final r = await st.versende(OffenerVersand(
        cid,
        [for (final f in gehen) (datei: f.datei, name: f.name, groesse: f.groesse)],
        unterschrift: wahl.unterschrift,
        freigabe: () async {
          for (final f in gehen) {
            await f.loslassen();
          }
        },
      ));
      // NICHT VERLIEREN: ging die Unterschrift nicht hinaus und wartet auch
      // kein Foto mehr, an dem sie haengt, kommt sie in die Schreibzeile
      // derselben Unterhaltung — sofern dort nicht schon etwas steht.
      final text = wahl.unterschrift.trim();
      if (!r.offen &&
          !r.unterschriftGesendet &&
          text.isNotEmpty &&
          mounted &&
          chat == cid &&
          draftCtl.text.trim().isEmpty) {
        setState(() => draftCtl.text = text);
      }
    } finally {
      for (final f in fotos) {
        if (!unterwegs.contains(f)) await f.loslassen();
      }
    }
  }

  /// Was gesendet werden soll: die Fotos (ohne die weggelassenen) und die
  /// Bildunterschrift. Null, wenn abgebrochen wurde.
  ///
  /// DIE GRENZE STEHT HIER, BEVOR GESENDET WIRD — nicht erst als Fehler
  /// danach (Erstnutzer-Bewertung vom 20.12.2026).
  Future<({String unterschrift, List<_FotoWahl> fotos})?> _fotoVorschau(
      List<_FotoWahl> fotos,
      {List<String> hinweise = const []}) async {
    final unterschrift = TextEditingController();
    final auswahl = List.of(fotos);
    final ergebnis =
        await showDialog<({String unterschrift, List<_FotoWahl> fotos})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, neu) {
          final passend =
              auswahl.where((f) => AppState.passtInsLager(f.groesse)).toList();
          final zuGross = auswahl.length - passend.length;
          final zusammen = passend.fold<int>(0, (s, f) => s + f.groesse);
          final eins = passend.length <= 1;
          void senden() {
            if (passend.isEmpty) return;
            Navigator.pop(
                ctx, (unterschrift: unterschrift.text, fotos: List.of(auswahl)));
          }

          // STEHT SCHON EIN TEXT DA, FRAGT EIN KLICK DANEBEN ERST NACH, wie bei
          // Umfrage und Liste (eingabe_dialog.dart). Vorher waren Foto und
          // Text ohne ein Wort weg.
          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (weg, _) async {
              if (weg) return;
              if (unterschrift.text.trim().isNotEmpty && !await _sollVerwerfen(ctx, null)) {
                return;
              }
              if (ctx.mounted) _schliesse(ctx);
            },
            child: Rueckfrage(
            key: const ValueKey('foto-vorschau'),
            backgroundColor: p.surf,
            title: Text(
                eins
                    ? t('fotos.titelEins')
                    : t('fotos.titelMehrere').replaceFirst('{n}', '${passend.length}'),
                style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
            content: SizedBox(
              width: 380,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_m3 != null)
                      _m3FotoGitter(auswahl,
                          auswahl.length > 1 ? (f) => neu(() => auswahl.remove(f)) : null)
                    else
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final f in auswahl)
                        _fotoKachel(f,
                            entfernen: auswahl.length > 1
                                ? () => neu(() => auswahl.remove(f))
                                : null),
                    ]),
                    const SizedBox(height: 12),
                    Text(
                        (eins ? t('fotos.groesseEins') : t('fotos.groesseMehrere'))
                            .replaceFirst('{groesse}', groesseText(zusammen, lang))
                            .replaceFirst('{grenze}', fotoGrenzeText()),
                        key: const ValueKey('foto-grenze'),
                        style: mono(size: 11, color: p.muted, height: 1.45)),
                    if (zuGross > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                          t('fotos.zuGross')
                              .replaceFirst('{grenze}', fotoGrenzeText())
                              .replaceFirst('{n}', '$zuGross'),
                          style: mono(size: 11, color: p.tintInk, height: 1.45)),
                    ],
                    for (final h in hinweise) ...[
                      const SizedBox(height: 4),
                      Text(h, style: mono(size: 11, color: p.tintInk, height: 1.45)),
                    ],
                    const SizedBox(height: 6),
                    Text(t('fotos.ohneOrt'),
                        style: mono(size: 10.5, color: p.dim, height: 1.45)),
                    const SizedBox(height: 10),
                    // Am Rechner wie die Schreibzeile: Eingabe sendet,
                    // Umschalt+Eingabe macht eine neue Zeile.
                    CallbackShortcuts(
                      bindings: {
                        const SingleActivator(LogicalKeyboardKey.enter, shift: true):
                            () => _neueZeile(unterschrift),
                        const SingleActivator(LogicalKeyboardKey.numpadEnter, shift: true):
                            () => _neueZeile(unterschrift),
                      },
                      child: Feldname(t('fotos.unterschrift'), TextField(
                      autofillHints: ausfuellen,
                      key: const ValueKey('foto-unterschrift'),
                      controller: unterschrift,
                      autofocus: _amRechner,
                      keyboardType: mehrzeilig(amRechner: _amRechner),
                      textInputAction: _amRechner
                          ? eingabeAktion(TextInputAction.send)
                          : TextInputAction.newline,
                      onEditingComplete: _amRechner ? () {} : null,
                      onSubmitted: _amRechner ? (_) => senden() : null,
                      minLines: 1,
                      maxLines: 4,
                      // Passt sicher in eine Nachricht (kMaxTextBytes, 4 KB),
                      // auch mit Umlauten und Emoji.
                      maxLength: 1000,
                      // INKOGNITO-TASTATUR wie in der Schreibzeile
                      // (unterhaltung.dart).
                      enableIMEPersonalizedLearning: false,
                      style: mono(size: 13, color: p.ink),
                      cursorColor: p.accent,
                      decoration: InputDecoration(
                        hintText: t('fotos.unterschrift'),
                        hintStyle: mono(size: 13, color: p.dim),
                        counterText: '',
                        helperText: eins
                            ? t('fotos.unterschriftEins')
                            : t('fotos.unterschriftMehrere'),
                        helperMaxLines: 2,
                        helperStyle: mono(size: 10, color: p.dim),
                      ),
                    ))),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                  key: const ValueKey('foto-abbrechen'),
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(t('cancel'))),
              TextButton(
                key: const ValueKey('foto-senden'),
                onPressed: passend.isEmpty ? null : senden,
                child: Text(t('send')),
              ),
            ],
          ));
        },
      ),
    );
    _entsorgeNachDemSchliessen([unterschrift]);
    return ergebnis;
  }

  /// Ein Foto in der Vorschau: Bild, Groesse, und ein Knopf zum Weglassen.
  Widget _fotoKachel(_FotoWahl f, {VoidCallback? entfernen}) {
    final zuGross = !AppState.passtInsLager(f.groesse);
    return SizedBox(
      width: 88,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Container(
                width: 88,
                height: 88,
                color: p.surf2,
                alignment: Alignment.center,
                // NUR ZUM ANSEHEN, auf diesem Geraet: die Datei, wie sie
                // gewaehlt wurde. Hinaus geht die bereinigte Kopie.
                // cacheWidth, sonst laege jedes Foto in voller Groesse im
                // Speicher — bei dreissig Fotos ein paar hundert Megabyte.
                child: Image(
                    image: ResizeImage(GeprueftesDateibild(f.datei), width: 176),
                    width: 88,
                    height: 88,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => endungsKaestchen(f.name)),
              ),
            ),
            if (entfernen != null)
              Positioned(
                top: 0,
                right: 0,
                child: Semantics(
                  key: ValueKey('foto-weglassen:${f.name}'),
                  button: true,
                  label: t('fotos.entfernen'),
                  child: Masse.trefferflaeche(
                    onTap: entfernen,
                    child: Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      // DER SCHLEIER VON "GLAS" IST IM HELLEN ZU DUENN dafuer: weiss auf einem
                      // hellen Foto hatte 1,5 : 1.
                      decoration: _deko(
                          shape: BoxShape.circle,
                          color: _apple != null && eigenesGlas ? const Color(0x99000000) : p.scrim),
                      child: const Text('×',
                          style: TextStyle(color: Colors.white, fontSize: 15, height: 1)),
                    ),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 3),
          Text(zuGross ? t('fotos.zuGrossMarke') : groesseText(f.groesse, lang),
              style: mono(size: 9.5, color: zuGross ? p.tintInk : p.dim)),
        ],
      ),
    );
  }
}
