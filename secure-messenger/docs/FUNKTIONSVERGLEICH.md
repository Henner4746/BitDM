# Funktionsvergleich — BitDM neben Signal, SimpleX, Session, Briar, Threema, Cwtch

Stand 25.09.2026, ergänzt am 21.12.2026 um die vierte Runde. Aufgeschrieben, nachdem die Funktionen der vergleichbaren
Messenger recherchiert und die fehlenden in BitDM eingebaut wurden. Jede
Zeile mit ✅ ist gebaut UND durch Tests belegt; die Testdatei steht dabei.

## Was die anderen haben — und was BitDM jetzt hat

| Funktion | Vorbild | BitDM | Belegt durch |
|---|---|---|---|
| Antworten mit Zitat | Signal, alle | ✅ nur die Kennung reist, das Zitat kommt aus dem eigenen Verlauf | `test/net/nachrichten_funktionen_test.dart` |
| Reaktionen | Signal | ✅ eine je Person, neuere ersetzt ältere | `test/store/nachrichten_regeln_test.dart` |
| Bearbeiten | Signal (24 h, 10×) | ✅ dieselben Grenzen, nur eigene Texte | dito, 4 Mutationsproben |
| Für alle löschen | Signal (24 h) | ✅ Leerstelle statt Loch, Anhang und Reaktionen fallen mit | dito |
| Für mich löschen | alle | ✅ | dito |
| Selbstlöschende Nachrichten je Chat | Signal, SimpleX | ✅ zusätzlich zur Grundeinstellung | `nachrichten_funktionen_test` |
| Tipp-Anzeige | Signal | ✅ ab Werk aus, flüchtig über den Relay | `test/net/tippen_test.dart` |
| Textformatierung, Spoiler | Signal | ✅ `*fett* _kursiv_ ~durch~ \`fest\` \|\|Spoiler\|\|` | `test/oberflaeche/formatierung_test.dart` |
| Angeheftete Nachrichten | Signal (Jan. 2026) | ✅ höchstens drei je Chat | `nachrichten_regeln_test` |
| Geplante Nachrichten | Signal | ✅ übersteht Neustarts | `nachrichten_funktionen_test` |
| Umfragen | Signal, Threema | ✅ Einzel- und Mehrfachwahl | `nachrichten_regeln_test`, `nachrichten_funktionen_test` |
| Sprachnachrichten | alle | ✅ Android; über den verschlüsselten Anhang-Weg | `test/oberflaeche/sprachnachricht_test.dart` |
| Gruppen | alle | ✅ bis 20 Mitglieder, Fanout über Zweiersitzungen | `test/net/gruppen_test.dart` |
| Notiz an mich | Signal | ✅ mit Spiegel auf die eigenen Geräte | `test/net/zwei_geraete_test.dart` |
| Anheften, Archiv, Stumm | Signal | ✅ nur örtlich | `test/oberflaeche/chatliste_ordnung_test.dart` |
| Suche | alle | ✅ nur örtlich | `nachrichten_regeln_test` |
| Verschlüsselte Sicherung | Signal, Threema | ✅ Verlauf ohne Schlüssel, geht nur mit den 12 Wörtern auf | `test/net/sicherung_test.dart` |
| Panik-/Selbstzerstörungs-Passwort | SimpleX | ✅ von außen nicht von einem echten Passwort zu unterscheiden | `test/lock/panik_passwort_test.dart` |
| Inkognito-Tastatur | Signal, Threema | ✅ immer, ohne Schalter | — |
| Keine Telefonnummer | Session, SimpleX, Threema, Briar | ✅ war schon da | — |
| Offline über Bluetooth | Briar | ✅ war schon da (`docs/NAHBEREICH.md`) | — |
| Sicherheitsnummer, QR-Prüfung | Signal, Threema | ✅ war schon da | — |
| Bildschirmschutz | Signal | ✅ war schon da | — |
| Eigener Server | SimpleX | ✅ war schon da (`install.sh`) | — |

### Zweite Runde (1.7.0, 25.09.2026)

