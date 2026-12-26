# Sicherheit / Security

## Eine Schwachstelle melden

**Bitte nicht als öffentliches Issue.** Zwei Wege, beide vertraulich:

1. **GitHub:** [Schwachstelle privat melden](https://github.com/Henner4746/BitDM/security/advisories/new)
   (Reiter *Security* → *Report a vulnerability*).
2. **E-Mail:** kontakt@bitdm.net

Hilfreich sind: betroffene Fassung (Einstellungen → Über), Plattform, Schritte
zum Nachvollziehen und was ein Angreifer damit erreicht. Eine Antwort kommt
innerhalb von 7 Tagen. Wir beheben, veröffentlichen eine neue Fassung und
nennen dich danach im Changelog, wenn du das möchtest.

## Report a vulnerability

**Please do not open a public issue.** Use GitHub's
[private vulnerability reporting](https://github.com/Henner4746/BitDM/security/advisories/new)
or write to kontakt@bitdm.net. You will get an answer within 7 days; we fix,
release, and credit you in the changelog if you wish.

## Unterstützte Fassungen / Supported versions

Nur die jeweils neueste Fassung von
[GitHub Releases](https://github.com/Henner4746/BitDM/releases) bekommt
Sicherheitskorrekturen. / Only the latest release receives security fixes.

## Im Umfang / In scope

- Die App (Android, Windows, Linux, Web unter bitdm.net/app/): `secure-messenger/app`
- Relay und Zwischenlager: `secure-messenger/server`
- Die Auslieferung unter bitdm.net, relay.bitdm.net und dem Onion-Dienst des Relays
- Updates aus der App: `secure-messenger/app/lib/core/update`, das Setup und der
  Tausch unter Linux. Ein Weg, BitDM eine Datei unterzuschieben, ohne den
  Schlüssel zu haben, der die Liste unterschreibt

Besonders interessiert uns alles, was dem **Bedrohungsmodell** widerspricht:
Inhalt lesbar für den Relay, Adressen fälschbar, Metadaten, die über das in der
Datenschutzerklärung Genannte hinausgehen, Umgehung der App-Sperre, der
Fernlöschung oder der Einmal-Ansicht. Seit 2.0.0 auch: eine Sitzung ohne Kyber,
ein abgemeldetes Gerät, das weiter Nachrichten bekommt oder wieder hereinkommt,
ein Gerät, das ohne Code beitritt, ohne die anderen abzumelden. Mit dem
Erstnutzer-Paket (Dezember 2026, noch nicht veröffentlicht) auch:

- ein **Einladungslink**, der etwas abschickt. Er darf nur das Feld füllen, nur
  im Arbeitsspeicher warten, vor der Sperre die ID nicht zeigen und nach
  Panik- oder Fernlöschung nicht mehr da sein.
- ein **Prüf-QR** (`bitdm-pruef:1:<eigener Schlüssel>:<fremder Schlüssel>`),
  der eine falsche Gegenseite oder das eigene Spiegelbild als „geprüft“
  durchlässt. Eine Warnung „Sicherheitsnummer hat sich geändert“ gibt es
  bewusst nicht: Die Adresse ist der Schlüssel, ein anderer Schlüssel ist ein
  anderer Kontakt.
- eine **blockierte Adresse**, deren Nachrichten doch gespeichert, angezeigt
  oder quittiert werden.
- Chatinhalte, die **unverschlüsselt in eine Datei** kommen, außer beim
  ausdrücklichen Export (mit Warnung; die Zwischendatei wird nach dem
  Speichern gelöscht).
- eine **Sperre am Relay**, die Adressen ins Journal schreibt oder einem
  Fremden ohne Besitznachweis verrät, dass eine Adresse gesperrt ist.

## Nicht im Umfang / Out of scope

- Denial of Service durch reine Last gegen die öffentlichen Server
- Fehlende Kopfzeilen ohne nachweisbare Auswirkung
- Angriffe, die ein entsperrtes Gerät in fremder Hand voraussetzen (außer: es
  lässt sich nicht abmelden oder kommt nach dem Abmelden wieder herein)
- Wer die 12 Wörter kennt, kann alle Geräte abmelden und die Adresse
  übernehmen. Das ist die benannte Grenze, kein Fund.
- Social Engineering, physische Angriffe auf Infrastruktur

## Stand der Prüfung / Audit status

**Kein externes Sicherheitsaudit.** Eigene Prüfungen und die gefundenen
Befunde stehen unter [`secure-messenger/docs/`](secure-messenger/docs/);
was sich um ein unabhängiges Audit bemüht, steht in
[`secure-messenger/docs/AUDIT.md`](secure-messenger/docs/AUDIT.md).
