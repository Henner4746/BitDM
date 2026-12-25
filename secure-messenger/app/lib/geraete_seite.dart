// geraete_seite.dart — Geraete verwalten, beitreten, abgemeldet sein.
//
// Die Oberflaeche der Geraeteabmeldung (docs/GERAETEABMELDUNG.md). EIGENE
// DATEI und nicht in oberflaeche/home: dort haengen nur drei Zeilen, die
// hierher zeigen (Meine ID, Chatliste, Startbildschirm).
//
// Was hier steht:
//   * [GeraeteKachel]     — in "Meine ID": wie viele Geraete, und der Weg
//                           zur Verwaltung.
//   * [zeigeGeraete]      — die Liste: abmelden, hinzufuegen (Code zeigen).
//   * [BeitrittsKarte]    — auf einem Geraet, das nicht in der Liste steht:
//                           Code eingeben oder alle anderen abmelden.
//   * [NeuesGeraetKarte]  — auf den alten: jemand hat die Woerter eingegeben.
//   * [abgemeldetText]    — der Satz fuer den Startbildschirm danach.

import 'dart:async';

import 'package:flutter/material.dart' hide showDialog;

import 'app_state.dart';
import 'core/real_messenger_core.dart' show ListenStand, GeraetAnzeige;
import 'core/spitzname.dart';
import 'data.dart' show Pal;
import 'oberflaeche/apple_stil.dart';
import 'oberflaeche/apple_teile.dart';
import 'oberflaeche/eingabetaste.dart' show ausfuellen;
import 'oberflaeche/feldname.dart';
import 'oberflaeche/markierbar.dart';
import 'oberflaeche/meldung.dart';

/// Was diese Oberflaeche vom Hauptbildschirm braucht: Farben, Texte,
/// Schriften und den Hinweiskasten. Als Buendel, weil die Bausteine dort
/// Methoden des Bildschirmzustands sind.
class GeraeteStil {
  const GeraeteStil({
    required this.p,
    required this.t,
    required this.text,
    required this.titel,
    required this.hinweis,
    this.frischBestaetigt,
  });

  final Pal p;
  final String Function(String) t;
  final TextStyle Function(double groesse, Color farbe, {bool fett}) text;
  final TextStyle Function(double groesse, Color farbe) titel;
  final Widget Function(String text, {bool warnend}) hinweis;

  /// Der Kasten einer Karte. In "Liquid Glass" ohne Linie und runder.
  static BoxDecoration kasten(BuildContext context, Color farbe, double rund, Color rand) =>
      AppleStil.von(context) == null
          ? BoxDecoration(
              color: farbe, borderRadius: BorderRadius.circular(rund), border: Border.all(color: rand))
          : BoxDecoration(color: farbe, borderRadius: BorderRadius.circular(12));

  /// Die frische Anmeldung des Startbildschirms (sperre.dart
  /// `frischBestaetigt`): Passwort, Fingerabdruck oder Sicherheitsschluessel,
  /// wenn eine App-Sperre eingerichtet ist — sonst sofort ja.
  ///
  /// VOR DEM ABMELDEN EINES ANDEREN GERAETS. Bis 22.11.2026 genuegte ein
  /// Tippen auf "Ja": wer ein entsperrtes Zweitgeraet einen Moment in der
  /// Hand hatte, meldete damit das Telefon des Besitzers ab (QA-Bericht vom
  /// 18.11.2026, T3-SIGNOUT). Dieselbe Huerde wie vor dem Zeigen der Woerter.
  final Future<bool> Function()? frischBestaetigt;
}

/// Hoechstens so viele Geraete nimmt der Relay (GERAETE_MAX).
const int _geraeteHoechstens = 5;

/// "Dieses Geraet wurde abgemeldet …" fuer den Startbildschirm.
String abgemeldetText(AppState st, String Function(String) t) {
  final von = st.abmeldung?.von;
  return t('abgemeldetHinweis').replaceFirst(
      '{von}', von == null ? '' : t('abgemeldetVon').replaceFirst('{name}', von));
}

String geraeteName(GeraetAnzeige g, String Function(String) t) =>
    g.eigenerName ?? _geraeteArt(g, t);

