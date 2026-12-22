// feld_fokus.js — mit Vorlesehilfe behaelt ein Textfeld beim Tipp auf einen
// Knopf den Fokus.
//
// WARUM (Zweiertest vom 22.12.2026, auch in 2.3.0): mit Vorlesehilfe ist ein
// Textfeld der App ein echtes <textarea> im Semantikbaum. Knoepfe darin nehmen
// selbst keinen Fokus an, also gibt ihn der Browser beim Druecken dem naechsten
// Knoten darueber, der es kann: dem Tastenfang (home/tastatur.dart), der ueber
// der ganzen Seite liegt. Das Feld verliert dabei seine Verbindung zu Flutter
// und bekommt sie je nach Tempo nicht wieder: nach der ersten Nachricht kam
// kein Buchstabe mehr an, auch nicht nach einem Tipp ins Feld (1 von 5).
//
// NUR DIESER EINE FALL wird verhindert: der Fokus steht in einem Feld, und er
// ginge an etwas, das dieses Feld selbst enthaelt. Wer ein anderes Feld oder
// etwas mit eigenem Fokus antippt, bekommt ihn wie bisher. Der Klick selbst
// kommt immer an.
//
// EINE EIGENE DATEI, weil die CSP von bitdm.net/app/ kein Skript im Dokument
// erlaubt. Ohne Vorlesehilfe gibt es keine solchen Felder, dann tut sie nichts.
(function () {
  'use strict';

  window.addEventListener('mousedown', function (e) {
    var feld = document.activeElement;
    if (!feld || feld.getAttribute('data-semantics-role') !== 'text-field') return;
    var ziel = e.target && e.target.closest &&
        e.target.closest('[tabindex], input, textarea, button, a[href]');
    if (ziel && ziel !== feld && ziel.contains(feld)) e.preventDefault();
  }, true);
})();
