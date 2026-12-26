// leitung.dart — was der Nutzer von der Verbindung sieht: die schmale Zeile im
// Chat, das Blatt hinter dem Verbindungsstand, "nur in der Naehe" in der Liste
// und das Ergebnis des Verbindungstests.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _Leitungsansicht on _HomeState {
  // ---- IM CHAT ----

  /// "Keine Verbindung" ueber dem Eingabefeld. Bis 22.12.2026 stand das nur in
  /// der Liste; im Chat blieb die Nachricht wortlos auf der Uhr.
  ///
  /// IMMER DERSELBE KASTEN, auch leer: kaeme und ginge er, hielte Flutter die
  /// Zeilen darunter fuer andere und baute das Eingabefeld neu (siehe dort).
  Widget keineVerbindungZeile(String cid) {
    // JETZT UND NICHT ERST IN [bau]: der laeuft spaeter, und dann gilt die Farbe fuer Schrift auf
    // Glas nicht mehr ([_mitPalette]).
    final farbe = _aufLeiste ? p.muted : null;
    return _NetzZeile(
        key: const ValueKey('netz-zeile'),
        // Bei "nur in der Naehe" steht schon oben, dass nichts hinausgeht, und
        // die Notizen gehen nirgendwo hin.
        seit: st.einstellungen.nurNahbereich || st.istNotizen(cid)
            ? null
            : st.ohneNetzSeit,
        bau: () => Semantics(
          liveRegion: true,
          child: Padding(
            // Auf der eigenen Tafel in der Mitte, sonst dicht ueber der Schreibzeile.
            padding: farbe == null
                ? const EdgeInsets.fromLTRB(17, 2, 17, 8)
                : const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
            child: Text(t('n_leitung.keineVerbindung'),
                style: mono(size: 11.5, color: farbe ?? p.muted, height: 1.4)),
          ),
        ),
      );
  }

  // ---- IN DER LISTE ----

  /// "Nur in der Naehe" ist an — und wer es vergessen hat, liest es hier. Bis
  /// 22.12.2026 stand nur "OFFLINE" da (t03, Fund 13).
  Widget nurNaheZeile() => Padding(
        key: const ValueKey('nur-nahe-zeile'),
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('n_leitung.nurNahe'),
              style: mono(size: 12, color: p.muted, height: 1.4)),
          const SizedBox(height: 8),
          outlineBtn(t('n_leitung.nurNaheAus'), _schalteNurNaheAus,
              accent: false,
              fontSize: 11,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7)),
        ]),
      );

  /// Der Verbindungsstand in der Kopfzeile, antippbar.
  Widget _verbindungsKnopf() => _Bedienbar(
        imFenster: _imFenster,
        onTap: _verbindungsBlatt,
        bau: (ueber, fokus) => Semantics(
          container: true,
          button: true,
          enabled: true,
          child: GestureDetector(
            key: const ValueKey('verbindungsstand'),
            behavior: HitTestBehavior.opaque,
            onTap: _verbindungsBlatt,
            child: Container(
              color: ueber || fokus ? p.wash : null,
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: verbindungsPunkt(),
            ),
          ),
        ),
      );

  void _schalteNurNaheAus() => unawaited(st.setzeEinstellungen(
      st.einstellungen.copyWith(nurNahbereich: false)));

  /// Das Blatt hinter dem Verbindungsstand: was los ist, und "Neu verbinden".
  Future<void> _verbindungsBlatt() async {
    final pruefen = await zeigeBlatt<bool>(
      context: context,
      backgroundColor: p.surf,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => SafeArea(
        child: ListenableBuilder(
          listenable: st,
          builder: (_, _) {
            final nurNahe = st.einstellungen.nurNahbereich;
            final online = st.verbindung == ConnectionState.online;
            final baut = st.verbindung == ConnectionState.connecting;
            final absage = online ? null : st.relayAbsage;
            return SingleChildScrollView(
              key: const ValueKey('verbindungs-blatt'),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  label6(t('n_leitung.blattTitel')),
                  Text(
                      t(nurNahe
                          ? 'n_leitung.nurNahe'
                          : online
                              ? 'n_leitung.standDa'
                              : baut
                                  ? 'n_leitung.standBaut'
                                  : absage != null
                                      ? 'relay.${absage.name}'
                                      : 'n_leitung.standWeg'),
                      style: mono(size: 12.5, color: p.ink, height: 1.5)),
                  if (online && !nurNahe)
                    _Sekundentakt(bau: () {
                      final zuletzt = st.zuletztGehoert;
                      if (zuletzt == null) return const SizedBox.shrink();
                      final s = DateTime.now().difference(zuletzt).inSeconds;
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                            t('n_leitung.gehoert')
                                .replaceFirst('{n}', '${math.max(0, s)}'),
                            style: mono(size: 11.5, color: p.muted, height: 1.5)),
                      );
                    }),
                  const SizedBox(height: 16),
                  if (nurNahe)
                    outlineBtn(t('n_leitung.nurNaheAus'), _schalteNurNaheAus,
                        padding: const EdgeInsets.all(12))
                  // Bei der Bremse ohne Knopf, wie auf der Karte
                  // ([absageKarte]): jeder Druck hielte sie laenger zu.
                  else if (absage != RelayAbsage.gebremst)
                    outlineBtn(t('n_leitung.neuVerbinden'),
                        baut ? null : () => unawaited(st.neuVerbinden()),
                        textColor: baut ? p.dim : null,
                        padding: const EdgeInsets.all(12)),
                  const SizedBox(height: 10),
                  outlineBtn(t('connTest'), () => Navigator.of(ctx).pop(true),
                      accent: false, padding: const EdgeInsets.all(12)),
                ],
              ),
            );
          },
        ),
      ),
    );
    if (pruefen != true || !mounted) return;
    go('test');
    unawaited(st.verbindungPruefen());
  }

  // ---- IM VERBINDUNGSTEST ----

  String _pruefSatz(Schritt s) {
    var satz = t(s.hinweis!);
    for (final e in s.werte.entries) {
      satz = satz.replaceAll('{${e.key}}', e.value);
    }
    return satz;
  }

  /// Unter der Zeile: was los ist, was man tun kann, und klein, was das System
  /// woertlich gemeldet hat.
  List<Widget> _pruefWorte(Schritt s) => [
        for (final (text, farbe) in [
          if (s.hinweis != null) (_pruefSatz(s), p.muted),
          if (s.rat != null) (t(s.rat!), p.ink),
          if (s.detail != null) (s.detail!, p.dim),
        ])
          Padding(
            padding: const EdgeInsets.only(left: 28, top: 6),
            child: SelectableText(text,
                style: mono(size: 11, color: farbe, height: 1.5)),
          ),
      ];

  /// Der ganze Test als Text, zum Weitergeben — OHNE DIE EIGENE ID und ohne
  /// die von anderen: das Ergebnis landet in Foren und fremden Chats.
  String _pruefErgebnis() {
    final jetzt = DateTime.now().toIso8601String();
    return ohneAdressen([
      'BitDM $appFassung · ${kIsWeb ? 'Web' : defaultTargetPlatform.name} · '
          '${jetzt.substring(0, 16).replaceFirst('T', ' ')}',
      for (final s in st.testSchritte)
        if (_nurAufAndroid || kIsWeb || s.schluessel != 'pruefFunk')
          [
            switch (s.befund) {
              Befund.gut => 'OK',
              Befund.schlecht => '!',
              Befund.hinweis => '·',
              Befund.uebersprungen => '-',
            },
            t(s.schluessel),
            if (s.hinweis != null) '· ${_pruefSatz(s)}',
            if (s.detail != null) '(${s.detail})',
          ].join(' '),
      if (st.letzteTechnischeMeldung case final m?) '${t('connLast')}: $m',
    ].join('\n'));
  }

  Widget _pruefKopieren() => _KurzAn(
        bau: (an, tun) => _knopfBreite(outlineBtn(
            t(an ? 'copied' : 'n_leitung.kopieren'),
            () async {
              await Clipboard.setData(ClipboardData(text: _pruefErgebnis()));
              tun();
            },
            accent: false,
            fontSize: 11,
            padding: const EdgeInsets.symmetric(vertical: 12))),
      );
}