String _geraeteArt(GeraetAnzeige g, String Function(String) t) =>
    g.name ?? t('geraeteOhneName').replaceFirst('{n}', '${g.id}');

/// MIT UHRZEIT: zwei "Android" vom selben Tag liessen sich sonst nicht
/// auseinanderhalten — und das falsche abzumelden ist schnell getan.
String _datum(DateTime d) {
  final l = d.toLocal();
  String zwei(int n) => '$n'.padLeft(2, '0');
  return '${l.day}.${l.month}.${l.year}, ${zwei(l.hour)}:${zwei(l.minute)}';
}

/// In "Meine ID": die Zahl der Geraete und der Knopf zur Verwaltung.
///
/// DIE ZAHL BLEIBT VERPFLICHTEND (MEHRGERAETE.md §6): aus einem unsichtbaren
/// Mitleser wird eine sichtbare Zahl, die nicht stimmt. Mit Geraeteliste kommt
/// der Weg dazu, ihn abzumelden; ohne (alter Relay) bleibt es bei der Warnung,
/// dass das nicht geht.
class GeraeteKachel extends StatelessWidget {
  const GeraeteKachel({super.key, required this.st, required this.stil});

  final AppState st;
  final GeraeteStil stil;

  @override
  Widget build(BuildContext context) {
    final t = stil.t;
    final liste = st.hatGeraeteliste;
    final n = liste ? st.eigeneGeraete.length : (st.geraeteZahl ?? 0);
    if (!liste && st.geraeteZahl == null) return const SizedBox.shrink();
    final satz = n <= 1
        ? t('geraeteEins')
        : (liste ? t('geraeteVieleListe') : t('geraeteViele'))
            .replaceFirst('{n}', '$n');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      stil.hinweis(satz, warnend: n > 1),
      if (liste) ...[
        const SizedBox(height: 8),
        OutlinedButton(
          key: const ValueKey('geraete-verwalten'),
          onPressed: () => zeigeGeraete(context, st, stil),
          child: Text(t('geraeteVerwalten'),
              style: stil.text(12.5, stil.p.accLight)),
        ),
      ],
    ]);
  }
}

/// Die Geraeteliste als Dialog.
Future<void> zeigeGeraete(BuildContext context, AppState st, GeraeteStil stil) =>
    showDialog<void>(
      context: context,
      builder: (ctx) => Rueckfrage(
        key: const ValueKey('geraete-dialog'),
        backgroundColor: stil.p.surf,
        // Er liegt noch darunter, wenn das Namensfenster die Tastatur holt:
        // quer passten Titel und Knopf allein schon nicht mehr.
        scrollable: true,
        title: Text(stil.t('geraeteTitel'),
            style: stil.titel(17, stil.p.ink)),
        content: SizedBox(
          width: 380,
          child: ListenableBuilder(
            listenable: st,
            builder: (ctx, _) => _GeraeteInhalt(st: st, stil: stil),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(stil.t('close'),
                  style: stil.text(12.5, stil.p.muted))),
        ],
      ),
    );

class _GeraeteInhalt extends StatelessWidget {
  const _GeraeteInhalt({required this.st, required this.stil});

  final AppState st;
  final GeraeteStil stil;

