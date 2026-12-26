// zurueck.js — in Firefox fuehrt der Zurueck-Knopf eine Seite zurueck statt aus BitDM hinaus.
//
// WARUM (26.12.2026): Flutter legt beim Start zwei Eintraege im Verlauf an, einen zum
// Zurueckgehen und einen darueber, auf dem man steht. Firefox ueberspringt beim Knopf und bei
// Alt+Links jeden Eintrag, auf dem niemand etwas angetippt hat, und das ist der untere immer:
// der zweite kommt, bevor jemand tippen kann. Zurueck aus einer Gruppe der Einstellungen
// verliess deshalb BitDM, oder der Knopf war grau. Chrome zaehlt jeden Tipp fuer beide.
//
// DER ZWEITE EINTRAG WARTET BIS ZUM ERSTEN TIPP. Dann steht man noch auf dem unteren, und er
// zaehlt als benutzt. Vorher gibt es in der App ohnehin nichts, wohin es zurueckginge.
//
// Mit `page.goBack()` von Playwright sieht man den Fehler nicht, das ueberspringt nichts. Der
// echte Knopf: tools/web_zurueck.py.
//
// EINE EIGENE DATEI, weil die CSP von bitdm.net/app/ kein Skript im Dokument erlaubt. Fehlt
// sie, startet die App trotzdem.
(function () {
  'use strict';

  var tipp = navigator.userActivation;
  if (!/Firefox\//.test(navigator.userAgent) || !tipp || tipp.hasBeenActive) return;

  var ersetze = history.replaceState;
  var wartet = null;
  history.pushState = function () { wartet = arguments; };
  // Was den wartenden Eintrag aendern soll, darf nicht den unteren treffen.
  history.replaceState = function () {
    if (wartet) wartet = arguments;
    else ersetze.apply(history, arguments);
  };

  var arten = ['pointerdown', 'pointerup', 'click', 'keydown', 'touchend'];
  function los() {
    if (!tipp.hasBeenActive) return;
    arten.forEach(function (a) { window.removeEventListener(a, los, true); });
    // Darunter kommen die echten wieder zum Vorschein.
    delete history.pushState;
    delete history.replaceState;
    if (wartet) history.pushState.apply(history, wartet);
  }
  arten.forEach(function (a) { window.addEventListener(a, los, true); });
})();