| Funktion | Vorbild | BitDM | Belegt durch |
|---|---|---|---|
| Bild-Metadaten entfernen (GPS, Kamera, Zeit), neutrale Bildnamen | Signal, SimpleX 6.3 | ✅ JPEG, PNG, WebP ohne Neukodierung; die Drehung bleibt | `test/anhang/metadaten_test.dart` (echte Bilder, geöffnet nach dem Entfernen) |
| Markierte Nachrichten (★) | Threema | ✅ nur örtlich, eigener Filter | `test/oberflaeche/chatliste_ordnung_test.dart`, `test/core/haken_test.dart` |
| Filter der Chatliste | Signal (Chat-Ordner) | ✅ Alle · Ungelesen · Gruppen · ★ | `chatliste_ordnung_test` |
| Quittungen zufällig verzögert | Forschung: Martiny u. a., NDSS 2021 | ✅ 0,3–2,5 s, gegen Zuordnung über die Zeit | `test/core/haken_test.dart` |
| Schlüsselbild (Randomart) | OpenSSH | ✅ unter Einstellungen › Identität & Geräte, in „Meine ID“ und im Verschlüsselungsblatt | `test/oberflaeche/schluesselbild_test.dart` |
| Befehle in der Schreibzeile (`/timer`, `/verify`, `/poll`, `/theme`, `/shrug`) | Terminal, Slack | ✅ unbekannte gehen als Text | `test/oberflaeche/befehle_test.dart` |
| Themen, auch Material (You) | Signal, Material 3 | ✅ neun Themen, langsamer Chiffre-Übergang, wanderndes Thema, Akzentfarbe des Systems ab Android 12. Dazu „Glas“ ([GLAS.md](GLAS.md)), auf Mac und iPhone „Liquid Glass“ | `test/oberflaeche/themen_test.dart`, `glas_systeme_test.dart` |
| Entschlüsseln-Effekt an neuen Nachrichten | — | ✅ abschaltbar, respektiert „Bewegung reduzieren“ | `themen_test` |
| Sprache und Aussehen merken | alle | ✅ vorher bei jedem Start vergessen | `test/core/preferences_test.dart` |

### Dritte Runde (1.8.0, 25.09.2026)

| Funktion | Vorbild | BitDM | Belegt durch |
|---|---|---|---|
| Echte Ungelesen-Zahl | alle | ✅ je Unterhaltung, Nachrichten in die offene Unterhaltung gelten sofort als gelesen | `test/oberflaeche/chatliste_ordnung_test.dart`, `test/store/encrypted_database_test.dart` |
| Ruhezeiten | Signal (Benachrichtigungsprofile) | ✅ Fenster auch über Mitternacht, angeheftete Chats kommen durch | `test/core/ruhezeit_test.dart` |
| Wiederherstellung über Vertrauenskontakte | Briar/Dark Crystal | ✅ Shamir über GF(256), 2/3, 3/5, 4/7; Teile mit Prüfsumme | `test/crypto/teilgeheimnis_test.dart`, `test/oberflaeche/vertrauen_test.dart` |
| Fernlöschung durch Vertrauenskontakte | Briar-Prototyp | ✅ k von n, 24 h, 10 min Countdown mit Abbrechen | `test/core/fernloeschung_test.dart`, `test/net/gruppen_test.dart`, `test/oberflaeche/fernloeschung_ui_test.dart` |
| Einmal-Ansicht | Signal | ✅ Fotos und Sprachnachrichten, erzwungene Bildschirmsperre, nicht in der Sicherung | `test/net/anhang_end_to_end_test.dart` |
| Bilder in der Blase | alle | ✅ nach dem Holen, Antippen zeigt groß | — |
| Verteilerlisten | Threema | ✅ einzeln verschickt, nur örtlich | `chatliste_ordnung_test`, `test/core/haken_test.dart` |
| Erwähnungen in Gruppen | SimpleX 6.3 | ✅ `@XLLW…S7JD`, kommen durch Stumm und Ruhezeit | `test/oberflaeche/erwaehnung_test.dart` |
| Zustellhaken je Mitglied | Signal | ✅ zwei Haken erst, wenn alle sie haben | `test/net/gruppen_test.dart` |
| Notizen: Bearbeiten/Löschen auf alle Geräte | Signal | ✅ | `test/net/zwei_geraete_test.dart` |
| Sicherung mit Anhangdateien | Signal | ✅ wahlweise, bis 100 MB | `anhang_end_to_end_test` |
| Metadaten auch aus HEIC/AVIF/Video | Signal | ✅ ohne Verschieben der Daten | `test/anhang/metadaten_test.dart` |
| Tor (SOCKS5/Orbot) und Relay als Onion-Dienst | Molly, Cwtch | ✅ kein DNS-Leck, TLS über dem Tunnel | `test/net/netzweg_test.dart` |
| Tarnverkehr | Loopix (Forschung) | ✅ wahlweise, gegen Beobachter der Leitung | `server/test_relay.py` |

