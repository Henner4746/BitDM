// passwortmanager.dart — "Im Passwortmanager speichern" unter den zwoelf Woertern und
// "Aus dem Passwortmanager holen" beim Wiederherstellen.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
// SICHERHEITSRELEVANT: was dabei gelten muss, steht in core/passwortmanager.dart.
part of '../home.dart';

extension _PasswortmanagerWeg on _HomeState {
  /// Ob es hier einen Weg in den Passwortmanager gibt.
  bool get _pmHier => Passwortmanager.dieser.weg != PmWeg.keiner;

  /// Der Knopf unter "Kopieren", oder dass es ihn hier nicht gibt.
  ///
  /// SO UNAUFFAELLIG WIE "KOPIEREN": der Hauptweg bleibt Papier.
  List<Widget> _pmSpeichern(List<String> woerter) {
    if (!_pmHier) {
      final warum = _pmWarumNicht;
      return [
        if (warum != null) ...[
          const SizedBox(height: 8),
          Text(t(warum),
              key: const ValueKey('pm-geht-nicht'),
              style: mono(size: 11, color: p.dim, height: 1.5)),
        ],
      ];
    }
    final tun = woerter.isEmpty ? null : () => _pmSpeichere(woerter);
    return [
      const SizedBox(height: 8),
      KeyedSubtree(
        key: const ValueKey('pm-speichern'),
        child: _knopfBreite(outlineBtn(t('passwortmanager.speichern'), tun,
            accent: false, padding: const EdgeInsets.all(11), weight: FontWeight.w400)),
      ),
      if (Passwortmanager.dieser.weg == PmWeg.browser && tun != null)
        _textVerweis(t('passwortmanager.anderer'), () => _pmSpeichere(woerter, anderer: true),
            key: const ValueKey('pm-speichern-anderer')),
    ];
  }

  /// Am iPhone, Mac, unter Windows und Linux gibt es keinen gemeinsamen Weg, warum, sagt die
  /// Hilfe. Auf aelterem Android fehlt nur der Knopf, im Browser gibt es immer einen.
  String? get _pmWarumNicht => imBrowser
      ? null
      : switch (defaultTargetPlatform) {
          TargetPlatform.iOS ||
          TargetPlatform.macOS ||
          TargetPlatform.windows ||
          TargetPlatform.linux =>
            'passwortmanager.nichtHier',
          _ => null,
        };

  /// Der Weg ueber ein Formular: wo es keinen anderen gibt, oder auf Wunsch
  /// ("Anderer Passwortmanager").
  PmFormular? _pmFormular(bool anderer, {required bool holen}) =>
      !anderer && Passwortmanager.dieser.weg != PmWeg.formular
          ? null
          : PmFormular(
              titel: t(holen ? 'passwortmanager.holen' : 'passwortmanager.speichern'),
              text: t(holen ? 'passwortmanager.formHolen' : 'passwortmanager.formSpeichern'),
              name: t('passwortmanager.formName'),
              woerter: t('passwortmanager.formWoerter'),
              ja: t(holen ? 'passwortmanager.formUebernehmen' : 'passwortmanager.formJa'),
              nein: t('cancel'),
            );

  /// Warnen, ausweisen, uebergeben. In dieser Reihenfolge, und nur auf Tipp.
  ///
  /// Zurueck kommt der Ausgang (Schritt 2 des Einstiegs merkt ihn sich), null, wenn nichts
  /// uebergeben wurde oder BitDM inzwischen gesperrt oder geloescht ist.
  Future<PmStand?> _pmSpeichere(List<String> woerter, {bool anderer = false}) async {
    if (_pmLaeuft) return null;
    final adresse = st.meineAdresse;
    if (adresse.isEmpty) return null;
    _pmLaeuft = true;
    try {
      if (!await _pmGewarnt() || !mounted || st.gesperrt) return null;
      // DAS WOERTERFENSTER DER EINSTELLUNGEN GEHT VORHER ZU. Der Passwortmanager legt sich mit
      // einem eigenen darueber, und ein anderer sieht vielleicht mit zu. Nach dem Anlegen
      // bleiben sie stehen: dort sollen sie noch aufs Papier.
      _woerterZu?.call();
      // EIN OFFENES WOERTERFENSTER IST KEIN AUSWEIS: sonst speicherte sie jemand, der
      // das Geraet kurz in der Hand hat, in SEINEN Passwortmanager.
      if (!await frischBestaetigt()) return null;
      // Waehrend des Ausweisens kann viel geschehen sein, auch eine Loeschung.
      if (!mounted || st.gesperrt || st.meineAdresse != adresse) return null;
      final stand = await Passwortmanager.dieser
          .speichere(adresse, woerter, formular: _pmFormular(anderer, holen: false));
      // GESPERRT ODER GELOESCHT, WAEHREND ER OFFEN WAR: dann kein Wort. Nach dem Panik-Wort oder
      // einer Fernloeschung sieht BitDM aus wie frisch installiert, und dieser Satz verriete,
      // dass es hier Woerter gab.
      if (!mounted || st.gesperrt || st.meineAdresse != adresse) return null;
      _hinweis(
          t(switch (stand) {
            PmStand.gespeichert => 'passwortmanager.gespeichert',
            PmStand.browserFragt => 'passwortmanager.browserFragt',
            PmStand.nichtsDa => 'passwortmanager.keiner',
            PmStand.abgebrochen => 'passwortmanager.nichts',
            // Ein Fehler, den BitDM nicht kennt: vielleicht steht der Eintrag trotzdem da.
            _ => 'passwortmanager.unklar',
          }),
          dauer: const Duration(seconds: 8));
      return stand;
    } finally {
      _pmLaeuft = false;
    }
  }

