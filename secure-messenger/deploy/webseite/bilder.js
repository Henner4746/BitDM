// Ein Bild gross ansehen: NUR AUF KLICK, ohne Bewegung. Zu geht es mit Escape, Zurueck, dem Kreuz und
// einem Klick daneben; mit den Pfeiltasten zum naechsten. Ohne Skript oeffnet der Link die Bilddatei.
(function () {
  'use strict';
  var alle = [].slice.call(document.querySelectorAll('.schuss'));
  if (!alle.length || !window.HTMLDialogElement) return;
  var root = document.documentElement, dran = 0;
  function sp() { return root.getAttribute('data-lang') === 'de' ? 0 : 1; }
  function neu(art, klasse, in_) { var e = document.createElement(art); if (klasse) e.className = klasse; if (in_) in_.append(e); return e; }
  function link(i) { return alle[i].querySelector('a.' + ['de', 'en'][sp()]); }

  var d = neu('dialog', 'gross', document.body), bild = neu('img', '', d), fuss = neu('div', 'gross-fuss', d);
  function knopf(klasse, zeichen, namen, tun, wo) {
    var b = neu('button', klasse, wo); b.type = 'button'; b.namen = namen; b.addEventListener('click', tun);
    var s = document.createElementNS('http://www.w3.org/2000/svg', 'svg'), p = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    s.setAttribute('viewBox', '0 0 14 14'); s.setAttribute('aria-hidden', 'true'); p.setAttribute('d', zeichen); s.append(p); b.append(s);
    return b;
  }
  var knoepfe = [
    knopf('', 'M9 1 3 7l6 6', ['Vorheriges Bild', 'Previous image'], function () { zeig(dran - 1); }, fuss)
  ];
  var text = neu('p', '', fuss); text.setAttribute('aria-live', 'polite');
  knoepfe.push(knopf('', 'M5 1l6 6-6 6', ['Nächstes Bild', 'Next image'], function () { zeig(dran + 1); }, fuss),
    knopf('gross-zu', 'M1 1l12 12M13 1 1 13', ['Schließen', 'Close'], function () { d.close(); }, fuss));

  // Nur, was gerade zu sehen ist: auf schmalen Schirmen fehlt ein Teil der Reihe.
  function zeig(i) {
    var n = alle.length;
    for (var r = i < dran ? -1 : 1, k = 0; k < n; k++, i += r) { i = (i + n) % n; if (alle[i].offsetParent) break; }
    dran = i;
    var a = link(i), klein = a.querySelector('img');
    bild.width = a.dataset.b; bild.height = a.dataset.h; bild.alt = klein.alt; bild.src = a.href;
    text.textContent = a.dataset.text; d.setAttribute('aria-label', klein.alt);
  }
  document.addEventListener('click', function (e) {
    var a = e.target.closest('.schuss a');
    if (!a || e.ctrlKey || e.metaKey || e.shiftKey) return;
    e.preventDefault();
    knoepfe.forEach(function (b) { b.setAttribute('aria-label', b.namen[sp()]); });
    dran = alle.indexOf(a.closest('.schuss')); zeig(dran);
    d.showModal(); root.classList.add('sucht'); history.pushState({ bild: 1 }, '');
  });
  d.addEventListener('click', function (e) { if (e.target === d) d.close(); });
  d.addEventListener('keydown', function (e) {
    if (e.key === 'ArrowLeft') zeig(dran - 1); else if (e.key === 'ArrowRight') zeig(dran + 1); else return;
    e.preventDefault();
  });
  d.addEventListener('close', function () {
    root.classList.remove('sucht'); bild.removeAttribute('src');
    if (history.state && history.state.bild) history.back();
    link(dran).focus();
  });
  addEventListener('popstate', function () { if (d.open && !(history.state && history.state.bild)) d.close(); });
  if (history.state && history.state.bild) history.replaceState(null, '');
})();