### Vierte Runde (Erstnutzer-Paket, Dezember 2026, noch nicht veröffentlicht)

| Funktion | Vorbild | BitDM | Belegt durch |
|---|---|---|---|
| Absender blockieren | Signal, WhatsApp | ✅ nur auf diesem Gerät; Nachrichten, Anfragen und Quittungen werden vor dem Entschlüsseln verworfen, auch die neuen Gruppennachrichten der Person | `test/net/blockieren_test.dart`, `test/store/blockiert_test.dart`, `test/oberflaeche/blockieren_test.dart` |
| Missbrauch melden | Signal, WhatsApp | ✅ als E-Mail aus dem eigenen Mailprogramm an kontakt@bitdm.net, Nachrichten nur auf Auswahl (ab Werk keine) | `test/core/meldung_test.dart`, `test/oberflaeche/melden_test.dart` |
| Sperrliste am Relay | winget-Richtlinie 2.12 | ✅ Datei des Betreibers, ohne Neustart, im Journal nur die Anzahl | `server/test_relay.py` |
| Spitznamen | alle | ✅ nur auf diesem Gerät, nie gesendet, nicht an die eigenen Geräte, nur in der eigenen Sicherung und im eigenen Chat-Export (dort im Klartext) | `test/store/spitznamen_test.dart`, `test/core/spitzname_kern_test.dart`, `test/oberflaeche/spitznamen_ui_test.dart` |
| Kontakt als geprüft markieren, QR-Abgleich | Signal, Threema | ✅ Abzeichen im Chatkopf, nur auf diesem Gerät; Code zeigen überall, scannen nur Android | `test/core/pruef_qr_test.dart`, `test/oberflaeche/schluessel_pruefung_test.dart` |
| Weiterleiten | alle | ✅ Vermerk „Weitergeleitet“ ohne Absender, Kennung oder Zeit des Originals | `test/core/weiterleitung_test.dart`, `test/net/weiterleiten_ende_zu_ende_test.dart`, `test/oberflaeche/weiterleiten_test.dart`, `test/store/schema18_test.dart` |
| Entwurf je Chat, Wischen zum Antworten | Signal | ✅ Entwürfe nur im Arbeitsspeicher; Wischen nur mit Finger oder Stift | `test/oberflaeche/chat_bedienung_test.dart` |
| Mehr Reaktionen | Signal | ✅ feste Auswahl von 24 Emojis, keine freie Emoji-Tastatur | `chat_bedienung_test` |
| Mehrere Fotos, Kamera, Bildunterschrift | alle | ✅ bis 30 auf einmal (am PC eins), Unterschrift als eigene Nachricht | `test/anhang/fotos_senden_test.dart`, `test/oberflaeche/fotos_menue_test.dart`, `test/oberflaeche/kamera_foto_test.dart` |
| Aus anderen Apps teilen | alle | ✅ Android: Text und bis 10 Bilder, gesendet erst auf Knopfdruck | `test/core/teilen_test.dart`, `test/oberflaeche/teilen_nach_bitdm_test.dart` |
| Chat exportieren | WhatsApp, Threema | ✅ Text oder HTML, mit Warnung, dass die Datei unverschlüsselt ist | `test/core/chat_export_test.dart`, `test/oberflaeche/chat_export_ui_test.dart` |
| Hinweiszeilen in Gruppen | Signal | ✅ nur auf dem Gerät, am Protokoll ändert sich nichts | `test/core/gruppen_hinweise_test.dart`, `test/net/gruppen_hinweise_test.dart`, `test/oberflaeche/gruppen_hinweise_test.dart` |
| Ausgetretene wieder aufnehmen, Gruppenblatt | Signal | ✅ Liste nur beim Admin; Entfernen mit Rückfrage; Anheften, Stumm und Frist im Blatt | `test/store/ausgetretene_test.dart`, `test/oberflaeche/gruppen_verwaltung_test.dart` |
| Gruppen in der Sicherung, Erinnerung | Signal, Threema | ✅ ab `stand` 2; Erinnerung nach 7 Tagen, abschaltbar | `test/store/sicherung_gruppen_test.dart`, `test/core/sicherung_erinnerung_test.dart`, `test/oberflaeche/sicherung_karten_test.dart` |
| Einladungslink | Signal, SimpleX | ✅ füllt nur das Feld, fügt nie von selbst hinzu; wartet bei gesperrter App nur im Arbeitsspeicher | `test/core/einladung_test.dart`, `test/core/einladung_eingang_test.dart`, `test/oberflaeche/einladungslink_test.dart` |
| Freund einladen | alle | ✅ fertiger Text mit Link, wird nie von selbst gesendet | `test/core/freund_einladen_test.dart`, `test/oberflaeche/freund_einladen_test.dart` |
| QR-Code aus einem Bild | WhatsApp (QR aus der Galerie) | ✅ am PC und im Browser, PNG/JPG bis 20 MB, bleibt auf dem Gerät | `test/core/qr_aus_bild_test.dart`, `test/core/id_finden_test.dart`, `test/oberflaeche/qr_am_pc_test.dart` |
| Erste Schritte in der leeren Chatliste | — | ✅ drei Schritte mit Knöpfen und Erklärblatt | `test/oberflaeche/leere_chatliste_test.dart` |
| Wörter-Kontrolle beim Einrichten | Wallets (BIP39) | ✅ drei Stellen, antippen statt tippen; findet Schreibfehler, kein Schutz | `test/core/woerter_probe_test.dart`, `test/oberflaeche/einstieg_test.dart` |
| Anzeige der Passwort-Stärke | Bitwarden, KeePassXC | ✅ drei Stufen auf derselben Schätzung wie die Ablehnung | `test/lock/passwort_staerke_test.dart` |
| Benachrichtigungen am PC | Signal Desktop | ✅ Windows und Linux, ohne Inhalt, nur ohne Fensterfokus | `test/core/pc_benachrichtigungen_test.dart`, `test/core/pc_fenster_fokus_test.dart`, `test/oberflaeche/pc_fenster_fokus_ui_test.dart` |
| Schriftgröße, hoher Kontrast | Signal, Android | ✅ drei Stufen zusätzlich zur Systemschrift; gedämpfte Schrift mindestens 4,5:1, kleinste Schrift 10 pt | `test/oberflaeche/lesbar_test.dart` |
| Ansagen für Bildschirmleser | Signal | ✅ Knöpfe mit Rolle und Namen, Chatzeilen als ein Satz | `test/oberflaeche/barrierefreiheit_semantik_test.dart` |
| Hilfe in der App, Tastenkürzel am PC | Signal, Threema | ✅ Einstellungen › Hilfe; F1 oder `?` zeigt Eingabe, Umschalt+Eingabe, Strg+Eingabe, Esc, Tab, Strg+F, Strg+N und Alt+Pfeil | `test/oberflaeche/hilfe_test.dart`, `test/oberflaeche/n_dialoge_kuerzel_test.dart` |
| Echte Umlaute in allen deutschen Texten | — | ✅ Liste typischer Umschreibungen | `test/oberflaeche/umlaute_test.dart` |

