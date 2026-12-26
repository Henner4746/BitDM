// Texte rund um App-Sperre und Zugriff (Dezember 2026).
//
// Jeder Schluessel beginnt mit "n_sperre." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('n_sperre.…') bzw. textFuer().
// Kein "Telefon"/"phone": diese Texte erscheinen auch am PC und im Browser.
const Map<String, Map<String, String>> texteNSperre = {
  'en': <String, String>{
    // Passwortfelder.
    'n_sperre.zeigen': 'Show password',
    'n_sperre.verbergen': 'Hide password',
    'n_sperre.pwLaeuft': 'Setting up …',

    // Sperrbildschirm: der Ausweg.
    'n_sperre.anders': 'Other ways to unlock / Forgot password?',
    'n_sperre.titel': 'Open another way',
    'n_sperre.woerterText':
        'Your 12 words open BitDM on this device too. Messages and contacts stay as they are. After that you can set up a new lock.',
    'n_sperre.woerterKnopf': 'Open with the 12 words',
    'n_sperre.laeuft': 'Opening …',
    'n_sperre.woerterFremd':
        'These words do not belong to the identity on this device. Nothing was changed.',
    'n_sperre.datenKaputt':
        'The words are right, but the data on this device cannot be read. It is probably damaged. Nothing was changed.',
    'n_sperre.woerterFehler': 'That did not work. Nothing was changed. Please try again.',
    'n_sperre.keinPlatz':
        'Nothing was changed, there is not enough free space on this device. Free up some space and try again.',
    'n_sperre.nichtPruefbar':
        'BitDM cannot check that right now. Restart BitDM or use your 12 words.',
    'n_sperre.resetTitel': 'No words either?',
    'n_sperre.resetText':
        'Then nobody can get to the messages on this device any more, not even us. All that is left is to reset BitDM here and start over.',
    'n_sperre.resetKnopf': 'Reset this device',
    'n_sperre.reset1Titel': 'Reset BitDM on this device?',
    'n_sperre.reset1Text':
        'This identity, all contacts and all messages in BitDM are deleted from this device. If you have a wallet in BitDM, its money is lost without the wallet words. Other apps and files are not touched.\n\nIf any other way still works, use that one instead.',
    'n_sperre.weiter': 'Continue',
    'n_sperre.reset2Titel': 'Really delete everything?',
    'n_sperre.reset2Text':
        'This cannot be undone. The messages on this device are then gone for good.',
    'n_sperre.reset2Ja': 'Delete for good',

    // Neuer Finger oder neues Gesicht am Geraet. Welcher Satz zu welcher
    // Anmeldeart gehoert, steht in home/zugriff.dart (neuEinrichten).
    'n_sperre.bioUngueltig':
        'Fingerprint or face unlock was changed on this device. So that nobody can add their own finger and get in, BitDM no longer accepts the old access.',
    'n_sperre.bioAnderer':
        'Use another method or your 12 words, then set up the fingerprint again.',
    'n_sperre.bioWoerter':
        'Open BitDM with your 12 words, then set up the fingerprint again. Your messages are still here.',
    'n_sperre.bioZeile': 'No longer valid. Tap to set it up again.',
    'n_sperre.neu': 'Redo',
    'n_sperre.bioFertig': 'Fingerprint or face unlock works again.',

    // Bildschirmsperre des Geraets zwischendurch ausgeschaltet.
    'n_sperre.geraetUngueltig':
        'The screen lock of this device was turned off or reset. Android deletes the access for BitDM when that happens.',
    'n_sperre.geraetAnderer':
        'Use another method or your 12 words, then set up the device lock again.',
    'n_sperre.geraetWoerter':
        'Open BitDM with your 12 words, then set up the device lock again. Your messages are still here.',
    'n_sperre.geraetFertig': 'The device lock opens BitDM again.',

    // Nach dem Oeffnen: neue Sperre.
    'n_sperre.neuTitel': 'Set up a new lock',
    'n_sperre.neuNachWoertern':
        'BitDM is open. Your old unlock methods stay valid until you replace them. Set up a new one now, or you will need the 12 words again next time.',
    'n_sperre.neuNachSchaden':
        'BitDM is open. The old lock was damaged and is gone. Until you set up a new one, BitDM opens without asking.',
    'n_sperre.neuNachFinger':
        'BitDM is open. The fingerprint only works again once you set it up anew.',
    'n_sperre.neuNachGeraet':
        'BitDM is open. The device lock only works again once you set it up anew.',
    'n_sperre.neuPasswort': 'New app password',
    'n_sperre.neuBio': 'Set up the fingerprint again',
    'n_sperre.neuGeraet': 'Set up the device lock again',
    'n_sperre.spaeter': 'Later',
    'n_sperre.nachweisWoerter': 'Enter the 12 words',

    // Zugriff: was eine Methode kann.
    'n_sperre.jedeAllein':
        'Each method opens BitDM on its own. Several do not make the lock stronger, but you still get in if one fails.',
    'n_sperre.nurBio':
        'If a new finger or face is added to this device, this access stops working. Set up a second method as well, best an app password. Otherwise only your 12 words help.',
    'n_sperre.nurGeraet':
        'If the screen lock of this device is turned off, this access stops working. Set up a second method as well, best an app password. Otherwise only your 12 words help.',
    'n_sperre.nurStick':
        'If the security key is lost or breaks, only a second method or your 12 words help. Best set up an app password as well.',

    // Empfang am Rechner und im Browser.
    'n_sperre.empfangTitel': 'When messages arrive',
    'n_sperre.empfangFenster':
        'As long as BitDM is open, even minimized. If you close it, messages arrive the next time you open it.',
    'n_sperre.empfangTab':
        'As long as this tab is open. If you close it, messages arrive the next time you open BitDM.',
    'n_sperre.empfangSofort':
        'With "Lock again after: Instantly" BitDM locks as soon as you minimize the window (in the browser also when you switch tabs). While it is locked, nothing arrives.',
    'n_sperre.empfangFrist':
        'If you leave BitDM minimized for longer than the lock delay, it locks. While it is locked, nothing arrives. After unlocking, you get everything that was waiting.',
    'n_sperre.empfangGesperrt':
        'While BitDM is locked, no new messages arrive here. They wait and come in once you unlock it.',
    'n_sperre.sofortText':
        'With "Instantly" BitDM locks as soon as you minimize the window (in the browser also when you switch tabs). While it is locked, nothing arrives: no messages and no notifications until you unlock it again. '
            'With 5 minutes it keeps receiving when you are only away briefly, with "Never" all the time.',

    // Der Anmeldedialog von Android.
    'n_sperre.dialogTitel': 'Unlock BitDM',
    'n_sperre.dialogBio': 'Fingerprint or face',
    'n_sperre.dialogGeraet': 'Screen lock of this device',

    // Warum eine Anmeldeart hier nicht geht (SchluesselfachKanal.kt).
    'n_sperre.geraet.abAndroid11':
        'This needs Android 11 or newer. Use your fingerprint or an app password instead.',
    'n_sperre.geraet.keineHardware': 'This device has no fingerprint or face sensor that BitDM can use.',
    'n_sperre.geraet.geradeNicht': 'The sensor is not available right now. Try again later.',
    'n_sperre.geraet.keinFinger':
        'No fingerprint and no face is set up on this device. Do that in the Android settings first.',
    'n_sperre.geraet.keineSperre':
        'This device has no screen lock. Set a PIN, pattern or password in the Android settings first.',
    'n_sperre.geraet.update': 'Android needs a security update first.',
    'n_sperre.geraet.gehtNicht': 'This does not work on this device.',
    'n_sperre.geraet.fehler': 'That did not work. Please try again.',

    // Der Sicherheitsschluessel (oberflaeche/stick_meldung.dart).
    'n_sperre.stick.nichtEingesteckt':
        'No security key plugged in. Plug it straight into the USB-C port; Android often does not see it through an adapter.',
    'n_sperre.stick.nfcAus': 'NFC is off or not available. Turn it on in the Android settings.',
    'n_sperre.stick.andereKarte': 'This is not a security key.',
    'n_sperre.stick.nichtAufgelegt': 'No security key was held to the back.',
    'n_sperre.stick.ohnePin':
        'This access was set up with the PIN of the key, but the key no longer has one. Was it reset?',
    'n_sperre.stick.kannNicht':
        'This key can sign you in, but it cannot lock BitDM (it lacks hmac-secret).',
    'n_sperre.stick.fehler':
        'The key did not answer properly. Take it off, connect it again and try once more.',
    'n_sperre.stick.code': 'The key reports an error ({code}). Connect it again and try once more.',
    'n_sperre.stick.neuAnsetzen': 'The PIN was wrong too often. Unplug the key, plug it in again and try once more.',
    'n_sperre.stick.gesperrt':
        'The PIN of this key is blocked for good. It can only be reset, and then it no longer opens BitDM.',
    'n_sperre.stick.beschaeftigt': 'The key is still busy. Wait a moment and try again.',
    'n_sperre.stick.nichtBeruehrt': 'The key was not touched in time. Try again and touch it when it blinks.',
    'n_sperre.stick.voll': 'There is no room left on this key for another login.',
    'n_sperre.stick.keinZugang': 'This key does not open this BitDM. Do you have another one?',
    'n_sperre.stick.verweigert': 'BitDM was not allowed to use the key. Try again and allow it.',

    // "Stick pruefen".
    'n_sperre.probe.kabel': 'Use a cable instead',
    'n_sperre.probe.ja': 'This key works.\n\nYou can lock BitDM with it (hmac-secret: yes).',
    'n_sperre.probe.nein':
        'This key does not work for this.\n\nIt can sign you in, but it cannot lock BitDM (hmac-secret: no).',
    'n_sperre.probe.protokoll': 'Protocol',
    'n_sperre.probe.erweiterungen': 'Extensions',
    'n_sperre.probe.keine': '(none)',
    'n_sperre.probe.eigenschaften': 'Properties',
    'n_sperre.probe.kennung': 'Model ID (AAGUID)',
  },
  'de': <String, String>{
    'n_sperre.zeigen': 'Passwort anzeigen',
    'n_sperre.verbergen': 'Passwort verbergen',
    'n_sperre.pwLaeuft': 'Wird eingerichtet …',

    'n_sperre.anders': 'Anders entsperren / Passwort vergessen?',
    'n_sperre.titel': 'Anders öffnen',
    'n_sperre.woerterText':
        'Deine 12 Wörter öffnen BitDM auch auf diesem Gerät. Nachrichten und Kontakte bleiben, wie sie sind. Danach kannst du eine neue Sperre einrichten.',
    'n_sperre.woerterKnopf': 'Mit den 12 Wörtern öffnen',
    'n_sperre.laeuft': 'Wird geöffnet …',
    'n_sperre.woerterFremd':
        'Diese Wörter gehören nicht zu der Identität auf diesem Gerät. Es wurde nichts geändert.',
    'n_sperre.datenKaputt':
        'Die Wörter stimmen, aber die Daten auf diesem Gerät lassen sich nicht lesen. Wahrscheinlich sind sie beschädigt. Es wurde nichts geändert.',
    'n_sperre.keinPlatz':
        'Es hat sich nichts geändert, auf diesem Gerät ist nicht genug Platz frei. Schaff Platz und versuch es noch einmal.',
    'n_sperre.nichtPruefbar':
        'Das lässt sich gerade nicht prüfen. Starte BitDM neu oder nimm deine 12 Wörter.',
    'n_sperre.woerterFehler':
        'Das hat nicht geklappt. Es wurde nichts geändert. Versuch es noch einmal.',
    'n_sperre.resetTitel': 'Auch die Wörter sind weg?',
    'n_sperre.resetText':
        'Dann kommt niemand mehr an die Nachrichten auf diesem Gerät, auch wir nicht. Du kannst BitDM hier nur noch zurücksetzen und neu anfangen.',
    'n_sperre.resetKnopf': 'Dieses Gerät zurücksetzen',
    'n_sperre.reset1Titel': 'BitDM auf diesem Gerät zurücksetzen?',
    'n_sperre.reset1Text':
        'Diese Identität, alle Kontakte und alle Nachrichten in BitDM werden von diesem Gerät gelöscht. Hast du in BitDM eine Wallet, ist ihr Geld ohne die Wallet-Wörter weg. Andere Apps und Dateien bleiben unberührt.\n\nGeht noch irgendein anderer Weg, nimm lieber den.',
    'n_sperre.weiter': 'Weiter',
    'n_sperre.reset2Titel': 'Wirklich alles löschen?',
    'n_sperre.reset2Text':
        'Das lässt sich nicht rückgängig machen. Die Nachrichten auf diesem Gerät sind danach für immer weg.',
    'n_sperre.reset2Ja': 'Endgültig löschen',

    'n_sperre.bioUngueltig':
        'Fingerabdruck oder Gesicht wurden auf diesem Gerät geändert. Damit niemand seinen eigenen Finger hinterlegen und hineinkommen kann, nimmt BitDM den alten Zugang nicht mehr an.',
    'n_sperre.bioAnderer':
        'Nimm eine andere Methode oder deine 12 Wörter und richte den Fingerabdruck dann neu ein.',
    'n_sperre.bioWoerter':
        'Öffne BitDM mit deinen 12 Wörtern und richte den Fingerabdruck dann neu ein. Deine Nachrichten sind noch da.',
    'n_sperre.bioZeile': 'Gilt nicht mehr. Antippen richtet es neu ein.',
    'n_sperre.neu': 'Neu',
    'n_sperre.bioFertig': 'Fingerabdruck oder Gesicht öffnen BitDM wieder.',

    'n_sperre.geraetUngueltig':
        'Die Bildschirmsperre dieses Geräts wurde ausgeschaltet oder zurückgesetzt. Dabei löscht Android den Zugang für BitDM.',
    'n_sperre.geraetAnderer':
        'Nimm eine andere Methode oder deine 12 Wörter und richte die Gerätesperre dann neu ein.',
    'n_sperre.geraetWoerter':
        'Öffne BitDM mit deinen 12 Wörtern und richte die Gerätesperre dann neu ein. Deine Nachrichten sind noch da.',
    'n_sperre.geraetFertig': 'Die Gerätesperre öffnet BitDM wieder.',

    'n_sperre.neuTitel': 'Neue Sperre einrichten',
    'n_sperre.neuNachWoertern':
        'BitDM ist offen. Deine alten Entsperr-Methoden gelten weiter, bis du sie ersetzt. Richte jetzt eine neue ein, sonst brauchst du beim nächsten Mal wieder die 12 Wörter.',
    'n_sperre.neuNachSchaden':
        'BitDM ist offen. Die alte Sperre war beschädigt und ist weg. Bis du eine neue einrichtest, öffnet BitDM ohne Rückfrage.',
    'n_sperre.neuNachFinger':
        'BitDM ist offen. Der Fingerabdruck geht erst wieder, wenn du ihn neu einrichtest.',
    'n_sperre.neuNachGeraet':
        'BitDM ist offen. Die Gerätesperre geht erst wieder, wenn du sie neu einrichtest.',
    'n_sperre.neuPasswort': 'Neues App-Passwort',
    'n_sperre.neuBio': 'Fingerabdruck neu einrichten',
    'n_sperre.neuGeraet': 'Gerätesperre neu einrichten',
    'n_sperre.spaeter': 'Später',
    'n_sperre.nachweisWoerter': 'Die 12 Wörter eingeben',

    'n_sperre.jedeAllein':
        'Jede Methode öffnet BitDM allein. Mehrere machen die Sperre nicht stärker, aber du kommst noch hinein, wenn eine ausfällt.',
    'n_sperre.nurBio':
        'Kommt auf diesem Gerät ein neuer Finger oder ein neues Gesicht dazu, gilt dieser Zugang nicht mehr. Richte noch eine zweite Methode ein, am besten ein App-Passwort. Sonst helfen nur deine 12 Wörter.',
    'n_sperre.nurGeraet':
        'Wird die Bildschirmsperre dieses Geräts ausgeschaltet, gilt dieser Zugang nicht mehr. Richte noch eine zweite Methode ein, am besten ein App-Passwort. Sonst helfen nur deine 12 Wörter.',
    'n_sperre.nurStick':
        'Geht der Sicherheitsschlüssel verloren oder kaputt, helfen nur eine zweite Methode oder deine 12 Wörter. Richte am besten noch ein App-Passwort ein.',

    'n_sperre.empfangTitel': 'Wann Nachrichten ankommen',
    'n_sperre.empfangFenster':
        'Solange BitDM offen ist, auch verkleinert. Wenn du es schließt, kommen Nachrichten beim nächsten Öffnen an.',
    'n_sperre.empfangTab':
        'Solange dieser Tab offen ist. Wenn du ihn schließt, kommen Nachrichten beim nächsten Öffnen an.',
    'n_sperre.empfangSofort':
        'Mit „Wieder sperren nach: Sofort“ sperrt sich BitDM, sobald du das Fenster verkleinerst (im Browser auch, wenn du den Tab wechselst). Solange es gesperrt ist, kommt nichts an.',
    'n_sperre.empfangFrist':
        'Bleibt BitDM länger als die Sperrfrist verkleinert, sperrt es sich. Solange es gesperrt ist, kommt nichts an. Nach dem Entsperren holt es alles nach.',
    'n_sperre.empfangGesperrt':
        'Solange BitDM gesperrt ist, kommen hier keine neuen Nachrichten an. Sie warten und kommen, sobald du entsperrst.',
    'n_sperre.sofortText':
        'Mit „Sofort“ sperrt sich BitDM, sobald du das Fenster verkleinerst (im Browser auch, wenn du den Tab wechselst). Solange es gesperrt ist, kommt nichts an: keine Nachrichten und keine Hinweise, bis du wieder entsperrst. '
            'Mit 5 Minuten empfängt es weiter, wenn du nur kurz weg bist, mit „Nie“ immer.',

    'n_sperre.dialogTitel': 'BitDM entsperren',
    'n_sperre.dialogBio': 'Fingerabdruck oder Gesicht',
    'n_sperre.dialogGeraet': 'Bildschirmsperre dieses Geräts',

    'n_sperre.geraet.abAndroid11':
        'Das geht erst ab Android 11. Nimm stattdessen den Fingerabdruck oder ein App-Passwort.',
    'n_sperre.geraet.keineHardware':
        'Dieses Gerät hat keinen Fingerabdruck- oder Gesichtssensor, den BitDM benutzen kann.',
    'n_sperre.geraet.geradeNicht': 'Der Sensor ist gerade nicht verfügbar. Versuch es später noch einmal.',
    'n_sperre.geraet.keinFinger':
        'Auf diesem Gerät ist kein Fingerabdruck und kein Gesicht hinterlegt. Richte das zuerst in den Android-Einstellungen ein.',
    'n_sperre.geraet.keineSperre':
        'Dieses Gerät hat keine Bildschirmsperre. Richte zuerst in den Android-Einstellungen eine PIN, ein Muster oder ein Passwort ein.',
    'n_sperre.geraet.update': 'Android braucht zuerst ein Sicherheitsupdate.',
    'n_sperre.geraet.gehtNicht': 'Das geht auf diesem Gerät nicht.',
    'n_sperre.geraet.fehler': 'Das hat nicht geklappt. Versuch es noch einmal.',

    'n_sperre.stick.nichtEingesteckt':
        'Kein Sicherheitsschlüssel eingesteckt. Steck ihn direkt in die USB-C-Buchse; über einen Adapter erkennt Android ihn oft nicht.',
    'n_sperre.stick.nfcAus': 'NFC ist aus oder nicht verfügbar. Schalte es in den Android-Einstellungen ein.',
    'n_sperre.stick.andereKarte': 'Das ist kein Sicherheitsschlüssel.',
    'n_sperre.stick.nichtAufgelegt': 'Es wurde kein Sicherheitsschlüssel aufgelegt.',
    'n_sperre.stick.ohnePin':
        'Dieser Zugang wurde mit der PIN des Schlüssels eingerichtet, der Schlüssel hat aber keine PIN mehr. Wurde er zurückgesetzt?',
    'n_sperre.stick.kannNicht':
        'Dieser Schlüssel kann dich anmelden, aber BitDM nicht sperren (ihm fehlt hmac-secret).',
    'n_sperre.stick.fehler':
        'Der Schlüssel hat nicht richtig geantwortet. Nimm ihn ab, verbinde ihn neu und versuch es noch einmal.',
    'n_sperre.stick.code':
        'Der Schlüssel meldet einen Fehler ({code}). Verbinde ihn neu und versuch es noch einmal.',
    'n_sperre.stick.neuAnsetzen':
        'Die PIN war zu oft falsch. Zieh den Schlüssel ab, steck ihn neu ein und versuch es dann noch einmal.',
    'n_sperre.stick.gesperrt':
        'Die PIN dieses Schlüssels ist endgültig gesperrt. Er lässt sich nur noch zurücksetzen, und danach öffnet er BitDM nicht mehr.',
    'n_sperre.stick.beschaeftigt': 'Der Schlüssel arbeitet noch. Warte kurz und versuch es noch einmal.',
    'n_sperre.stick.nichtBeruehrt':
        'Der Schlüssel wurde nicht rechtzeitig berührt. Versuch es noch einmal und berühre ihn, wenn er blinkt.',
    'n_sperre.stick.voll': 'Auf diesem Schlüssel ist kein Platz mehr für einen weiteren Zugang.',
    'n_sperre.stick.keinZugang': 'Dieser Schlüssel öffnet dieses BitDM nicht. Hast du noch einen anderen?',
    'n_sperre.stick.verweigert':
        'BitDM durfte den Schlüssel nicht benutzen. Versuch es noch einmal und erlaube es.',

    'n_sperre.probe.kabel': 'Stattdessen per Kabel',
    'n_sperre.probe.ja': 'Dieser Schlüssel geht.\n\nDu kannst BitDM damit sperren (hmac-secret: ja).',
    'n_sperre.probe.nein':
        'Dieser Schlüssel geht dafür nicht.\n\nEr kann dich anmelden, aber BitDM nicht sperren (hmac-secret: nein).',
    'n_sperre.probe.protokoll': 'Protokoll',
    'n_sperre.probe.erweiterungen': 'Erweiterungen',
    'n_sperre.probe.keine': '(keine)',
    'n_sperre.probe.eigenschaften': 'Eigenschaften',
    'n_sperre.probe.kennung': 'Modellkennung (AAGUID)',
  },
};
