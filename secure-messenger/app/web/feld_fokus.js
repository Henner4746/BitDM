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

  // KAM DIE VORLESEHILFE ERST NACH DEM ERSTEN TEXTFELD DAZU, tippt man in Safari ins
  // Leere: das Passwort steht im Feld, die App sieht nichts, und sie bleibt zu
  // (Funktionstest vom 25.12.2026, B-012). Flutter entscheidet beim ersten Feld
  // fuer immer, worueber es mit dem Browser spricht (HybridTextEditing.strategy).
  // War die Vorlesehilfe da noch aus, ist es sein eigenes Feld (.flt-text-editing),
  // und das im Vorlesebaum hat keine Verbindung. In Chrome holt sich das eigene den
  // Fokus von selbst zurueck, in Safari nicht. Also geben wir ihn hin, samt Namen.
  //
  // WELCHES, entscheidet der Ort, nicht die Reihenfolge: Flutter laesst jedes Feld von
  // vorhin fuers Ausfuellen stehen, weit ausserhalb des Bildes. Nach einem Foto war das
  // letzte die Bildunterschrift, und alles Getippte ging dorthin statt in den Chat.
  // Beim Druecken liegt das richtige noch nicht da, deshalb das kurze Warten.
  //
  // Lief die Vorlesehilfe von Anfang an, gibt es das eigene Feld nicht.
  var VORLESEFELD = '[data-semantics-role="text-field"]';

  function gibAnFlutter(e) {
    var feld = e.target;
    if (!feld || !feld.matches) return;
    if (feld.matches('.flt-text-editing')) {
      // Es hat keinen Namen, angesagt wuerde nur "Textfeld". Ihn traegt das Feld im
      // Vorlesebaum an derselben Stelle; dorthin rueckt dieses erst gleich danach.
      setTimeout(function () { nenne(feld); }, 100);
      return;
    }
    if (feld.matches(VORLESEFELD)) reiche(feld, performance.now() + 1500);
  }

  function reiche(feld, bis) {
    if (document.activeElement !== feld) return;
    var alle = document.querySelectorAll('flt-text-editing-host .flt-text-editing');
    for (var i = 0; i < alle.length; i++) {
      if (alle[i] !== feld && liegtIn(alle[i], feld)) {
        alle[i].focus({ preventScroll: true });
        return;
      }
    }
    if (alle.length && performance.now() < bis) {
      requestAnimationFrame(function () { reiche(feld, bis); });
    }
  }

  // Ob die Mitte von [eigenes] in [feld] liegt.
  function liegtIn(eigenes, feld) {
    var b = eigenes.getBoundingClientRect(), r = feld.getBoundingClientRect();
    var x = b.left + b.width / 2, y = b.top + b.height / 2;
    return b.width > 0 && x >= r.left && x <= r.right && y >= r.top && y <= r.bottom;
  }

  function nenne(eigenes) {
    document.querySelectorAll(VORLESEFELD).forEach(function (f) {
      var name = f.getAttribute('aria-label');
      if (name && f !== eigenes && liegtIn(eigenes, f)) eigenes.setAttribute('aria-label', name);
    });
  }

  window.addEventListener('focusin', gibAnFlutter, true);
})();
