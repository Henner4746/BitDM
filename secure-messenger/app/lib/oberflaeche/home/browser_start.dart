// browser_start.dart — das App-Passwort im Browser, nach dem Wiederherstellen.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState.
//
// WARUM EIN EIGENER WEG (Nachttest vom 22.12.2026, iPhone ohne App): im
// Browser liegt die Identitaet ohne App-Passwort nur im Arbeitsspeicher. Wer
// den Schritt "Geraet absichern" mit "Spaeter" uebersprang, hatte am naechsten
// Tag nichts mehr — und die Startseite tat, als waere nie etwas gewesen. In der
// Liste des Freundes blieb ein toter Kontakt stehen. In der App ist der Schutz
// eine Zugabe, hier ist er die Bedingung dafuer, dass es ein Morgen gibt.
//
// BEIM ANLEGEN steht dasselbe seit 27.12.2026 in Schritt 2 (identitaet.dart,
// [_Identitaet._passwortImEinstieg]). Wer wiederherstellt, kommt an keinem
// Schritt vorbei; fuer ihn ist diese Seite.
part of '../home.dart';

extension _BrowserStart on _HomeState {
  /// Nach dem Wiederherstellen: im Browser ist das App-Passwort der normale
  /// Weg und steht gleich als Feld da. Ohne geht es auch, aber klein
  /// und mit dem, was es heisst.
  Widget browserSchutzScreen() {
    final da = st.faktoren.isNotEmpty;
    return SingleChildScrollView(
      key: const ValueKey('browser-schutz'),
      padding: const EdgeInsets.fromLTRB(22, 17, 22, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        h2(t('enrollPw')),
        const SizedBox(height: 6),
        Text(t(da ? 'n_browser.passwortDa' : 'n_browser.passwortText'),
            style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
        const SizedBox(height: 14),
        if (da)
          _knopfBreite(outlineBtn(t('secureDone'), _weiterNachSchutz,
              padding: const EdgeInsets.all(14)))
        else ...[
          ..._passwortFelder(_browserPasswortFestlegen),
          const SizedBox(height: 14),
          _knopfBreite(outlineBtn(
              t(_pwLaeuft ? 'n_browser.passwortLaeuft' : 'n_browser.passwortKnopf'),
              _pwLaeuft ? null : _browserPasswortFestlegen,
              padding: const EdgeInsets.all(14))),
          const SizedBox(height: 10),
          Text(t('pwLostNote'), style: mono(size: 11, color: p.dim, height: 1.5)),
          const SizedBox(height: 14),
          _textVerweis(t('n_browser.nurProbieren'), _weiterNachSchutz,
              key: const ValueKey('browser-nur-probieren')),
        ],
      ]),
    );
  }

  Future<void> _browserPasswortFestlegen() async {
    if (_pwLaeuft) return;
    await _passwortAnlegen();
    if (!mounted) return;
    if (st.faktoren.isNotEmpty && screen == 'secure') go('chats');
  }
}