  Future<bool> _frage(BuildContext context, String text, String ja) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => Rueckfrage(
          backgroundColor: stil.p.surf,
          content: Text(text, style: stil.text(13, stil.p.ink)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(stil.t('cancel'),
                    style: stil.text(12.5, stil.p.muted))),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(ja, style: stil.text(12.5, stil.p.accLight))),
          ],
        ),
      ) ??
      false;

  /// Ob weitergemacht werden darf — siehe [GeraeteStil.frischBestaetigt].
  Future<bool> _ausgewiesen() async =>
      await (stil.frischBestaetigt?.call() ?? Future<bool>.value(true));

  Future<void> _versuche(BuildContext context, Future<void> Function() tu) async {
    // Vorher geholt: "Dieses Geraet abmelden" schliesst das Fenster gleich.
    final melder = Melder.von(context);
    try {
      await tu();
    } catch (_) {
      melder.melde(stil.t('geraeteFehler'), dauer: const Duration(seconds: 6));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = stil.t;
    final p = stil.p;
    final geraete = st.eigeneGeraete;
    final mehrere = geraete.length > 1;
    // NUR WER SELBST IN DER LISTE STEHT, kann sie aendern. Bis 22.12.2026
    // standen die Knoepfe auch auf einem unbestaetigten Geraet da und endeten
    // in "Das hat nicht geklappt".
    final mitglied = st.geraeteStand == ListenStand.mitglied;
    return SingleChildScrollView(
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!st.hatGeraeteliste) stil.hinweis(t('geraeteKeineListe')),
            // DER RELAY LIEFERT UNSERE LETZTE AENDERUNG NICHT AUS
            // (docs/GERAETEABMELDUNG.md §12.4). Kontakte erfahren sie trotzdem,
            // Ende-zu-Ende — aber der Besitzer soll wissen, dass sein Server
            // luegt oder hinterherhinkt.
            if (st.relayVerschweigtListe != null)
              KeyedSubtree(
                key: const ValueKey('hinweis-relay-verschweigt'),
                child: stil.hinweis(t('geraeteRelayVerschweigt')),
              ),
            if (st.geraeteStand == ListenStand.beitrittNoetig ||
                st.geraeteStand == ListenStand.wartetAufBestaetigung) ...[
              stil.hinweis(t('n_geraete.nichtInListe'), warnend: false),
              const SizedBox(height: 8),
            ],
            for (final g in geraete)
              Container(
                key: ValueKey('geraet-${g.id}'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: GeraeteStil.kasten(context, p.surf2, 6, g.istDieses ? p.accent : p.line),
                // DIE KNOEPFE DARUNTER, nicht daneben: bei grosser Schrift
                // blieb dem Namen sonst eine Spalte von drei Buchstaben.
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  Text(geraeteName(g, t),
                      style: stil.text(14, p.ink, fett: true)),
                  Text(
                      [
                        if (g.istDieses) t('geraeteDieses'),
                        if (g.eigenerName != null) _geraeteArt(g, t),
                        if (g.seit != null)
                          t('geraeteSeit').replaceFirst('{d}', _datum(g.seit!)),
                      ].join(' · '),
                      style: stil.text(11, p.muted)),
                  if (mitglied) Wrap(spacing: 4, children: [
                  TextButton(
                    key: ValueKey('umbenennen-${g.id}'),
                    onPressed: () => _benenne(context, g),
                    child: Text(t('n_geraete.umbenennen'),
                        style: stil.text(12, p.accLight)),
                  ),
                  if (!g.istDieses)
                    TextButton(
                      key: ValueKey('abmelden-${g.id}'),
                      onPressed: () async {
                        final ja = await _frage(
                            context,
                            t('geraeteAbmeldenFrage')
                                .replaceFirst('{name}', geraeteName(g, t)),
                            t('geraeteAbmelden'));
                        if (!ja || !context.mounted) return;
                        if (!await _ausgewiesen()) return;
                        if (context.mounted) {
                          await _versuche(context, () => st.meldeGeraetAb(g.id));
                        }
                      },
                      child: Text(t('geraeteAbmelden'),
                          style: stil.text(12, p.accLight)),
                    ),
                  ]),
                ]),
              ),
            const SizedBox(height: 8),
            if (mitglied)
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (geraete.length < _geraeteHoechstens)
                  OutlinedButton(
                    key: const ValueKey('geraet-hinzufuegen'),
                    onPressed: () => zeigeBeitrittscode(context, st, stil),
                    child: Text(t('geraeteHinzufuegen'),
                        style: stil.text(12.5, p.accLight)),
                  ),
                if (mehrere)
                  OutlinedButton(
                    key: const ValueKey('alle-anderen-abmelden'),
                    onPressed: () async {
                      final ja = await _frage(context,
                          t('geraeteAlleAnderenFrage'), t('geraeteAlleAnderen'));
                      if (!ja || !context.mounted) return;
                      if (!await _ausgewiesen()) return;
                      if (context.mounted) {
                        await _versuche(context, st.meldeAlleAnderenAb);
                      }
                    },
                    child: Text(t('geraeteAlleAnderen'),
                        style: stil.text(12.5, p.accLight)),
                  ),
                if (mehrere)
                  TextButton(
                    key: const ValueKey('dieses-abmelden'),
                    onPressed: () async {
                      final ja = await _frage(context,
                          t('geraeteDiesesAbmeldenFrage'),
                          t('geraeteDiesesAbmelden'));
                      if (!ja || !context.mounted) return;
                      if (!await _ausgewiesen()) return;
                      if (context.mounted) {
                        final fertig = _versuche(context, st.meldeDiesesGeraetAb);
                        Navigator.of(context).pop();
                        await fertig;
                      }
                    },
                    child: Text(t('geraeteDiesesAbmelden'),
                        style: stil.text(12.5, p.muted)),
                  ),
              ]),
            if (geraete.length >= _geraeteHoechstens) ...[
              const SizedBox(height: 8),
              stil.hinweis(t('geraeteVoll'), warnend: false),
            ],
            const SizedBox(height: 12),
            // DER EHRLICHE SATZ, immer sichtbar. Abmelden haelt jedes Geraet
            // auf, das nur ein Geraet ist — nicht jemanden, der die Woerter
            // kennt (docs/GERAETEABMELDUNG.md §4).
            stil.hinweis(t('geraeteWoerterHinweis'), warnend: false),
          ]),
    );
  }

  Future<void> _benenne(BuildContext context, GeraetAnzeige g) async {
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => _NameFenster(stil: stil, g: g),
    );
    if (name == null || !context.mounted) return;
    await _versuche(context, () => st.benenneGeraet(g.id, name));
  }
}

