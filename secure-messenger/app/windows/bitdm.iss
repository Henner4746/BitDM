; BitDM — Windows-Installer
;
; Bauen (nach `flutter build windows --release`):
;   & "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" windows\bitdm.iss
; Ergebnis: releases\bitdm-windows-setup-1.6.0.exe
;
; WARUM OHNE ADMINRECHTE. `PrivilegesRequired=lowest` installiert nach
; %LOCALAPPDATA% statt nach "Program Files". Das kostet nichts und erspart die
; UAC-Abfrage — ein Messenger braucht keine Rechte am ganzen System, und wer
; nach Adminrechten fragt, ohne sie zu brauchen, hat die Begruendung schon
; verloren.
;
; WARUM KEIN AUTOSTART. Die App bringt einen Empfangstakt mit, den der Nutzer
; in den Einstellungen waehlt. Ein Installer, der sich selbst in den Autostart
; schreibt, nimmt diese Wahl vorweg.
;
; NICHT SIGNIERT, und das laesst sich hier nicht besser machen: Windows-
; Codesigning braucht ein Authenticode-Zertifikat einer Zertifizierungsstelle
; (kostenpflichtig, jaehrlich). Der Android-Schluessel taugt dafuer nicht.
; SmartScreen wird also warnen — genau wie Play Protect bei der APK. Der Weg
; dagegen ist derselbe: den sha256 der Datei veroeffentlichen, damit die Warnung
; pruefbar wird statt geglaubt.

#define Name      "BitDM"
; Die Fassung kommt beim Bauen mit: ISCC /DVersion=1.8.0 windows\bitdm.iss
#ifndef Version
  #define Version "0.0.0-lokal"
#endif
#define Publisher "BitDM"
#define ExeName   "bitdm.exe"