## Was bewusst NICHT gebaut wurde — und warum

| Funktion | Vorbild | Warum nicht |
|---|---|---|
| Sender Keys für Gruppen | Signal (seit 2021) | Sie sind eine Maßnahme für **Effizienz** in großen Gruppen, keine für Sicherheit — und haben sogar die schwächere Erholung nach einem Einbruch ins Gerät. Bei höchstens 20 Mitgliedern ist die Verteilung über die Zweiersitzungen (wie bei Session und SimpleX) die bessere Wahl. Der eigentliche Gewinn — ein Upload statt zwanzig — bräuchte außerdem einen Relay mit Mehrfachzustellung. |
| Linkvorschau | Signal, WhatsApp | Die Vorschau lädt die Seite — also erfährt der fremde Server, dass und wann jemand den Link bekommen hat. Das widerspricht dem Grund, warum es BitDM gibt. |
| Profilnamen, die mitreisen | Signal, WhatsApp | Ein Name, der mit jeder Anfrage oder Nachricht hinausgeht, ist eine Angabe mehr über den Menschen hinter der Adresse. Bis Dezember 2026 hieß es hier auch „Namen gibt es nicht — auch nicht lokal“ (`noNames`). Das stimmt nicht mehr: Seit der vierten Runde gibt es Spitznamen, die nur auf dem eigenen Gerät liegen, nie gesendet und nicht mit den eigenen anderen Geräten abgeglichen werden (siehe oben). |
| Anrufe (Sprache, Video) | Signal, Session, Threema | Braucht WebRTC und TURN-Server, die Metadaten sehen. Ein eigenes Vorhaben mit eigener Bedrohungsanalyse. |
| Post-Quanten-Schlüsseltausch (PQXDH) | Signal, SimpleX | **Überholt, seit 2.0.0 gebaut:** libsignal mit PQXDH (X25519 und Kyber-1024), siehe `LIBSIGNAL-UMSTIEG.md`. Bis dahin stand hier, dass `libsignal_protocol_dart` 0.8.2 kein Kyber kennt. |
| Keine dauerhafte Kennung | SimpleX | Bei BitDM IST die Adresse der Schlüssel — der Kern des Entwurfs. |
| Storys, Sticker | Signal | Kein Messenger-Kern; jede davon vergrößert die Angriffsfläche. Zahlungen standen bis 2.1.0 ebenfalls hier; seitdem gibt es Zahlungsanfragen im Chat und eine experimentelle, nicht auditierte Bitcoin-Wallet (siehe `CHANGELOG.md`). |
| Gruppen über 20 | Signal (1000) | Ohne Sender-Keys kostet jede Nachricht einen Umschlag je Mitglied und Gerät; die Relay-Bremse (180 im Schub, 6/s) setzt die Grenze. Sender-Keys wären der Ausbau. |
| Verborgene Chats | Threema | Nicht gebaut. Das Panik-Passwort deckt den Zwangsfall ab. |

