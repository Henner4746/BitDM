// einladen_blatt.dart — das Blatt "Freund einladen": QR-Code mit dem
// Einladungslink, teilen, als Bild speichern.
//
// Aufgerufen ueber _HomeState.freundEinladen() (identitaet.dart), aus "Meine
// ID" und aus "Kontakt hinzufügen". EIGENE DATEI UND KEIN part von home.dart:
// alles, was es braucht, steht im AppState und in [anzeigeThema].
//
// IM QR-CODE STEHT DER LINK, nicht die nackte ID wie unter "Meine ID". Wer
// BitDM noch nicht hat, haelt seine gewoehnliche Kamera darauf und landet auf
// der Einladungsseite, die beim Einrichten hilft. Der Code unter "Meine ID"
// bleibt die nackte ID, weil 2.0.0 bis 2.2.0 beim Scannen nichts anderes
// annehmen.

import 'dart:async';
import 'dart:io' show File, Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/browser/browser_zugang.dart';
import '../../core/einladung.dart';
import '../../core/einladung_bild.dart';
import '../../core/fenster.dart';
import '../../core/freund_einladen.dart';
import '../../core/qr_bild.dart';
import '../../core/zwischenordner.dart';
import '../../data.dart';
import '../../masse.dart';
import '../../themen.dart';
import '../app_thema.dart';
import '../apple_teile.dart';
import '../lesbar.dart';
import '../m3_stil.dart';
import '../m3_teile.dart';
import '../systemschrift.dart';

/// Oeffnet das Blatt. Ohne eigene ID geschieht nichts: dann gibt es nichts,
/// wozu man einladen koennte.
///
/// [perMail] oeffnet einen Mailentwurf und sagt, ob das ging; ohne ihn gibt es
/// den Knopf nicht (Android: dort steht Mail im Teilen-Dialog).
///
/// Rueckgabe: ob hier etwas geteilt, verschickt oder gespeichert wurde. Wer
/// nur nachgesehen hat, wartet auf keine Antwort.
Future<bool> zeigeEinladenBlatt(BuildContext context, AppState st,
    {Future<bool> Function()? perMail}) async {
  if (st.meineAdresse.isEmpty) return false;
  var benutzt = false;
  await zeigeBlatt<void>(
    context: context,
    // Hoeher als 9/16 des Bildschirms, wenn noetig, und dann rollbar.
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
    builder: (_) => EinladenBlatt(
        st: st, perMail: perMail, beimBenutzen: () => benutzt = true),
  );
  return benutzt;
}

/// Gibt die Einladung mit dem Link von [id] weiter: hier und in Schritt 3 des
/// Einstiegs (erster_kontakt.dart).
///
/// Android und iPhone oeffnen den Teilen-Dialog ([dialog]). Alle anderen kopieren: den
/// Kanal zum Teilen gibt es dort nicht, und ein Text in der Zwischenablage passt
/// in jeden Chat. [meldung] ist der Schluessel des Satzes dazu, oder null.
Future<({bool ok, String? meldung})> teileEinladung(String id, String lang,
    {required bool dialog}) async {
  final text = einladungsText(id, lang);
  if (dialog) {
    final ok = await FremdeApp.teile(text, titel: textFuer(lang, 'freund_einladen.knopf'));
    return (ok: ok, meldung: ok ? null : 'shareFailed');
  }
  try {
    await Clipboard.setData(ClipboardData(text: text));
  } on Object {
    return (ok: false, meldung: 'freund_einladen.kopierFehler');
  }
  return (ok: true, meldung: 'freund_einladen.kopiert');
}

class EinladenBlatt extends StatefulWidget {
  const EinladenBlatt(
      {super.key, required this.st, this.perMail, this.beimBenutzen});

  final AppState st;
  final Future<bool> Function()? perMail;
  final VoidCallback? beimBenutzen;

  @override
  State<EinladenBlatt> createState() => _EinladenBlattState();
}

class _EinladenBlattState extends State<EinladenBlatt> {
  /// Was der letzte Druck ergeben hat. IM BLATT und nicht als Leiste am
  /// unteren Rand: die laege hinter dem Blatt.
  String? _meldung;
  bool _beschaeftigt = false;

  AppState get st => widget.st;

  String get _lang =>
      st.einstellungen.sprache ??
      (WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'de'
          ? 'de'
          : 'en');

  String t(String k) => textFuer(_lang, k);