/// Einen eigenen Namen fuer ein Geraet. Leer heisst: wieder nur die Art.
class _NameFenster extends StatefulWidget {
  const _NameFenster({required this.stil, required this.g});

  final GeraeteStil stil;
  final GeraetAnzeige g;

  @override
  State<_NameFenster> createState() => _NameFensterState();
}

class _NameFensterState extends State<_NameFenster> {
  late final _name = TextEditingController(text: widget.g.eigenerName ?? '');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.stil;
    return Rueckfrage(
      key: const ValueKey('geraetename-dialog'),
      backgroundColor: s.p.surf,
      // DIE UEBERSCHRIFT ROLLT MIT, und das Fenster darf bis fast an den Rand:
      // quer mit Tastatur bleiben 160 dp, und Titel und Knoepfe nahmen sie
      // ganz — vom Feld war nichts mehr zu sehen (22.12.2026).
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      title: Text(s.t('n_geraete.nameTitel'), style: s.titel(16, s.p.ink)),
      content: _nameFeld(s, _name,
          autofokus: true, fertig: () => Navigator.pop(context, _name.text)),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.t('cancel'), style: s.text(12.5, s.p.muted))),
        TextButton(
            key: const ValueKey('geraetename-speichern'),
            onPressed: () => Navigator.pop(context, _name.text),
            child: Text(s.t('n_geraete.nameSpeichern'),
                style: s.text(12.5, s.p.accLight, fett: true))),
      ],
    );
  }
}

Widget _nameFeld(GeraeteStil s, TextEditingController ctl,
        {bool autofokus = false, VoidCallback? fertig}) =>
    Feldname(s.t('n_geraete.nameFeld'), TextField(
      autofillHints: ausfuellen,
      key: const ValueKey('geraetename-eingabe'),
      controller: ctl,
      autofocus: autofokus,
      maxLength: Spitzname.maxLaenge,
      style: s.text(14, s.p.ink),
      decoration: InputDecoration(
        counterText: '',
        hintText: s.t('n_geraete.nameFeld'),
        hintStyle: s.text(13, s.p.dim),
        helperText: s.t('n_geraete.nameHinweis'),
        helperStyle: s.text(11, s.p.muted),
        helperMaxLines: 3,
      ),
      onSubmitted: (_) => fertig?.call(),
    ));

