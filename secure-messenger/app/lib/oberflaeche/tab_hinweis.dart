// tab_hinweis.dart — was ein zweiter Browser-Tab zeigt, solange BitDM schon in
// einem anderen arbeitet: "Hier benutzen" oder zurueck in den anderen.
//
// EIGENE KLEINE APP, NICHT TEIL VON HOME: hier gibt es noch keinen Kern und
// keinen AppState, und genau das ist der Sinn (core/browser/tab_waechter.dart).
// Sprache und Thema sind deshalb die Vorgaben — die eingestellten liegen in
// der Datenbank, die gerade der andere Tab offen hat.

import 'package:flutter/material.dart';

import '../core/browser/tab_waechter.dart';
import '../core/einladung_eingang.dart';
import '../data.dart';
import 'app_thema.dart';
import 'sprach_ort.dart';

/// Haelt an, bis dieser Tab der arbeitende ist. Solange ein anderer arbeitet,
/// steht hier der Hinweis.
///
/// Ein Einladungslink, der in diesem Tab aufging, geht an den arbeitenden
/// weiter und bleibt trotzdem in [einladungen] liegen: wer hier uebernimmt,
/// findet ihn vor.
Future<void> warteAufTab(TabWaechter tabs, Einladungseingang einladungen,
    {void Function(Widget app) zeige = runApp}) async {
  tabs.beiEinladung = einladungen.nimmId;
  if (await tabs.starte()) return;

  void reicheWeiter() {
    final id = einladungen.wartend;
    if (id != null) tabs.schickeEinladung(id);
  }

  reicheWeiter();
  einladungen.addListener(reicheWeiter);
  zeige(TabHinweisApp(tabs: tabs, einladungen: einladungen));
  await tabs.dran;
  einladungen.removeListener(reicheWeiter);
}

class TabHinweisApp extends StatelessWidget {
  const TabHinweisApp({super.key, required this.tabs, required this.einladungen});

  final TabWaechter tabs;
  final Einladungseingang einladungen;

  @override
  Widget build(BuildContext context) {
    final thema = anzeigeThema.value;
    return MaterialApp(
      title: 'BitDM',
      debugShowCheckedModeBanner: false,
      // Damit auch das Vorlesen Deutsch spricht ("Benachrichtigung").
      locale: sprachOrt(null, View.of(context).platformDispatcher.locale),
      supportedLocales: appSprachen,
      localizationsDelegates: appSprachpakete,
      theme: bitThema(thema.pal,
          dunkel: thema.dunkel, mono: thema.monoSchrift, text: thema.textSchrift),
      home: TabHinweis(tabs: tabs, einladungen: einladungen, pal: thema.pal),
    );
  }
}

class TabHinweis extends StatelessWidget {
  const TabHinweis({
    super.key,
    required this.tabs,
    required this.einladungen,
    required this.pal,
  });

  final TabWaechter tabs;
  final Einladungseingang einladungen;
  final Pal pal;

  @override
  Widget build(BuildContext context) {
    final sprache =
        View.of(context).platformDispatcher.locale.languageCode == 'de'
            ? 'de'
            : 'en';
    String t(String k) => textFuer(sprache, 'n_webtabs.$k');
    final text = Theme.of(context).textTheme;
    final grund = text.bodyMedium!.copyWith(color: pal.muted, height: 1.6);

    return Scaffold(
      body: ListenableBuilder(
        listenable: Listenable.merge([tabs, einladungen]),
        builder: (context, _) => Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(t('tabTitel'),
                        style: text.titleLarge!.copyWith(
                            color: pal.ink, fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(height: 14),
                  Text(t('tabText'), style: grund),
                  if (einladungen.wartend != null) ...[
                    const SizedBox(height: 14),
                    _kasten(
                      const ValueKey('tab-link'),
                      t(tabs.einladungAngekommen ? 'tabLinkDort' : 'tabLinkHier'),
                      grund.copyWith(color: pal.tintInk),
                      pal.tint,
                      pal.tintLine,
                    ),
                  ],
                  if (tabs.nurDort) ...[
                    const SizedBox(height: 14),
                    _kasten(
                      const ValueKey('tab-ohne-passwort'),
                      t('tabOhnePasswort'),
                      grund.copyWith(color: pal.ink),
                      pal.surf,
                      pal.accent,
                    ),
                  ],
                  const SizedBox(height: 22),
                  OutlinedButton(
                    key: const ValueKey('tab-hier'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: pal.ink,
                      side: BorderSide(color: pal.accent),
                      padding: const EdgeInsets.all(16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: tabs.uebernimmt
                        ? null
                        : () => _hierBenutzen(context, t),
                    child: Text(
                      tabs.uebernimmt
                          ? t('tabMoment')
                          : t(tabs.nurDort ? 'tabTrotzdem' : 'tabHier'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _kasten(Key key, String inhalt, TextStyle stil, Color fuellung, Color rand) =>
      Container(
        key: key,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: fuellung,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: rand)),
        child: Text(inhalt, style: stil),
      );

  Future<void> _hierBenutzen(
      BuildContext context, String Function(String) t) async {
    // OHNE APP-PASSWORT KOSTET DAS DIE IDENTITAET, bis jemand die zwoelf
    // Woerter eingibt. Das darf nicht an einem Klick haengen.
    if (tabs.frageNurDort()) {
      final ja = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(t('tabFrageTitel')),
          content: Text(t('tabFrageText')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(t('tabFrageNein'))),
            TextButton(
                key: const ValueKey('tab-frage-ja'),
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(t('tabFrageJa'))),
          ],
        ),
      );
      if (ja != true) return;
    }
    await tabs.hierBenutzen();
  }
}
