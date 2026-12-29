// Klingt etwas danach, dass jemand nicht mehr leben will? Dann gibt es hier nur noch Hilfe
// (Muster und Regeln: notlage.txt). Nichts wird gemerkt oder verschickt.
// NUMMERN GEPRUEFT AM 28.12.2026: telefonseelsorge.de, 988lifeline.org, samaritans.org, findahelpline.com.
(function () {
  'use strict';
  var ganz = [], irgendwo = [], offen = [];
  __MUSTER__.forEach(function (m) { (m[0] === '=' ? ganz : m[0] === '?' ? offen : irgendwo).push(new RegExp(/^[=?]/.test(m) ? m.slice(1) : m)); });
  // 2: Hilfe zeigen. 1: noch offen, gar nichts zeigen. 0: eine gewoehnliche Suche.
  window.bitdmNotlage = function (s) {
    var f = s.toLowerCase().replace(/ä/g, 'ae').replace(/ö/g, 'oe').replace(/ü/g, 'ue').replace(/ß/g, 'ss').replace(/[^a-z0-9]+/g, ' ').trim();
    function passt(m) { return m.test(f); }
    return irgendwo.some(passt) || ganz.some(passt) ? 2 : offen.some(passt) ? 1 : 0;
  };
  var text = {
    de: ['Du musst da nicht allein durch.', 'Bei der TelefonSeelsorge hört dir jemand zu: Tag und Nacht, kostenlos und anonym.',
      [['0800 111 0 111 anrufen', 'tel:08001110111', '0800 111 0 111'], ['116 123 anrufen', 'tel:116123', '116 123'], ['Lieber schreiben', 'https://online.telefonseelsorge.de/', 'Schreiben'], ['Außerhalb von Deutschland', 'https://findahelpline.com/', 'Andere Länder']], 'Bist du gerade in Gefahr, ruf die 112 an.'],
    en: ['You don’t have to go through this alone.', 'Someone will listen: day and night, free of charge.',
      [['Find help in your country', 'https://findahelpline.com/', 'Your country'], ['US: call 988', 'tel:988', 'US: call 988'], ['US: text 988', 'sms:988', 'US: text 988'], ['UK: call 116 123', 'tel:116123', 'UK: 116 123']], 'If you are in danger right now, call your local emergency number.']
  };
  // Fuellt [el], [kurz] im schmalen Chat. Ruhig und sofort da: nichts fliegt, nichts entschluesselt sich.
  window.bitdmHilfe = function (el, sp, kurz) {
    var t = text[sp], h = document.createElement('h3'), p = document.createElement('p'), w = document.createElement('p'), g = document.createElement('p');
    el.classList.add('beistand'); h.textContent = t[0]; p.textContent = t[1]; w.className = 'beistand-wege'; g.textContent = t[3];
    t[2].forEach(function (x) {
      var a = document.createElement('a'); a.textContent = x[kurz ? 2 : 0]; if (kurz) a.setAttribute('aria-label', x[0]); a.href = x[1];
      if (x[1].indexOf('http') === 0) { a.target = '_blank'; a.rel = 'noopener noreferrer'; }
      w.append(a);
    });
    el.append(h, p, w, g);
  };
})();