/// Nimmt BitDM-Adressen aus [text], mit und ohne Striche.
///
/// Am Stueck oder in VIERERGRUPPEN mit immer demselben Trenner, wie
/// BitdmAddress.format sie setzt. Trenner an jeder Stelle machten auch aus einem
/// englischen Satz ohne Komma eine Adresse. Nach oben offen: klebt etwas an der
/// Adresse, faellt lieber das mit weg, als dass ihr Ende stehen bleibt.
String ohneAdressen(String text) => text.replaceAll(
    RegExp(r'[a-z2-7]{56,}|[a-z2-7]{4}([- ])(?:[a-z2-7]{4}\1){12,}[a-z2-7]{4}',
        caseSensitive: false),
    '[ID]');

/// Zeigt [bau] erst, wenn [seit] ein paar Sekunden her ist.
///
/// ERST DANN: beim Oeffnen der App und nach jedem kurzen Aussetzer verbindet
/// sie sich in ein, zwei Sekunden. Eine Zeile, die dabei jedes Mal aufblitzt,
/// macht nervoes und liest bald niemand mehr.
class _NetzZeile extends StatefulWidget {
  const _NetzZeile({super.key, required this.seit, required this.bau});

  /// Null: alles gut.
  final DateTime? seit;
  final Widget Function() bau;

  static const geduld = Duration(seconds: 6);

  @override
  State<_NetzZeile> createState() => _NetzZeileState();
}

class _NetzZeileState extends State<_NetzZeile> {
  Timer? _takt;

  @override
  void dispose() {
    _takt?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _takt?.cancel();
    final seit = widget.seit;
    if (seit == null) return const SizedBox.shrink();
    final rest = _NetzZeile.geduld - DateTime.now().difference(seit);
    if (rest <= Duration.zero) return widget.bau();
    _takt = Timer(rest, () => setState(() {}));
    return const SizedBox.shrink();
  }
}

/// Baut [bau] jede Sekunde neu.
class _Sekundentakt extends StatefulWidget {
  const _Sekundentakt({required this.bau});
  final Widget Function() bau;

  @override
  State<_Sekundentakt> createState() => _SekundentaktState();
}

class _SekundentaktState extends State<_Sekundentakt> {
  late final Timer _takt =
      Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _takt;
  }

  @override
  void dispose() {
    _takt.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.bau();
}

/// Ein Zustand, der nach anderthalb Sekunden von selbst wieder ausgeht
/// ("Kopiert").
class _KurzAn extends StatefulWidget {
  const _KurzAn({required this.bau});
  final Widget Function(bool an, VoidCallback anstossen) bau;

  @override
  State<_KurzAn> createState() => _KurzAnState();
}

class _KurzAnState extends State<_KurzAn> {
  Timer? _aus;
  var _an = false;

  void _anstossen() {
    if (!mounted) return;
    _aus?.cancel();
    setState(() => _an = true);
    _aus = Timer(const Duration(milliseconds: 1500),
        () => setState(() => _an = false));
  }

  @override
  void dispose() {
    _aus?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.bau(_an, _anstossen);
}
