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
  // Auf manches hat sie eine eigene Antwort.
  var eigene = [
    [/\b(fib|iaa|fbi|cia|nsa|bnd)\b/i, 'Pssst. Die Wände haben Ohren. Unser Chat zum Glück nicht.', 'Shh. The walls have ears. Luckily our chat doesn’t.'],
    [/passwor[td]/i, 'Schreib mir bloß nicht dein Passwort!', 'Don’t you dare send me your password!'],
    [/\b(hund|dog)\b/i, 'Der schläft. Neben deiner Schüssel.', 'He’s asleep. Next to your bowl.'],
    [/\b(suppe|soup)\b/i, 'Kartoffelsuppe. Das Rezept ist streng geheim.', 'Potato soup. The recipe is top secret.'],
    [/\b(rezept|recipe)\b/i, 'Kriegst du nicht. Auch nicht verschlüsselt.', 'Not telling. Not even encrypted.'],
    [/\b(liebe dich|love you)\b/i, 'Ich dich auch. Bring trotzdem Brot mit.', 'Love you too. Bring bread anyway.'],
    [/\b(ex|exfreund|exfreundin)\b/i, 'Schreib dem Hund. Nicht deinem Ex.', 'Text the dog. Not your ex.'],
    [/(nudes?\b|nacktbild|dick ?pic|\bsex\b)/i, 'Nein. Schick mir lieber ein Bild vom Brot.', 'No. Send me a picture of the bread instead.'],
    [/\b(chef|boss)\b/i, 'Dein Chef sitzt neben mir. Er isst deine Suppe.', 'Your boss is sitting next to me. Eating your soup.'],
    [/(schei(ß|ss)|\bfuck|\barsch|\bshit\b)/i, 'So redest du mit der Frau, die den Schlüssel zur Hütte hat?', 'Is that how you talk to the woman with the key to the hut?'],
    [/\b(drogen|gras|weed|drugs|koks)\b/i, 'Das in der Suppe ist Petersilie. Glaube ich.', 'That’s parsley in the soup. I think.'],
    [/\b(leiche|mord|dead body|murder)\b/i, 'Nicht vor dem Essen.', 'Not before dinner.'],
    [/\b(bier|wein|schnaps|beer|wine)\b/i, 'War da. Der Hund schläft nicht ohne Grund.', 'There was some. There’s a reason the dog’s asleep.'],
    [/\bhenrik\b/i, 'Der hat mich gebaut und mir keinen Nachtisch gegeben.', 'He built me and never gave me dessert.'],
    [/\b(wer bist du|who are you)\b/i, 'Vergleich die Prüfnummer, dann weißt du es.', 'Compare the safety number and you’ll know.']
  ];
  function antwort(inhalt) {
    var e = eigene.filter(function (x) { return x[0].test(inhalt); })[0];
    return e ? e[de() ? 1 : 2] : antworten[Math.min(nr++, antworten.length - 1)][de() ? 0 : 1];
  }
  // OSTEREI: Wer Maras Suppe schlechtmacht, dem loest sich das Fenster in Luft auf (Henrik,
  // 27.12.2026). Zurueck kommt es erst nach einer Entschuldigung.
  function schlecht(t) {
    if (!/supp|soup/i.test(t) || /nicht (so |ganz )?(schlecht|übel|eklig)|not (so |too |that )?bad/i.test(t)) return false;
    return /schlecht|eklig|ekel|widerlich|scheu(ß|ss)lich|furchtbar|schrecklich|grausam|mies|übel|kotz|bäh|igitt|versalzen|fade?\b|schei(ß|ss)|hasse|nicht|kein(en)? (appetit|hunger)|bad|awful|terrible|horrible|disgusting|gross|nasty|yuck|hate|sucks|worst|salty|(don.?t|doesn.?t|not) /i.test(t);
  }
  var kasten = chat.parentNode, ruhig = window.matchMedia('(prefers-reduced-motion: reduce)');
  function beleidigt(t) {
    if (!schlecht(t)) return false;
    setTimeout(function () { blase(de() ? 'Wie bitte?' : 'Excuse me?', false); }, 800);
    setTimeout(function () {
      var teile = ruhig.matches ? [] : staub();
      chat.classList.add('fort');
      flieg(teile, false, function () {
        var weg = document.createElement('div'), satz = document.createElement('p'), knopf = document.createElement('button');
        weg.className = 'beleidigt'; weg.tabIndex = -1; weg.setAttribute('role', 'status'); knopf.type = 'button'; knopf.className = 'btn';
        satz.textContent = de() ? 'Mara ist gegangen. Die Suppe hat sie mitgenommen.' : 'Mara has left. She took the soup with her.';
        knopf.textContent = de() ? 'Entschuldigung, Mara' : 'Sorry, Mara'; weg.append(satz, knopf); kasten.append(weg); weg.focus({ preventScroll: true });
        knopf.addEventListener('click', function () {
          weg.remove();
          flieg(teile, true, function () { chat.classList.remove('fort'); blase(de() ? 'Na gut. Aber du isst auf.' : 'Fine. But you’re finishing your bowl.', false); wartet = false; });
        });
      });
    }, 2100);
    return true;
  }
  // Staub in den Farben des Fensters: jedes Teil im Bild gibt seine Farbe her.
  function staub() {
    var r = chat.getBoundingClientRect(), v = verlauf.getBoundingClientRect(), k = 5, breit = Math.ceil(r.width / k), hoch = Math.ceil(r.height / k), feld = [], teile = [];
    function fuell(q, farbe, dicht, g) {   // g: nur innerhalb davon (oben hinausgeschobene Nachrichten)
      for (var y = Math.round((Math.max(q.top, g.top) - r.top) / k); y < Math.min(hoch, Math.round((Math.min(q.bottom, g.bottom) - r.top) / k)); y++)
        for (var x = Math.max(0, Math.round((q.left - r.left) / k)); x < Math.min(breit, Math.round((q.right - r.left) / k)); x++) if (Math.random() < dicht) feld[y * breit + x] = farbe;
    }
    function text(el, farbe, g) {   // die Zeilen, wie sie dastehen
      var w = document.createTreeWalker(el, NodeFilter.SHOW_TEXT), z = document.createRange();
      while (w.nextNode()) { z.selectNodeContents(w.currentNode); [].slice.call(z.getClientRects()).forEach(function (q) { fuell({ left: q.left, right: q.right, top: q.top + q.height * .28, bottom: q.bottom - q.height * .22 }, farbe, .5, g); }); }
    }
    [].slice.call(chat.querySelectorAll('.blase')).forEach(function (el) { fuell(el.getBoundingClientRect(), getComputedStyle(el).backgroundColor, 1, v); text(el, '#b9bbd2', v); });
    [['.app-ident', '#9184d9', 1], ['.app-knopf,.app-plus,.app-feld', '#262939', 1], ['.app-pfeil', '#9184d9', 1]].forEach(function (t) {
      [].slice.call(chat.querySelectorAll(t[0])).forEach(function (el) { fuell(el.getBoundingClientRect(), t[1], t[2], r); });
    });
    text(chat.querySelector('.app-kopf'), '#8f93ab', r);
    for (var y = 0; y < hoch; y++) for (var x = 0; x < breit; x++) {
      var i = y * breit + x;
      teile.push({ x: x * k, y: y * k, g: k, f: feld[i] || '#191b28', w: (1 - y / hoch) * .3 + Math.random() * .16, vx: (Math.random() - .3) * 190, vy: -60 - Math.random() * 230, d: (Math.random() - .5) * 34 });
    }
    return teile;
  }
  function flieg(teile, heim, fertig) {
    if (!teile.length) return fertig();
    var r = chat.getBoundingClientRect(), links = Math.min(130, r.left), rechts = Math.min(190, document.documentElement.clientWidth - r.right), oben = Math.min(240, r.top + scrollY);
    var c = document.createElement('canvas'), x = c.getContext('2d'), d = Math.min(2, devicePixelRatio || 1), b = r.width + links + rechts, h = r.height + oben, start = performance.now();
    c.className = 'staub'; c.width = b * d; c.height = h * d;
    c.style.cssText = 'left:' + (r.left + scrollX - links) + 'px;top:' + (r.top + scrollY - oben) + 'px;width:' + b + 'px;height:' + h + 'px';
    document.body.append(c); x.scale(d, d);
    (function bild(jetzt) {
      var t = Math.max(0, Math.min(1, (jetzt - start) / 1500)), s = heim ? 1 - t : t;
      x.clearRect(0, 0, b, h);
      teile.forEach(function (p) {
        var u = Math.max(0, Math.min(1, (s - p.w) / .54)), e = u * u * (3 - 2 * u);
        if (u >= 1) return;
        x.globalAlpha = 1 - e * e; x.fillStyle = p.f;
        var g = p.g * (1 - e * .72) + (u ? 0 : .5);
        x.fillRect(links + p.x + p.vx * e + Math.sin(u * 7) * p.d * e, oben + p.y + p.vy * e, g, g);
      });
      if (t < 1) requestAnimationFrame(bild); else { c.remove(); fertig(); }
    })(start);
  }

  form.addEventListener('submit', function (e) {
    e.preventDefault();
    var inhalt = feld.value.trim();
    if (!inhalt || wartet) return;
    wartet = beruehrt = true; feld.value = '';
    var fuss = blase(inhalt, true);
    if (beleidigt(inhalt)) return;
    if (!gezeigt) {
      gezeigt = true;
      setTimeout(function () { wartet = false; auf(); }, 650);
      return;
    }
    setTimeout(function () { haken(fuss); }, 500);
    setTimeout(function () { var vorher = nr; blase(antwort(inhalt), false); wartet = false; if (nr !== vorher && nr % 5 === 0) auf(); }, 1300);
  });

  // OSTEREI: Die Knoepfe im Bild tun nichts. Mara merkt es trotzdem, wenn jemand darauf drueckt.
  var stups = [
    ['.app-ident', [['Ja?', 'Yes?'], ['Das ist mein Gesicht.', 'That’s my face.'], ['Finger weg.', 'Hands off.'], ['Noch einmal, und ich blockiere dich.', 'Once more and I’ll block you.'], ['Du bist blockiert.', 'You’re blocked.'], ['Spaß. Die Suppe wird kalt.', 'Kidding. The soup’s getting cold.']]],
    ['.app-plus', [['Kein Foto. Du weißt genau, warum.', 'No photos. You know exactly why.'], ['Auch kein Video.', 'No videos either.'], ['Und zieh dir was an.', 'And put something on.']]],
    ['.app-info', [['Neugierig? Das FIB auch.', 'Curious? So is the FIB.'], ['Mehr erfährst du nur mit Suppe.', 'You’ll only learn more over soup.']]],
    ['.app-knopf:not(.app-info):not(:first-child)', [['Selbstlöschend? Gute Idee, nach dem, was du gestern geschrieben hast.', 'Disappearing messages? Good idea, after what you wrote yesterday.'], ['Ich habe es trotzdem gelesen.', 'I still read it.']]],
    ['.app-knopf:first-child', [['Hiergeblieben!', 'You’re staying right here!'], ['Du kommst hier nicht raus.', 'There’s no way out.']]]
  ], gestupst = stups.map(function () { return 0; });
  chat.addEventListener('click', function (e) {
    if (wartet || !blatt.hidden) return;
    stups.some(function (s, i) {
      if (!e.target.closest(s[0])) return false;
      wartet = true;
      var satz = s[1][gestupst[i]++ % s[1].length][de() ? 0 : 1];
      setTimeout(function () { blase(satz, false); wartet = false; }, 260);
      return true;
    });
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
