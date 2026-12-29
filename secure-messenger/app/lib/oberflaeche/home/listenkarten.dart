// listenkarten.dart — die Karten am Anfang der Chatliste: Geraet nicht
// bestaetigt, Woerter unbekannt, Passwort im Browser, Sicherung, neue Fassung.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
//
// SIE ROLLEN MIT. Bis 22.12.2026 standen sie fest ueber der Liste. Nach dem
// Zurueckholen im Browser, mit grosser Schrift, fuellten zwei davon die ganze
// Spalte: kein Chat war zu sehen, und rollen liess sich auch nichts ("Jetzt
// sind sie doch weg", Nachttest k1-4). Fest bleibt nur die laufende
// Fernloeschung (fernBanner), denn die laesst sich nur anhalten, solange man
// sie sieht.
//
// Bei der Suche, im Archiv und unter ★ fehlen sie: dort sucht jemand etwas
// Bestimmtes. In der gewoehnlichen Liste stehen sie ganz oben.
part of '../home.dart';

extension _Listenkarten on _HomeState {
  bool get _geraetFehlt =>
      st.geraeteStand == ListenStand.beitrittNoetig ||
      st.geraeteStand == ListenStand.wartetAufBestaetigung;

  /// Was dem Nutzer gerade fehlt, steht zuerst; das Angebot einer neuen
  /// Fassung kann warten.
  List<Widget> _listenKarten() {
    final karten = <Widget>[
        // ZUERST: es geht gerade gar nichts hinaus.
        if (st.speicherKlemmt)
          Padding(
            key: const ValueKey('speicher-voll'),
            padding: EdgeInsets.fromLTRB(_kartenRand(22), 10, _kartenRand(22), 0),
            child: webHinweis(t('n_browser.speicherVoll')),
          ),
        // NICHT IN DER GERAETELISTE: Code eingeben oder alle anderen abmelden
        // (geraete_seite.dart). Ohne das stuende hier nur "keine Verbindung".
        if (_geraetFehlt && !st.listeBeimServerAelter)
          _BleibtDa(
              key: const ValueKey('beitritt'),
              child: BeitrittsKarte(st: st, stil: _geraeteStil)),
        // DER SERVER HAT DATEN VERLOREN, und welches Geraet bleibt, entscheidet
        // der Nutzer. "Keine Verbindung" allein schickte einen zum WLAN.
        if (st.listeBeimServerAelter)
          NachVerlustKarte(
              key: const ValueKey('liste-aelter'),
              st: st,
              stil: _geraeteStil,
              mehr: () => _zeigeHilfe('geraeteliste')),
        // VERTIPPT? Zu den eben eingegebenen Woertern kennt der Relay kein
        // Geraet (SEC-H2, RealMessengerCore.wiederhergestelltUnbekannt).
        if (st.wiederhergestelltUnbekannt) unbekannteWoerterKarte(),
        // SOLANGE ES KEIN APP-PASSWORT GIBT, steht das hier, und zwar ohne
        // Knopf zum Wegklicken: die Identitaet ist in dem Zustand beim
        // naechsten Neuladen weg, und das ist keine Meldung, die man einmal
        // liest und dann vergessen darf.
        if (imBrowser && st.faktoren.isEmpty)
          Padding(
            key: const ValueKey('ohne-passwort'),
            padding: EdgeInsets.fromLTRB(_kartenRand(22), 10, _kartenRand(22), 0),
            child: webHinweis(t('webVolatile'),
                knopf: t('n_browser.passwortJetzt'), beiKnopf: () => methodAct('pw')),
          ),
        // DIE ZWOELF WOERTER STEHEN NOCH NIRGENDS, danach das App-Passwort
        // (woerter_sichern.dart).
        ..._einstiegsKarten(),
        // NACH DEN ZWOELF WOERTERN gleich die Sicherung anbieten — aber nicht,
        // solange sie vertippt sein koennen: dann ginge sie ohnehin nicht auf.
        // Und erst, wenn dieses Geraet dazugehoert; das Angebot uebersteht
        // Neustarts.
        if (st.sicherungAnbieten && !st.wiederhergestelltUnbekannt && !_geraetFehlt)
          sicherungAngebotKarte(),
        // EINMAL NACH EINER WOCHE OHNE SICHERUNG (abschaltbar).
        if (st.sicherungErinnerungFaellig) sicherungErinnerungKarte(),
        if (st.updateKarte case final k?) updateKarte(k),
    ];
    return [...karten, if (karten.isNotEmpty) const SizedBox(height: Masse.nah)];
  }
}

/// Behaelt den Zustand von [child], auch wenn es aus dem Bild gerollt ist.
///
/// Fuer die Karte mit dem Feld fuer den Code: ohne das waere der halb getippte
/// Code weg, sobald man einmal hinunter und wieder herauf rollt.
class _BleibtDa extends StatefulWidget {
  const _BleibtDa({super.key, required this.child});

  final Widget child;

  @override
  State<_BleibtDa> createState() => _BleibtDaState();
}

class _BleibtDaState extends State<_BleibtDa> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
