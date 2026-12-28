// einstellungen.dart — was in den Einstellungen steht: jede Gruppe mit ihren Zeilen, dazu
// Empfangstakt, Ruhezeit und Push-Hilfe. Die Uebersicht und die Suche stehen in
// einst_uebersicht.dart.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

extension _Einstellungen on _HomeState {
  bool get _genugVertraute =>
      st.fernloeschung.vertraute.length >= st.fernloeschung.schwelle;

  /// Wo es eine Gegenseite zur Screenshot-Sperre gibt (core/fenster.dart).
  bool get _screenshotSperreMoeglich =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.windows ||
      (_amMac && _macSperre);

  Future<void> _waehleRuhe(bool anfang) async {
    final jetzt = anfang ? st.einstellungen.ruheVon : st.einstellungen.ruheBis;
    if (_apple != null) {
      final m = await _appleUhrzeit(t(anfang ? 'quietFrom' : 'quietTo'), jetzt);
      if (m != null) await _setzeRuhe(anfang, m);
      return;
    }
    final zeit = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: jetzt ~/ 60, minute: jetzt % 60),
        helpText: anfang ? t('quietFrom') : t('quietTo'),
        // DIE WOERTER SELBST MITGEBEN: Flutters eigene gibt es hier nur auf
        // Englisch, und die deutsche App fragte nach "AM" oder "PM".
        cancelText: t('cancel'),
        confirmText: t('n_meldungen.uhrFertig'),
        hourLabelText: t('n_meldungen.uhrStunde'),
        minuteLabelText: t('n_meldungen.uhrMinute'),
        errorInvalidText: t('n_meldungen.uhrFehler'),
        builder: (ctx, uhr) {
          final mq = MediaQuery.of(ctx);
          return MediaQuery(
              data: mq.copyWith(
                  alwaysUse24HourFormat: lang == 'de' || mq.alwaysUse24HourFormat),
              child: uhr!);
        });
    if (zeit == null) return;
    await _setzeRuhe(anfang, zeit.hour * 60 + zeit.minute);
  }

  Future<void> _setzeRuhe(bool anfang, int minuten) => st.setzeEinstellungen(anfang
      ? st.einstellungen.copyWith(ruheVon: minuten)
      : st.einstellungen.copyWith(ruheBis: minuten));

  /// Stellt um, wie oft im Hintergrund nach Nachrichten gesehen wird.
  Future<void> _setzeEmpfangsTakt(int minuten, {String? pushApp}) async {
    setState(() => lockFehler = empfangFehler = null);
    try {
      await st.setzeEmpfangsTakt(EmpfangsTakt.vonMinuten(minuten),
          verteiler: pushApp);
    } on PushException catch (e) {
      // KEIN VERTEILER: statt einer Fehlermeldung die Anleitung. Der Nutzer
      // hat nichts falsch gemacht — ihm fehlt eine App, und er kann nicht
      // wissen welche.
      if (!mounted) return;
      if (e.grund == PushHindernis.mehrereVerteiler) {
        final app = await _waehlePushApp();
        if (app != null && mounted) await _setzeEmpfangsTakt(minuten, pushApp: app);
      } else if (e.grund == PushHindernis.keinVerteiler) {
        // DIE VORIGE STUFE GILT WEITER: AppState.setzeEmpfangsTakt meldet erst
        // an und speichert dann, hier ist also noch nichts umgestellt. Bis
        // 22.12.2026 stand an dieser Stelle "aus" — wer die Anleitung nur
        // ansehen wollte, bekam danach keine Nachrichten mehr.
        setState(() => enroll = 'pushHilfe');
      } else {
        setState(() => empfangFehler = t('pushFailed'));
      }
    } catch (e) {
      if (mounted) setState(() => empfangFehler = '$e');
    }
  }

  /// Mehrere Push-Apps auf dem Handy: welche soll BitDM anstossen? Null heisst
  /// abgebrochen.
  Future<String?> _waehlePushApp() async {
    final apps = [
      for (final paket in await st.push?.verteiler() ?? const <String>[])
        (paket: paket, name: await FremdeApp.name(paket) ?? paket),
    ];
    if (!mounted) return null;
    return showDialog<String>(
      context: context,
      builder: (ctx) => Rueckfrage(
        key: const ValueKey('push-app-wahl'),
        backgroundColor: p.surf,
        scrollable: true,
        title: Text(t('n_meldungen.pushWahl'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final a in apps)
                Semantics(
                  button: true,
                  child: InkWell(
                    key: ValueKey('push-app-${a.paket}'),
                    onTap: () => Navigator.pop(ctx, a.paket),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(a.name, style: mono(size: 13.5, color: p.ink)),
                    ),
                  ),
                ),
            ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
        ],
      ),
    );
  }

  /// Was die gewaehlte Einstellung praktisch bedeutet.
  ///
  /// Ein Satz unter der Auswahl: wann etwas ankommt und was es kostet. Mehr
  /// steht in der Hilfe (hilfe.hintergrund, hilfe.push).
  String _empfangErklaerung() => switch (st.empfangsTakt) {
        EmpfangsTakt.aus => t('bgOffNote'),
        EmpfangsTakt.staendig => t('bgLiveNote'),
        EmpfangsTakt.viertelstunde => t('bg15Note'),
        EmpfangsTakt.stunde => t('bg60Note'),
        EmpfangsTakt.vierStunden => t('bg240Note'),
        EmpfangsTakt.push => t('bgPushNote'),
      };

  /// Wann am Rechner und im Browser etwas ankommt — ohne Wahl, weil es keine
  /// gibt. Und was die Sperre damit macht, denn das erraet niemand.
  List<Widget> _empfangAmRechner() {
    final frist = st.sperrfristAlsZahl;
    // Auf dem iPhone steht alles in dem einen Satz.
    final sperrt = !_aufIphone && st.faktoren.isNotEmpty && frist >= 0;
    return [
      settingCard(
          child: Column(
              key: const ValueKey('empfang-rechner'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            settingHead(t('n_sperre.empfangTitel'),
                t(imBrowser
                    ? st.webPushAn && st.webPushAngeboten
                        ? 'n_webtabs.empfangPush'
                        : 'n_sperre.empfangTab'
                    : _aufIphone
                        ? 'n_apple.empfangIphone'
                        : _amMac && st.einstellungen.menueleiste
                            ? 'n_apple.empfangMac'
                            : 'n_sperre.empfangFenster')),
            if (sperrt) ...[
              const SizedBox(height: 10),
              _hinweisKasten(
                  t(frist == 0
                      ? 'n_sperre.empfangSofort'
                      : 'n_sperre.empfangFrist'),
                  warnend: false),
            ],
          ])),
      if (_amMac) ...[
        const SizedBox(height: 3),
        toggleRow(
            t('n_apple.leiste'),
            sperrt
                ? t(frist == 0 ? 'n_apple.leisteSubSofort' : 'n_apple.leisteSubFrist')
                    .replaceFirst('{frist}', _fristWort(frist))
                : t('n_apple.leisteSub'),
            st.einstellungen.menueleiste,
            () => st.setzeEinstellungen(st.einstellungen
                .copyWith(menueleiste: !st.einstellungen.menueleiste))),
      ],
      if (st.webPushAngeboten) ..._webPushZeile(),
    ];
  }

  /// Die Sperrfrist ausgeschrieben, fuer einen Satz.
  String _fristWort(int sekunden) => t(sekunden <= 60 ? 'n_apple.frist60' : 'n_apple.frist300');

  /// "Melden, wenn BitDM geschlossen ist" im Browser. NUR DA, WO DER RELAY ES
  /// ANBIETET, und ab Werk aus. Der Satz darunter nennt den fremden Dienst beim
  /// Namen, bevor jemand einschaltet.
  List<Widget> _webPushZeile() {
    final w = st.webPush!;
    String text(String k) => t(k).replaceAll('{dienst}', w.dienst);
    final an = st.webPushAn;
    final fehlt = w.lage == WebPushLage.erstHomeBildschirm
        ? 'n_webtabs.pushHome'
        : st.faktoren.isEmpty
            ? 'n_webtabs.pushPasswort'
            : null;
    return [
      const SizedBox(height: 3),
      KeyedSubtree(
        key: const ValueKey('web-push'),
        child: fehlt != null && !an
            ? settingCard(child: settingHead(t('n_webtabs.pushTitel'), text(fehlt)))
            : toggleRow(
                t('n_webtabs.pushTitel'),
                [
                  text('n_webtabs.pushSub'),
                  if (st.einstellungen.ruheAn) t('n_webtabs.pushRuhe'),
                ].join(' '),
                an, () async {
                try {
                  await st.setzeWebPush(!an);
                } on WebPushException catch (e) {
                  _hinweisLang(text(e.grund == WebPushHindernis.keineErlaubnis
                      ? 'n_webtabs.pushVerboten'
                      : 'n_webtabs.pushGescheitert'));
                }
              }),
      ),
    ];
  }

  Widget geraeteZeile() {
    final n = st.eigeneGeraete.length;
    return KeyedSubtree(
      key: const ValueKey('einstellungen-geraete'),
      child: settingCard(
        onTap: () => zeigeGeraete(context, st, _geraeteStil),
        child: Row(children: [
          Expanded(
              child: settingHead(
                  t('geraeteTitel'),
                  n > 1
                      ? t('n_geraete.zeileMehr').replaceFirst('{n}', '$n')
                      : t('n_geraete.zeileEins'))),
          _weiterPfeil,
        ]),
      ),
    );
  }

  /// WAS IN WELCHER GRUPPE STEHT, und in welcher Reihenfolge. Jede Einstellung steht genau
  /// einmal hier; die Seite einer Gruppe und die Suche lesen dieselbe Liste
  /// (einst_uebersicht.dart). Eine neue gehoert mit anderen Woertern dafuer in texte/n_einst.dart.
  List<_EinstPunkt> _einstPunkte(String gruppe) {
    _EinstPunkt punkt(String id, String titel, List<Widget> Function() zeilen, {String? kopf}) =>
        _EinstPunkt(id, titel, zeilen, kopf: kopf, worte: '${t('n_einst.w_$id')} ${einstMehrWorte[lang]?[id] ?? ''}');
    return switch (gruppe) {
      'konto' => [
          punkt('id', t('myIdQr'), () => [_meineIdZeile()]),
          // DIE ZWOELF WOERTER, WEIT OBEN. Bis 22.12.2026 standen sie elf Wischer weiter unten,
          // und die Erinnerung sagte nur "in den Einstellungen".
          punkt('woerter', t('phraseShow'), () => [_woerterZeile()]),
          punkt('pruefen', t('n_einstieg.pruefen'), () => [_pruefZeile()]),
          punkt('aufteilen', t('n_einst.aufteilen'), () => [_aufteilenKarte()]),
          // GERAETE: ein zweites hinzufuegen oder ein verlorenes abmelden.
          if (st.hatGeraeteliste) punkt('geraete', t('geraeteTitel'), () => [geraeteZeile()]),
          punkt('bild', t('keyArt'), () => [_schluesselbildKarte()]),
        ],
      'sperre' => [
          punkt('methoden', t('n_einst.methoden'), _sperrTeile, kopf: t('n_einst.methoden')),
          // Die Frist erscheint erst, wenn es etwas zu sperren gibt.
          if (st.faktoren.isNotEmpty)
            punkt('frist', t('lockDelay'), () => [_fristKarte()], kopf: t('n_einst.wann')),
        ],
      'privat' => [
          punkt('selbst', t('selfDestruct'), () => [_selbstloeschenKarte()]),
          punkt('lesen', t('readReceipts'), () => [_lesebestaetigungZeile()]),
          punkt('tippen', t('typingSetting'), () => [_tippZeile()]),
          if (!kIsWeb) punkt('screenshot', t('screenshot'), () => [_screenshotZeile()]),
          // BLOCKIERT: wer hier steht, dessen Nachrichten und Anfragen
          // verwirft dieses Geraet still — und hier wird es aufgehoben.
          punkt('blockiert', t('blockieren.liste'), () => [blockiertKarte()]),
        ],
      'sicherung' => [
          punkt('sichern', t('backup'), () => [_sicherungKarte()]),
          punkt('erinnern', t('sicherung.erinnernTitel'), () => [_sicherungErinnernZeile()]),
        ],
      'notfall' => [
          punkt('panik', t('panic'), () => [panikZeile()], kopf: t('n_einst.jetzt')),
          punkt('panikwort', t('panicPw'), () => [_panikWortZeile()], kopf: t('n_einst.vorher')),
          punkt('fern', t('n_einst.fernloeschung'),
              () => _m3 != null ? _m3FernTeile() : [_fernloeschungKarte()]),
        ],
      'meldungen' => [
          if (_hinweiseAn == false)
            punkt('hinweise', t('n_meldungen.ausTitel'), () => [_hinweiseAus(wegklickbar: false), const SizedBox(height: 14)]),
          punkt('empfang', _nurAufAndroid ? t('bgReceive') : t('receiving'),
              () => !_nurAufAndroid
                  ? _empfangAmRechner()
                  : _m3 != null
                      ? _m3EmpfangTeile()
                      : [_empfangKarte()]),
          punkt('ruhe', _aufIphone ? t('n_apple.meldungenHand') : t('quietHours'), _ruheTeile),
        ],
      'chats' => [
          punkt('bilder', t('n_anhang.holenTitel'), () => [bilderHolenKarte()]),
          punkt('folgen', t('autoScroll'), () => [_folgenZeile()]),
          punkt('effekt', t('decryptFx'), () => [_effektZeile()]),
        ],
      'verbindung' => [
          // ZUERST DER TEST: wer hier landet, sucht meist einen Fehler.
          punkt('test', t('connTestRow'), () => [_testZeile()]),
          punkt('server', t('n_server.titel'), () => [_serverZeile()]),
          // TOR: alles, was zum Relay und ins Zwischenlager geht, ueber Orbot.
          // Nicht im Browser: der kann weder SOCKS noch .onion.
          if (!kIsWeb) punkt('tor', t('torTitle'), () => [_torZeile()]),
          punkt('tarn', t('coverTitle'), () => [_tarnZeile()]),
          // NUR WO ES FUNK GIBT. Der Nahbereich haengt vollstaendig am Kotlin-Kanal
          // `bitdm/nahfunk`; anderswo waeren es Schalter, die nichts schalten.
          if (_nurAufAndroid)
            punkt('naehe', t('nearby'), () => [
                  const SizedBox(height: 14),
                  if (_eigeneForm || _retro != null) ..._nahbereichTeile() else nahbereichBlock(),
                ]),
          // Wer es vom Android-Handy kennt, sucht es genau hier.
          if (_aufIphone) punkt('naehe', t('nearby'), () => [_naheAmIphone()], kopf: t('nearby')),
        ],
      'aussehen' => [
          punkt('sprache', t('language'), () => [_spracheKarte()]),
          punkt('thema', t('appearance'), () => [_themaKarte()]),
          // "Liquid Glass" wandert nicht; dann stuende hier ein Schalter ohne Wirkung.
          if (!_eigeneForm && _retro == null) punkt('wandern', t('themeDrift'), () => [_wandernKarte()]),
          // LESBARKEIT: Schriftgroesse und hoher Kontrast, siehe lesbar.dart.
          punkt('schrift', t('barrierefreiheit_darstellung.schrift_titel'), () => [_schriftKarte()],
              kopf: t('n_einst.lesbar')),
          punkt('kontrast', t('barrierefreiheit_darstellung.kontrast_titel'), () => [_kontrastZeile()]),
        ],
      _ => [
          // Version, Webseite, Nutzungsregeln (identitaet.dart).
          punkt('fassung', t('einstieg.ueberTitel'), () => [ueberBitdmBlock()]),
          if (st.update != null)
            punkt('update', t('n_update.titel'), _updateTeile, kopf: t('n_update.titel')),
        ],
    };
  }

  Widget _spracheKarte() => settingCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          settingHead(t('language'), ''),
          const SizedBox(height: 8),
          segmented(['en', 'de'], ['English', 'Deutsch'], lang, (v) {
            setState(() { lang = v; _setzeMeldetexte(); });
            // Gespeichert — bis 25.09.2026 vergass die App die Sprache bei
            // jedem Neustart.
            st.setzeEinstellungen(st.einstellungen.copyWith(sprache: v));
            unawaited(Fenster.sprache(v));
          }),
        ]));

  Widget _themaKarte() => settingCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          settingHead(
              t('appearance'),
              _apple == null
                  ? ''
                  : t(eigenesGlas
                      ? 'n_glas.folgt'
                      : appleHand
                      ? 'n_apple.folgtHand'
                      : 'n_apple.folgtMac')),
          const SizedBox(height: 10),
          themenWahl(),
        ]));

  Widget _wandernKarte() => settingCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            settingHead(t('themeDrift'), t('themeDriftSub')),
            const SizedBox(height: 8),
            segmented(['0', '1', '10', '60'], [t('off'), '1 min', '10 min', '1 h'],
                '${st.einstellungen.themaWandern}',
                (v) => st.setzeEinstellungen(
                    st.einstellungen.copyWith(themaWandern: int.parse(v)))),
        ]));

  Widget _schriftKarte() => settingCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          settingHead(t('barrierefreiheit_darstellung.schrift_titel'),
              t('barrierefreiheit_darstellung.schrift_hinweis')),
          const SizedBox(height: 8),
          segmented(schriftStufen, [
            t('barrierefreiheit_darstellung.schrift_normal'),
            t('barrierefreiheit_darstellung.schrift_gross'),
            t('barrierefreiheit_darstellung.schrift_sehrgross'),
          ], st.einstellungen.schriftGroesse,
              (v) => st.setzeEinstellungen(st.einstellungen.copyWith(schriftGroesse: v))),
        ]));

  Widget _kontrastZeile() => toggleRow(
            t('barrierefreiheit_darstellung.kontrast_titel'),
            t('barrierefreiheit_darstellung.kontrast_hinweis'),
            st.einstellungen.hoherKontrast,
            () => st.setzeEinstellungen(st.einstellungen.copyWith(
                hoherKontrast: !st.einstellungen.hoherKontrast)));

  List<Widget> _ruheTeile() => [
        // AUF DEM IPHONE MELDET NICHTS, also gibt es auch nichts ruhigzustellen. Statt eines
        // Schalters ohne Wirkung steht da, warum.
        if (_aufIphone)
          KeyedSubtree(
              key: const ValueKey('iphone-meldungen'),
              child: settingCard(
                  child: settingHead(t('n_apple.meldungenHand'), t('n_apple.meldungenHandSub'))))
        else
          toggleRow(
              t('quietHours'),
              [
                t('quietHoursSub'),
                if (st.webPushAn && st.webPushAngeboten) t('n_webtabs.pushRuhe'),
              ].join(' '),
              st.einstellungen.ruheAn,
            () => st.setzeEinstellungen(st.einstellungen.copyWith(ruheAn: !st.einstellungen.ruheAn))),
        if (st.einstellungen.ruheAn && !_aufIphone && _m3 != null) ...[
          const SizedBox(height: 3),
          _m3UhrZeile('quietFrom', st.einstellungen.ruheVon, () => _waehleRuhe(true)),
          const SizedBox(height: 3),
          _m3UhrZeile('quietTo', st.einstellungen.ruheBis, () => _waehleRuhe(false)),
        ] else if (st.einstellungen.ruheAn && !_aufIphone)
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 6, 11, 4),
            child: _knopfPaar(
                outlineBtn('${t('quietFrom')} ${_uhr(st.einstellungen.ruheVon)}',
                    () => _waehleRuhe(true), padding: const EdgeInsets.all(10)),
                outlineBtn('${t('quietTo')} ${_uhr(st.einstellungen.ruheBis)}',
                    () => _waehleRuhe(false), padding: const EdgeInsets.all(10))),
          ),
      ];

  Widget _effektZeile() => toggleRow(t('decryptFx'), t('decryptFxSub'), st.einstellungen.entschluesseln,
            () => st.setzeEinstellungen(st.einstellungen.copyWith(
                entschluesseln: !st.einstellungen.entschluesseln)));

  Widget _folgenZeile() => toggleRow(t('autoScroll'), t('autoScrollSub'), st.einstellungen.autoScroll,
            () => st.setzeEinstellungen(st.einstellungen.copyWith(
                autoScroll: !st.einstellungen.autoScroll)));

  List<Widget> _sperrTeile() => [
        ...zugriffsBlock(),
        // Nur, solange es stimmt: mit einer Sperre fragt BitDM ja.
        if (st.faktoren.isEmpty)
          _ausserhalb(_m3 != null
              ? _m3Fussnote(t('minOne'))
              : Padding(
                  padding: _apple == null
                      ? const EdgeInsets.only(top: 6)
                      : EdgeInsets.fromLTRB(mass(12, 16), 7, 12, 0),
                  child: Text(t('minOne'), style: mono(size: 10.5, color: p.dim)))),
        if (_aufIphone)
          _ausserhalb(Padding(
              padding: _apple == null
                  ? const EdgeInsets.fromLTRB(11, 6, 11, 0)
                  : const EdgeInsets.fromLTRB(16, 7, 12, 0),
              child: Text(t('n_apple.stickHand'),
                  key: const ValueKey('iphone-stick'), style: mono(size: 10.5, color: p.dim)))),
      ];

  Widget _fristKarte() => settingCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                settingHead(t('lockDelay'), ''),
                const SizedBox(height: 8),
                segmented(
                  const ['0', '60', '300', '-1'],
                  [t('delayNow'), t('delay1m'), t('delay5m'), t('delayNever')],
                  '${st.sperrfristAlsZahl}',
                  (v) => _setzeSperrfrist(int.parse(v)),
                ),
              ]));

  Widget _empfangKarte() =>
          settingCard(
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            settingHead(t('bgReceive'), ''),
            const SizedBox(height: 8),
            segmented(
              const ['0', '-2', '-1', '15', '60'],
              [t('bgOff'), t('bgPush'), t('bgLive'), t('bg15'), t('bg60')],
              '${st.empfangsTakt.minuten}',
              (v) => _setzeEmpfangsTakt(int.parse(v)),
            ),
            const SizedBox(height: 10),
            Text(_empfangErklaerung(),
                style: mono(size: 11, color: p.dim, height: 1.55)),

            for (final (luft, w) in _empfangSaetze()) ...[SizedBox(height: luft), w],
          ]));

  /// Was am Empfang gerade nicht stimmt oder zu wissen ist, jedes mit dem Abstand davor.
  List<(double, Widget)> _empfangSaetze() => [
        // Hier und nicht unter "Zugriff", wo es bis 25.12.2026 stand.
        if (empfangFehler != null) (10, _RolltInsBild(child: _hinweisKasten(empfangFehler!))),

        // Die Anleitung bleibt erreichbar, auch wenn Push schon laeuft:
        // ntfy kann nach einer Neuinstallation wieder auf seinem eigenen
        // Server stehen, und dann geht es ohne erkennbaren Grund nicht mehr.
        if (st.empfangsTakt.angestossen) (8, _pushAnleitungLink()),

        // DER WIDERSPRUCH, DEN DER NUTZER KENNEN MUSS: eine Sperre, die
        // sofort zugeht, macht Hintergrundempfang unmoeglich. Nicht aus
        // Bequemlichkeit — der Relay verlangt eine Unterschrift mit dem
        // Identitaetsschluessel, und der liegt hinter der Sperre.
        if (st.empfangsTakt.an && !st.empfangMoeglich)
          (
            10,
            _hinweisKasten(
                st.empfangsTakt.angestossen
                    ? '${t('bgConflict')} ${t('n_meldungen.anstossGesperrt')}'
                    : t('bgConflict'),
                warnend: false)
          )
        // Und die mildere Form davon: bei 1 oder 5 Minuten empfaengt die
        // App nur, bis die Frist um ist — sie verlaengert sich dafuer
        // nicht (AppState, "Sperren im Hintergrund").
        else if (st.empfangEndetMitFrist)
          (10, _hinweisKasten(t('bgUntilLock'), warnend: false)),

        // WAS GERADE NICHT GEHT, obwohl es eingestellt ist. Eine Wahl, die
        // still nicht gilt, ist schlimmer als keine.
        if (st.empfangsHindernis != null || (st.pushGestoert && st.empfangsTakt.angestossen))
          (
            10,
            KeyedSubtree(
              key: const ValueKey('empfang-hindernis'),
              child: _hinweisKasten(t(st.empfangsHindernis != null
                  ? 'n_meldungen.hindernis'
                  : st.pushFremd
                      ? (st.eigenerServer == null ? 'n_meldungen.pushFremd' : 'n_server.pushFremd')
                      : 'n_meldungen.pushGestoert')),
            )
          ),

        // AKKU-OPTIMIERUNG DER HERSTELLER (nur Android): Xiaomi, Samsung
        // u. a. beenden Apps im Hintergrund, auch mit Dienst. Das kann die
        // App nicht abstellen — nur der Mensch in den Systemeinstellungen.
        if (akkuHinweisZeigen(takt: st.empfangsTakt, android: _nurAufAndroid)) (10, _akkuHinweis()),
      ];

  Widget _pushAnleitungLink() {
    void auf() => setState(() {
          lockFehler = null;
          enroll = 'pushHilfe';
        });
    return _m3 != null
        ? Align(
            alignment: AlignmentDirectional.centerStart,
            child: M3Knopf(gross(t('pushGuideLink')), auf, ansage: t('pushGuideLink'), art: M3Art.getoent))
        : GestureDetector(
            onTap: auf,
            child: Text(gross(t('pushGuideLink')),
                style: mono(
                    size: 10, weight: FontWeight.w600, color: p.accLight, spacing: 1.2)),
          );
  }

  Widget _akkuHinweis() => _m3 != null
      ? _m3AkkuHinweis()
      : Container(
          key: const ValueKey('akku-hinweis'),
          width: double.infinity,
          padding: const EdgeInsets.all(Masse.innen),
          decoration: _deko(
              color: _apple?.fuellHauch ?? p.surf2,
              borderRadius: BorderRadius.circular(_apple == null ? 8 : 16),
              border: Border.all(color: p.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('empfang_hinweise.akkuTitel'),
                style: mono(size: 11.5, weight: FontWeight.w600, color: p.ink, height: 1.5)),
            const SizedBox(height: 4),
            Text(t('empfang_hinweise.akkuText'),
                style: mono(size: 11.5, color: p.muted, height: 1.5)),
            const SizedBox(height: 8),
            _kleinerKnopf(t('empfang_hinweise.akkuOeffnen'),
                () => FremdeApp.oeffneAkkuEinstellungen()),
          ]),
        );

  Widget _naheAmIphone() => KeyedSubtree(
              key: const ValueKey('iphone-nahbereich'),
              child: settingCard(
                  child: settingHead(t('n_apple.naheHand'), t('n_apple.naheHandSub'))));

  /// UNTER LINUX, AUF DEM IPHONE UND VOR macOS 27.3 GIBT ES DEN SCHUTZ NICHT
  /// ODER ER IST NICHT GEPRUEFT. Unter Linux stand bis 22.12.2026 ein
  /// Schalter auf "an", der nichts schaltete. Statt ihn wegzulassen, steht
  /// jetzt da, woran man ist — wer ihn vom Handy kennt, sucht ihn hier.
  Widget _screenshotZeile() => _screenshotSperreMoeglich
      ? toggleRow(t("screenshot"), t("screenshotSub"), st.einstellungen.blockScreenshots,
              () => st.setzeEinstellungen(st.einstellungen.copyWith(
                  blockScreenshots: !st.einstellungen.blockScreenshots)))
      : settingCard(
              child: settingHead(
                  t("screenshot"),
                  t(_aufIphone
                      ? st.vorschauVerbergen
                          ? 'n_apple.screenshotIphone'
                          : 'n_apple.screenshotIphoneOffen'
                      : _amMac
                          ? 'n_apple.screenshotMac'
                          : 'n_pcstart.keinScreenshotSchutz')));

  Widget _lesebestaetigungZeile() => toggleRow(t("readReceipts"), t('n_einst.leseSub'), st.einstellungen.readReceipts,
            () => st.setzeEinstellungen(st.einstellungen.copyWith(
                readReceipts: !st.einstellungen.readReceipts)));

  Widget _tippZeile() => toggleRow(t("typingSetting"), t('n_einst.tippSub'), st.einstellungen.tippAnzeige,
            () => st.setzeEinstellungen(st.einstellungen.copyWith(
                tippAnzeige: !st.einstellungen.tippAnzeige)));

  Widget _selbstloeschenKarte() => settingCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          settingHead(t('selfDestruct'), t('n_einst.selbstSub')),
          const SizedBox(height: 8),
          segmented(["off", "1h", "24h", "7d"], [t("off"), t("h1"), t("h24"), t("d7")],
              _fristSchluessel,
              (v) => st.setzeEinstellungen(st.einstellungen.copyWith(
                  messageLifetime: _fristen[v], loescheLebensdauer: _fristen[v] == null))),
        ]));

  /// FERNLOESCHUNG: gemeinsam koennen Vertrauenskontakte dieses Geraet
  /// loeschen lassen (k von n, 24 Stunden, 10 Minuten Countdown).
  Widget _fernloeschungKarte() => settingCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          settingHead(t('n_einst.fernloeschung'), t('wipeSub')),
          const SizedBox(height: 8),
          outlineBtn(st.fernloeschung.an && _genugVertraute
                  ? t('wipeOn').replaceFirst('{k}', '${st.fernloeschung.schwelle}')
                      .replaceFirst('{n}', '${st.fernloeschung.vertraute.length}')
                  // "An (2 von 1 Kontakten)" stand da bis 25.12.2026.
                  : t(st.fernloeschung.an ? 'n_notfall.aendern' : 'wipeSetup'),
              _richteFernloeschungEin, padding: const EdgeInsets.all(9)),
          // Etwa, weil ein Vertrauter aus den Kontakten entfernt wurde.
          if (st.fernloeschung.an && !_genugVertraute) ...[
            const SizedBox(height: 8),
            _hinweisKasten(t('n_notfall.fernZuWenige')),
          ],
          const SizedBox(height: 10),
          // DAS CODEWORT: statt /wipe schreibt ein Vertrauenskontakt das
          // vereinbarte Wort. Angezeigt wird nur, OB es gesetzt ist — das
          // Wort selbst steht nirgends mehr (fern_codewort.dart).
          Text(t('wipeCode'), style: mono(size: 12, weight: FontWeight.w600, color: p.ink)),
          const SizedBox(height: 3),
          Text(st.fernCodewortGesetzt ? t('wipeCodeIsSet') : t('wipeCodeNone'),
              key: const ValueKey('codewort-stand'),
              style: mono(size: 11, color: p.dim, height: 1.45)),
          const SizedBox(height: 6),
          if (st.fernCodewortGesetzt)
            _knopfPaar(
                outlineBtn(t('wipeCodeChange'), _richteCodewortEin,
                    accent: false, padding: const EdgeInsets.all(9)),
                outlineBtn(t('wipeCodeRemove'), _entferneCodewort,
                    accent: false, padding: const EdgeInsets.all(9)))
          else
            outlineBtn(t('wipeCodeSet'), _richteCodewortEin,
                accent: false, padding: const EdgeInsets.all(9)),
        ]));

  /// Die zwoelf Woerter in Teile zerlegt (Shamir, core/crypto/teilgeheimnis.dart). Einige
  /// zusammen stellen die Identitaet wieder her, einer allein verraet nichts.
  ///
  /// HIESS BIS 25.12.2026 "Vertrauenskontakte", und direkt darueber stand "Fernloeschung durch
  /// Vertrauenskontakte": zwei verschiedene Dinge mit demselben Namen.
  Widget _aufteilenKarte() => settingCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          settingHead(t('n_einst.aufteilen'), t('trustSub')),
          const SizedBox(height: 8),
          outlineBtn(t('trustCreate'), _erzeugeTeile, padding: const EdgeInsets.all(9)),
        ]));

  Widget _torZeile() => toggleRow(t('torTitle'), t(_aufIphone ? 'n_apple.torIphone' : 'torSub').replaceFirst('{port}', '${st.einstellungen.torPort}'),
              st.einstellungen.tor,
              () => st.setzeEinstellungen(st.einstellungen.copyWith(tor: !st.einstellungen.tor)));

  Widget _tarnZeile() => toggleRow(t('coverTitle'), t('coverSub'), st.einstellungen.tarnverkehr,
            () => st.setzeEinstellungen(st.einstellungen.copyWith(tarnverkehr: !st.einstellungen.tarnverkehr)));

  /// SICHERUNG: Kontakte, Gruppen und Verlauf als verschluesselte Datei,
  /// die nur mit den zwoelf Woertern aufgeht. Zwei Knoepfe, weil es zwei
  /// Wege sind, und die Erklaerung darunter sagt, was NICHT darin ist.
  /// Beide Wege stehen in sicherung_ablauf.dart — die Karten ueber der
  /// Chatliste rufen dieselben auf.
  Widget _sicherungKarte() => settingCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          settingHead(t('backup'), t('sicherung.untertitel')),
          // Auch hier und nicht nur im Dialog: den gibt es im Browser nicht.
          Text(t('n_zustellung.sicherungOhne'), style: _zeilenText),
          const SizedBox(height: 8),
          _knopfPaar(
              outlineBtn(t('backupCreate'),
                  st.sicherungLaeuftEin ? null : () => unawaited(_sicherungErstellen()),
                  padding: const EdgeInsets.all(9)),
              outlineBtn(t('backupRestore'),
                  st.sicherungLaeuftEin ? null : () => unawaited(_sicherungEinspielen()),
                  accent: false, padding: const EdgeInsets.all(9))),
          if (st.sicherungLaeuftEin) ...[
            const SizedBox(height: 6),
            _sicherungLaeuft(),
          ] else if (st.letzterFehler == 'sicherungPasstNicht') ...[
            const SizedBox(height: 6),
            Text(t('backupWrong'), style: mono(size: 11.5, color: p.tintInk, height: 1.4)),
          ],
        ]));

  /// DIE ERINNERUNG: einmal nach 7 Tagen ohne Sicherung eine Karte ueber
  /// der Chatliste. Nur hier, nur auf diesem Geraet.
  Widget _sicherungErinnernZeile() => toggleRow(t('sicherung.erinnernTitel'), t('sicherung.erinnernSub'),
            st.einstellungen.sicherungErinnern,
            () => st.setzeEinstellungen(st.einstellungen.copyWith(
                sicherungErinnern: !st.einstellungen.sicherungErinnern)));

  /// DAS PANIK-WORT (frueher "Panik-Passwort"; ein Wort oder Satz). Ohne Sperre fragt die App
  /// nach nichts, und das Wort haette keinen Ort, an dem man es eingeben koennte. Bis 25.12.2026
  /// fehlte die Zeile dann ganz, und niemand erfuhr, warum: jetzt steht da, was noetig ist, und
  /// ein Tippen fuehrt hin.
  Widget _panikWortZeile() => st.sichtbareFaktoren.isEmpty
      ? KeyedSubtree(
          key: const ValueKey('panikwort-braucht-sperre'),
          child: settingCard(
            onTap: () => go('set-sperre'),
            child: Row(children: [
              Expanded(child: settingHead(t('panicPw'), t('n_einst.panikBraucht'))),
              const SizedBox(width: 8),
              _weiterPfeil,
            ]),
          ),
        )
      : toggleRow(t('panicPw'), t('panicPwSub'), st.hatPanikPasswort,
              () async {
                // Das Panik-Passwort ist Teil der Sperre: erst ausweisen.
                if (!await frischBestaetigt()) return;
                if (st.hatPanikPasswort) {
                  await st.entfernePanikPasswort();
                } else {
                  await _richtePanikPasswortEin();
                }
              });

  Widget _testZeile() => settingCard(
            onTap: () {
              go('test');
              st.verbindungPruefen();
            },
            child: Row(children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t('connTestRow'),
                          style: _zeilenTitel),
                      if (_m3 == null) const SizedBox(height: 2),
                      Text(t('connTestRowSub'), style: _zeilenText),
                    ]),
              ),
              _weiterPfeil,
            ]));

  Widget _meineIdZeile() => settingCard(
          onTap: () => go('id'),
          child: _m3 != null && _grosseSchrift
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('myIdQr'), style: _zeilenTitel),
                  Text(shortId(meineAdresseAnzeige), style: _alsKennung(_zeilenText)),
                ])
              : Row(children: [
            // Expanded: auf Deutsch ist die Beschriftung laenger, und die Zeile
            // lief bei 420 Punkten Breite um 38 ueber (Widget-Test 25.09.2026).
            Expanded(child: Text(t('myIdQr'), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: _zeilenTitel)),
            const SizedBox(width: 8),
            Flexible(
              // BEI GROSSER SCHRIFT teilen sich beide die Zeile; sonst bleibt die ID, wie sie ist.
              flex: _grosseSchrift ? 1 : 0,
              child: Text(shortId(meineAdresseAnzeige),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _alsKennung(doto(size: 12.5, weight: FontWeight.w600, color: p.dim, spacing: 0.8))),
            ),
            const SizedBox(width: 8),
            _weiterPfeil,
          ]),
        );

  /// DAS SCHLUESSELBILD. Hier stand bis 25.09.2026 ein erfundener
  /// "Fingerabdruck" ('b7d2 4e10 9af3') — derselbe Fehler, den die
  /// Pruefnummer im Verschluesselungsblatt schon hinter sich hatte: er sah
  /// nach Sicherheit aus und war keine. Das Bild entsteht aus der eigenen
  /// Adresse, und die Kontakte sehen fuer diesen Schluessel dasselbe.
  Widget _schluesselbildKarte() => settingCard(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SchluesselbildAnsicht(schluessel: st.meineAdresse, farbe: p.accLight, leer: p.line, punkt: 7, beschriftung: t('keyArtLabel')),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('keyArt'), style: _zeilenTitel),
            if (_m3 == null) const SizedBox(height: 3),
            Text(t('keyArtSelf'),
                style: _m3 != null ? _zeilenText : mono(size: 10.5, color: p.dim, height: 1.45)),
          ])),
        ]));

  /// Die folgenreichste Zeile der App. Keine settingCard (eigene Warnfarben), und sie sagt der
  /// Vorlesefunktion, dass sie ein Knopf ist.
  Widget panikZeile() => _apple != null
      ? _appleZeile(
              Row(children: [
                Zeichen('exclamationmark.octagon.fill', groesse: 17, farbe: _apple!.rot),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t('panic'), style: _zeilenTitel.copyWith(color: _apple!.rotText)),
                    const SizedBox(height: 2),
                    Text(t('panicSub'), style: mono(size: 11, color: p.dim, height: 1.4)),
                  ]),
                ),
              ]),
              () => setState(() => panic = true))
      : _m3 != null
      ? _m3PanikZeile(() => setState(() => panic = true))
      : _retro != null
      ? _retroPanikZeile(() => setState(() => panic = true))
      : Semantics(container: true, button: true, child: _Bedienbar(
          imFenster: _imFenster,
          onTap: () => setState(() => panic = true),
          bau: (ueber, fokus) => GestureDetector(
            onTap: () => setState(() => panic = true),
            child: Container(
              // Wie die Karten darueber; sonst nur so breit wie ihr Text.
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: _deko(color: p.tint, borderRadius: BorderRadius.circular(8), border: Border.all(color: ueber || fokus ? p.accHover : p.tintLine)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('panic'), style: TextStyle(fontSize: 13.5, color: p.tintInk)),
                Text(t('panicSub'), style: mono(size: 11, color: p.muted, height: 1.4)),
              ]),
            ),
          ),
        ));

  /// Die Anleitung fuer den Anstoss-Verteiler.
  ///
  /// WARUM DAS EINE EIGENE SEITE BRAUCHT: der Nutzer muss in einer ANDEREN App
  /// eine Einstellung finden, und zwar VOR dem Einschalten hier. Wer das in
  /// einen Satz packt, schickt ihn suchen. Die Menuepunkte stehen deshalb
  /// woertlich da, in der Reihenfolge, in der sie vorkommen.
  ///
  /// DIE REIHENFOLGE IST NICHT KOSMETISCH: ntfy baut die Anstoss-Adresse beim
  /// Anmelden aus dem eingestellten Standardserver. Wer erst hier einschaltet,
  /// bekommt eine Adresse auf ntfy.sh — und BitDM lehnt sie ab, weil der Relay
  /// nur den eigenen Push-Server annimmt. Warum, steht in der Hilfe (hilfe.push).
  Widget pushHilfeModal() {
    return scrim(
      titel: t('pushGuideTitle'),
      onTapOutside: _schliesseBlatt,
      sheetCard(children: [
        Center(
            child: Container(
                width: 36,
                height: 3,
                decoration: _deko(
                    color: p.line, borderRadius: BorderRadius.circular(99)))),
        const SizedBox(height: 11),
        h2(t('pushGuideTitle'), size: 20),
        const SizedBox(height: 8),
        Text(t('empfang_hinweise.pushKurz'),
            style: mono(size: 12, color: p.muted, height: 1.55)),
        const SizedBox(height: 16),

        _schritt(1, t('pushStep1'), t('pushStep1Sub'), knoepfe: [
          _kleinerKnopf('F-Droid',
              () => _oeffneLink('https://f-droid.org/packages/io.heckel.ntfy/')),
          _kleinerKnopf('Play Store',
              () => _oeffneLink('https://play.google.com/store/apps/details?id=io.heckel.ntfy')),
        ]),

        _schritt(2, t('pushStep2'), t('pushStep2Sub'), knoepfe: [
          _kleinerKnopf(t('copy'), () {
            Clipboard.setData(const ClipboardData(text: pushBasis));
            setState(() => copied = true);
            Future.delayed(const Duration(milliseconds: 1400), () {
              if (mounted) setState(() => copied = false);
            });
          }),
          _kleinerKnopf(t('pushOpenNtfy'), () async {
            final da = await FremdeApp.oeffne(FremdeApp.ntfy);
            if (mounted) setState(() => lockFehler = da ? null : t('pushNoNtfy'));
          }),
        ]),

        if (lockFehler != null) ...[
          _RolltInsBild(child: _hinweisKasten(lockFehler!)),
          const SizedBox(height: 14),
        ],

        // Die Adresse zum Abtippen, falls das Kopieren nicht ankommt.
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          margin: EdgeInsets.only(left: _m3 != null ? 48 : 32, bottom: 14),
          decoration: _deko(
              color: p.surf2,
              borderRadius: BorderRadius.circular(_m3 != null ? 12 : 6),
              border: Border.all(color: p.line)),
          child: Text(copied ? t('copied') : pushBasis,
              style: mono(size: 12, color: copied ? p.accLight : p.ink)),
        ),

        _schritt(3, t('pushStep3'), t('pushStep3Sub')),
        _schritt(4, t('pushStep4'), t('pushStep4Sub')),

        _mehrDazuImFenster(context, 'push'),
        const SizedBox(height: 14),

        outlineBtn(t('close'), _schliesseBlatt,
            padding: EdgeInsets.all(_m3 != null ? 12 : 11)),
      ]),
    );
  }

  String _uhr(int minuten) =>
      '${(minuten ~/ 60).toString().padLeft(2, '0')}:${(minuten % 60).toString().padLeft(2, '0')}';
}