## Bekannte Grenzen des Gebauten

- **Gruppen:** Der Admin ändert die Mitglieder; tritt er aus, rückt das
  nächste Mitglied nach (`Gruppe.nachfolger`, Test „GEHT DER ADMIN, RUECKT DER
  NAECHSTE NACH“). Der Wechsel gilt erst mit dem Austritt des Admins selbst;
  kommt der Stand des Nachfolgers früher an, wartet er so lange
  (`legeStandZurueck`). Neue Mitglieder sehen den Verlauf vor ihrem Beitritt nicht
  (wie bei Signal). Zustellhaken je Mitglied seit 25.09.2026, Lesehaken in
  Gruppen bewusst nicht. Noch keine Sender Keys: jede Nachricht geht einzeln
  über die Zweiersitzung an jedes Mitglied.
- **Gruppenpost nachfordern (seit 22.12.2026, `core/gruppen_kern.dart`):**
  Fehlt die Sitzung zu einem Mitglied oder passt ein Umschlag nicht zu ihr,
  schickt die App eine Zustellquittung mit `gruppe`, aber ohne `refs` (eine
  Sitzung baut sie nur, wenn es keine gibt). Der andere reicht nach, was er an
  dieses Mitglied schickte und nie bestätigt bekam (höchstens 50 Nachrichten,
  14 Tage). Fassungen bis 2.2.0 übergehen die leere Quittung, haben damit aber
  wieder eine Sitzung. Reaktionen und Änderungen werden nicht nachgereicht.