  /// Das Warnfenster. Vorgabe ist "Abbrechen", und beim Weglegen geht es mit dem
  /// Woerterfenster zu.
  Future<bool> _pmGewarnt() async {
    var vorher = _woerterZu;
    try {
      return await showDialog<bool>(
            context: context,
            builder: (ctx) {
              _woerterZu = () {
                final auch = vorher;
                vorher = null;
                _nimmFensterWeg(ctx);
                auch?.call();
              };
              return Rueckfrage(
                key: const ValueKey('pm-warnung'),
                warnend: true,
                title: Text(t('passwortmanager.warnTitel')),
                content: SingleChildScrollView(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t('passwortmanager.warnText')),
                        const SizedBox(height: 10),
                        // Beim Sperren und Loeschen geht sie mit zu ([_raeumeOberflaecheAuf]).
                        _mehrDazuImFenster(ctx, 'passwortmanager'),
                      ]),
                ),
                actions: [
                  TextButton(
                      autofocus: true,
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(t('cancel'))),
                  TextButton(
                      key: const ValueKey('pm-trotzdem'),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(t('passwortmanager.trotzdem'))),
                ],
              );
            },
          ) ??
          false;
    } finally {
      _woerterZu = vorher;
    }
  }

  /// Der Knopf unter dem Feld, NUR beim Wiederherstellen. Der Sperrbildschirm benutzt
  /// dasselbe Feld und bekommt keinen: dort koennte jeder den Tresor aufrufen, der das
  /// Geraet in der Hand hat.
  List<Widget> _pmHolen({required bool vollstaendig}) {
    if (!_pmHier || screen != 'restore' || st.gesperrt) return const [];
    return [
      const SizedBox(height: 10),
      KeyedSubtree(
        key: const ValueKey('pm-holen'),
        child: _knopfBreite(outlineBtn(t('passwortmanager.holen'), _pmHole,
            accent: false, padding: const EdgeInsets.all(11), weight: FontWeight.w400)),
      ),
      if (Passwortmanager.dieser.weg == PmWeg.browser)
        _textVerweis(t('passwortmanager.anderer'), () => _pmHole(anderer: true),
            key: const ValueKey('pm-holen-anderer')),
      if (_pmGeholt && vollstaendig) ...[
        const SizedBox(height: 10),
        _angesagt(KeyedSubtree(
            key: const ValueKey('pm-geholt'),
            child: _hinweisKasten(t('passwortmanager.geholt'), warnend: false))),
      ],
    ];
  }

  /// Traegt die Woerter nur ins Feld ein. WIEDERHERGESTELLT WIRD ERST MIT DEM KNOPF
  /// DAFUER, mit allen seinen Fragen: hier kann auch die Wallet gewaehlt worden sein.
  Future<void> _pmHole({bool anderer = false}) async {
    if (_pmLaeuft || screen != 'restore' || st.gesperrt) return;
    _pmLaeuft = true;
    final lauf = ++_pmLauf;
    try {
      final PmGeholt(:stand, :woerter) = await Passwortmanager.dieser
          .hole(formular: _pmFormular(anderer, holen: true));
      // Weggegangen oder gesperrt, waehrend der Passwortmanager offen war: verfaellt, auch wenn
      // man inzwischen wieder hier steht.
      if (!mounted || lauf != _pmLauf || screen != 'restore' || st.gesperrt) return;
      if (stand == PmStand.abgebrochen) return;
      setState(() {
        if (woerter != null) {
          phraseCtl.text = woerter.join(' ');
          _pmGeholt = true;
          restoreFehler = null;
        } else {
          restoreFehler = t(switch (stand) {
            PmStand.ungueltig => 'passwortmanager.ungueltig',
            PmStand.nichtsDa => 'passwortmanager.keinEintrag',
            _ => 'passwortmanager.holenFehler',
          });
        }
      });
    } finally {
      _pmLaeuft = false;
    }
  }
}
