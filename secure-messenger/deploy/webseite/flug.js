// Senden im Chat der Startseite: der Pfeil zerfaellt in Pixel und wird zur Nachricht.
// NUR AUF KLICK, UND WENIGE (Henrik, 27.12.2026: "nicht sowas was automatisch kommt und nicht so
// viele"). Es gibt genau drei: die Lupe (suche.js), dies hier und das Panik-Bild (spiel.js).
(function () {
  'use strict';
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  var farben = ['#d2cefd', '#b5abfc', '#9184d9', '#796cbf'];
  function zufall(n) { return (Math.random() - .5) * n; }

  /// Jedes Teil: von (x, y) nach (zx, zy), [los] 0 bis .4, [bogen] zur Seite. [hin] true: nur hin.
  function flug(teile, dauer, fertig, unterwegs) {
    var c = document.createElement('canvas'), x = c.getContext('2d'), d = Math.min(2, devicePixelRatio || 1), start = performance.now();
    c.className = 'regen'; c.width = innerWidth * d; c.height = innerHeight * d; document.body.append(c);
    (function bild(jetzt) {
      var t = Math.max(0, Math.min(1, (jetzt - start) / dauer)), da = 0;
      x.setTransform(d, 0, 0, d, 0, 0); x.clearRect(0, 0, innerWidth, innerHeight);
      teile.forEach(function (p) {
        var u = Math.max(0, Math.min(1, (t - p.los) / (1 - p.vor))), e = u < .5 ? 4 * u * u * u : 1 - Math.pow(-2 * u + 2, 3) / 2, s = Math.sin(u * Math.PI);
        if (u >= 1) da++;
        x.globalAlpha = p.aus ? 1 - u : 1; x.fillStyle = p.f;
        x.fillRect(p.x + (p.zx - p.x) * e + s * (p.bx || 0) - p.g / 2, p.y + (p.zy - p.y) * e + s * (p.by || 0) - p.g / 2, p.g, p.g);
      });
      if (unterwegs) unterwegs(da / teile.length);
      if (t < 1) return requestAnimationFrame(bild);
      c.remove(); if (fertig) fertig();
    })(start);
  }
  function teil(x, y, zx, zy, g, extra) {
    var p = { x: x, y: y, zx: zx, zy: zy, g: g, f: farben[Math.random() * 4 | 0], los: Math.random() * .3, vor: .3 };
    for (var k in extra) p[k] = extra[k];
    return p;
  }

  // ---- Senden: der Pfeil zerfaellt und wird zur Nachricht (chat.js ruft) ----
  window.bitdmSende = function (knopf, blase) {
    var a = knopf.querySelector('svg').getBoundingClientRect(), z = blase.getBoundingClientRect(), teile = [], n = 90;
    for (var i = 0; i < n; i++) {
      var t = Math.random(), h = (1 - t) * a.height / 2;   // im Dreieck des Pfeils
      teile.push(teil(a.left + t * a.width, a.top + a.height / 2 + zufall(2 * h), z.left + Math.random() * z.width, z.top + Math.random() * z.height, 2.4 + Math.random() * 1.6, { by: -30 - Math.random() * 40, bx: zufall(50), los: (1 - t) * .22, vor: .26 }));
    }
    knopf.classList.add('leer'); blase.classList.add('kommt');
    flug(teile, 520, function () { blase.classList.remove('kommt'); setTimeout(function () { knopf.classList.remove('leer'); }, 120); });
  };
})();
