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
; Die Fassung kommt beim Bauen mit: ISCC /DVersion=1.8.0 windowsitdm.iss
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

[Languages]
Name: "deutsch"; MessagesFile: "compiler:Languages\German.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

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
; EINLADUNGSLINKS (Dezember 2026): bitdm://add/<ID> startet BitDM mit dem Link
; als Startargument, und die App oeffnet "Kontakt hinzufuegen" mit der ID im
; Feld (lib/core/einladung_eingang.dart). Hinzugefuegt wird nie von selbst.
;
; HKA ist ohne Adminrechte HKCU, mit ihnen HKLM — passend zu
; PrivilegesRequired=lowest oben. uninsdeletekey nimmt den ganzen Schluessel
; beim Deinstallieren wieder mit; ein Link liefe sonst ins Leere.
;
; "%1" IN ANFUEHRUNGSZEICHEN: der Link ist ein einziges Argument. Die App liest
; aus den Argumenten nur einen Einladungslink und sonst nichts.
Root: HKA; Subkey: "Software\Classes\bitdm"; ValueType: string; ValueName: ""; \
  ValueData: "URL:BitDM"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\bitdm"; ValueType: string; \
  ValueName: "URL Protocol"; ValueData: ""
Root: HKA; Subkey: "Software\Classes\bitdm\DefaultIcon"; ValueType: string; \
  ValueName: ""; ValueData: """{app}\{#ExeName}"",0"
Root: HKA; Subkey: "Software\Classes\bitdm\shell\open\command"; \
  ValueType: string; ValueName: ""; ValueData: """{app}\{#ExeName}"" ""%1"""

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

[Run]
Filename: "{app}\{#ExeName}"; Description: "{cm:LaunchProgram,{#Name}}"; \
  Flags: nowait postinstall skipifsilent

[UninstallDelete]
; Der Bau-Ausgang, nicht die Nutzerdaten. Identitaet und Nachrichten liegen in
; %APPDATA%\com.bitdm und BLEIBEN beim Deinstallieren liegen — wer die App neu
; installiert, findet seine Unterhaltungen wieder. Wer sie wirklich loswerden
; will, benutzt in der App "alles loeschen"; das ist der Weg, der auch die
; Anhaenge und den Schluesselspeicher mitnimmt.
Type: filesandordirs; Name: "{app}"