  /// Ob das System einen Teilen-Dialog hat, den BitDM oeffnen kann.
  bool get _teilenDialog =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _tu(Future<String?> Function() was) async {
    if (_beschaeftigt) return;
    widget.beimBenutzen?.call();
    setState(() {
      _beschaeftigt = true;
      _meldung = null;
    });
    String? ergebnis;
    try {
      ergebnis = await was();
    } catch (_) {
      ergebnis = t('n_einladen.blattFehler');
    }
    if (mounted) {
      setState(() {
        _beschaeftigt = false;
        _meldung = ergebnis;
      });
    }
  }

  Future<String?> _teile() async {
    final (ok: _, :meldung) =
        await teileEinladung(st.meineAdresse, _lang, dialog: _teilenDialog);
    return meldung == null ? null : t(meldung);
  }

  Future<String?> _mail() async =>
      await widget.perMail!() ? null : t('freund_einladen.mailFehler');

  Future<String?> _speichere() async {
    final daten = await einladungAlsPng(
      einladungsLink(st.meineAdresse),
      zeile: t('n_einladen.bildZeile'),
      schrift: anzeigeThema.value.monoSchrift,
    );
    if (daten == null) return t('n_einladen.blattFehler');
    // Ohne ID im Namen: ein Dateiname steht in jeder Liste.
    final name = t('n_einladen.bildName');
    if (kIsWeb) {
      await browserDownload(daten, name);
      return t('n_einladen.bildGespeichert');
    }
    final tmp = await zwischenordner();
    final datei = File('${tmp.path}${Platform.pathSeparator}$name');
    await datei.writeAsBytes(daten, flush: true);
    try {
      final wo = await st
          .imSystemDialog(() => st.dateien.speichere(datei.path, name));
      if (wo == null) return null; // abgebrochen
      // Am PC ist es ein Pfad: dann sagen, wo das Bild liegt.
      return wo == name
          ? t('n_einladen.bildGespeichert')
          : '${t('n_einladen.bildGespeichert')} $wo';
    } finally {
      try {
        await datei.delete();
      } catch (_) {}
    }
  }

