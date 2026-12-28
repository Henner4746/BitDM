// Der Chat auf der Startseite: man kann hineinschreiben. Wer abschickt, sieht seine Nachricht und
// bekommt gesagt, wo es in echt geht. Nichts davon verlaesst die Seite.
(function () {
  'use strict';
  var chat = document.querySelector('.held-chat .app'), form = chat && chat.querySelector('form'), feld = form && form.querySelector('input'), verlauf = chat && chat.querySelector('.app-verlauf'), blatt = chat && chat.querySelector('.app-blatt');
  if (!form) return;
  var root = document.documentElement, mal = 0, wartet = false, nr = 0, beruehrt = false;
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
  var antworten = [['Beeilt euch, sie wird kalt!', 'Hurry, it’s getting cold!'], ['Es gibt auch Nachtisch.', 'There’s dessert, too.'], ['Der Hund hat deine Schüssel gefunden.', 'The dog found your bowl.'], ['Aha. Und was sagt die Suppe dazu?', 'I see. And what does the soup say?'],
    ['Erzähl das dem Hund. Der hört zu.', 'Tell the dog. He’s a good listener.'], ['Okay, jetzt ist sie leer. Kommt trotzdem.', 'Okay, it’s empty now. Come anyway.'], ['Ich habe neue gemacht.', 'I made a new pot.'], ['Du weißt, dass ich nur eine Webseite bin?', 'You know I’m just a website, right?']];
  // Auf vieles hat sie eine eigene Antwort. Die erste, die passt, gilt: Genaues steht vor Allgemeinem.
  var eigene = [
    [/(nicht schlecht|nicht übel|not bad)/i, 'Nicht schlecht? Höher wird hier nicht gelobt.', 'Not bad? That’s the highest praise we give.'],
    [/(lecker|köstlich|schmeckt|delicious|yummy|tasty|best soup|beste suppe)/i, 'Endlich jemand mit Geschmack. Nachschlag?', 'Finally, someone with taste. Seconds?'],
    [/\b(fib|iaa|fbi|cia|nsa|bnd)\b/i, 'Pssst. Die Wände haben Ohren. Unser Chat zum Glück nicht.', 'Shh. The walls have ears. Luckily our chat doesn’t.'],
    [/passwor[td]/i, 'Schreib mir bloß nicht dein Passwort!', 'Don’t you dare send me your password!'],
    [/\b(hund|dog)\b/i, 'Der schläft. Neben deiner Schüssel.', 'He’s asleep. Next to your bowl.'],
    [/\b(rezept|recipe)\b/i, 'Kriegst du nicht. Auch nicht verschlüsselt.', 'Not telling. Not even encrypted.'],
    [/\b(liebe dich|love you)\b/i, 'Ich dich auch. Bring trotzdem Brot mit.', 'Love you too. Bring bread anyway.'],
    [/\b(ex|exfreund|exfreundin)\b/i, 'Schreib dem Hund. Nicht deinem Ex.', 'Text the dog. Not your ex.'],
    [/\b(chef|boss)\b/i, 'Dein Chef sitzt neben mir. Er isst deine Suppe.', 'Your boss is sitting next to me. Eating your soup.'],
    [/\b(bier|wein|schnaps|beer|wine)\b/i, 'War da. Der Hund schläft nicht ohne Grund.', 'There was some. There’s a reason the dog’s asleep.'],
    [/\b(stiefmutter|schwiegermutter|stepmother|mother.in.law)\b/i, 'Dann koche ich lieber zwei Töpfe.', 'I’d better make two pots, then.'],
    [/\b(wer bist du|who are you)\b/i, 'Vergleich die Prüfnummer, dann weißt du es.', 'Compare the safety number and you’ll know.'],
    [/\b(anna|otto|reliefpfeiler|lagerregal)\b/i, 'Das liest sich von vorn wie von hinten. Nur die Suppe nicht.', 'That reads the same both ways. The soup doesn’t.'],
    [/^\W*sos\W*$/i, '... ..- .--. .--. .', '... --- ..- .--.'],
    [/\b(trevor|michael|gta|noose|franklin)\b/i, 'Trevor war gestern hier. Wir haben jetzt keine Tür mehr.', 'Trevor came by yesterday. We no longer have a door.'],
    [/\b(whatsapp|telegram|sms)\b/i, 'Da bin ich nicht. Die wollten meine Nummer.', 'I’m not on there. They wanted my number.'],
    [/(nummer|\bnumber\b)/i, 'Meine Nummer? Ich bin bei BitDM. Ich habe keine.', 'My number? I’m on BitDM. I don’t have one.'],
    [/\b(bist du echt|bot|ki|ai|chatgpt|robot(er)?|are you real)\b/i, 'Ich bin drei Zeilen Code und ein Topf.', 'I’m three lines of code and a pot.'],
    [/(hacker|hacken|\bhack)/i, 'Versuch es mit 1234. Das ist das Fahrradschloss.', 'Try 1234. That’s the bike lock.'],
    [/\b(wie geht|wie gehts|how are you|how.?s it going)/i, 'Heiß, salzig, mit Kartoffeln. Ach so, mir? Gut.', 'Hot, salty, with potatoes. Oh, me? Fine.'],
    [/\b(was machst|was macht ihr|what are you doing|wyd)\b/i, 'Umrühren. Seit Stunden.', 'Stirring. For hours.'],
    [/\b(danke|dankeschön|thanks|thank you|thx)\b/i, 'Bedank dich beim Hund. Er hat dir etwas übrig gelassen.', 'Thank the dog. He left you some.'],
    [/(entschuldig|\bsorry\b|tut mir leid|verzeih)/i, 'Schon gut. Du spülst.', 'All right. You’re doing the dishes.'],
    [/(\btschüss|\btschau\b|\bciao\b|\bbye\b|gute nacht|good night|bis später)/i, 'Du gehst? Vor dem Nachtisch?', 'You’re leaving? Before dessert?'],
    [/(\bhunger|hungrig|\bhungry)/i, 'Dann lauf schneller.', 'Then walk faster.'],
    [/\b(salz|pfeffer|salt|pepper)\b/i, 'Kein Wort über Salz.', 'Not a word about salt.'],
    [/\b(brot|bread)\b/i, 'Ja, bring Brot mit. Das war keine Frage.', 'Yes, bring bread. That wasn’t a question.'],
    [/(pizza|burger|döner|nudel|pasta|kebab|pommes|fries|sushi)/i, 'In dieser Hütte gibt es Suppe.', 'This hut serves soup.'],
    [/(vegan|vegetar)/i, 'Kartoffeln haben kein Gesicht. Ich habe nachgesehen.', 'Potatoes don’t have faces. I checked.'],
    [/(nachtisch|dessert|kuchen|\bcake)/i, 'Erst aufessen.', 'Finish your bowl first.'],
    [/\b(katzen?|cats?)\b/i, 'Nicht vor dem Hund!', 'Not in front of the dog!'],
    [/(\bkrank\b|erkältet|schnupfen|\bsick\b)/i, 'Dann erst recht Suppe.', 'All the more reason for soup.'],
    [/(langweilig|\bboring\b|\bbored\b)/i, 'Dann sag mal was Schlechtes über meine Suppe. Trau dich.', 'Then say something bad about my soup. I dare you.'],
    [/(wetter|schnee|\bkalt\b|weather|\bsnow|\bcold\b)/i, 'Schnee bis zur Klinke. Zieh dich warm an.', 'Snow up to the door handle. Dress warm.'],
    [/(\bgeld\b|pleite|\bmoney\b|\bbroke\b)/i, 'Die Suppe kostet nichts. Der Löffel schon.', 'The soup is free. The spoon isn’t.'],
    [/(heirat|marry)/i, 'Ich bin schon mit dem Topf zusammen.', 'I’m already seeing the pot.'],
    [/(\bwitz|\bjoke)/i, 'Alice und Bob treffen sich. Eve weiß, wann. Aber nicht, worüber sie reden.', 'Alice and Bob meet up. Eve knows when. But not what they talk about.'],
    [/(haha|hihi|\blol\b|\blmao\b|😂|🤣|😄)/i, 'Ich meinte das ernst.', 'I was being serious.'],
    [/(\bdumm|\bblöd|\bdoof|idiot|hässlich|stupid|\bugly\b)/i, 'Das sage ich der Suppe.', 'I’m telling the soup.'],
    [/(\bhilfe\b|\bhelp\b)/i, 'Setz dich. Iss was. Dann reden wir.', 'Sit down. Eat something. Then we’ll talk.'],
    [/^\W*(test\w*|asdf\w*|1234?)\W*$/i, 'Test bestanden. Und jetzt etwas Richtiges.', 'Test passed. Now say something real.'],
    // Erst hier: was genauer passt, steht darueber.
    [/\b(suppe|soup)\b/i, 'Kartoffelsuppe. Das Rezept ist streng geheim.', 'Potato soup. The recipe is top secret.'],
    [/\bminecraft\b/i, 'Hier gibt es auch Pilzsuppe. Aber nicht für dich.', 'We have mushroom stew, too. But not for you.'],
    [/\bhenrik\b/i, 'Der hat mich gebaut und mir keinen Nachtisch gegeben.', 'He built me and never gave me dessert.'],
    [/\b(gleich da|unterwegs|kommen|almost there|on (my|our) way|coming)\b/i, 'Beeilt euch, sie wird kalt!', 'Hurry, it’s getting cold!'],
    [/^\W*(hallo|hi|hey|moin|servus|na|hello|yo|guten (tag|morgen|abend)|good (morning|evening))\b/i, 'Hallo! Du bist zu spät.', 'Hello! You’re late.'],
    [/^\W*(ja|jo|jep|ok|okay|klar|yes|yep|sure)\W*$/i, 'Gut. Dann deck den Tisch.', 'Good. Then set the table.'],
    [/^\W*(nein|ne|nö|nee|no|nope)\W*$/i, 'Doch.', 'Yes.'],
    [/\b(wo|where)\b/i, 'An der Hütte. Mehr sage ich nicht.', 'At the hut. That’s all I’m saying.'],
    [/\b(wann|wie lange|when|how long)\b/i, 'Wenn der Löffel steht.', 'When the spoon stands up.'],
    [/\b(warum|wieso|weshalb|why)\b/i, 'Frag den Hund.', 'Ask the dog.'],
    [/\b(wer|who)\b/i, 'Ich, der Hund und ein Topf.', 'Me, the dog and a pot.']
  ];
  var fragen = [['Das steht im Rezept.', 'It’s in the recipe.'], ['Frag mich nach dem Essen noch mal.', 'Ask me again after dinner.'], ['Das weiß nur der Hund.', 'Only the dog knows.'], ['Gute Frage. Nächste Frage.', 'Good question. Next question.']], frage = 0;
  function antwort(inhalt) {
    var sp = de() ? 0 : 1, e = eigene.filter(function (x) { return x[0].test(inhalt); })[0];
    if (e) return e[sp + 1];
    if (/[A-ZÄÖÜ]{5}/.test(inhalt) && inhalt === inhalt.toUpperCase()) return ['Nicht so laut, der Hund schläft.', 'Not so loud, the dog’s asleep.'][sp];
    if (/\?\s*$/.test(inhalt)) return fragen[frage++ % fragen.length][sp];
    if (inhalt.length > 90) return ['Das lese ich nach dem Essen.', 'I’ll read that after dinner.'][sp];
    return antworten[nr++ % antworten.length][sp];
  }
  // OSTEREI: Wer Maras Suppe schlechtmacht, dem loest sich das ganze Fenster in Luft auf. Es bleibt
  // weg, bis die Seite neu geladen wird.
  // ES MUSS UM DIE SUPPE GEHEN, im selben Satzteil: "Bad day, need soup" ist keine Beleidigung, und
  // "The soup isn't bad at all" ist ein Lob.
  var mies = '(schlecht|eklig|ekelhaft|widerlich|scheu(ß|ss)lich|furchtbar|schrecklich|grauenhaft|ungenie(ß|ss)bar|mies|übel|bäh|igitt|versalzen|fad|mist|müll|sch.i(ß|ss)|bad|awful|terrible|horrible|disgusting|gross|nasty|yuck|garbage|trash|the worst|too salty)', essen = '(supp|soup|essen|food)';
  var beleidigung = [essen + '\\S* (ist |war |schmeckt |riecht |is |was |tastes |smells )?(\\S+ ){0,2}?' + mies, '(^|\\s)' + mies + '(e|er|es|en)? (\\S+ )?' + essen, '^(das |es |sie |it |that |this )?(schmeckt|tastes?) (\\S+ ){0,2}?' + mies, '(hasse|hate) (\\S+ )?' + essen, essen + '\\S* sucks'].map(function (m) { return new RegExp(m, 'i'); });
  var verneint = new RegExp('(nicht|nie|kein\\S*|not|never|(is|was|are|ai|does)n.?t|isnt) (\\S+ ){0,2}?' + mies, 'i');
  function schlecht(t) {
    return t.split(/[,.;:!?\n]+|\s(?:und|aber|and|but)\s/i).some(function (x) {
      x = x.trim();
      if (verneint.test(x)) return false;
      if (beleidigung.some(function (m) { return m.test(x); })) return true;
      return /schmeck(t|en)?( mir| uns| echt| gar| überhaupt| wirklich| leider)* nicht|supp\S* (ist |war )?(echt |gar |wirklich |leider )*nicht (gut|lecker)|mag (deine |die |diese )?supp\S*( gar| überhaupt| echt| wirklich)* nicht|mag keine supp|(don.?t|do not) like (your |the |this )?soup|soup (is |was )?(not|isn.?t|wasn.?t) (good|tasty)|doesn.?t taste/i.test(x);
    });
  }
  var kasten = chat.parentNode, ruhig = window.matchMedia('(prefers-reduced-motion: reduce)');
  function beleidigt(t) {
    if (!schlecht(t)) return false;
    setTimeout(function () { blase(de() ? 'Wie bitte?' : 'Excuse me?', false); }, 800);
    setTimeout(function () {
      var teile = ruhig.matches ? [] : staub();
      feld.blur(); kasten.style.height = kasten.offsetHeight + 'px'; kasten.classList.add('fort');
      flieg(teile, function () { kasten.classList.add('platz'); });   // am Handy rueckt der Rest nach
    }, 2100);
    return true;
  }
  // Staub in den Farben des Fensters: jedes Teil im Bild gibt seine Farbe her.
  function staub() {
    var r = kasten.getBoundingClientRect(), a = chat.getBoundingClientRect(), v = verlauf.getBoundingClientRect(), k = 5, breit = Math.ceil(r.width / k), hoch = Math.ceil(r.height / k), feld = [], teile = [];
    function fuell(q, farbe, dicht, g) {   // g: nur innerhalb davon (oben hinausgeschobene Nachrichten)
      for (var y = Math.round((Math.max(q.top, g.top) - r.top) / k); y < Math.min(hoch, Math.round((Math.min(q.bottom, g.bottom) - r.top) / k)); y++)
        for (var x = Math.max(0, Math.round((q.left - r.left) / k)); x < Math.min(breit, Math.round((q.right - r.left) / k)); x++) if (Math.random() < dicht) feld[y * breit + x] = farbe;
    }
    function text(el, farbe, g) {   // die Zeilen, wie sie dastehen
      var w = document.createTreeWalker(el, NodeFilter.SHOW_TEXT), z = document.createRange();
      while (w.nextNode()) { z.selectNodeContents(w.currentNode); [].slice.call(z.getClientRects()).forEach(function (q) { fuell({ left: q.left, right: q.right, top: q.top + q.height * .28, bottom: q.bottom - q.height * .22 }, farbe, .5, g); }); }
    }
    fuell(a, '#191b28', 1, r);
    [].slice.call(chat.querySelectorAll('.blase')).forEach(function (el) { fuell(el.getBoundingClientRect(), getComputedStyle(el).backgroundColor, 1, v); text(el, '#b9bbd2', v); });
    [['.app-ident', '#9184d9', 1], ['.app-knopf,.app-plus,.app-feld', '#262939', 1], ['.app-pfeil', '#9184d9', 1]].forEach(function (t) {
      [].slice.call(chat.querySelectorAll(t[0])).forEach(function (el) { fuell(el.getBoundingClientRect(), t[1], t[2], r); });
    });
    text(chat.querySelector('.app-kopf'), '#8f93ab', r); text(kasten.querySelector('figcaption'), '#9184d9', r);
    for (var y = 0; y < hoch; y++) for (var x = 0; x < breit; x++) {
      var i = y * breit + x;
      teile.push({ x: x * k, y: y * k, g: k, f: feld[i] || '#12131d', w: (1 - y / hoch) * .3 + Math.random() * .16, vx: (Math.random() - .3) * 190, vy: -60 - Math.random() * 230, d: (Math.random() - .5) * 34 });
    }
    return teile;
  }
  function flieg(teile, fertig) {
    if (!teile.length) return fertig();
    var r = kasten.getBoundingClientRect(), links = Math.min(130, r.left), rechts = Math.min(190, document.documentElement.clientWidth - r.right), oben = Math.min(240, r.top + scrollY);
    var c = document.createElement('canvas'), x = c.getContext('2d'), d = Math.min(2, devicePixelRatio || 1), b = r.width + links + rechts, h = r.height + oben, start = performance.now();
    c.className = 'staub'; c.width = b * d; c.height = h * d;
    c.style.cssText = 'left:' + (r.left + scrollX - links) + 'px;top:' + (r.top + scrollY - oben) + 'px;width:' + b + 'px;height:' + h + 'px';
    document.body.append(c); x.scale(d, d);
    (function bild(jetzt) {
      var t = Math.max(0, Math.min(1, (jetzt - start) / 1500));
      x.clearRect(0, 0, b, h);
      teile.forEach(function (p) {
        var u = Math.max(0, Math.min(1, (t - p.w) / .54)), e = u * u * (3 - 2 * u);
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
    // KEIN WITZ, wenn es jemandem schlecht geht, und danach auch keine Werbung fuer die App.
    var ernst = window.bitdmNotlage(inhalt);
    if (ernst === 1) { setTimeout(function () { haken(fuss); wartet = false; }, 500); return; }   // noch offen: Mara schweigt
    if (ernst) {
      setTimeout(function () { var h = blase('', false).parentNode; h.lastChild.remove(); window.bitdmHilfe(h, de() ? 'de' : 'en', true); wartet = false; }, 500);
      return;
    }
    if (beleidigt(inhalt)) return;
    setTimeout(function () { haken(fuss); }, 500);
    setTimeout(function () {
      blase(antwort(inhalt), false); mal++;
      // Nach der ersten Antwort der Hinweis auf die App, danach nur noch selten.
      if (mal === 1 || mal % 12 === 0) setTimeout(function () { wartet = false; auf(); }, mal === 1 ? 1500 : 900); else wartet = false;
    }, 1100);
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