/// Zeigt den Code fuer ein neues Geraet (§8.5).
///
/// ES GEHT NICHT DURCH EINEN TIPP DANEBEN ZU. Der Code gilt nur, solange das
/// Fenster offen ist; wer es zum Umschauen wegtippte, wartete am neuen Geraet
/// auf eine Antwort, die nie kam. Deshalb steht das auch darin.
Future<void> zeigeBeitrittscode(
    BuildContext context, AppState st, GeraeteStil stil) async {
  final code = await st.starteHinzufuegen();
  if (code == null || !context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => ListenableBuilder(
      listenable: st,
      builder: (ctx, _) => _CodeFenster(st: st, stil: stil),
    ),
  );
  st.beendeHinzufuegen();
}

class _CodeFenster extends StatefulWidget {
  const _CodeFenster({required this.st, required this.stil});

  final AppState st;
  final GeraeteStil stil;

  @override
  State<_CodeFenster> createState() => _CodeFensterState();
}

class _CodeFensterState extends State<_CodeFenster> {
  /// Fuer die Restzeit.
  late final Timer _uhr;
  final _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    _uhr = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _uhr.cancel();
    _name.dispose();
    super.dispose();
  }

  Future<void> _neuerCode() async {
    try {
      await widget.st.starteHinzufuegen();
    } catch (_) {
      // Inzwischen selbst abgemeldet — dann raeumt die App das Fenster ab.
    }
  }

  Future<void> _fertig() async {
    final st = widget.st;
    final id = st.zuletztHinzugefuegt;
    final name = _name.text.trim();
    Navigator.pop(context);
    if (id != null && name.isNotEmpty) await st.benenneGeraet(id, name);
  }

  String _rest(DateTime bis) {
    final s = bis.difference(DateTime.now()).inSeconds.clamp(0, 3600);
    return '${s ~/ 60}:${'${s % 60}'.padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.st;
    final stil = widget.stil;
    final t = stil.t;
    final p = stil.p;
    final code = st.beitrittscode;
    final bis = st.beitrittscodeBis;
    final fertig = code == null && st.zuletztHinzugefuegt != null;
    final Widget inhalt;
    if (fertig) {
      inhalt = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(t('geraeteHinzugefuegt'),
                  style: stil.text(14, p.accLight, fett: true)),
            ),
            const SizedBox(height: 10),
            Text(
                t('n_geraete.kommtMit').replaceFirst('{sicherung}', t('backup')),
                style: stil.text(12, p.muted)),
            const SizedBox(height: 16),
            Text(t('n_geraete.nameFrage'), style: stil.text(12.5, p.ink)),
            _nameFeld(stil, _name, fertig: _fertig),
          ]);
    } else if (code == null) {
      // ABGELAUFEN. Der alte Code verschwindet: bis 22.12.2026 blieb er stehen
      // und sah aus, als gaelte er noch.
      inhalt = Semantics(
        liveRegion: true,
        child: Text(t('n_geraete.codeAbgelaufen'),
            key: const ValueKey('code-abgelaufen'),
            style: stil.text(13, p.ink)),
      );
    } else {
      inhalt = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t('geraeteCodeText'), style: stil.text(12, p.muted)),
            const SizedBox(height: 14),
            Center(
              child: markierbar(code,
                  key: const ValueKey('beitrittscode'),
                  textAlign: TextAlign.center,
                  style: stil.titel(22, p.ink)),
            ),
            const SizedBox(height: 14),
            if (st.falscheCodes > 0) ...[
              Semantics(
                liveRegion: true,
                child: KeyedSubtree(
                    key: const ValueKey('code-falsch'),
                    child: stil.hinweis(t('n_geraete.codeFalsch'))),
              ),
              const SizedBox(height: 10),
            ],
            Row(children: [
              SizedBox(
                  width: 14,
                  height: 14,
                  child:
                      CircularProgressIndicator(strokeWidth: 2, color: p.muted)),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(t('geraeteCodeWartet'),
                      style: stil.text(11.5, p.muted))),
            ]),
            const SizedBox(height: 8),
            Text(t('n_geraete.codeOffen'), style: stil.text(11.5, p.ink)),
            if (bis != null)
              Text(t('n_geraete.codeRest').replaceFirst('{zeit}', _rest(bis)),
                  key: const ValueKey('code-rest'),
                  style: stil.text(11.5, p.muted)),
          ]);
    }
    return Rueckfrage(
      key: const ValueKey('beitrittscode-dialog'),
      backgroundColor: p.surf,
      title: Text(t('geraeteCodeTitel'), style: stil.titel(16, p.ink)),
      content: SizedBox(width: 340, child: SingleChildScrollView(child: inhalt)),
      actions: [
        if (!fertig && (code == null || st.falscheCodes > 0))
          TextButton(
              key: const ValueKey('code-neu'),
              onPressed: _neuerCode,
              child: Text(t('n_geraete.codeNeu'),
                  style: stil.text(12.5, p.accLight))),
        TextButton(
            key: const ValueKey('code-schliessen'),
            onPressed: fertig ? _fertig : () => Navigator.pop(context),
            child: Text(
                t(fertig ? 'n_geraete.fertig' : 'n_geraete.codeAbbrechen'),
                style: stil.text(12.5, fertig ? p.accLight : p.muted))),
      ],
    );
  }
}

