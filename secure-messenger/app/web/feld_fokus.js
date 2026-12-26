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
    if (!feld || !feld.matches || belebt) return;
    if (feld.matches('.flt-text-editing')) {
      // Es hat keinen Namen, angesagt wuerde nur "Textfeld". Ihn traegt das Feld im
      // Vorlesebaum an derselben Stelle; dorthin rueckt dieses erst gleich danach.
      setTimeout(function () { nenne(feld); }, 100);
      return;
    }
    if (feld.matches(VORLESEFELD)) {
      reiche(feld, performance.now() + 1500);
      belebe(feld);
    }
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

  // EIN FELD MIT FOKUS, DAS FLUTTER NICHT MEHR HOERT. Verliert es den Fokus an nichts
  // (anderer Tab, „Fertig“ auf der Tastatur), haengt Flutter es ab. Wieder an haengt es
  // das Feld nur, wenn sich dabei auch fuer die App der Fokus aendert — und die glaubt
  // oft, er sei nie weg gewesen. Dann ging nach jedem Tabwechsel die erste Nachricht
  // ins Leere (Firefox 4 von 5, auch in 2.3.1). Also einmal ganz loslassen und wieder
  // nehmen. Nicht zu frueh: auf einem langsamen Geraet braucht Flutter ein paar Bilder,
  // bis es das Feld von selbst anhaengt.
  //
  // WAS BIS DAHIN GETIPPT WIRD, KOMMT MIT. Flutter schreibt beim Anhaengen seinen eigenen
  // Stand ins Feld, deshalb merkt es sich hier jeder Tastendruck ([getippt]). Ausser im
  // Feld steht dann etwas anderes als [vorher]: sonst kaeme eine gesendete zurueck.
  var wache = null;
  var belebt = false;

  function belebe(feld) {
    wache = { feld: feld, vorher: feld.value, getippt: null, seit: performance.now(),
              bilder: 0, versuche: 0 };
    sieh(wache);
  }

  function sieh(w) {
    var feld = w.feld;
    if (w !== wache) return;
    if (document.activeElement !== feld ||
        document.querySelector('flt-text-editing-host .flt-text-editing')) {
      wache = null;
      return;
    }
    if (haengtAnFlutter(feld)) {
      wache = null;
      if (w.getippt !== null && w.getippt !== w.vorher && feld.value === w.vorher) {
        feld.value = w.getippt;
        feld.dispatchEvent(new Event('input', { bubbles: true }));
      }
      return;
    }
    if (++w.bilder > 12 && performance.now() - w.seit > 150) {
      if (w.versuche++ === 2) {
        wache = null;
        return;
      }
      belebt = true;
      feld.blur();
      setTimeout(function () {
        var frei = document.activeElement;
        if (!frei || frei === document.body || frei === feld || frei.contains(feld)) {
          feld.focus({ preventScroll: true });
        }
        belebt = false;
        w.bilder = 0;
        w.seit = performance.now();
        sieh(w);
      }, 60);
      return;
    }
    requestAnimationFrame(function () { sieh(w); });
  }

  window.addEventListener('input', function (e) {
    if (wache && e.target === wache.feld && !haengtAnFlutter(wache.feld)) {
      wache.getippt = wache.feld.value;
    }
  }, true);

  // Solange Flutter ein Feld hoert, haelt es dort das Uebliche bei Mausbewegungen auf
  // (preventDefaultForMouseEvents). Das ist das einzige, woran man es von aussen sieht.
  function haengtAnFlutter(feld) {
    return !feld.dispatchEvent(new MouseEvent('mousemove', { cancelable: true }));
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
