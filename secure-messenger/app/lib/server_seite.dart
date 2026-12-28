// server_seite.dart — an welchem Server BitDM haengt: ansehen, einen anderen
// pruefen, umschalten, zurueck (docs/EIGENER-SERVER.md).
//
// EIGENE DATEI wie geraete_seite.dart: in home/ haengt nur eine Zeile, die
// hierher zeigt, und im Einstieg [ServerKnopf].
//
// NUR EIN MENSCH STELLT UM, und zwar hier. Ein Link, eine Nachricht oder ein
// gescannter Code kann das nicht: der Code fuellt das Feld, sonst nichts.
// Umschalten geht erst nach einer Pruefung und noch einer Frage.

import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart' hide showDialog, ConnectionState;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import 'app_state.dart';
import 'core/browser/im_browser.dart';
import 'core/fenster.dart' show FremdeApp;
import 'core/freund_einladen.dart';
import 'core/messenger_core.dart' show ConnectionState;
import 'core/net/eigener_server.dart';
import 'core/net/server_pruefung.dart';
import 'geraete_seite.dart' show GeraeteStil;
import 'kamera_foto_screen.dart' show kameraFotoMoeglich;
import 'oberflaeche/apple_stil.dart';
import 'oberflaeche/apple_teile.dart';
import 'oberflaeche/eingabetaste.dart' show ausfuellen;
import 'oberflaeche/m3_fenster.dart';
import 'oberflaeche/m3_stil.dart';
import 'oberflaeche/m3_teile.dart';
import 'oberflaeche/retro_stil.dart' show RetroStil;
import 'qr_scan_screen.dart';

/// Fuer den ersten Schritt des Einstiegs: ein leiser Knopf, der die Wahl
/// oeffnet, BEVOR sich BitDM zum ersten Mal irgendwo anmeldet. Ist einer
/// gewaehlt, steht er da. Im Browser nichts: dort gibt es keine Wahl.
class ServerKnopf extends StatelessWidget {
  const ServerKnopf({super.key, required this.st, required this.stil});

  final AppState st;
  final GeraeteStil stil;

  @override
  Widget build(BuildContext context) => imBrowser
      ? const SizedBox.shrink()
      : ListenableBuilder(
          listenable: st,
          builder: (context, _) {
            final s = st.eigenerServer;
            return Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: const ValueKey('server-beim-start'),
                // Links buendig mit dem Text darueber, aber 48 hoch.
                style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: RetroStil.verweisInnen(context)),
                onPressed: () => unawaited(zeigeServer(context, st, stil)),
                child: Text(
                    s == null
                        ? stil.t('n_server.knopf')
                        : stil.t('n_server.knopfMit').replaceFirst('{server}', s.name),
                    style: stil.text(11.5, s == null ? stil.p.muted : stil.p.accLight)),
              ),
            );
          },
        );
}

/// Die Wahl als Fenster.
Future<void> zeigeServer(BuildContext context, AppState st, GeraeteStil stil) =>
    showDialog<void>(
      context: context,
      useSafeArea: M3Stil.von(context) == null,
      builder: (ctx) => Rueckfrage(
        key: const ValueKey('server-dialog'),
        backgroundColor: stil.p.surf,
        // Mitsamt dem Titel rollbar: quer mit Tastatur bliebe sonst kein Platz
        // fuer das Feld, und der Knopf darunter laege hinter ihr.
        scrollable: true,
        vollbild: true,
        title: Text(stil.t('n_server.titel'), style: stil.titel(17, stil.p.ink)),
        content: SizedBox(width: 380, child: _ServerInhalt(st: st, stil: stil)),
        actions: [
          TextButton(
              key: const ValueKey('server-schliessen'),
              onPressed: () => Navigator.pop(ctx),
              child: Text(stil.t('close'), style: stil.text(12.5, stil.p.muted))),
        ],
      ),
    );

class _ServerInhalt extends StatefulWidget {
  const _ServerInhalt({required this.st, required this.stil});

  final AppState st;
  final GeraeteStil stil;

  @override
  State<_ServerInhalt> createState() => _ServerInhaltState();
}

class _ServerInhaltState extends State<_ServerInhalt> {
  final _adresse = TextEditingController();

