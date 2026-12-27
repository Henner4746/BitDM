// Ostereier. Wer sie nicht findet, verpasst nichts; keins stoert, keins schickt etwas ab.
(function () {
  'use strict';
  var root = document.documentElement, ruhig = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  function de() { return root.getAttribute('data-lang') === 'de'; }

  // 1. Mara antwortet, wenn man im Chat der Startseite weiterschreibt: chat.js.

  // 2. Hoch hoch runter runter links rechts links rechts b a: es regnet Chiffre.
  var folge = 'ArrowUp ArrowUp ArrowDown ArrowDown ArrowLeft ArrowRight ArrowLeft ArrowRight b a'.split(' '), stelle = 0, regnet = false;
  document.addEventListener('keydown', function (e) {
    stelle = e.key === folge[stelle] ? stelle + 1 : e.key === folge[0] ? 1 : 0;
    if (stelle === folge.length) { stelle = 0; regen(); }
  });
  function regen() {
    if (ruhig || regnet) return;
    regnet = true;
    var c = document.createElement('canvas'), x = c.getContext('2d'), b = c.width = innerWidth, h = c.height = innerHeight, s = 18, salat = 'ABCDEFGHJKLMNPQRSTUVWXYZ234567', spalten = [], start = performance.now(), letzt = 0;
    c.className = 'regen'; document.body.append(c);
    for (var i = 0; i < b / s; i++) spalten.push(-Math.random() * 26);
    (function bild(jetzt) {
      var t = (jetzt - start) / 1000;
      if (t > 6) { c.remove(); regnet = false; return; }
      c.style.opacity = Math.min(1, t * 2, (6 - t) / 1.2);
      if (jetzt - letzt > 45) {
        letzt = jetzt; x.fillStyle = 'rgba(11,12,18,.17)'; x.fillRect(0, 0, b, h); x.font = '600 15px "Chivo Mono",monospace';
        spalten.forEach(function (y, n) {
          x.fillStyle = Math.random() < .1 ? '#f3f5fe' : '#9184d9'; x.fillText(salat[Math.random() * salat.length | 0], n * s, y * s);
          spalten[n] = y * s > h && Math.random() < .03 ? 0 : y + 1;
        });
      }
      requestAnimationFrame(bild);
    })(start);
  }

  // 3. Die Suche hat Humor (suche.js fragt hier nach).
  var sprueche = [
    [/^(hallo|hi|hey|moin|servus|hello)$/, 'Hallo du!', 'Hello there!', 'Nur wir zwei hier. Und niemand liest mit.', 'Just the two of us. And nobody reads along.'],
    [/^42$/, 'Die Antwort.', 'The answer.', 'Aber wie war noch mal die Frage?', 'But what was the question again?'],
    [/^(suppe|soup)$/, 'Steht auf dem Tisch.', 'Is on the table.', 'Schick Mara auf der Startseite doch mal eine Nachricht.', 'Try sending Mara a message on the home page.'],
    [/^(geheimnis|secret|osterei|ostereier|easter ?eggs?)$/, 'Pssst.', 'Pssst.', 'Hoch, hoch, runter, runter, links, rechts, links, rechts, B, A.', 'Up, up, down, down, left, right, left, right, B, A.'],
    [/^(meine nummer|telefonnummer|my number|phone number)$/, 'Wollen wir gar nicht wissen.', 'We don’t want to know.', 'Behalt sie. BitDM fragt nie danach.', 'Keep it. BitDM never asks.'],
    [/^(nsa|bnd|cia|fbi)$/, 'Schöne Grüße!', 'Say hi!', 'Hier gibt es leider nichts zu sehen.', 'Sadly, there is nothing to see here.']
  ];
  window.bitdmSpruch = function (frage) {
    var f = frage.trim().toLowerCase().replace(/[!?.]+$/, ''), s = sprueche.filter(function (x) { return x[0].test(f); })[0];
    return s ? (de() ? [s[1], s[3]] : [s[2], s[4]]) : null;
  };

  // 4. Fuer die, die in die Konsole schauen.
  try { console.log('%c BitDM %c\n' + (de() ? 'Neugierig? Gut so. Der ganze Quellcode liegt offen:' : 'Curious? Good. All of the source code is open:') + '\nhttps://github.com/Henner4746/BitDM\n' + (de() ? 'Lücke gefunden? kontakt@bitdm.net' : 'Found a hole? kontakt@bitdm.net'), 'background:#423a6a;color:#d2cefd;font:700 22px monospace;padding:4px 10px', ''); } catch (e) {}
})();
