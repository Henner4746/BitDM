// lade.js — was auf dem Ladebildschirm steht, bis die App da ist.
//
// WARUM ES DAS GIBT (Nachttest vom 22.12.2026): riss die Leitung beim Laden ab,
// lief der Balken endlos weiter, auch als das Netz laengst wieder da war. Bei
// langsamem Netz sah man eine halbe Minute lang nicht, ob ueberhaupt etwas
// geschieht.
//
// EINE EIGENE DATEI, weil die CSP von bitdm.net/app/ kein Skript im Dokument
// erlaubt. Sie muss VOR flutter_bootstrap.js laufen: dessen Fehler faengt sie.
// Fehlt sie, bleibt der einfache Balken aus index.html — die App startet auch so.
//
// KEIN fetch UMGEBOGEN, um Bytes zu zaehlen: Chrome merkt sich das uebersetzte
// canvaskit.wasm nur, wenn es die Antwort unveraendert bekommt, und jeder
// spaetere Start wuerde langsamer. Der Balken kennt deshalb nur, was wirklich
// fertig ist: erst die App, dann der Zeichenmotor, dann der Start.
(function () {
  'use strict';

  var lade = document.getElementById('lade');
  var zeile = document.getElementById('lade-text');
  var knopf = document.getElementById('lade-knopf');
  if (!lade || !zeile || !knopf) return;

  var de = /^de/i.test(navigator.language || '');
  var TEXTE = {
    groesse: de ? 'Beim ersten Mal werden rund 5 MB geladen.'
                : 'The first time, about 5 MB are loaded.',
    langsam: de ? 'Das dauert länger als sonst. Die Verbindung ist gerade langsam.'
                : 'This is taking longer than usual. The connection is slow right now.',
    ohneNetz: de ? 'Keine Verbindung zum Internet. Es geht weiter, sobald sie wieder da ist.'
                 : 'No internet connection. It continues as soon as it is back.',
    fehler: de ? 'Das Laden hat nicht geklappt. Prüf deine Verbindung und versuch es noch einmal.'
               : 'Loading did not work. Check your connection and try again.',
    nochmal: de ? 'Noch einmal' : 'Try again'
  };

  // Anteile nach Groesse (gepackt: App 1,4 MB, Zeichenmotor 2,9 MB), der Rest
  // ist das Starten selbst.
  var ANTEIL = { app: 30, motor: 60, bereit: 7 };
  var stand = 3;
  var fertig = {};
  var gescheitert = false;

  function balken() {
    lade.style.setProperty('--stand', stand + '%');
  }

  /** Ist die App schon zu sehen? Dann redet hier niemand mehr. */
  function daIst() {
    return !!document.querySelector('flutter-view, flt-glass-pane');
  }

  function sage(text, mitKnopf) {
    zeile.textContent = text;
    knopf.hidden = !mitKnopf;
  }

  function schritt(name) {
    if (fertig[name] || !ANTEIL[name]) return;
    fertig[name] = true;
    stand += ANTEIL[name];
    balken();
  }

  function fehler() {
    if (daIst() || gescheitert) return;
    gescheitert = true;
    lade.classList.add('steht');
    sage(navigator.onLine === false ? TEXTE.ohneNetz : TEXTE.fehler, true);
  }

  knopf.textContent = TEXTE.nochmal;
  knopf.addEventListener('click', function () { location.reload(); });

  // Ein Skript, das nicht ankommt, meldet sich nur am Element selbst; deshalb
  // auf dem Weg nach unten (true), nicht beim Aufsteigen.
  window.addEventListener('error', function (e) {
    var ziel = e.target;
    if (ziel && ziel.tagName === 'SCRIPT') fehler();
  }, true);

  window.addEventListener('offline', function () {
    if (!daIst() && !gescheitert) sage(TEXTE.ohneNetz, true);
  });
  // Abgerissen und wieder da: von selbst noch einmal, auch ohne Fehler — eine
  // halb geholte Datei haengt sonst an der toten Leitung. Was schon geladen
  // war, kommt aus dem Zwischenspeicher.
  window.addEventListener('online', function () {
    if (!daIst()) location.reload();
  });

  setTimeout(function () {
    if (!daIst() && !gescheitert && !zeile.textContent) sage(TEXTE.groesse, false);
  }, 2500);
  setTimeout(function () {
    if (!daIst() && !gescheitert) {
      sage(navigator.onLine === false ? TEXTE.ohneNetz : TEXTE.langsam, true);
    }
  }, 20000);

  lade.classList.add('echt');
  balken();

  window.bitdmLade = { schritt: schritt, fehler: fehler };
})();
