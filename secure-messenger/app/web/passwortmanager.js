// passwortmanager.js — die zwoelf Woerter in den Passwortmanager des Browsers und zurueck.
// Aufgerufen von lib/core/passwortmanager_web.dart, nur auf Tipp.
//
// ZWEI WEGE. Chromium hat eine Schnittstelle fuer Knoepfe (PasswordCredential). Firefox,
// Safari und Passwortmanager als Erweiterung verstehen nur ein echtes Formular; das
// entsteht erst beim Tipp und ist danach wieder weg.
//
// SICHERHEITSRELEVANT:
//   * Das Formular hat kein Ziel und seine Felder keinen Namen. Abgeschickt wird nichts,
//     und die CSP (form-action 'none') verboete es auch.
//   * Kein console, keine URL, kein Speicher. Nach aussen geht nur, was zurueckgegeben wird.
//   * mediation 'required' und preventSilentAccess: der Browser gibt den Eintrag nie her,
//     ohne den Menschen zu fragen.
//
// EINE EIGENE DATEI, weil die CSP von bitdm.net/app/ kein Skript im Dokument erlaubt.
// Fehlt sie, bietet BitDM den Knopf nicht an.
(function () {
  'use strict';

  var offen = null;

  function knopfWeg() {
    return !!(window.isSecureContext && window.PasswordCredential &&
        navigator.credentials && navigator.credentials.store);
  }

  function nieStill() {
    try {
      var p = navigator.credentials.preventSilentAccess();
      if (p && p.catch) p.catch(function () {});
    } catch (_) { /* dann fragt der Browser ohnehin */ }
  }

  function antwort(stand, text) { return { stand: stand, text: text || null }; }

  async function speichere(name, woerter) {
    try {
      await navigator.credentials.store(
          new PasswordCredential({ id: name, name: name, password: woerter }));
      nieStill();
      // Ob der Mensch zugestimmt hat, sagt der Browser nicht.
      return antwort('browserFragt');
    } catch (_) {
      return antwort('fehler');
    }
  }

  async function hole() {
    try {
      var e = await navigator.credentials.get({ password: true, mediation: 'required' });
      nieStill();
      // Kein Eintrag und "Abbrechen" sehen hier gleich aus.
      if (!e || e.type !== 'password') return antwort('nichtsDa');
      return antwort('geholt', e.password);
    } catch (_) {
      return antwort('fehler');
    }
  }

  // [t]: titel, text, name, woerter (Feldnamen), ja, nein. [vorher]: was gespeichert werden
  // soll, oder null beim Holen.
  function formular(t, vorher) {
    brichAb();
    return new Promise(function (fertig) {
      var alterFokus = document.activeElement;
      var decke = document.createElement('div');
      decke.id = 'bitdm-passwortmanager';
      decke.setAttribute('role', 'dialog');
      decke.setAttribute('aria-modal', 'true');
      decke.setAttribute('aria-labelledby', 'bitdm-pm-titel');
      decke.style.cssText = 'position:fixed;inset:0;z-index:2147483000;display:flex;' +
          'align-items:center;justify-content:center;padding:16px;box-sizing:border-box;' +
          'background:rgba(0,0,0,.72);overflow:auto;' +
          'font:15px/1.5 system-ui,-apple-system,"Segoe UI",sans-serif;color:#e8e9f2';

      var f = document.createElement('form');
      f.autocomplete = 'on';
      f.style.cssText = 'width:100%;max-width:380px;margin:auto;padding:20px;box-sizing:border-box;' +
          'background:#171923;border:1px solid #3a3e52;border-radius:12px;' +
          'display:flex;flex-direction:column;gap:12px';

      var titel = document.createElement('h2');
      titel.id = 'bitdm-pm-titel';
      titel.textContent = t.titel;
      titel.style.cssText = 'margin:0;font-size:18px;line-height:1.3';
      var text = document.createElement('p');
      text.textContent = t.text;
      text.style.cssText = 'margin:0;color:#b9bdd0;font-size:14px';
      f.append(titel, text);

      function feld(id, beschriftung, art, auto, wert) {
        var l = document.createElement('label');
        l.htmlFor = id;
        l.textContent = beschriftung;
        l.style.cssText = 'display:flex;flex-direction:column;gap:4px;font-size:13px;color:#b9bdd0';
        var i = document.createElement('input');
        i.id = id;
        i.type = art;
        // 16 px, sonst zoomt das iPhone beim Antippen hinein.
        i.style.cssText = 'font:16px system-ui,sans-serif;min-height:44px;padding:0 12px;width:100%;' +
            'box-sizing:border-box;color:#e8e9f2;background:#0b0c12;border:1px solid #565b75;border-radius:8px';
        i.setAttribute('autocomplete', auto);
        i.setAttribute('autocapitalize', 'none');
        i.setAttribute('autocorrect', 'off');
        i.spellcheck = false;
        if (wert != null) i.value = wert;
        l.append(i);
        f.append(l);
        return i;
      }
      var name = feld('bitdm-pm-name', t.name, 'text', 'username', vorher && vorher.name);
      var pw = feld('bitdm-pm-woerter', t.woerter, 'password',
          vorher ? 'new-password' : 'current-password', vorher && vorher.woerter);

      function knopf(beschriftung, art, haupt) {
        var b = document.createElement('button');
        b.type = art;
        b.textContent = beschriftung;
        b.style.cssText = 'font:600 15px system-ui,sans-serif;min-height:44px;border-radius:8px;cursor:pointer;' +
            (haupt ? 'color:#0b0c12;background:#b5abfc;border:0'
                : 'color:#d2cefd;background:none;border:1px solid #565b75');
        f.append(b);
        return b;
      }
      knopf(t.ja, 'submit', true);
      knopf(t.nein, 'button', false).addEventListener('click', function () { zu(antwort('abgebrochen')); });

      // FLUTTER HOERT AM FENSTER auf Tipper und naehme sie sich. Die Tasten haelt [taste] auf.
      ['pointerdown', 'pointerup', 'pointermove', 'mousedown', 'mouseup',
        'click', 'touchstart', 'touchend', 'wheel', 'focusin', 'focusout', 'input', 'beforeinput',
        'paste', 'copy', 'cut', 'contextmenu'].forEach(function (a) {
        decke.addEventListener(a, function (e) { e.stopPropagation(); });
      });

      function verdeckt() {
        // Die Woerter bleiben beim Weglegen nirgends stehen.
        if (vorher && document.visibilityState === 'hidden') zu(antwort('abgebrochen'));
      }
      document.addEventListener('visibilitychange', verdeckt);
      // Der Zurueck-Knopf blaettert in der App darunter: dann gehoert das Formular nirgends mehr hin.
      function zurueck() { zu(antwort('abgebrochen')); }
      window.addEventListener('popstate', zurueck);

      function zu(a) {
        // NUR DAS EIGENE: eine spaete Antwort traefe sonst das naechste Formular, und das ginge
        // auch beim Sperren nicht mehr zu.
        if (offen !== zu) return;
        offen = null;
        document.removeEventListener('visibilitychange', verdeckt);
        window.removeEventListener('popstate', zurueck);
        // Leer, bevor es verschwindet: Firefox haelt ein verschwundenes Formular unter Umstaenden
        // fuer ein abgeschicktes. Nach "Speichern" ist genau das gewollt.
        if (a.stand !== 'browserFragt') name.value = pw.value = '';
        decke.remove();
        dahinter.forEach(function (e) { e.inert = false; });
        vorher = null;
        if (alterFokus && alterFokus.isConnected && alterFokus.focus) alterFokus.focus();
        fertig(a);
      }

      var unterwegs = false;
      f.addEventListener('submit', function (e) {
        e.preventDefault();
        if (!vorher) {
          var w = pw.value;
          pw.value = '';
          zu(w ? antwort('geholt', w) : antwort('nichtsDa'));
          return;
        }
        if (unterwegs) return;
        unterwegs = true;
        // SO ERKENNT DER BROWSER EINE GEGLUECKTE ANMELDUNG ohne neue Seite: eine Abfrage
        // gelingt, danach ist das Formular weg. Geholt wird eine feste eigene Datei, und
        // mitgeschickt wird nichts. HAENGT DAS NETZ, geht das Formular nach fuenf Sekunden
        // trotzdem zu: laenger sollen die Woerter nicht darin stehen.
        Promise.race([
          fetch('favicon.png', { cache: 'no-store', credentials: 'omit' }).catch(function () {}),
          new Promise(function (r) { setTimeout(r, 5000); })
        ]).then(function () {
          if (offen !== zu) return;
          history.replaceState(history.state, '');
          zu(antwort('browserFragt'));
        });
      });

      decke.append(f);
      // DIE APP DAHINTER IST SO LANGE STILL: sonst fuehrte die Tab-Taste aus dem Formular in
      // Knoepfe, die niemand sieht, und eine Vorlesehilfe laese sie vor.
      var dahinter = [].filter.call(document.body.children, function (e) { return !e.inert; });
      dahinter.forEach(function (e) { e.inert = true; });
      zu.decke = decke;
      offen = zu;
      document.body.append(decke);
      pw.focus();
    });
  }

  // TASTEN IM FORMULAR SIEHT FLUTTER NICHT. Es hoert am Fenster, bevor sie im Formular
  // ankommen, und behielt Escape fuer sich: das Formular ging damit nicht zu (gemessen am
  // 28.12.2026). Diese Datei steht vor Flutter im Dokument und ist deshalb zuerst dran. Was der
  // Browser selbst mit der Taste tut (schreiben, weiterspringen, absenden), bleibt.
  //
  // AUCH, WENN DANEBEN GETIPPT WURDE und kein Feld mehr dran ist (body). Was eine Erweiterung
  // eingehaengt hat, bekommt seine Tasten weiter.
  function taste(e) {
    if (!offen || !(e.target === document.body || offen.decke.contains(e.target))) return;
    e.stopImmediatePropagation();
    if (e.type === 'keydown' && e.key === 'Escape') brichAb();
  }
  ['keydown', 'keyup', 'keypress'].forEach(function (a) { window.addEventListener(a, taste, true); });

  // Beim Sperren und Loeschen: das Formular liegt ueber der App und ginge sonst nicht zu.
  function brichAb() { if (offen) offen(antwort('abgebrochen')); }

  // KEIN ANDERES PASSWORTFELD DARF AN DIESEN EINTRAG. Der Browser kennt nur die Adresse,
  // nicht die App. Lag der Eintrag erst einmal da, geschah am Sperrbildschirm zweierlei
  // (gemessen am 26.12.2026):
  //   * Chrome fragte nach dem Entsperren "Passwort aktualisieren?". Ein Tipp darauf, und
  //     statt der zwoelf Woerter stand das App-Passwort im Eintrag.
  //   * Firefox fuellte die zwoelf Woerter von selbst ins Feld.
  // Auf autocomplete="off" hoeren beide bei Passwoertern nicht. Chrome merkt sich nichts
  // aus einem "one-time-code", Firefox fuellt nichts in ein "new-password". Beim Antippen
  // bieten sie den Eintrag weiter an; das ist die Wahl des Menschen und aendert ihn nicht.
  //
  // FUER JEDES FELD, auch ohne Eintrag: er kann von frueher oder einem anderen Geraet sein.
  var KEIN_PASSWORT = /Firefox\//.test(navigator.userAgent) ? 'new-password' : 'one-time-code';

  function nimmAus(i) {
    if (i.type === 'password' && !(offen && i.closest('#bitdm-passwortmanager')) &&
        i.getAttribute('autocomplete') !== KEIN_PASSWORT) {
      i.setAttribute('autocomplete', KEIN_PASSWORT);
    }
  }
  function seheNach(knoten) {
    if (knoten.nodeType !== 1) return;
    if (knoten.tagName === 'INPUT') nimmAus(knoten);
    else if (knoten.firstElementChild) knoten.querySelectorAll('input').forEach(nimmAus);
  }
  new MutationObserver(function (alle) {
    alle.forEach(function (m) {
      if (m.type === 'childList') m.addedNodes.forEach(seheNach);
      else seheNach(m.target);
    });
  }).observe(document.documentElement,
      { subtree: true, childList: true, attributes: true, attributeFilter: ['type', 'autocomplete'] });

  window.bitdmPasswortmanager = {
    knopfWeg: knopfWeg,
    speichere: speichere,
    hole: hole,
    formularSpeichern: function (t, name, woerter) {
      return formular(t, { name: name, woerter: woerter });
    },
    formularHolen: function (t) { return formular(t, null); },
    brichAb: brichAb
  };
})();
