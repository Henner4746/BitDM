// Ostereier. Wer sie nicht findet, verpasst nichts; keins stoert, keins schickt etwas ab.
(function () {
  'use strict';
  var root = document.documentElement, ruhig = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  function de() { return root.getAttribute('data-lang') === 'de'; }

  // 1. Mara antwortet, wenn man im Chat der Startseite weiterschreibt: chat.js.

  // 2. Hoch hoch runter runter links rechts links rechts b a: es regnet Chiffre.
  // Zaehlt die letzten zehn Tasten: einmal zu oft "hoch" oder die Feststelltaste schaden nicht.
  var folge = 'arrowup arrowup arrowdown arrowdown arrowleft arrowright arrowleft arrowright b a', tasten = [], regnet = false;
  document.addEventListener('keydown', function (e) {
    if (!e.key || e.repeat) return;
    tasten = tasten.concat(e.key.toLowerCase()).slice(-10);
    if (tasten.join(' ') === folge) { tasten = []; regen(); }
  });
  function regen() {
    if (ruhig || regnet) return;
    regnet = true;
    var c = document.createElement('canvas'), x = c.getContext('2d'), b = c.width = innerWidth, h = c.height = innerHeight, s = 18, salat = 'ABCDEFGHJKLMNPQRSTUVWXYZ234567', spalten = [], start = performance.now(), letzt = 0;
    c.className = 'regen'; (document.querySelector('dialog[open]') || document.body).append(c);   // ueber der offenen Suche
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

  // 3. Die Suche hat Humor (suche.js fragt hier nach). Letztes Feld: 'mit' zeigt darunter die
  // echten Treffer, denn danach sucht auch jemand im Ernst; 'regen' gibt einen Knopf dazu.
  var sprueche = [
    [/^(iaa|fib)$/, 'Michael benutzt BitDM leider noch nicht.', 'Sadly, Michael doesn’t use BitDM yet.', 'Trevor auch nicht. Den hört man aber auch so.', 'Neither does Trevor. But you can hear him anyway.', ''],
    [/^(fib)$/, 'Das FIB war nie hier.', 'The FIB was never here.', 'Und dieses Gespräch hat nicht stattgefunden.', 'And this conversation didn’t happen.', ''],
    [/^(fib)$/, 'Akte Michael: leer.', 'File on Michael: empty.', 'Seit er keine Telefonnummer mehr angibt, läuft es schlecht.', 'It’s been going badly since he stopped giving out his number.', ''],
    [/^(iaa)$/, 'Die IAA fragt höflich nach dem Schlüssel.', 'The IAA politely asks for the key.', 'Wir haben keinen. Der liegt auf deinem Gerät.', 'We don’t have one. It’s on your device.', ''],
    [/^(iaa)$/, 'Die IAA sucht das FIB. Das FIB sucht die IAA.', 'The IAA is after the FIB. The FIB is after the IAA.', 'Hier findet keiner den anderen.', 'Nobody finds anybody here.', ''],
    [/^(noose)$/, 'NOOSE steht vor der Tür.', 'NOOSE is at the door.', 'Mit fünf Sternen. Leider ohne Passwort.', 'With five stars. Sadly without the password.', ''],
    [/^(noose)$/, 'Der Hubschrauber kreist schon.', 'The helicopter is already circling.', 'Von oben sieht man aber auch nur Buchstabensalat.', 'But all you see from up there is gibberish, too.', ''],
    [/^(lspd|lssd|bcso|sahp)$/, 'Ein Stern für zu viel Neugier.', 'One star for being nosy.', 'Einmal umlackieren, dann ist alles wieder gut.', 'One respray and all is forgiven.', ''],
    [/^(merryweather)$/, 'Merryweather bewacht hier nichts.', 'Merryweather isn’t guarding anything here.', 'Das macht die Verschlüsselung. Die ist billiger.', 'Encryption does that. It’s cheaper.', ''],
    [/^(life ?invader|bleeter)$/, 'Wollen alles über dich wissen.', 'Want to know everything about you.', 'Wir nicht mal deine Telefonnummer.', 'We don’t even want your phone number.', ''],
    [/^(gta ?(5|6|v|vi|online)?|los santos|san andreas)$/, 'Willkommen in Los Santos.', 'Welcome to Los Santos.', 'Probier es mal mit FIB, IAA, NOOSE oder Lester.', 'Try FIB, IAA, NOOSE or Lester.', ''],
    [/^(cj|big smoke)$/, 'Folge einfach dem Zug.', 'Just follow the train.', 'Und bestell nicht wieder für alle.', 'And don’t order for everyone again.', ''],
    [/^(niko|roman|bowling)$/, 'Dein Cousin will bowlen gehen.', 'Your cousin wants to go bowling.', 'Zum Glück kann man hier Leute blockieren.', 'Good thing you can block people here.', ''],
    [/^(wasted|busted)$/, 'Erwischt.', 'Busted.', 'Deine Nachrichten zum Glück nicht.', 'Luckily, your messages weren’t.', ''],
    [/^(michael|trevor|franklin)$/, 'Kennen wir nicht.', 'Never heard of him.', 'Und wenn doch, würden wir es dem FIB nicht sagen.', 'And if we had, we wouldn’t tell the FIB.', ''],
    [/^((mein(e|en)? )?ex(freund(in)?)?|my ex)$/, 'Blockieren. Löschen. Atmen.', 'Block. Delete. Breathe.', 'Die ersten beiden kann BitDM.', 'BitDM can do the first two.', ''],
    [/^(schwiegermutter|mother.in.law)$/, 'Nur 5 GB Speicherplatz.', 'Only 5 GB of storage.', '', '', ''],
    [/^((mein )?(chef|boss)|my boss)$/, 'Der liest hier nicht mit.', 'Not reading along here.', 'Du darfst ihn also ruhig beim Namen nennen.', 'So go ahead, call him what he is.', ''],
    [/^(nudes?|nacktbild(er)?|sex|porno?|dick ?pics?)$/, 'Wir sehen nichts. Zum Glück.', 'We can’t see a thing. Thank goodness.', 'Trotzdem: Erst fragen, dann schicken.', 'Still: ask first, then send.', ''],
    [/^(drogen|gras|weed|drugs|koks)$/, 'Wir sind ein Messenger, kein Lieferdienst.', 'We’re a messenger, not a delivery service.', 'Versuch es mit Petersilie.', 'Try parsley.', ''],
    [/^(finanzamt|steuern|taxes|irs)$/, 'Welches Konto in der Schweiz?', 'What account in Switzerland?', 'Wir wissen von nichts. Wirklich, das ist technisch so.', 'We know nothing. Really, that’s how it’s built.', ''],
    [/^(leiche|mord|dead body)$/, 'Wir fragen nicht.', 'We’re not asking.', 'Aber der Teppich war gestern noch nicht so schwer.', 'But that rug wasn’t so heavy yesterday.', ''],
    [/^(stasi)$/, 'Hätte uns gehasst.', 'Would have hated us.', 'Kilometerweise Akten, und überall steht nur Buchstabensalat.', 'Miles of files, and all of them gibberish.', ''],
    [/^(bundestrojaner|staatstrojaner)$/, 'Bitte in dreifacher Ausfertigung.', 'In triplicate, please.', 'Im Ernst: Ist dein Gerät verwanzt, hilft auch BitDM nicht.', 'Seriously: if your device is bugged, BitDM can’t help either.', ''],
    [/^(schei(ß|ss)e?|fuck|arsch(loch)?|shit|kacke)$/, 'Na, na.', 'Now, now.', 'Verschlüsselt darfst du das.', 'Encrypted, you’re allowed to.', ''],
    [/^(henrik)$/, '„Kann nicht sein, die habe ich vor zwei Tagen gekauft!“', '“Can’t be, I bought it two days ago!”', 'Henrik über eine Festplatte. Gebraucht. Ohne Rücknahme.', 'Henrik about a drive. Second-hand. No returns.', ''],
    [/^(henrik)$/, '„Ich Vollidiot.“', '“I’m such an idiot.”', 'Henriks kürzeste Fehleranalyse. Er hatte vergessen, F8 zu drücken.', 'Henrik’s shortest error analysis. He forgot to press F8.', ''],
    [/^(kabel|absturz|abgest(ü|ue)rzt)$/, '„Der Absturz war meine Schuld, weil ich immer aus Versehen das Kabel ziehe.“', '“The crash was my fault, because I keep pulling the cable by accident.”', 'Henrik über seinen Bastelrechner. Sein Fazit: „Das ist egal.“', 'Henrik about his tinkering PC. His conclusion: “Doesn’t matter.”', ''],
    [/^(henrik)$/, '„Die Festplatte hatte einen kleinen Aussetzer.“', '“The drive had a little hiccup.”', 'Henrik, im selben Satz: „Ich habe aus Versehen den Strom abgestellt.“', 'Henrik, same sentence: “I accidentally turned off the power.”', ''],
    [/^(henrik)$/, 'Henrik wollte nur eine Festplatte einbauen.', 'Henrik just wanted to install a drive.', 'Dabei hat er die andere abgerissen. Ihr Anschluss steckt noch im Kabel.', 'He ripped off the other one. Its connector is still stuck in the cable.', ''],
    [/^(schlechteste idee|macbook zerlegt|basteln)$/, '„Das war die schlechteste Idee des Planeten.“', '“That was the worst idea on the planet.”', 'Henrik hat einen Mac zerlegt und wieder zusammengebaut. Er ging nie wieder an.', 'Henrik took a Mac apart and put it back together. It never turned on again.', ''],
    [/^(henrik)$/, '„Ich gehe jetzt wirklich schlafen. Ich habe morgen eine super tolle Idee.“', '“I’m really going to bed now. I’ll have a super great idea tomorrow.”', 'Henrik weiß so etwas vorher.', 'Henrik knows these things in advance.', ''],
    [/^(windows ?98|win ?98)$/, '„Windows 98 läuft! Problem ist: Meine Tastatur und meine Maus gehen nicht.“', '“Windows 98 is running! Problem is, my keyboard and my mouse don’t work.”', 'Henrik, kurz vor dem Ziel.', 'Henrik, so close.', ''],
    [/^(henrik)$/, '„Da war tatsächlich eine Festplatte drin. Ich bin ein bisschen dumm.“', '“There actually was a drive in there. I’m a bit stupid.”', 'Henrik, nachdem er in die Tüte geschaut hat.', 'Henrik, after looking inside the bag.', ''],
    [/^(windows ?98|win ?98|heute abend)$/, '„ICH WILL ES HEUTE ABEND NOCH BENUTZEN, MANN!“', '“I WANT TO USE IT TONIGHT, MAN!”', 'Es ging um einen Laptop mit Windows 98.', 'It was about a laptop with Windows 98.', ''],
    [/^(kabel|30 stunden)$/, '„30 Stunden? Digga, das sind 1,3 GB!“', '“30 hours? Dude, that’s 1.3 GB!”', 'Henrik lernt ein Kabel aus den Neunzigern kennen.', 'Henrik meets a cable from the nineties.', ''],
    [/^(henrik)$/, '„Kann nicht sein, dass schon wieder nur noch 2 GB frei sind!“', '“Can’t be that there are only 2 GB left again!”', 'Konnte sein.', 'Could be.', ''],
    [/^(henrik)$/, '„Die Stimme ist so unfassbar scheiße.“', '“The voice is so unbelievably shit.”', 'Henrik über BitDraw. BitDraw ist von Henrik.', 'Henrik about BitDraw. Henrik made BitDraw.', ''],
    [/^(code|programmieren|programmierer|coding)$/, '„JUNGE, DAS IST 1 ZEILE CODE! MACH DAS JETZT SOFORT!“', '“DUDE, THAT’S 1 LINE OF CODE! DO IT RIGHT NOW!”', 'Es war nicht 1 Zeile Code.', 'It was not 1 line of code.', 'mit'],
    [/^(henrik)$/, '„Warum ist er so dumm?“', '“Why is he so stupid?”', 'Henrik über seinen Computer. Der Computer hat dasselbe gefragt.', 'Henrik about his computer. The computer asked the same thing.', ''],
    [/^(henrik|to ?-?do( ?-?liste?)?|aufgaben(liste)?)$/, 'Henriks TODO-Liste: 455 offen, 142 erledigt.', 'Henrik’s to-do list: 455 open, 142 done.', 'Dieses Easter Egg stand nicht drauf.', 'This easter egg wasn’t on it.', ''],
    [/^(henrik|readme)$/, 'Henriks README hatte 41.000 Zeichen.', 'Henrik’s README had 41,000 characters.', 'Gelesen hat sie niemand. Henrik auch nicht.', 'Nobody read it. Neither did Henrik.', ''],
    [/^(schlechte ideen?|ideen?|bad ideas?|projekte?|projects?|groschen)$/, '„Groschen war auch eine schlechte Idee.“', '“Groschen was a bad idea, too.”', 'Henrik über eins seiner Projekte. Achte auf das Wort „auch“.', 'Henrik about one of his projects. Note the word “too”.', ''],
    [/^(schlechte ideen?|ideen?|bad ideas?|projekte?|projects?|heiligabend|weihnachten)$/, '„Das Projekt können wir auch streichen.“', '“We can scrap that project, too.”', 'Henrik an Heiligabend. Drei Projekte haben Silvester nicht erlebt.', 'Henrik on Christmas Eve. Three projects never made it to New Year.', ''],
    [/^(br(ü|ue)cken?|wald|beamng|rampen?)$/, 'TODO: „Brücken sind bisher nur Rampen.“', 'TO DO: “Bridges are only ramps so far.”', 'Henrik baut einen Wald für ein Autospiel. Bitte nicht zu schnell fahren.', 'Henrik is building a forest for a driving game. Please don’t drive too fast.', ''],
    [/^(stra(ß|ss)en?|beamng|stra(ß|ss)enbauamt)$/, 'TODO: „Fahrbahnränder sind blass.“', 'TO DO: “Road edges look pale.”', 'Henrik arbeitet nicht beim Straßenbauamt.', 'Henrik does not work for the highways department.', ''],
    [/^(g(ü|ue)rteltiere?|armadillos?|schafe?|sheep)$/, 'Idee 1: Gürteltiere automatisch bürsten.', 'Idea 1: brush armadillos automatically.', 'Idee 2: „Schafe statt Gürteltiere.“ Henrik entwickelt sich weiter.', 'Idea 2: “Sheep instead of armadillos.” Henrik is evolving.', ''],
    [/^(headset|kopfh(ö|oe)rer|stumm)$/, 'Henriks Headset schaltet sich manchmal stumm.', 'Henrik’s headset sometimes mutes itself.', 'Er hat kein neues gekauft. Er hat ein Programm geschrieben, das alle 3 Sekunden nachsieht.', 'He didn’t buy a new one. He wrote a program that checks every 3 seconds.', ''],
    [/^(schlechte ideen?|ideen?|bad ideas?|projekte?|projects?)$/, 'TODO: „Umsetzen oder verwerfen.“', 'TO DO: “Build it or drop it.”', 'Henrik hat sich für eine dritte Möglichkeit entschieden: stehen lassen.', 'Henrik chose a third option: leave it there.', ''],
    [/^(ideen?|bad ideas?|schlafen|schlaf)$/, 'Henrik hat 273 Ideen aufgeschrieben.', 'Henrik has written down 273 ideas.', '„Schlafen“ war keine davon.', '“Sleep” was not one of them.', ''],
    [/^(erde|earth|beamng)$/, 'Henrik hat an einer ganzen Erde mitgebaut.', 'Henrik helped build an entire Earth.', 'TODO: „Im Menü nicht auffindbar.“', 'TO DO: “Can’t be found in the menu.”', ''],
    [/^(henrik)$/, 'Henrik ist gerade beschäftigt.', 'Henrik is busy right now.', 'Er baut noch schnell ein Easter Egg ein.', 'He’s just adding one more easter egg.', ''],
    [/^(henrik)$/, 'Der hat BitDM gebaut.', 'He built BitDM.', 'Und kommt trotzdem nicht an deine Nachrichten.', 'And still can’t get at your messages.', ''],
    [/^(henrik)$/, 'Wird in drei Städten gesucht.', 'Wanted in three cities.', 'Los Santos, Vice City und Liberty City.', 'Los Santos, Vice City and Liberty City.', ''],
    [/^(henrik)$/, 'Hat Maras Suppe kritisiert.', 'Criticised Mara’s soup.', 'Seitdem hat ihn niemand mehr gesehen.', 'Nobody has seen him since.', ''],
    [/^(henrik)$/, 'Henrik? Nie gehört.', 'Henrik? Never heard of him.', 'Und falls das FIB fragt: Er war den ganzen Abend hier.', 'And if the FIB asks: he was here all evening.', ''],
    [/^(henrik)$/, 'Henrik hat ein Alibi.', 'Henrik has an alibi.', 'Mara bezeugt alles. Gegen Bargeld.', 'Mara will testify to anything. For cash.', ''],
    [/^(henrik)$/, 'Liest deine Nachrichten nicht.', 'Doesn’t read your messages.', 'Seine eigenen auch nicht.', 'Doesn’t read his own either.', ''],
    [/^(reich|reich werden|geld|money)$/, 'Reich wird Henrik damit nicht.', 'This won’t make Henrik rich.', 'Keine Werbung, keine Daten, kein Lambo.', 'No ads, no data, no Lambo.', 'mit'],
    [/^(henrik)$/, 'Hat das Panik-Wort getestet.', 'Tested the panic word.', 'Seitdem sucht er seine Chats.', 'He’s been looking for his chats ever since.', ''],
    [/^(sterne|f(ü|ue)nf sterne|stars)$/, 'Henrik hat fünf Sterne.', 'Henrik has five stars.', 'Leider nicht für die App, sondern vom LSPD.', 'Sadly not for the app, but from the LSPD.', ''],
    [/^(auswendig|ged(ä|ae)chtnis)$/, 'Henrik kennt seine zwölf Wörter auswendig.', 'Henrik knows his twelve words by heart.', 'Nur nicht die Reihenfolge.', 'Just not the order.', ''],
    [/^(nsa)$/, 'Die NSA wollte Henrik anrufen.', 'The NSA tried to call Henrik.', 'Ging nicht. Keine Nummer.', 'Didn’t work. No number.', ''],
    [/^(henrik)$/, 'Behauptet, die App sei fertig.', 'Claims the app is finished.', 'Das behauptet er seit der ersten Version.', 'He’s been claiming that since the first version.', ''],
    [/^(anwalt|lawyer)$/, 'Henriks Anwalt rät ihm zu schweigen.', 'Henrik’s lawyer advised him to stay silent.', 'Deshalb steht hier nichts.', 'That’s why there’s nothing here.', ''],
    [/^(minecraft|mods?)$/, 'Henrik baut auch Minecraft-Mods.', 'Henrik builds Minecraft mods, too.', 'Die Blöcke halten meistens.', 'The blocks mostly hold.', ''],
    [/^(henrik)$/, 'Seine Webseiten zerfallen zu Pixeln.', 'His websites crumble into pixels.', 'Absichtlich. Sagt er.', 'On purpose. So he says.', ''],
    [/^(henrik)$/, 'Seine To-do-Liste ist verschlüsselt.', 'His to-do list is encrypted.', 'Er versteht sie auch nicht mehr.', 'He can’t make sense of it anymore either.', ''],
    [/^(geburtstag|birthday)$/, 'Henrik wollte nur schnell einen Messenger bauen.', 'Henrik just wanted to build a quick messenger.', 'Das ist eine Weile her.', 'That was a while ago.', ''],
    [/^(webseite|website)$/, 'Henrik hat eine ganze Webseite gebaut.', 'Henrik built a whole website.', 'Die Leute reden nur über die Suppe.', 'People only talk about the soup.', 'mit'],
    [/^(touchpad|maus|mouse)$/, 'Henrik hat ein Touchpad repariert und ein Projekt daraus gemacht.', 'Henrik fixed a touchpad and turned it into a project.', 'Andere hätten eine Maus gekauft.', 'Others would have bought a mouse.', ''],
    [/^(minecraft|mods?|tierheim)$/, 'Henrik pflegt Minecraft-Mods, die sonst keiner mehr will.', 'Henrik looks after Minecraft mods nobody else wants.', 'Ein Tierheim, nur mit Blöcken.', 'Like an animal shelter, but with blocks.', ''],
    [/^(lyrics in the sky|himmel|wolken|sky)$/, 'Henrik schreibt Songtexte in den Minecraft-Himmel.', 'Henrik writes song lyrics into the Minecraft sky.', 'Wolken waren ihm zu langweilig.', 'Clouds were too boring for him.', ''],
    [/^(google)$/, 'Henrik hat bei Google die Werbung ausgeblendet.', 'Henrik hid the ads on Google.', 'BitDM hat vorsichtshalber gar keine.', 'BitDM doesn’t have any, just to be safe.', 'mit'],
    [/^(chunky ?fish|fisch|fish)$/, 'Henrik hat ein Spiel mit einem dicken Fisch gebaut.', 'Henrik built a game about a chubby fish.', 'Der Fisch weiß noch nichts von der Suppe.', 'The fish doesn’t know about the soup yet.', ''],
    [/^(flugbuch|weltall|space)$/, 'Henriks Projektseite ist ein Landeanflug aus dem Weltall.', 'Henrik’s project page is a descent from orbit.', 'Kleiner ging es nicht.', 'He couldn’t do anything smaller.', ''],
    [/^(faul|faulheit|lazy)$/, 'Henrik hat ein Programm gebaut, das Codes aus SMS einträgt.', 'Henrik built a program that fills in codes from texts.', 'Aus Faulheit entstehen die besten Sachen.', 'Laziness makes the best things.', ''],
    [/^(geburtstag|birthday)$/, 'Henrik hat am 25. Juli 2026 mit dem Code angefangen.', 'Henrik started the code on 25 July 2026.', 'Fünf Monate später redet die Webseite über Suppe.', 'Five months later the website talks about soup.', ''],
    [/^(smalltalk|stille|silence)$/, 'Henrik hat zwei Handys ganz ohne Netz reden lassen.', 'Henrik got two phones talking with no network at all.', 'Sie hatten sich nicht viel zu sagen.', 'They didn’t have much to say.', ''],
    [/^(erde|earth|beamng)$/, 'Henrik hat mitgebaut an einer Erde in Originalgröße.', 'Henrik helped build a life-size Earth.', 'Damit man irgendwo Autos kaputtfahren kann.', 'So there’s somewhere to crash cars.', ''],
    [/^(lennard)$/, 'Von Lennard kam die Idee zu BitDM.', 'BitDM was Lennard’s idea.', 'Henrik hat sie dann ernst genommen.', 'Then Henrik took it seriously.', ''],
    [/^(stiefmutter|stepmother|stepmom)$/, '5 GB werden knapp.', '5 GB will be tight.', '', '', ''],
    [/^(bitdraw)$/, 'Du fragst, und die Antwort zeichnet sich aus Teilchen.', 'You ask, and the answer draws itself from particles.', 'Text wäre auch gegangen. Sagt keiner, der Henrik kennt.', 'Text would have worked, too. Nobody who knows Henrik would say that.', ''],
    [/^(pixelweb)$/, 'Damit zerfallen auch andere Webseiten.', 'It makes other websites crumble, too.', 'Gern geschehen.', 'You’re welcome.', ''],
    [/^(lyrics in the sky)$/, 'Schau nach oben.', 'Look up.', 'Mitsingen auf eigene Gefahr.', 'Sing along at your own risk.', ''],
    [/^(chunky ?fish)$/, 'Der dicke Fisch.', 'The chubby fish.', 'Er ist nicht dick. Er hat nur viel Auftrieb.', 'He’s not chubby. He’s just very buoyant.', ''],
    [/^(flugbuch)$/, 'Bitte anschnallen.', 'Fasten your seat belt.', 'Henriks Projekte liegen unter den Wolken.', 'Henrik’s projects are below the clouds.', ''],
    [/^(beamng)$/, 'Totalschaden.', 'Written off.', 'Die Nachrichten sind unverletzt.', 'The messages are unharmed.', ''],
    [/^(minecraft)$/, 'Creeper im Chat.', 'Creeper in the chat.', 'Ssssss. Keine Sorge, der ist verschlüsselt.', 'Ssssss. Don’t worry, it’s encrypted.', ''],
    [/^(creeper)$/, 'Ssssss.', 'Ssssss.', 'Schöne Hütte hast du da.', 'Nice hut you’ve got there.', ''],
    [/^(oma|grandma|opa|grandpa)$/, 'Kriegt das auch hin.', 'Can do it, too.', 'Zwölf Wörter, ein Zettel, keine Telefonnummer.', 'Twelve words, one piece of paper, no phone number.', ''],
    [/^(bielefeld)$/, 'Gibt es nicht.', 'Doesn’t exist.', 'Und wir dürfen nicht sagen, woher wir das wissen.', 'And we’re not allowed to say how we know.', ''],
    [/^(hausaufgaben?|homework)$/, 'Hat der Hund gefressen.', 'The dog ate it.', 'Maras Hund. Er ist satt.', 'Mara’s dog. He’s full.', ''],
    [/^(lehrer(in)?|teacher|schule|school)$/, 'Zettel durchreichen, nur in modern.', 'Passing notes, but modern.', 'Und wenn ihn jemand abfängt, steht nur Buchstabensalat drauf.', 'And if someone grabs it, all they get is gibberish.', ''],
    [/^(gl(ü|ue)ckskeks|fortune cookie|orakel|oracle)$/, 'Du wirst bald zwölf Wörter aufschreiben.', 'You will soon write down twelve words.', 'Deine Glückszahl hat 60 Stellen.', 'Your lucky number has 60 digits.', ''],
    [/^(w(ü|ue)rfeln?|dice)$/, 'Vier.', 'Four.', 'Ehrlich gewürfelt. Beim nächsten Mal auch.', 'Fair roll. Next time, too.', ''],
    [/^(rick ?roll(ed)?|rick)$/, 'Netter Versuch.', 'Nice try.', 'Hier wird niemand reingelegt. Außer bei der Suppe.', 'Nobody gets tricked here. Except about the soup.', ''],
    [/^(zombies?|zombieapokalypse)$/, 'Kein Netz, keine Server, nur Bluetooth.', 'No network, no servers, just Bluetooth.', 'Du bist vorbereitet. Die Zombies haben iPhones.', 'You’re ready. The zombies have iPhones.', ''],
    [/^(lambo|lamborghini)$/, 'Steht nicht in der Garage.', 'Not in the garage.', 'Eine Garage steht da auch nicht.', 'There’s no garage either.', ''],
    [/^(passwort|password|kennwort)$/, 'Schreib es bloß nicht hier rein.', 'Just don’t type it in here.', 'Das ist eine Suche.', 'This is a search box.', 'mit'],
    [/^(easter ?egg liste|osterei(er)? liste|alle eier|list of easter eggs)$/, 'Netter Versuch.', 'Nice try.', 'Such weiter. Es sind mehr, als du denkst.', 'Keep looking. There are more than you think.', ''],
    [/^(lester)$/, 'Der benutzt BitDM bestimmt schon.', 'He surely uses BitDM already.', 'Fragen können wir ihn nicht. Wir haben ja keine Nummer.', 'We can’t ask him. We don’t have a number.', ''],
    [/^(nsa|bnd|cia|fbi|mi5|mi6|kgb|mossad|gchq)$/, 'Schöne Grüße!', 'Say hi!', 'Hier gibt es leider nichts zu sehen.', 'Sadly, there is nothing to see here.', ''],
    [/^(123456|12345678|passwort ?1(23)?|password ?1(23)?|qwertz|qwerty|hallo123)$/, 'Das errät sogar der Hund von Mara.', 'Even Mara’s dog could guess that.', 'Nimm lieber etwas Langes, das nur du kennst.', 'Pick something long that only you know.', ''],
    [/^(hunter2)$/, 'Wir sehen nur *******.', 'All we see is *******.', 'Ehrlich.', 'Honest.', ''],
    [/^(007|bond|james bond)$/, 'Der Name reicht uns nicht.', 'The name is not enough.', 'Wir brauchen deine ID. Geschüttelt, nicht gerührt.', 'We need your ID. Shaken, not stirred.', ''],
    [/^(mission impossible|ethan hunt)$/, 'Dieser Text zerstört sich in fünf Sekunden.', 'This text will self-destruct in five seconds.', 'Den Rauch musst du dir denken.', 'You’ll have to imagine the smoke.', ''],
    [/^(alice|bob|alice (und|and|&) bob)$/, 'Alice und Bob lassen grüßen.', 'Alice and Bob say hi.', 'Eve hat mitgehört und kein Wort verstanden.', 'Eve was listening and didn’t get a word.', ''],
    [/^(eve)$/, 'Na, wieder am Lauschen?', 'Eavesdropping again?', 'Alice und Bob reden gerade. Du verstehst nur Buchstabensalat.', 'Alice and Bob are talking. All you get is gibberish.', ''],
    [/^(rot ?13|c(ä|ae?)sar)$/, 'Nhpu qh, Oehghf?', 'Rg gh, Oehgr?', 'Jeder Buchstabe um 13 verschoben. BitDM nimmt etwas Stärkeres.', 'Every letter moved by 13. BitDM uses something stronger.', ''],
    [/^(enigma)$/, 'Wurde geknackt.', 'Got cracked.', 'Auch, weil im Funk ständig dieselben Sätze standen.', 'Partly because the same phrases kept coming up on the radio.', ''],
    [/^(aluhut|tinfoil( hat)?)$/, 'Steht dir gut.', 'Looks good on you.', 'Zum Schreiben brauchst du ihn hier nicht.', 'You don’t need it to write here.', ''],
    [/^(area ?51|aliens?|ufos?)$/, 'Dazu sagen wir nichts.', 'No comment.', 'Die Grünen haben uns ihre ID gegeben, nicht ihre Adresse.', 'The green ones gave us their ID, not their address.', ''],
    [/^(sudo.*|root|admin)$/, 'Netter Versuch.', 'Nice try.', 'Einen Hauptschlüssel gibt es hier nicht.', 'There is no master key here.', ''],
    [/^(hintert(ü|ue)r|backdoor)$/, 'Suchst du die Hintertür?', 'Looking for the back door?', 'Wir haben keine eingebaut. Der Quellcode liegt offen, schau nach.', 'We didn’t build one. The source code is open, go and look.', 'mit'],
    [/^(matrix|regen|rain)$/, 'Folge dem weißen Kaninchen.', 'Follow the white rabbit.', 'Und nimm einen Schirm mit.', 'And bring an umbrella.', 'regen'],
    [/^(geheimnis|secret|osterei(er)?|easter ?eggs?|konami|cheats?|cheat ?codes?)$/, 'Pssst.', 'Pssst.', 'Auf der Tastatur: ↑ ↑ ↓ ↓ ← → ← → B A. Oder hier drücken:', 'On your keyboard: ↑ ↑ ↓ ↓ ← → ← → B A. Or press here:', 'regen'],
    [/^(hallo|hi|hey|moin|servus|hello)$/, 'Hallo du!', 'Hello there!', 'Nur wir zwei hier. Und niemand liest mit.', 'Just the two of us. And nobody reads along.', ''],
    [/^(42)$/, 'Die Antwort.', 'The answer.', 'Aber wie war noch mal die Frage?', 'But what was the question again?', ''],
    [/^(1337|leet)$/, 'D31N3 N4CHR1CHT3N.', 'Y0UR M3554G35.', 'D31N3 1D3NT1TÄT.', 'Y0UR 1D3NT1TY.', ''],
    [/^(suppe|soup)$/, 'Steht auf dem Tisch.', 'Is on the table.', 'Schick Mara auf der Startseite doch mal eine Nachricht.', 'Try sending Mara a message on the home page.', ''],
    [/^(mara)$/, 'Die wartet mit der Suppe.', 'She’s waiting with the soup.', 'Schreib ihr auf der Startseite.', 'Write to her on the home page.', ''],
    [/^(katze|cat)$/, 'Miau.', 'Meow.', 'Verschlüsselt: Zvnh.', 'Encrypted: Zrbj.', ''],
    [/^(mama|mutti|mum|mom)$/, 'Meld dich mal wieder bei ihr.', 'Drop her a line.', 'Sie freut sich. Auch ohne Telefonnummer.', 'She’ll be happy. Even without a phone number.', ''],
    [/^(meine nummer|telefonnummer|my number|phone number)$/, 'Wollen wir gar nicht wissen.', 'We don’t want to know.', 'Behalt sie. BitDM fragt nie danach.', 'Keep it. BitDM never asks.', 'mit']
  ];
  var letzte = '', dran = {};
  window.bitdmSpruch = function (frage) {
    var f = frage.trim().toLowerCase().replace(/[!?.]+$/, ''), alle = sprueche.filter(function (x) { return x[0].test(f); }), s;
    // Gibt es mehrere, kommt bei jeder Suche der naechste.
    if (f !== letzte) { letzte = f; if (alle.length) dran[f] = f in dran ? dran[f] + 1 : 0; }
    s = alle[(dran[f] || 0) % (alle.length || 1)];
    return s ? { titel: s[de() ? 1 : 2], text: s[de() ? 3 : 4], mit: s[5] === 'mit', tun: s[5] === 'regen' && !ruhig ? regen : null, knopf: de() ? 'Regnen lassen' : 'Let it rain' } : null;
  };

  // 4. Fuer die, die in die Konsole schauen.
  try { console.log('%c BitDM %c\n' + (de() ? 'Neugierig? Gut so. Der ganze Quellcode liegt offen:' : 'Curious? Good. All of the source code is open:') + '\nhttps://github.com/Henner4746/BitDM\n' + (de() ? 'Lücke gefunden? kontakt@bitdm.net' : 'Found a hole? kontakt@bitdm.net'), 'background:#423a6a;color:#d2cefd;font:700 22px monospace;padding:4px 10px', ''); } catch (e) {}
})();
