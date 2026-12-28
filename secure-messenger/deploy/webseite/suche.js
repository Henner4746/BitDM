// Die Suche: fliegt ueber die Seite herein, wenn jemand sie ruft, und ist sonst nicht da.
// Sucht in dem, was in der Seite steht. Nichts wird geladen, gemerkt oder verschickt.
// Dieselbe Rechnung wie in der App (app/lib/texte/hilfe_suche.dart): seltene Woerter zaehlen mehr.
(function () {
  'use strict';
  var root = document.documentElement, fenster = document.getElementById('suche'), feld = document.getElementById('suchfeld'),
      aus = document.getElementById('treffer'), titel = fenster.querySelector('h2'), kiste = fenster.querySelector('.feld'), leinwand = fenster.querySelector('canvas');
  function form(s) {
    return s.toLowerCase().replace(/ä/g, 'ae').replace(/ö/g, 'oe').replace(/ü/g, 'ue').replace(/ß/g, 'ss').replace(/[^a-z0-9]+/g, ' ').trim();
  }
  var daten, fuell = {};
  function lade() {   // erst beim ersten Oeffnen
    if (daten) return;
    daten = JSON.parse(document.getElementById('suchdaten').textContent);
    daten.fuell.forEach(function (w) { fuell[w] = 1; });
    daten.seiten.forEach(function (s) {
      s.f = [0, 1].map(function (i) { return { t: form(s.t[i]).split(' '), w: form(s.w[i]).split(' '), a: form(s.l[i]).split(' ') }; });
    });
  }
  function fast(a, b) {   // ein Buchstabe falsch, zu viel, zu wenig oder vertauscht
    if (Math.abs(a.length - b.length) > 1) return false;
    var i = 0; while (i < a.length && i < b.length && a[i] === b[i]) i++;
    if (a.length === b.length) return a.slice(i + 1) === b.slice(i + 1) || a[i] === b[i + 1] && a[i + 1] === b[i] && a.slice(i + 2) === b.slice(i + 2);
    return a.length > b.length ? a.slice(i + 1) === b.slice(i) : b.slice(i + 1) === a.slice(i);
  }
  function suche(frage, sp, tipp) {
    var worte = form(frage).split(' ').filter(Boolean), gut = worte.filter(function (w) { return !fuell[w]; });
    if (gut.length) worte = gut;
    var punkte = daten.seiten.map(function () { return 0; }), sicher = {}, irgend = false;
    worte.forEach(function (w) {
      function passt(x) { return x.indexOf(w) === 0 || x.length >= 5 && w.length - x.length <= 2 && w.indexOf(x) === 0 || w.length >= 4 && x.indexOf(w) > 0; }
      var je = daten.seiten.map(function (s) {
        var f = s.f[sp];
        return f.t.some(passt) ? 4 : f.w.some(passt) ? 3
          : tipp && w.length >= 5 && f.t.concat(f.w).some(function (x) { return fast(w, x); }) ? 2
          : w.length >= 4 && f.a.some(function (x) { return x.indexOf(w) === 0; }) ? 1 : 0;
      });
      var oft = Math.max(1, je.filter(function (x) { return x > 1; }).length);
      je.forEach(function (x, i) { punkte[i] += x / oft; if (x > 1) sicher[i] = irgend = true; });
    });
    var liste = daten.seiten.map(function (s, i) { return i; }).filter(function (i) { return irgend ? sicher[i] : punkte[i] > 0; });
    var beste = Math.max.apply(null, liste.map(function (i) { return punkte[i]; }).concat(0));
    liste = liste.filter(function (i) { return punkte[i] * 2 >= beste; }).sort(function (a, b) { return punkte[b] - punkte[a] || a - b; }).slice(0, 5);
    return liste.length || tipp ? liste : suche(frage, sp, true);
  }
  // Unter einem Spruch nur, was sicher gemeint sein kann: das Wort selbst steht im Titel oder in den Suchwoertern.
  // Findet sich in dieser Sprache nichts, zaehlt die andere: "secret" tippt auch, wer deutsch liest.
  function sicher(frage, sp) { var l = genau(frage, sp); return l.length ? l : genau(frage, 1 - sp); }
  function genau(frage, sp) {
    var worte = form(frage).split(' ').filter(function (w) { return w && !fuell[w]; });
    return suche(frage, sp, true).filter(function (i) {
      var f = daten.seiten[i].f[sp];
      return worte.some(function (w) { return f.t.concat(f.w).some(function (x) { return x === w || w.length >= 5 && x.indexOf(w) === 0; }); });
    });
  }
  var ruhig = window.matchMedia('(prefers-reduced-motion: reduce)');
  function sprache() { return root.getAttribute('data-lang') === 'de' ? 0 : 1; }

  // ---- Die Lupe ----
  // SIE GIBT IHRE FARBE HER, solange gesucht wird, und bekommt sie mit den Pixeln zurueck.
  var lupe = document.querySelector('.lupe'), farbe = lupe && lupe.querySelector('.voll');
  function lupeLeer() { if (lupe) { lupe.classList.add('leer'); farbe.style.clipPath = ''; } }
  function lupeFuellt(anteil) {
    farbe.style.clipPath = 'inset(' + (1 - anteil) * 100 + '% 0 0 0)';
    lupe.classList.toggle('zittert', anteil > 0);
  }
  function lupeVoll() {
    if (!lupe) return;
    lupe.classList.remove('leer'); farbe.style.clipPath = '';
    // Der Rahmen fuer die Tastatur erst wieder, wenn jemand wirklich mit Tab hier ist.
    lupe.classList.add('still');
    setTimeout(function () { lupe.classList.remove('zittert'); }, 190);
  }
  if (lupe) lupe.addEventListener('blur', function () { if (!fenster.open) lupe.classList.remove('still'); });

  // ---- Die Pixel ----
  // Jeder hat seinen Platz in der Schrift oder am Rand des Felds und kommt von ausserhalb des Bilds.
  var farben = ['#d2cefd', '#b5abfc', '#9184d9', '#796cbf'], pixel = [], lauf = 0;
  function sammle() {
    var b = innerWidth, h = innerHeight, r = titel.getBoundingClientRect(), k = kiste.getBoundingClientRect(), c = document.createElement('canvas'), st = getComputedStyle(titel),
        punkte = [], schritt = 3;
    c.width = Math.ceil(r.width) + 4; c.height = Math.ceil(r.height) + 4;
    var x = c.getContext('2d', { willReadFrequently: true });
    x.font = st.fontWeight + ' ' + st.fontSize + ' ' + st.fontFamily; x.textBaseline = 'middle'; x.fillStyle = '#fff';
    if ('letterSpacing' in x) x.letterSpacing = st.letterSpacing;
    x.fillText(titel.innerText.trim().toUpperCase(), 0, c.height / 2);
    var bild = x.getImageData(0, 0, c.width, c.height).data;
    for (var py = 1; py < c.height; py += schritt) for (var px = 1; px < c.width; px += schritt) if (bild[(py * c.width + px) * 4 + 3] > 110) punkte.push([r.left + px, r.top + py, 2.6]);
    var rand = 2 * (k.width + k.height), abstand = Math.max(7, rand / 260);
    for (var w = 0; w < rand; w += abstand) {
      var v = w;
      punkte.push(v < k.width ? [k.left + v, k.top, 2.2] : (v -= k.width) < k.height ? [k.right, k.top + v, 2.2] : (v -= k.height) < k.width ? [k.right - v, k.bottom, 2.2] : [k.left, k.bottom - (v - k.width), 2.2]);
    }
    var q = lupe && lupe.getBoundingClientRect();
    return punkte.map(function (p) {
      var win = Math.random() * 6.283, weit = Math.hypot(b, h) * (.42 + Math.random() * .3), ausLupe = q && q.width && Math.random() < .3;   // ein Teil ist die Farbe der Lupe
      return { x: p[0], y: p[1], g: p[2], vx: ausLupe ? q.left + q.width * Math.random() : p[0] + Math.cos(win) * weit, vy: ausLupe ? q.top + q.height * Math.random() : p[1] + Math.sin(win) * weit * .8,
        dreh: (Math.random() - .5) * 1.5, wart: (p[0] - k.left) / Math.max(1, k.width) * .16 + Math.random() * .1, f: farben[Math.random() * 4 | 0] };
    });
  }
  function male(anteil) {   // 0: weit draussen, 1: am Platz
    var d = Math.min(2, devicePixelRatio || 1), x = leinwand.getContext('2d');
    if (leinwand.width !== innerWidth * d || leinwand.height !== innerHeight * d) { leinwand.width = innerWidth * d; leinwand.height = innerHeight * d; }
    x.setTransform(d, 0, 0, d, 0, 0); x.clearRect(0, 0, innerWidth, innerHeight);
    pixel.forEach(function (p) {
      var t = Math.max(0, Math.min(1, (anteil - p.wart) / .74)), e = 1 - Math.pow(1 - t, 3), rest = 1 - e, bogen = Math.sin(e * Math.PI) * 46 * p.dreh;
      if (t <= 0) return;
      x.globalAlpha = Math.min(1, t * 3); x.fillStyle = p.f;
      var g = p.g + rest * 3;
      p.jx = p.x + (p.vx - p.x) * rest + bogen; p.jy = p.y + (p.vy - p.y) * rest - bogen;   // wo er gerade ist
      x.fillRect(p.jx - g / 2, p.jy - g / 2, g, g);
    });
    x.globalAlpha = 1;
  }
  function ablauf(dauer, bild, fertig) {
    var meiner = ++lauf, start = performance.now();
    (function schritt(jetzt) {
      if (meiner !== lauf) return;
      var t = Math.max(0, Math.min(1, (jetzt - start) / dauer));
      bild(t);
      if (t < 1) requestAnimationFrame(schritt); else fertig();
    })(start);
  }

  // ---- Zurueck in die Lupe ----
  // Wort, Feld und Treffer zerfallen, und die Lupe neben "Download" saugt die Pixel ein.
  function zerfalle() {
    var mitten = fenster.classList.contains('fliegt'), alle = mitten ? pixel : sammle();
    alle.forEach(function (p) { if (!mitten || p.jx === undefined) { p.jx = p.x; p.jy = p.y; } });
    if (mitten) return alle;
    [kiste].concat([].slice.call(aus.children)).forEach(function (el, n) {
      var r = el.getBoundingClientRect(), weite = Math.max(11, Math.sqrt(r.width * r.height / 420));
      for (var y = r.top + weite / 2; y < Math.min(r.bottom, innerHeight); y += weite) for (var x = r.left + weite / 2; x < r.right; x += weite)
        alle.push({ jx: x + (Math.random() - .5) * weite, jy: y + (Math.random() - .5) * weite, g: 2 + Math.random() * 1.6, dreh: (Math.random() - .5) * 1.5, f: farben[1 + Math.random() * 3 | 0] });
    });
    return alle;
  }
  function sauge(t, ziel, weit) {
    var d = Math.min(2, devicePixelRatio || 1), x = leinwand.getContext('2d');
    if (leinwand.width !== innerWidth * d || leinwand.height !== innerHeight * d) { leinwand.width = innerWidth * d; leinwand.height = innerHeight * d; }
    x.setTransform(d, 0, 0, d, 0, 0); x.clearRect(0, 0, innerWidth, innerHeight);
    var da = 0;
    pixel.forEach(function (p) {
      if (p.los === undefined) p.los = Math.hypot(p.jx - ziel.x, p.jy - ziel.y) / weit * .26 + Math.random() * .12;   // die naechsten zuerst
      var u = Math.max(0, Math.min(1, (t - p.los) / .62)), e = u * u * (3 - 2 * u) * (.35 + .65 * u), dx = ziel.x - p.jx, dy = ziel.y - p.jy,
          bogen = Math.sin(u * Math.PI) * p.dreh * .16, zittern = (1 - u) * Math.min(1, t * 8) * 5 * p.dreh;
      if (u >= .97) da++;
      if (u >= 1) return;
      var g = p.g * (1 - e * .45);
      x.globalAlpha = u > .92 ? (1 - u) / .08 : 1; x.fillStyle = p.f;
      x.fillRect(p.jx + dx * e - dy * bogen + zittern - g / 2, p.jy + dy * e + dx * bogen - zittern - g / 2, g, g);
    });
    x.globalAlpha = 1;
    lupeFuellt(da / pixel.length);
  }
  function leere() { leinwand.getContext('2d').clearRect(0, 0, leinwand.width, leinwand.height); }

  function auf() {
    if (fenster.open) return;
    lade();
    feld.value = ''; feld.placeholder = daten.feld[sprache()]; zuletzt = ''; aus.textContent = '';
    lupeLeer(); fenster.className = ''; fenster.showModal(); root.classList.add('sucht'); feld.focus();
    if (ruhig.matches) { fenster.className = 'da'; return; }
    var los = function () {
      pixel = sammle(); fenster.className = 'fliegt';
      setTimeout(function () { if (fenster.open) fenster.classList.add('da'); }, 430);
      ablauf(720, male, function () { fenster.classList.remove('fliegt'); setTimeout(leere, 160); });
    };
    document.fonts && document.fonts.status !== 'loaded' ? document.fonts.ready.then(los) : los();
  }
  function zu() {
    if (!fenster.open || fenster.classList.contains('geht')) return;
    var r = lupe && lupe.getBoundingClientRect();
    var ende = function () { lauf++; leere(); lupeVoll(); fenster.close(); fenster.className = ''; root.classList.remove('sucht'); };
    if (ruhig.matches || !r || !r.width) return ende();
    pixel = zerfalle(); fenster.className = 'geht';
    var ziel = { x: r.left + r.width / 2, y: r.top + r.height / 2 }, weit = Math.hypot(innerWidth, innerHeight);
    ablauf(860, function (t) { sauge(t, ziel, weit); }, ende);
  }

  // ---- Treffer: entschluesseln sich, wie Nachrichten in der App ----
  var zuletzt = '', salat = 'ABCDEFGHJKLMNPQRSTUVWXYZ234567';
  function entschluessle(el, text, warte) {
    if (ruhig.matches) { el.textContent = text; return; }
    var start = performance.now() + warte;
    (function bild(jetzt) {
      if (!el.isConnected) return;
      var n = Math.max(0, Math.floor((jetzt - start) / 300 * text.length)), s = text.slice(0, n);
      for (var i = n; i < text.length; i++) s += text[i] === ' ' ? ' ' : salat[Math.random() * salat.length | 0];
      el.textContent = s;
      if (n < text.length) requestAnimationFrame(bild);
    })(performance.now());
  }
  function zeige() {
    // ERST DAS: dann gibt es keine Treffer und keinen Witz (notlage.js).
    var ernst = window.bitdmNotlage(feld.value);
    if (ernst === 1) { zuletzt = ''; aus.textContent = ''; return; }
    if (ernst) {
      if (zuletzt === 'notlage') return;
      zuletzt = 'notlage'; aus.textContent = '';
      var not = document.createElement('li'); window.bitdmHilfe(not, sprache() ? 'en' : 'de'); aus.append(not);
      return;
    }
    var sp = sprache(), leer = !form(feld.value), spruch = window.bitdmSpruch && window.bitdmSpruch(feld.value), l = leer ? [] : spruch && !spruch.mit ? sicher(feld.value, sp) : suche(feld.value, sp, false), stand = leer ? '' : (spruch ? spruch.titel : '') + l.join() || 'nichts';
    if (stand === zuletzt) return;
    zuletzt = stand; aus.textContent = '';
    l.forEach(function (i, n) {
      var s = daten.seiten[i], li = document.createElement('li'), a = document.createElement('a'), h = document.createElement('h3'), p = document.createElement('p');
      a.href = s.u; a.setAttribute('aria-label', s.t[sp]); p.textContent = s.l[sp]; li.style.animationDelay = n * 45 + 'ms';
      a.append(h, p); li.append(a); aus.append(li); entschluessle(h, s.t[sp], n * 45);
    });
    if (spruch) {
      var o = document.createElement('li'), oh = document.createElement('h3'), op = document.createElement('p');
      o.className = 'nichts spruch'; op.textContent = spruch.text; o.append(oh, op); aus.prepend(o); entschluessle(oh, spruch.titel, 0);
      if (spruch.tun) { var k = document.createElement('button'); k.type = 'button'; k.className = 'btn'; k.textContent = spruch.knopf; k.addEventListener('click', spruch.tun); o.append(k); }
    } else if (!leer && !l.length) { var e = document.createElement('li'); e.className = 'nichts'; e.textContent = daten.nichts[sp]; aus.append(e); }
  }
  window.bitdmSuche = function (frage, sp) { lade(); return form(frage) && !window.bitdmNotlage(frage) ? suche(frage, sp, false).map(function (i) { return daten.seiten[i].u; }) : []; };

  window.bitdmSicher = function (frage, sp) { lade(); return sicher(frage, sp).map(function (i) { return daten.seiten[i].u; }); };

  feld.addEventListener('input', zeige);
  feld.form.addEventListener('submit', function (e) { e.preventDefault(); var a = aus.querySelector('a'); if (a && !a.closest('.beistand')) a.click(); });
  aus.addEventListener('click', function (e) { if (e.target.closest('a') && !e.target.closest('.beistand')) { lauf++; lupeVoll(); fenster.close(); root.classList.remove('sucht'); } });
  fenster.addEventListener('cancel', function (e) { e.preventDefault(); zu(); });
  fenster.addEventListener('click', function (e) { if (e.target === fenster || e.target.closest('.zu')) zu(); });
  // Mit den Pfeilen durch die Treffer.
  fenster.addEventListener('keydown', function (e) {
    // Ein Suchfeld leert sich bei Escape sonst nur, statt dass die Suche zugeht.
    if (e.key === 'Escape') { e.preventDefault(); return zu(); }
    if (e.key !== 'ArrowDown' && e.key !== 'ArrowUp') return;
    var alle = [feld].concat([].slice.call(aus.querySelectorAll('a'))), i = alle.indexOf(document.activeElement) + (e.key === 'ArrowDown' ? 1 : -1);
    if (alle[i]) { e.preventDefault(); alle[i].focus(); }
  });
  document.addEventListener('click', function (e) { if (e.target.closest('[data-suche]')) auf(); });
  document.addEventListener('pointerover', function (e) { if (!daten && e.target.closest && e.target.closest('[data-suche]')) lade(); });   // damit es beim ersten Mal nicht hakt
  document.addEventListener('keydown', function (e) {
    if (e.key === '/' && !e.ctrlKey && !e.metaKey && !e.altKey && !/INPUT|TEXTAREA|SELECT/.test(document.activeElement.tagName)) { e.preventDefault(); auf(); }
  });
  if (location.hash === '#suche') { history.replaceState(null, '', location.pathname); auf(); }
})();