  /// Was gerade laeuft: 'pruefen' oder 'umschalten'.
  String? _laeuft;
  ServerErgebnis? _ergebnis;

  /// Ein Satz unter dem Feld, und ob er warnt.
  String? _satz;
  bool _warnt = false;

  AppState get st => widget.st;
  GeraeteStil get stil => widget.stil;
  String t(String k) => stil.t(k);

  @override
  void initState() {
    super.initState();
    _adresse.addListener(_geaendert);
  }

  @override
  void dispose() {
    _adresse.dispose();
    super.dispose();
  }

  String _geprueft = '';

  /// Das Ergebnis gilt nur fuer die Adresse, die geprueft wurde.
  void _geaendert() {
    if (_adresse.text == _geprueft) return;
    _geprueft = _adresse.text;
    if (_ergebnis == null && _satz == null) return;
    setState(() => _ergebnis = _satz = null);
  }

  void _sage(String satz, {bool warnt = true}) {
    if (!mounted) return;
    setState(() {
      _satz = satz;
      _warnt = warnt;
    });
  }

  Future<void> _scanne() async {
    bool passt(String s) => EigenerServer.lies(s).server != null;
    final code = await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => QrScanScreen(
        titel: t('n_server.scannen'),
        hinweis: t('n_server.scanHinweis'),
        keineKamera: t('scanNoCamera'),
        abbrechen: t('cancel'),
        keinZugriff: t('n_einladen.scanKeinZugriff'),
        fremderCode: t('n_server.scanFremd'),
        istGueltig: passt,
      ),
    ));
    final s = code == null ? null : EigenerServer.lies(code).server;
    if (s != null && mounted) _adresse.text = s.adresse;
  }

  Future<void> _pruefe() async {
    if (_laeuft != null) return;
    FocusScope.of(context).unfocus();
    final (:server, :fehler) = EigenerServer.lies(_adresse.text);
    if (server == null) return _sage(t('n_server.${fehler!.name}'));
    final jetzt = st.eigenerServer;
    if (st.istMitgeliefert(server)) {
      // Nichts zu pruefen: den bringt die App mit.
      if (jetzt == null) return _sage(t('n_server.schonDa'), warnt: false);
      return _schalteUm(null);
    }
    if (server.relay == jetzt?.relay) {
      return _sage(t('n_server.schonDa'), warnt: false);
    }
    setState(() {
      _laeuft = 'pruefen';
      _ergebnis = _satz = null;
    });
    final text = _adresse.text;
    final e = await st.pruefeServerAdresse(server);
    if (!mounted) return;
    setState(() {
      _laeuft = null;
      if (_adresse.text == text) _ergebnis = e;
    });
  }

  /// [e] ist das Ergebnis der Pruefung, null heisst zurueck.
  Future<void> _schalteUm(ServerErgebnis? e) async {
    if (_laeuft != null) return;
    final name = e?.server.name ?? st.mitgelieferterServer;
    if (st.hatIdentitaet) {
      if (st.updateHindernis case final h?) {
        return _sage(t('n_server.gehtNicht')
            .replaceFirst('{grund}', t('n_update.grund_${h.name}')));
      }
    }
    if (!await _frage(name) || !mounted) return;
    // Mit App-Sperre fragt BitDM hier nach ihr: ein entsperrtes Handy in
    // fremder Hand soll nicht an einem fremden Server landen.
    if (st.hatIdentitaet &&
        !await (stil.frischBestaetigt?.call() ?? Future<bool>.value(true))) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _laeuft = 'umschalten';
      _satz = null;
    });
    String satz;
    var ging = true;
    try {
      await st.stelleServerUm(e?.server);
      satz = t('n_server.fertig').replaceFirst('{server}', name);
    } catch (_) {
      ging = false;
      satz = t('n_server.fehler');
    }
    if (!mounted) return;
    setState(() {
      _laeuft = null;
      if (ging) {
        _ergebnis = null;
        _geprueft = '';
        _adresse.clear();
      }
      _satz = satz;
      _warnt = !ging;
    });
  }

  Future<bool> _frage(String name) async {
    final dateien = st.nochNichtGeladen;
    final p = stil.p;
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => Rueckfrage(
            key: const ValueKey('server-frage'),
            backgroundColor: p.surf,
            scrollable: true,
            // In "Material" bricht die Adresse nicht mitten durch. Eine sehr lange doch: so klein, dass
            // sie passt, laese sie niemand mehr, und sie ist hier das Wichtigste.
            title: M3Stil.von(context) != null && name.length <= 28
                ? M3Worte(t('n_server.frageTitel').replaceFirst('{server}', name),
                    stil: M3Schrift.kopfKlein(M3Stil.fest(context).s.onSurface))
                : Text(t('n_server.frageTitel').replaceFirst('{server}', name),
                    style: stil.titel(16, p.ink)),
            // NUR DIE FOLGE. Alles Weitere steht in der Hilfe (eigenserver); nur
            // was nach vierzehn Tagen weg waere, gehoert hierher.
            content: Text(
                [
                  t(st.hatIdentitaet ? 'n_server.frage' : 'n_server.frageNeu'),
                  if (dateien > 0)
                    t('n_server.frageDateien').replaceFirst('{n}', '$dateien'),
                ].join('\n\n'),
                key: const ValueKey('server-frage-satz'),
                style: stil.text(13, p.ink)),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(t('cancel'), style: stil.text(12.5, p.muted))),
              TextButton(
                  key: const ValueKey('server-frage-ja'),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(t('n_server.umschalten'),
                      style: stil.text(12.5, p.accLight, fett: true))),
            ],
          ),
        ) ??
        false;
  }

  /// Der gewoehnliche Einladungstext, und davor, an welchem Server ich bin.
  /// DER LINK BLEIBT, WIE ER IST: so liest ihn jede Fassung von BitDM.
  Future<void> _teile(EigenerServer s) async {
    final lang = st.einstellungen.sprache ??
        (WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'de'
            ? 'de'
            : 'en');
    final text = '${t('n_server.teilenZeile').replaceFirst('{server}', s.adresse)}\n\n'
        '${einladungsText(st.meineAdresse, lang)}';
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      if (!await FremdeApp.teile(text, titel: t('n_server.teilen'))) {
        _sage(t('shareFailed'));
      }
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } on Object {
      return _sage(t('freund_einladen.kopierFehler'));
    }
    _sage(t('freund_einladen.kopiert'), warnt: false);
  }

  String _befundText(ServerErgebnis e) => [
        t('n_server.b_${e.befund.name}'),
        // NUR, WAS FEHLT. Ohne Push sieht BitDM selbst nach; dass es so ist,
        // steht unter "Meldungen", wenn jemand Push eingeschaltet hat.
        if (e.gut && !e.anhaenge) t('n_server.anhaengeWeg'),
      ].join(' ');

  Widget _angesagt(Widget kind, {Key? key}) =>
      Semantics(key: key, container: true, liveRegion: true, child: kind);

  Widget _knopf(String key, String text, VoidCallback? tu,
      {bool betont = false, bool dreht = false, bool haupt = false, String? zeichen}) {
    if (M3Stil.von(context) != null) {
      return M3Knopf(text, _laeuft == null ? tu : null,
          key: ValueKey(key),
          art: haupt || betont ? M3Art.gefuellt : M3Art.getoent,
          klein: !haupt,
          breit: haupt,
          laeuft: dreht,
          zeichen: zeichen);
    }
    final p = stil.p;
    final inhalt = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dreht) ...[
            SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: p.muted)),
            const SizedBox(width: 10),
          ],
          Flexible(
              child: Text(text,
                  textAlign: TextAlign.center,
                  style: stil.text(12.5, betont ? p.accLight : p.muted, fett: betont))),
        ]);
    return OutlinedButton(
        key: ValueKey(key),
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: _laeuft == null ? tu : null,
        child: inhalt);
  }

  /// Ob BitDM gerade an seinem Server haengt. Im Einstieg gibt es noch keine Verbindung.
  String? get _stand {
    if (!st.hatIdentitaet || st.einstellungen.nurNahbereich) return null;
    final eigener = st.eigenerServer;
    return t(eigener != null && eigener.onion && !st.einstellungen.tor
        ? 'n_server.torNoetig'
        : switch (st.verbindung) {
            ConnectionState.online => 'n_server.verbunden',
            ConnectionState.connecting => 'n_server.verbindet',
            _ => 'n_server.getrennt',
          });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: st,
        builder: (context, _) {
          final p = stil.p;
          if (imBrowser) {
            return Text(t('n_server.imBrowser'),
                key: const ValueKey('server-im-browser'),
                style: stil.text(12.5, p.ink));
          }
          final eigener = st.eigenerServer;
          final e = _ergebnis;
          final m3 = M3Stil.von(context) != null;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (m3)
                M3Eintrag(
                    key: const ValueKey('server-jetzt'),
                    vorn: const M3Kreis('safari'),
                    titel: st.serverName,
                    unter: _stand ?? '')
              else
              Container(
                key: const ValueKey('server-jetzt'),
                padding: const EdgeInsets.all(10),
                decoration: GeraeteStil.kasten(
                    context, p.surf2, 6, eigener == null ? p.line : p.accent),
                child: MergeSemantics(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(st.serverName, style: stil.text(14, p.ink, fett: true)),
                    if (_stand case final wie?) Text(wie, style: stil.text(11.5, p.muted)),
                  ]),
                ),
              ),
              SizedBox(height: m3 ? 24 : 14),
              mitFeldnamen(
                  context,
                  t('n_server.feld'),
                  TextField(
                    autofillHints: ausfuellen,
                    key: const ValueKey('server-adresse'),
                    controller: _adresse,
                    enabled: _laeuft == null,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.go,
                    style: stil.text(13.5, p.ink),
                    decoration: AppleStil.von(context) == null
                        ? InputDecoration(
                            labelText: t('n_server.feld'),
                            hintText: t('n_server.beispiel'))
                        : InputDecoration(hintText: t('n_server.beispiel')),
                    onSubmitted: (_) => unawaited(_pruefe()),
                  )),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: m3 ? 0 : 8, children: [
                _knopf(
                    'server-pruefen',
                    t(_laeuft == 'pruefen' ? 'n_server.prueft' : 'n_server.pruefen'),
                    () => unawaited(_pruefe()),
                    betont: e?.gut != true,
                    dreht: _laeuft == 'pruefen'),
                if (kameraFotoMoeglich(imBrowser: imBrowser))
                  _knopf('server-scannen', t('n_server.scannen'), () => unawaited(_scanne()),
                      zeichen: 'qrcode'),
              ]),
              if (e != null) ...[
                const SizedBox(height: 12),
                _angesagt(stil.hinweis(_befundText(e), warnend: !e.gut),
                    key: ValueKey('server-befund-${e.befund.name}')),
                if (e.gut) ...[
                  const SizedBox(height: 10),
                  _knopf(
                      'server-umschalten',
                      t(st.hatIdentitaet ? 'n_server.umschalten' : 'n_server.nehmen'),
                      () => unawaited(_schalteUm(e)),
                      betont: true,
                      haupt: true,
                      dreht: _laeuft == 'umschalten'),
                ],
              ],
              if (_satz case final s?) ...[
                const SizedBox(height: 12),
                _angesagt(stil.hinweis(s, warnend: _warnt), key: const ValueKey('server-satz')),
              ],
              if (eigener != null) ...[
                const SizedBox(height: 18),
                if (st.hatIdentitaet) ...[
                  _knopf('server-teilen', t('n_server.teilen'), () => unawaited(_teile(eigener))),
                  const SizedBox(height: 8),
                ],
                _knopf(
                    'server-zurueck',
                    t('n_server.zurueck')
                        .replaceFirst('{server}', st.mitgelieferterServer),
                    () => unawaited(_schalteUm(null)),
                    dreht: _laeuft == 'umschalten' && e == null),
              ],
              // Nicht vor dem Anlegen der Identitaet: dort soll nichts vom ersten Schritt wegfuehren.
              if (st.hatIdentitaet)
                if (stil.mehrDazu case final mehr?) ...[
                  const SizedBox(height: 10),
                  mehr(context, 'eigenserver'),
                ],
            ],
          );
        },
      );
}