- **Einladungen nur von Kontakten:** Einen neuen Stand nimmt nur an, wer den
  Admin als aktiven Kontakt hat (`_nimmGruppenStand`). Gibt sich später jemand
  anderes als Admin derselben Gruppe aus, bleibt alles, wie es ist, und eine
  Zeile im Verlauf sagt es (`_meldeZweitenVerwalter`). Seit 22.12.2026
  bestätigt der Empfänger ihn mit einer Gruppenquittung, die die Kennung des
  Stands nennt; der Admin sieht, wer fehlt, und schickt den Stand nach dem
  Annehmen und einmal am Tag wieder. Fassungen bis 2.2.0 gelten als
  bestätigt, sobald irgendetwas aus der Gruppe von ihnen kommt.
- **Notizen:** Bearbeiten, Reaktionen und Löschen in den Notizen bleiben auf
  dem Gerät, auf dem sie passieren; nur neue Notizen werden gespiegelt.
- **Tor:** ab Werk aus und nur mit laufendem Orbot (SOCKS5, Standard
  127.0.0.1:9050); im Browser wirkungslos, der kann weder SOCKS noch .onion.
  Der eingebaute Relay wird als Onion-Dienst erreicht (ein eigener nur mit
  `BITDM_RELAY_ONION`, sonst über einen Tor-Ausgang), das Zwischenlager über
  einen Tor-Ausgang. Ohne den Schalter sieht der Relay die IP-Adresse. Bis
  15.10.2026 stand Tor zusätzlich oben unter „bewusst NICHT gebaut“ als
  „Offen“ — überholt seit der dritten Runde.
- **Anhänge je Plattform:** Aussuchen und Öffnen unter Android, Windows und
  Linux — am PC erst seit 2.0.0 (`windows/runner/datei_kanal.cpp`,
  `linux/runner/datei_kanal.cc`). Bis 1.9.x stand „Datei anhängen“ am PC da
  und tat nichts. Unter Windows geht ein empfangener Anhang vor dem Öffnen
  durch die Anhangprüfung des Systems (Markierung „aus dem Internet“,
  Virenscanner). „Speichern unter“ legt am PC in den Download-Ordner. Im
  Browser seit der nächsten Fassung: senden bis 100 MB, holen bis 200 MB,
  speichern als Download. Geöffnet wird dort nichts, eine fremde Datei liefe
  sonst im Tab von BitDM (`tools/web_zwei_browser.py`).
  Belegt durch `test/oberflaeche/anhang_knopf_test.dart` und
  `integration_test/datei_kanal_test.dart`.
- **Sprachnachrichten:** nur Android. Das Manifest trägt dafür wieder
  `RECORD_AUDIO` (vorher ausdrücklich entfernt) — Begründung dort.
- **Tipp-Anzeige:** braucht einen Relay mit flüchtigen Rahmen (ab dieser
  Fassung von `relay_server.py`). Gegen einen alten Relay sendet der Client
  keine, statt dass sie gepuffert werden und Telefone wecken.
- **Sicherung:** Enthalten sind Kontakte samt Spitznamen, Gruppen (auch
  verlassene, seit `stand` 2 im Dezember 2026), Nachrichten, Reaktionen,
  Stimmen, die Anleitungen der Anhänge und auf Wunsch die Dateien bis 100 MB.
  Ohne die Dateien sind Anhänge nur holbar, solange sie im Zwischenlager
  liegen (14 Tage). Nie enthalten: Schlüssel und Sitzungen. Nicht enthalten:
  Blockierliste, Verteilerlisten, Gruppen-Hinweiszeilen, die Liste der
  Ausgetretenen, Namen für Gruppenmitglieder ohne Kontakt und an wen eine
  Gruppennachricht ging. Eine ältere Sicherung bringt ältere Gruppenstände
  zurück; die
  Mitglieder verwerfen Änderungen eines Admins, bis seine Fassung wieder höher
  ist.
- **Blockieren** wirkt nur auf diesem Gerät und löscht dort den Chat. Einen
  Modus „blockieren, Chat behalten“ gibt es nicht; wer Belege braucht, meldet
  vorher. Ältere Gruppennachrichten der Person bleiben sichtbar.
