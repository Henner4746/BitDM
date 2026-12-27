// Der Chat auf der Startseite: man kann hineinschreiben. Wer abschickt, sieht seine Nachricht und
// bekommt gesagt, wo es in echt geht (Henrik, 27.12.2026). Nichts davon verlaesst die Seite.
(function () {
  'use strict';
  var chat = document.querySelector('.held-chat .app'), form = chat && chat.querySelector('form'), feld = form && form.querySelector('input'), verlauf = chat && chat.querySelector('.app-verlauf'), blatt = chat && chat.querySelector('.app-blatt');
  if (!form) return;
  var root = document.documentElement, gezeigt = false, wartet = false, nr = 0, beruehrt = false;
  function de() { return root.getAttribute('data-lang') === 'de'; }
  function text(el) { return el.getAttribute(de() ? 'data-de' : 'data-en'); }
  function sprache() { if (!beruehrt) feld.value = text(feld); feld.placeholder = de() ? 'Nachricht' : 'Message'; }
  feld.readOnly = false; sprache();
  document.querySelectorAll('[data-set-lang]').forEach(function (b) { b.addEventListener('click', sprache); });
  feld.addEventListener('focus', function () { if (!beruehrt) feld.select(); });
  feld.addEventListener('input', function () { beruehrt = true; });

  function blase(inhalt, ich) {
    var b = document.createElement('div'), f = document.createElement('div'), z = new Date();
    b.className = 'blase neu' + (ich ? ' ich' : ''); b.textContent = inhalt; f.className = 'blase-fuss';
    f.textContent = ('0' + z.getHours()).slice(-2) + ':' + ('0' + z.getMinutes()).slice(-2); b.append(f);
    // Die Hoehe bleibt: oben geht hinaus, was unten dazukommt.
    if (!verlauf.style.height) { verlauf.style.height = verlauf.getBoundingClientRect().height + 'px'; verlauf.classList.add('voll'); }
    verlauf.append(b);
    if (ich && window.bitdmSende) { b.classList.remove('neu'); window.bitdmSende(form.querySelector('.app-pfeil'), b); }
    return f;
  }
  function haken(f) { var h = document.createElement('span'); h.className = 'haken'; h.textContent = '✓✓'; f.append(h); }

  // OSTEREI: Wer trotzdem hier weiterschreibt, bekommt Antwort von Mara.
  var antworten = [['Beeilt euch, sie wird kalt!', 'Hurry, it’s getting cold!'], ['Es gibt auch Nachtisch.', 'There’s dessert, too.'], ['Der Hund hat deine Schüssel gefunden.', 'The dog found your bowl.'],
    ['Okay, jetzt ist sie leer. Kommt trotzdem.', 'Okay, it’s empty now. Come anyway.'], ['Du weißt, dass ich nur eine Webseite bin?', 'You know I’m just a website, right?']];
  form.addEventListener('submit', function (e) {
    e.preventDefault();
    var inhalt = feld.value.trim();
    if (!inhalt || wartet) return;
    wartet = beruehrt = true; feld.value = '';
    var fuss = blase(inhalt, true);
    if (!gezeigt) {
      gezeigt = true;
      setTimeout(function () { wartet = false; auf(); }, 650);
      return;
    }
    setTimeout(function () { haken(fuss); }, 500);
    setTimeout(function () { blase(antworten[Math.min(nr++, antworten.length - 1)][de() ? 0 : 1], false); wartet = false; if (nr % 5 === 0) auf(); }, 1300);
  });

  function auf() {
    // Dieselben zwei Knoepfe wie links, also der Download fuer genau dieses Geraet.
    var platz = blatt.querySelector('.wege'); platz.textContent = '';
    [].slice.call(document.querySelectorAll('.held .zwei a')).filter(function (a) { return a.offsetWidth; }).forEach(function (a) { platz.append(a.cloneNode(true)); });
    blatt.hidden = false; blatt.offsetWidth; blatt.classList.add('da');
    blatt.focus({ preventScroll: true });   // das Blatt, nicht der erste Knopf: sonst staende der umrandet da
  }
  function zu() { blatt.classList.remove('da'); setTimeout(function () { blatt.hidden = true; }, 260); feld.focus({ preventScroll: true }); }
  blatt.querySelector('.weiter').addEventListener('click', zu);
  blatt.addEventListener('keydown', function (e) { if (e.key === 'Escape') zu(); });
})();
