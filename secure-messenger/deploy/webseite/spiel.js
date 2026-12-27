// Das Panik-Bild auf der Startseite, nur auf Klick. Wer weniger Bewegung will, bekommt keine.
(function () {
  'use strict';
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;

  // Das Panik-Wort macht, was es verspricht: der Sperrbildschirm zerfaellt in seine eigenen
  // Farben, und dahinter steht BitDM wie frisch installiert. Beides sind Bilder der echten App.
  var bild = document.querySelector('.gruende .sperrbild'), kasten = bild && bild.closest('.gb'), weg = false;
  function panik() {
    if (weg) return;
    var sp = document.documentElement.getAttribute('data-lang') === 'de' ? 'de' : 'en', vorn = bild.querySelector('img.' + sp + ':not(.nach)');
    if (!vorn.complete || !vorn.naturalWidth) return;
    weg = true;
    var k = kasten.getBoundingClientRect(), r = bild.getBoundingClientRect(), c = document.createElement('canvas'), d = Math.min(2, devicePixelRatio || 1), x = c.getContext('2d'), teile = [], s = 6;
    var klein = document.createElement('canvas'), n = Math.floor(r.width / s), m = Math.floor(r.height / s);
    klein.width = n; klein.height = m;
    var kx = klein.getContext('2d', { willReadFrequently: true }); kx.imageSmoothingQuality = 'high'; kx.drawImage(vorn, 0, 0, n, m);
    var f = kx.getImageData(0, 0, n, m).data;
    c.width = k.width * d; c.height = k.height * d; c.className = 'scherben'; kasten.append(c); x.scale(d, d);
    for (var y = 0; y < m; y++) for (var q = 0; q < n; q++) {
      var o = (y * n + q) * 4, hell = Math.min(1, (f[o] + f[o + 1] + f[o + 2]) / 330);
      var px = r.left - k.left + q * s, py = r.top - k.top + y * s, dx = px - k.width / 2, dy = py - k.height / 2;
      teile.push({ x: px, y: py, vx: dx * (.7 + Math.random()) + (Math.random() - .5) * 110, vy: dy * (.5 + Math.random()) - 40 - Math.random() * 90, w: q / n * .22 + Math.random() * .1,
        f: 'rgb(' + (f[o] + 34 * hell | 0) + ',' + (f[o + 1] + 30 * hell | 0) + ',' + (f[o + 2] + 60 * hell | 0) + ')' });
    }
    bild.classList.add('weg');
    var start = performance.now();
    (function schritt(jetzt) {
      var t = (jetzt - start) / 950; x.clearRect(0, 0, k.width, k.height);
      teile.forEach(function (p) {
        var u = Math.max(0, t - p.w), g = (s + .4) * Math.max(0, 1 - u * 1.05);
        if (g <= 0) return;
        x.globalAlpha = Math.max(0, 1 - u * u); x.fillStyle = p.f; x.fillRect(p.x + p.vx * u, p.y + p.vy * u + 230 * u * u, g, g);
      });
      if (t < 1.35) return requestAnimationFrame(schritt);
      c.remove();
      setTimeout(function () { bild.classList.remove('weg'); setTimeout(function () { weg = false; }, 700); }, 2200);
    })(start);
  }
  if (kasten) {
    kasten.style.cursor = 'pointer';
    kasten.addEventListener('click', panik);
  }
})();