- **Melden** geht nur für Einzelkontakte, nicht für Gruppen oder einzelne
  Gruppenmitglieder, und läuft über das eigene Mailprogramm. Die Sperre am
  Relay trifft nur diese Adresse auf diesem Relay; die App zeigt einer
  gesperrten Adresse noch keinen eigenen Text.
- **Einladungslinks:** Unter Android ab 12 öffnen https-Links erst nach
  Freigabe in den App-Einstellungen (ohne autoVerify, damit Android bei der
  Installation nicht bei bitdm.net nachfragt); `bitdm://` geht direkt. Unter
  Linux öffnet `bitdm://` BitDM, sobald man es mit `menu-entry.sh` ins Menü
  eingetragen hat. Unter Windows meldet sich BitDM dafür noch nicht an: Dort
  öffnet der Link bitdm.net/add, und man kopiert die ID.
- **Weiterleiten** geht an ein Ziel auf einmal; der Vermerk „Weitergeleitet“
  ist nicht erzwingbar, ein veränderter Client kann ihn weglassen.
- **Fotos und Teilen:** Mehrfachauswahl am PC noch eins pro Durchgang; Teilen
  an BitDM nur unter Android und nur Text und Bilder.
- **Bildschirmleser:** belegt ist nur, was die App an die Vorlesefunktion
  weitergibt (Widget-Tests), nicht, wie es mit TalkBack oder NVDA klingt.
- **Metadaten:** HEIC, Videos und Dokumente gehen unverändert hinaus — nur
  JPEG, PNG und WebP werden bereinigt.
- **Themen:** vor dem Entsperren gilt Nocturne; das gewählte Thema liegt in der
  verschlüsselten Datenbank und wird danach langsam eingeblendet.
- **Alle neuen Nutzlast-Arten (9–18):** eine ältere App-Fassung verwirft sie
  still. Sie sieht also keine Reaktionen, Umfragen oder Gruppen, stürzt aber
  auch nicht ab.

## Quellen der Recherche

- Zweite Runde: [Signal View-once](https://support.signal.org/hc/en-us/articles/360038443071-View-Once-Media),
  [SimpleX 6.3](https://simplex.chat/blog/20250308-simplex-chat-v6-3-new-user-experience-safety-in-public-groups.html),
  [Threema Features](https://threema.com/en/faq/features),
  [Improving Signal's Sealed Sender (NDSS 2021)](https://www.researchgate.net/publication/350050666_Improving_Signal's_Sealed_Sender),
  [The drunken bishop](http://dirk-loss.de/sshvis/drunken_bishop.pdf)

- Signal: [Message Reactions](https://support.signal.org/hc/en-us/articles/360039929972-Message-Reactions),
  [Edit Message](https://support.signal.org/hc/en-us/articles/6255134251546-Edit-Message),
  [Delete for everyone](https://support.signal.org/hc/en-us/articles/360050426432-Delete-for-everyone),
  [Disappearing messages](https://support.signal.org/hc/en-us/articles/360007320771-Set-and-manage-disappearing-messages),
  [Pinned messages](https://alternativeto.net/news/2026/1/signal-now-lets-users-pin-messages-in-one-on-one-and-group-chats-with-time-limits),
  [Scheduled messages](https://alternativeto.net/news/2023/7/signal-introduces-new-message-scheduling-feature/)
- Vergleiche: [Secure Messaging July 2026](https://stateofsurveillance.org/guides/basic/secure-messaging-comparison/),
  [Briar vs. Session vs. SimpleX](https://sourceforge.net/software/compare/Briar-vs-Session-vs-SimpleX-Chat/),
  [SecuChart](https://bkil.gitlab.io/secuchart/),
  [Alternatives to Session](https://vsx.global/alternatives-to-session-simplex-cwtch-briar-and-other-messengers-that-protect-metadata/)
- Session: [Wikipedia](https://en.wikipedia.org/wiki/Session_(software)),
  [Finanzierungskrise 2026](https://alternativeto.net/news/2026/4/encrypted-messaging-app-session-will-shut-down-in-90-days-unless-new-funding-are-secured/)