/// "Ein neues Geraet moechte deine Identitaet benutzen. Warst du das?"
///
/// Jemand hat anderswo die zwoelf Woerter eingegeben, und hier ist kein Code
/// offen (core/eigene_geraete.dart, _pruefeFremdeAnfrage). Bis 22.12.2026
/// blieb das still — ausgerechnet das Zeichen, dass die Woerter weg sind.
class NeuesGeraetKarte extends StatelessWidget {
  const NeuesGeraetKarte({super.key, required this.st, required this.stil});

  final AppState st;
  final GeraeteStil stil;

  // DER KONTEXT DES NAVIGATORS, vor dem Wegraeumen geholt: mit der Antwort
  // verschwindet diese Karte, und ihr eigener Kontext gilt nicht mehr.
  void _ja(BuildContext context) {
    final oben = Navigator.of(context).context;
    st.vergissNeuesGeraet();
    // Voll: dann zuerst eines abmelden, und das steht in der Liste.
    unawaited(st.eigeneGeraete.length >= _geraeteHoechstens
        ? zeigeGeraete(oben, st, stil)
        : zeigeBeitrittscode(oben, st, stil));
  }

  Future<void> _nein(BuildContext context) async {
    final t = stil.t;
    final oben = Navigator.of(context).context;
    final verwalten = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        key: const ValueKey('neues-geraet-nein'),
        backgroundColor: stil.p.surf,
        title: Text(t('n_geraete.neuNeinTitel'),
            style: stil.titel(16, stil.p.ink)),
        content: SingleChildScrollView(
            child: Text(t('n_geraete.neuNeinText'),
                style: stil.text(12.5, stil.p.ink))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('close'), style: stil.text(12.5, stil.p.muted))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('geraeteVerwalten'),
                  style: stil.text(12.5, stil.p.accLight))),
        ],
      ),
    );
    st.vergissNeuesGeraet();
    if (verwalten == true && oben.mounted) await zeigeGeraete(oben, st, stil);
  }

  @override
  Widget build(BuildContext context) {
    final t = stil.t;
    final p = stil.p;
    final art = st.neuesGeraetName;
    Widget knopf(String key, String text, VoidCallback tu) => TextButton(
        key: ValueKey(key),
        onPressed: tu,
        child: Text(text, style: stil.text(12.5, p.tintInk, fett: true)));
    return Container(
      key: const ValueKey('neues-geraet-karte'),
      margin: const EdgeInsets.fromLTRB(22, 8, 22, 10),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: GeraeteStil.kasten(context, p.tint, 8, p.tintLine),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          liveRegion: true,
          child: Text(t('n_geraete.neuTitel'),
              style: stil.text(14, p.tintInk, fett: true)),
        ),
        const SizedBox(height: 6),
        Text(
            t('n_geraete.neuText').replaceFirst(
                '{art}',
                art == null
                    ? ''
                    : t('n_geraete.neuArt').replaceFirst('{art}', art)),
            style: stil.text(12, p.tintInk)),
        Wrap(spacing: 4, children: [
          knopf('neues-geraet-ja', t('n_geraete.neuJa'), () => _ja(context)),
          knopf('neues-geraet-nein-knopf', t('n_geraete.neuNein'),
              () => unawaited(_nein(context))),
          knopf('neues-geraet-verwalten', t('geraeteVerwalten'),
              () => unawaited(zeigeGeraete(context, st, stil))),
        ]),
      ]),
    );
  }
}