[Setup]
AppId={{7E2A9C41-5B3D-4F18-9A6C-BD1E0F3A8C52}
AppName={#Name}
AppVersion={#Version}
AppVerName={#Name} {#Version}
AppPublisher={#Publisher}
AppPublisherURL=https://bitdm.net
AppSupportURL=https://bitdm.net/docs
AppCopyright=Copyright (C) 2026 Henrik. GNU AGPL v3.0
DefaultDirName={autopf}\{#Name}
DefaultGroupName={#Name}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=..\..\releases
OutputBaseFilename=bitdm-windows-setup-{#Version}
SetupIconFile=runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#ExeName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; Beim Aktualisieren nicht nach dem Zielordner fragen — die alte Fassung wird
; ersetzt, und eine zweite Installation daneben waere eine zweite Identitaet.
DisableDirPage=auto
; KEIN `AppMutex=`, obwohl es den Mutex gibt: damit braeche ein stilles
; Aktualisieren (winget) ab, sobald BitDM offen ist. Still schliesst Windows
; BitDM selbst (CloseApplications, von Haus aus an). Gefragt wird unten in
; [Code], und nur, wenn jemand davorsitzt.

[Languages]
Name: "deutsch"; MessagesFile: "compiler:Languages\German.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
deutsch.DatenWeg=Sollen auch deine Nachrichten, deine Kontakte und deine Identität von diesem PC gelöscht werden?%n%nNein: Sie bleiben hier. Installierst du BitDM wieder, ist alles noch da.%n%nJa: Alles ist weg. Deine Identität bekommst du nur mit deinen 12 Wörtern zurück, deine Nachrichten nur aus einer Sicherung.
english.DatenWeg=Do you also want to delete your messages, your contacts and your identity from this PC?%n%nNo: They stay here. If you install BitDM again, everything is still there.%n%nYes: Everything is gone. You can only restore your identity with your 12 words, and your messages from a backup.
deutsch.DatenRest=Nicht alles ließ sich löschen. Lösche diesen Ordner bitte selbst:%n%n%1
english.DatenRest=Not everything could be deleted. Please delete this folder yourself:%n%n%1

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; \
  GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; Der ganze Bau-Ausgang. Die DLLs und `data\` MUESSEN neben der .exe liegen —
; sqlite3mc.dll ist die verschluesselte Datenbank, webcrypto.dll die Krypto,
; und in data\app.so steckt der eigentliche Dart-Code.
;
; Dazu gehoert Microsofts C++-Laufzeit: msvcp140.dll, vcruntime140.dll und
; vcruntime140_1.dll. Ein frisches Windows hat sie nicht, und ohne sie startet
; bitdm.exe gar nicht (0xC0000135, gesehen in der winget-Pruefung am
; 17.10.2026). Der Installer fragt deshalb nicht nach vc_redist und braucht
; dafuer keine Adminrechte: windows\CMakeLists.txt legt die drei DLLs beim
; Bauen aus dem Visual-Studio-Redist-Ordner in den Bau-Ausgang, und die Zeile
; unten nimmt sie mit. Warum genau diese drei, steht dort.
Source: "..\build\windows\x64\runner\Release\{#ExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Release\*";          DestDir: "{app}"; \
  Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#Name}";           Filename: "{app}\{#ExeName}"
Name: "{autodesktop}\{#Name}";     Filename: "{app}\{#ExeName}"; Tasks: desktopicon

[Registry]
; EINLADUNGSLINKS (bitdm://add/<ID>) MELDET DER INSTALLER NOCH NICHT AN.
;
; Eingetragen war bis zum 21.12.2026 "{app}\{#ExeName}" "%1" unter
; Software\Classes\bitdm. Jeder Klick auf einen Link startete damit einen
; NEUEN Prozess, und bei offener App liefen zwei Kerne auf derselben
; verschluesselten Datenbank: Der eine schreibt dann veraltete Ratchet-Staende
; ueber die des anderen, und Sitzungen zerbrechen.
;
; SEIT DEM 22.12.2026 IST DER GRUND BEHOBEN, ABER NOCH NICHT AUF EINEM ECHTEN
; WINDOWS GEPRUEFT. runner\einzelstart.cpp gibt den Link per WM_COPYDATA an das
; offene Fenster und endet, und eine Sperrdatei neben der Datenbank haelt
; jeden zweiten Kern auf (lib\core\store\instanz_sperre.dart).
;
; VOR DER WIEDERAUFNAHME an einem echten Rechner pruefen: BitDM offen lassen
; und in einer Eingabeaufforderung  bitdm.exe "bitdm://add/<ID>"  starten. Das
; offene Fenster muss nach vorn kommen und "Kontakt hinzufuegen" mit der ID
; zeigen, im Task-Manager darf nur ein bitdm.exe stehen; dasselbe mit
; verkleinertem und mit gesperrtem BitDM. Stimmt das, die vier Zeilen wieder
; eintragen (HKA, uninsdeletekey, "%1" in Anfuehrungszeichen, siehe git log
; dieser Datei).
;
; Bis dahin oeffnet bitdm.net/add den Link im Browser und bietet "ID
; kopieren"; in BitDM fuegt man sie unter "Kontakt hinzufuegen" ein. Die App
; liest einen Link aus den Startargumenten weiterhin (main.dart), wenn jemand
; sie von Hand damit startet.

; Benachrichtigungen (lib/core/benachrichtigungen.dart): beim Start traegt
; BitDM sich unter seiner Kennung "BitDM.Messenger" bei Windows ein — ohne
; das zeigt Windows einer App ohne Paket keine Meldung. Der Installer legt
; dabei nichts an (dontcreatekey), er nimmt die beiden Schluessel nur beim
; Deinstallieren wieder mit (uninsdeletekey). Die Kennung steht genauso in
; Benachrichtigungen.windowsKennung.
Root: HKCU; Subkey: "Software\Classes\AppUserModelId\BitDM.Messenger"; \
  Flags: dontcreatekey uninsdeletekey
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\PushNotifications\Backup\BitDM.Messenger"; \
  Flags: dontcreatekey uninsdeletekey
; Groesse und Ort des Fensters (runner\fenster_platz.cpp).
Root: HKCU; Subkey: "Software\BitDM"; Flags: dontcreatekey uninsdeletekey

[Run]
Filename: "{app}\{#ExeName}"; Description: "{cm:LaunchProgram,{#Name}}"; \
  Flags: nowait postinstall skipifsilent

[UninstallDelete]
; Der Bau-Ausgang, nicht die Nutzerdaten. Die liegen in %APPDATA%\com.bitdm
; und bleiben, ausser jemand waehlt unten in [Code] ausdruecklich "Ja".
Type: filesandordirs; Name: "{app}"

[Code]
const
  // Derselbe Name wie kMutex in runner\einzelstart.cpp.
  Mutex = 'BitDM.Messenger.Instanz';

var
  DatenLoeschen: Boolean;

// Wartet, bis BitDM beendet ist. False: abgebrochen. [Text] ist die fertige
// Meldung von Inno Setup ("... wird zurzeit ausgefuehrt ...").
function BitDMIstZu(const Text: String): Boolean;
begin
  Result := True;
  while Result and CheckForMutexes(Mutex) do
    Result := SuppressibleMsgBox(Text, mbError, MB_OKCANCEL, IDCANCEL) = IDOK;
end;

function InitializeSetup(): Boolean;
begin
  Result := WizardSilent() or
    BitDMIstZu(FmtMessage(SetupMessage(msgSetupAppRunningError), ['{#Name}']));
end;

// Beim Deinstallieren auch still: laufende Programme bleiben sonst halb
// geloescht liegen, und ein offenes BitDM schriebe weiter in seine Daten.
function InitializeUninstall(): Boolean;
begin
  Result := BitDMIstZu(
    FmtMessage(SetupMessage(msgUninstallAppRunningError), ['{#Name}']));
end;

function DatenOrdner(): String;
begin
  // CompanyName aus runner\Runner.rc; darunter liegt ProductName ("bitdm").
  Result := ExpandConstant('{userappdata}\com.bitdm');
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  // GEFRAGT WIRD VORHER, GELOESCHT NACHHER, und die Vorgabe ist Behalten:
  // still (winget, /SILENT) bleibt immer alles liegen. Fuer alle Benutzer
  // installiert, laeuft das hier unter Umstaenden als ein anderer Benutzer,
  // dessen Ordner nicht der gemeinte ist. Dann wird nicht gefragt.
  if CurUninstallStep = usUninstall then
    DatenLoeschen := not UninstallSilent() and not IsAdminInstallMode() and
      DirExists(DatenOrdner()) and
      (MsgBox(CustomMessage('DatenWeg'), mbConfirmation,
              MB_YESNO or MB_DEFBUTTON2) = IDYES);

  if (CurUninstallStep = usPostUninstall) and DatenLoeschen then
    if not DelTree(DatenOrdner(), True, True, True) then
      MsgBox(FmtMessage(CustomMessage('DatenRest'), [DatenOrdner()]),
             mbError, MB_OK);
end;