  /// In "Material" (m3_stil.dart): der Code auf Weiss in der Mitte, darunter ein grosser Knopf und
  /// die leiseren.
  Widget _m3(BuildContext ctx, double kante) {
    final s = M3Stil.fest(ctx).s;
    final titel = t('freund_einladen.knopf');
    String wort(String w) => M3Stil.versalienImTest ? w.toUpperCase() : w;
    Widget knopf(String text, Future<String?> Function() tun, String schluessel, String zeichen,
            {bool haupt = false}) =>
        M3Knopf(wort(text), _beschaeftigt ? null : () => unawaited(_tu(tun)),
            key: ValueKey(schluessel),
            ansage: text,
            art: haupt ? M3Art.gefuellt : M3Art.getoent,
            klein: !haupt,
            breit: true,
            zeichen: zeichen);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
              header: true,
              child: Text(wort(titel),
                  semanticsLabel: titel,
                  textAlign: TextAlign.center,
                  style: M3Schrift.kopfKlein(s.onSurface))),
          const SizedBox(height: 8),
          Text(t('n_einladen.blattText'),
              textAlign: TextAlign.center, style: M3Schrift.textMittel(s.onSurfaceVariant)),
          const SizedBox(height: 20),
          Center(
            child: Semantics(
              image: true,
              label: t('n_einladen.qrAnsage'),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.white, borderRadius: BorderRadius.circular(M3Ecke.sehrGross)),
                child: QrBild(
                  einladungsLink(st.meineAdresse),
                  key: const ValueKey('einladen-qr'),
                  vordergrund: const Color(0xFF0B0B10),
                  hintergrund: Colors.white,
                  kante: kante,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          knopf(t(_teilenDialog ? 'n_einladen.linkTeilen' : 'n_einladen.einladungKopieren'), _teile,
              'einladen-teilen', _teilenDialog ? 'square.and.arrow.up' : 'doc.on.doc',
              haupt: true),
          const SizedBox(height: 8),
          if (widget.perMail != null)
            knopf(t('freund_einladen.mail'), _mail, 'einladen-mail', 'message'),
          knopf(t('n_einladen.alsBild'), _speichere, 'einladen-bild', 'square.and.arrow.down'),
          if (_meldung case final m?) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(m,
                  key: const ValueKey('einladen-meldung'),
                  textAlign: TextAlign.center,
                  style: M3Schrift.textMittel(s.primary)),
            ),
          ],
          const SizedBox(height: 12),
          Text(t('n_einladen.blattFuss'),
              textAlign: TextAlign.center, style: M3Schrift.textKlein(s.onSurfaceVariant)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Thema>(
      valueListenable: anzeigeThema,
      builder: (ctx, thema, _) {
        final p =
            lesbarePalette(thema.pal, hoch: st.einstellungen.hoherKontrast);

        TextStyle schrift(double groesse, Color farbe,
                {String? familie,
                FontWeight dicke = FontWeight.w400,
                double? abstand,
                double hoehe = 1.5}) =>
            thema.apple != null
                ? systemschrift(appleGrad(groesse),
                    gewicht: dicke, farbe: farbe, hoehe: hoehe < 1.25 ? hoehe : 1.32)
                : TextStyle(
              fontFamily: familie ?? thema.monoSchrift,
              fontFamilyFallback: symbolSchriften,
              fontVariations: [FontVariation('wght', dicke.value.toDouble())],
              fontSize: groesse,
              fontWeight: dicke,
              color: farbe,
              letterSpacing: abstand,
              height: hoehe,
            );

        Widget knopf(String text, Future<String?> Function() tun,
                {required String schluessel, bool betont = false}) {
          final los = _beschaeftigt ? null : () => unawaited(_tu(tun));
          if (thema.apple != null) {
            return AppleKapsel(text, los, key: ValueKey(schluessel), haupt: betont, breit: true);
          }
          return OutlinedButton(
              key: ValueKey(schluessel),
              onPressed: los,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                foregroundColor: betont ? p.ink : p.muted,
                side: BorderSide(color: betont ? p.accent : p.line),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
                textStyle: schrift(12, p.ink,
                    dicke: betont ? FontWeight.w600 : FontWeight.w400,
                    abstand: 1.4),
              ),
              child: Text(text.toUpperCase(), textAlign: TextAlign.center),
            );
        }

        // 6 statt 5 Bildpunkte je Modul, wo die Hoehe reicht (45 Module mit
        // Ruhezone). Auf einem kleinen Bildschirm soll "Link teilen" noch
        // ohne Rollen zu sehen sein.
        final kante = MediaQuery.sizeOf(ctx).height < 700 ? 225.0 : 270.0;
        if (thema.m3 != null) return _m3(ctx, kante);
        final hell = thema.apple != null ? Colors.white : const Color(0xFFF2F2F2);

        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
                    Masse.rand, 4, Masse.rand, Masse.block) +
                EdgeInsets.only(top: thema.apple != null ? 16 : 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                      thema.apple != null
                          ? t('freund_einladen.knopf')
                          : t('freund_einladen.knopf').toUpperCase(),
                      style: schrift(20, p.ink,
                          familie: thema.anzeigeSchrift,
                          dicke: FontWeight.w700,
                          abstand: 0.4,
                          hoehe: 1.2)),
                ),
                const SizedBox(height: Masse.eng),
                Text(t('n_einladen.blattText'), style: schrift(12, p.muted)),
                const SizedBox(height: Masse.block),
                // Dunkel auf hell in jedem Thema, aus demselben Grund wie
                // unter "Meine ID": umgekehrt lesen ihn viele Kameras nicht.
                Center(
                  child: Semantics(
                    image: true,
                    label: t('n_einladen.qrAnsage'),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                          color: hell,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: p.line)),
                      child: QrBild(
                        einladungsLink(st.meineAdresse),
                        key: const ValueKey('einladen-qr'),
                        vordergrund: const Color(0xFF0B0B10),
                        hintergrund: hell,
                        kante: kante,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: Masse.block),
                knopf(
                    t(_teilenDialog
                        ? 'n_einladen.linkTeilen'
                        : 'n_einladen.einladungKopieren'),
                    _teile,
                    schluessel: 'einladen-teilen',
                    betont: true),
                if (widget.perMail != null) ...[
                  const SizedBox(height: Masse.nah),
                  knopf(t('freund_einladen.mail'), _mail,
                      schluessel: 'einladen-mail'),
                ],
                const SizedBox(height: Masse.nah),
                knopf(t('n_einladen.alsBild'), _speichere,
                    schluessel: 'einladen-bild'),
                if (_meldung case final m?) ...[
                  const SizedBox(height: Masse.innen),
                  Semantics(
                    liveRegion: true,
                    child: Text(m,
                        key: const ValueKey('einladen-meldung'),
                        style: schrift(12, p.accLight)),
                  ),
                ],
                const SizedBox(height: Masse.innen),
                Text(t('n_einladen.blattFuss'), style: schrift(11, p.dim)),
              ],
            ),
          ),
        );
      },
    );
  }
}