/// Auf einem Geraet, das nicht in der Liste steht: Code eingeben — oder,
/// wenn kein anderes Geraet mehr da ist, alle anderen abmelden.
class BeitrittsKarte extends StatefulWidget {
  const BeitrittsKarte({super.key, required this.st, required this.stil});

  final AppState st;
  final GeraeteStil stil;

  @override
  State<BeitrittsKarte> createState() => _BeitrittsKarteState();
}

class _BeitrittsKarteState extends State<BeitrittsKarte> {
  final _code = TextEditingController();
  String? _fehler;
  bool _laeuft = false;

  /// EIN FALSCHER CODE BLEIBT OHNE ANTWORT, und das ist so gewollt: das andere
  /// Geraet antwortet nur auf den richtigen. Hier drehte sich dann der Kreisel
  /// ohne Ende. Nach dieser Zeit sagt die Karte, woran es liegen kann. Mit dem
  /// richtigen Code dauert es ein, zwei Sekunden; der Rest ist Geduld fuer
  /// Tor und schlechtes Netz.
  static const _geduldZeit = Duration(seconds: 20);
  Timer? _geduld;
  bool _keineAntwort = false;

  /// NACH ZEHN MINUTEN gibt der Kern auf, und gleich, wenn das andere Geraet den
  /// Code nicht mehr zeigt. Bis 22.12.2026 stand dann wortlos wieder das leere
  /// Feld da.
  bool _abgelaufen = false;
  bool _selbstAbgebrochen = false;

  /// Startet und beendet die Frist mit dem Warten.
  void _achteAufWarten(bool wartet) {
    if (wartet == (_geduld != null)) return;
    _abgelaufen = !wartet &&
        !_selbstAbgebrochen &&
        widget.st.geraeteStand == ListenStand.beitrittNoetig;
    _selbstAbgebrochen = false;
    _geduld?.cancel();
    _keineAntwort = false;
    _geduld = !wartet
        ? null
        : Timer(_geduldZeit, () {
            if (mounted) setState(() => _keineAntwort = true);
          });
  }

  @override
  void dispose() {
    _geduld?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _bestaetigen() async {
    setState(() {
      _fehler = null;
      _abgelaufen = false;
      _laeuft = true;
    });
    try {
      final ok = await widget.st.trittBei(_code.text);
      if (!ok) _fehler = widget.stil.t('beitrittCodeFalsch');
    } catch (_) {
      _fehler = widget.stil.t('geraeteFehler');
    }
    if (mounted) setState(() => _laeuft = false);
  }

  Future<void> _zuruecksetzen() async {
    final s = widget.stil;
    final ja = await showDialog<bool>(
          context: context,
          builder: (ctx) => Rueckfrage(
            key: const ValueKey('zuruecksetzen-frage'),
            backgroundColor: s.p.surf,
            title: Text(s.t('beitrittZuruecksetzen'), style: s.titel(16, s.p.ink)),
            content: Text(s.t('beitrittZuruecksetzenFrage'),
                style: s.text(12.5, s.p.ink)),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(s.t('cancel'), style: s.text(12.5, s.p.muted))),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(s.t('beitrittZuruecksetzen'),
                      style: s.text(12.5, s.p.accLight))),
            ],
          ),
        ) ??
        false;
    if (!ja) return;
    setState(() => _laeuft = true);
    try {
      await widget.st.setzeZurueck();
    } catch (_) {
      _fehler = s.t('geraeteFehler');
    }
    if (mounted) setState(() => _laeuft = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.stil;
    final p = s.p;
    final wartet = widget.st.geraeteStand == ListenStand.wartetAufBestaetigung;
    _achteAufWarten(wartet);
    return Container(
      key: const ValueKey('beitritts-karte'),
      margin: const EdgeInsets.fromLTRB(22, 10, 22, 0),
      padding: const EdgeInsets.all(14),
      decoration: GeraeteStil.kasten(context, p.tint, 8, p.tintLine),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.t('beitrittTitel'), style: s.text(14, p.tintInk, fett: true)),
        const SizedBox(height: 6),
        Text(s.t('beitrittText'), style: s.text(12, p.tintInk)),
        const SizedBox(height: 10),
        if (wartet) ...[
          Row(children: [
            SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: p.tintInk)),
            const SizedBox(width: 10),
            Expanded(
                child: Text(s.t('beitrittWartet'),
                    style: s.text(12, p.tintInk))),
            TextButton(
                onPressed: () {
                  _selbstAbgebrochen = true;
                  widget.st.brichBeitrittAb();
                },
                child: Text(s.t('beitrittAbbrechen'),
                    style: s.text(12, p.tintInk))),
          ]),
          if (_keineAntwort) ...[
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Text(s.t('n_einstieg.beitrittStumm'),
                  key: const ValueKey('beitritt-stumm'),
                  style: s.text(12, p.tintInk, fett: true)),
            ),
            // DER CODE ZUM VERGLEICHEN: das Eingabefeld ist waehrend des
            // Wartens weg. Nach einem Neustart kennt ihn hier niemand mehr.
            if (_code.text.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(_code.text.trim(),
                  key: const ValueKey('beitritt-stumm-code'),
                  style: s.titel(15, p.ink)),
            ],
          ],
        ] else ...[
          // SCHON FUENF: dann hilft auch der richtige Code nicht. Das sagte
          // bisher nur das alte Geraet, und dort sucht man zuletzt.
          if (widget.st.eigeneGeraete.length >= _geraeteHoechstens) ...[
            Text(s.t('n_geraete.beitrittVoll'),
                key: const ValueKey('beitritt-voll'),
                style: s.text(12, p.tintInk, fett: true)),
            const SizedBox(height: 10),
          ],
          if (_abgelaufen) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                  s.t(widget.st.beitrittscodeIstZu
                      ? 'n_geraete.beitrittCodeZu'
                      : 'n_geraete.beitrittAbgelaufen'),
                  key: const ValueKey('beitritt-abgelaufen'),
                  style: s.text(12, p.tintInk, fett: true)),
            ),
            const SizedBox(height: 10),
          ],
          mitFeldnamen(context, s.t('beitrittCode'), TextField(
            autofillHints: ausfuellen,
            key: const ValueKey('beitrittscode-eingabe'),
            controller: _code,
            enabled: !_laeuft,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            style: s.titel(15, p.ink),
            decoration: AppleStil.von(context) == null
                ? InputDecoration(
                    labelText: s.t('beitrittCode'),
                    hintText: 'ABCD-EFGH-IJKL-MNOP',
                    errorText: _fehler,
                    // Sonst fehlt in einer schmalen Liste gerade, wie lang der Code ist.
                    errorMaxLines: 4,
                  )
                : InputDecoration(
                    hintText: 'ABCD-EFGH-IJKL-MNOP', errorText: _fehler, errorMaxLines: 4),
            onSubmitted: (_) => _bestaetigen(),
          )),
          const SizedBox(height: 10),
          FilledButton(
            key: const ValueKey('beitritt-senden'),
            onPressed: _laeuft ? null : _bestaetigen,
            child: Text(s.t('beitrittSenden'),
                style: s.text(12.5, Theme.of(context).colorScheme.onPrimary,
                    fett: true)),
          ),
          const SizedBox(height: 14),
          Text(s.t('beitrittKeinGeraet'), style: s.text(11.5, p.tintInk)),
          TextButton(
            key: const ValueKey('beitritt-zuruecksetzen'),
            onPressed: _laeuft ? null : _zuruecksetzen,
            // Auf einer Linie mit der Frage darueber.
            style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 8),
                alignment: AlignmentDirectional.centerStart),
            child: Text(s.t('beitrittZuruecksetzen'),
                style: s.text(12.5, p.tintInk, fett: true)),
          ),
        ],
      ]),
    );
  }
}
