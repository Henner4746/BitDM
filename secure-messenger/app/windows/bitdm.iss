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
; Wer das Symbol geloescht hat, bekommt es mit einem Update aus der App nicht wieder.
Name: "{autodesktop}\{#Name}";     Filename: "{app}\{#ExeName}"; Tasks: desktopicon; \
  Check: DesktopSymbolSoll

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
; NICHT "{app}" (bis 2.3.1 stand es hier): wer BitDM in einen Ordner mit eigenen
; Dateien eingerichtet hatte, etwa C:\Daten, verlor sie dabei alle. Was das Setup
; hingelegt hat, nimmt Inno selbst wieder mit; den Rest macht WirfWeg in [Code].
; Die Nutzerdaten liegen in %APPDATA%\com.bitdm und bleiben, ausser jemand waehlt
; unten in [Code] ausdruecklich "Ja".
; Geladene Fassungen (lib\core\update). CompanyName und ProductName aus runner\Runner.rc.
Type: filesandordirs; Name: "{localappdata}\com.bitdm\bitdm\update"

[Code]
const
  // Derselbe Name wie kMutex in runner\einzelstart.cpp.
  Mutex = 'BitDM.Messenger.Instanz';

  // Was Windows beim naechsten Anmelden EINMAL ausfuehrt. Kein Autostart: Microsoft sieht den
  // Schluessel genau dafuer vor, eine angefangene Installation zu Ende zu bringen. Das "!" heisst:
  // erst nach dem Lauf loeschen, nicht davor.
  Einmal = 'Software\Microsoft\Windows\CurrentVersion\RunOnce';
  EinmalName = '!{#Name}-Update';

var
  DatenLoeschen: Boolean;

  // Nur beim Update aus der App. [Programmordner]: wo BitDM liegt. [Beiseite]: der alte Ordner,
  // umbenannt; leer, solange nichts angefasst ist. [Laeuft]: die neue Fassung hat sich hier
  // starten lassen. [Ueberholt]: beim Weitermachen zeigt sich, dass nichts mehr zu tun ist.
  Programmordner: String;
  Beiseite: String;
  Laeuft: Boolean;
  Ueberholt: Boolean;
  EintragNamen: TArrayOfString;
  EintragTexte: TArrayOfString;
  EintragZahlen: array of Cardinal;
  EintragIstText: array of Boolean;

// Wartet, bis BitDM beendet ist. False: abgebrochen. [Text] ist die fertige
// Meldung von Inno Setup ("... wird zurzeit ausgefuehrt ...").
function BitDMIstZu(const Text: String): Boolean;
begin
  Result := True;
  while Result and CheckForMutexes(Mutex) do
    Result := SuppressibleMsgBox(Text, mbError, MB_OKCANCEL, IDCANCEL) = IDOK;
end;

// ═══════════════════════════════════ Das Update aus der App
//
// BitDM hat dieses Setup selbst geladen, geprueft und gestartet (runner\update_setup.cpp, dort
// stehen auch die Schalter) und beendet sich gerade. ALLES HIER UNTEN GILT NUR DANN. Von Hand und
// mit winget laeuft es wie immer.
//
//   /BITDMUPDATE="<bitdm.exe>"  aus der App
//   /BITDMWEITER=1              nach einem Stromausfall mittendrin, von Windows beim Anmelden
//
// DER ALTE ORDNER WIRD UMBENANNT, NICHT UEBERSCHRIEBEN. Inno sichert ueberschriebene Dateien
// nicht: eine volle Platte in der Mitte liesse sonst ein Gemisch aus alt und neu zurueck. So liegt
// die alte Fassung heil daneben, bis die neue einmal gestartet ist.

// Windows schreibt die Registry erst nach und nach auf die Platte. Der Vermerk fuer den
// Stromausfall muss vorher dort sein.
function RegFlushKey(Schluessel: LongWord): Integer;
  external 'RegFlushKey@advapi32.dll stdcall';

function Weiter(): Boolean;
begin
  Result := ExpandConstant('{param:BITDMWEITER}') <> '';
end;

function AusDerApp(): Boolean;
begin
  Result := (ExpandConstant('{param:BITDMUPDATE}') <> '') or Weiter();
end;

function DesktopSymbolSoll(): Boolean;
begin
  Result := not AusDerApp() or
    FileExists(ExpandConstant('{autodesktop}\{#Name}.lnk'));
end;

function EintragPfad(): String;
begin
  Result := 'Software\Microsoft\Windows\CurrentVersion\Uninstall\' +
    ExpandConstant('{#SetupSetting("AppId")}') + '_is1';
end;

// Merkt sich, was in der Programmliste von Windows steht: Fassung, Groesse, wie man deinstalliert.
procedure MerkeEintrag();
var
  I: Integer;
begin
  if not RegGetValueNames(HKCU, EintragPfad(), EintragNamen) then
    exit;
  SetArrayLength(EintragTexte, GetArrayLength(EintragNamen));
  SetArrayLength(EintragZahlen, GetArrayLength(EintragNamen));
  SetArrayLength(EintragIstText, GetArrayLength(EintragNamen));
  for I := 0 to GetArrayLength(EintragNamen) - 1 do
  begin
    EintragIstText[I] :=
      RegQueryStringValue(HKCU, EintragPfad(), EintragNamen[I], EintragTexte[I]);
    if not EintragIstText[I] then
      if not RegQueryDWordValue(HKCU, EintragPfad(), EintragNamen[I], EintragZahlen[I]) then
        EintragNamen[I] := '';
  end;
end;

procedure StelleEintragZurueck();
var
  I: Integer;
begin
  for I := 0 to GetArrayLength(EintragNamen) - 1 do
    if EintragNamen[I] <> '' then
      if EintragIstText[I] then
        RegWriteStringValue(HKCU, EintragPfad(), EintragNamen[I], EintragTexte[I])
      else
        RegWriteDWordValue(HKCU, EintragPfad(), EintragNamen[I], EintragZahlen[I]);
end;

// Die Fassung in der Programmliste gegen die in diesem Setup: groesser als 0, wenn dort schon eine
// neuere steht. Eingetragen wird sie von Inno erst, wenn alle Dateien da sind.
function VergleicheFassung(): Integer;
var
  Da: String;
  A, B: Int64;
begin
  Result := -1;
  if RegQueryStringValue(HKCU, EintragPfad(), 'DisplayVersion', Da) and
     StrToVersion(Da, A) and StrToVersion('{#Version}', B) then
    Result := ComparePackedVersion(A, B);
end;

// Ob [Name] zu BitDM gehoert. DIESELBE LISTE WIE IN runner\update_setup.cpp. Faellt in einer
// Fassung etwas weg, bleibt es hier stehen: geprueft wird der Ordner der alten.
function BringtMit(const Name: String; InData: Boolean): Boolean;
var
  N: String;
begin
  N := Lowercase(Name);
  if InData then
    Result := (N = 'app.so') or (N = 'icudtl.dat') or (N = 'flutter_assets')
  else
    Result := (N = Lowercase('{#ExeName}')) or (N = 'data') or
      (ExtractFileExt(N) = '.dll') or (Copy(N, 1, 6) = 'unins0');
end;

// Ob in [Ordner] nur liegt, was BitDM mitbringt. Auch wahr, wenn es ihn nicht gibt.
function NurMitgebrachtes(const Ordner: String; InData: Boolean): Boolean;
var
  F: TFindRec;
begin
  Result := True;
  if FindFirst(Ordner + '\*', F) then
  try
    repeat
      if (F.Name <> '.') and (F.Name <> '..') and not BringtMit(F.Name, InData) then
        Result := False;
    until not Result or not FindNext(F);
  finally
    FindClose(F);
  end;
  if Result and not InData then
    Result := NurMitgebrachtes(Ordner + '\data', True);
end;

// Mehrere Versuche, denn ein Virenscanner haelt frische Dateien gern kurz fest.
function Loesche(const Ordner: String): Boolean;
var
  I: Integer;
begin
  Result := not DirExists(Ordner);
  for I := 1 to 20 do
  begin
    if Result then
      exit;
    Result := DelTree(Ordner, True, True, True);
    if not Result then
      Sleep(250);
  end;
end;

// Loescht einen Ordner, in dem BitDM lag. NIE EINEN MIT ETWAS EIGENEM DARIN: der bleibt stehen.
function WirfWeg(const Ordner: String): Boolean;
begin
  Result := NurMitgebrachtes(Ordner, False) and Loesche(Ordner);
end;

// Was ein abgeschossenes Update liegen liess. DER VERMERK MUSS MIT WEG: sonst setzte Windows beim
// naechsten Anmelden die aeltere Fassung ueber die, die hier gerade eingerichtet wurde.
procedure RaeumeHalbesUpdate();
var
  Ordner: String;
begin
  if IsAdminInstallMode() then
    exit;
  Ordner := RemoveBackslashUnlessRoot(ExpandConstant('{app}'));
  RegDeleteValue(HKCU, Einmal, EinmalName);
  WirfWeg(Ordner + '.alt');
  // So heissen Dateien, solange Inno sie schreibt. Blieben sie liegen, hielte BitDM sie fuer etwas
  // Eigenes und boete nie wieder ein Update an.
  DelTree(Ordner + '\is-*.tmp', False, True, False);
  DelTree(Ordner + '\data\is-*.tmp', False, True, False);
end;

// Eben war BitDM noch offen, und ein Virenscanner sieht gern noch einmal hin.
function BenenneUm(const Von, Nach: String): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to 40 do
  begin
    Result := RenameFile(Von, Nach);
    if Result then
      exit;
    Sleep(250);
  end;
end;

function InitializeSetup(): Boolean;
var
  I: Integer;
begin
  Ueberholt := Weiter() and (VergleicheFassung() > 0);
  if Ueberholt then
  begin
    Result := False;
    exit;
  end;
  if AusDerApp() then
  begin
    // Damit auch ein Abbruch vor dem ersten Schritt weiss, was er wieder startet.
    Programmordner := RemoveBackslashUnlessRoot(ExpandConstant('{param:DIR}'));
    for I := 1 to 240 do
    begin
      if not CheckForMutexes(Mutex) then
        break;
      Sleep(250);
    end;
    // Geht es nicht zu, passiert hier nichts, und es laeuft einfach weiter.
    Result := not CheckForMutexes(Mutex);
    exit;
  end;
  Result := WizardSilent() or
    BitDMIstZu(FmtMessage(SetupMessage(msgSetupAppRunningError), ['{#Name}']));
end;

// Der letzte Schritt vor der ersten Datei. Ein Text heisst: abbrechen, nichts ist angefasst.
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Daneben, Befehl: String;
begin
  Result := '';
  if not AusDerApp() then
    exit;
  Programmordner := RemoveBackslashUnlessRoot(ExpandConstant('{app}'));
  Daneben := Programmordner + '.alt';
  MerkeEintrag();

  // LIEGT SCHON EINE ALTE DANEBEN, blieb ein Lauf auf halbem Weg stehen. Dann ist sie die heile,
  // und was am Platz liegt, vielleicht nur halb da. DAS KOMMT UNGESEHEN WEG: es stammt von diesem
  // Setup. Nur wenn es schon fertig war, kann jemand es benutzt und etwas hineingelegt haben.
  if Weiter() and FileExists(Daneben + '\{#ExeName}') then
  begin
    Ueberholt := (VergleicheFassung() = 0) and not NurMitgebrachtes(Programmordner, False);
    if Ueberholt then
    begin
      Result := 'Im Programmordner liegt etwas Eigenes.';
      exit;
    end;
    Beiseite := Daneben;
    if not Loesche(Programmordner) then
      Result := 'Der Programmordner ist nicht frei.';
    exit;
  end;

  // Der alte Ordner kommt am Ende weg. Was jemand hineingelegt hat, ginge mit.
  if not NurMitgebrachtes(Programmordner, False) then
  begin
    Result := 'Im Programmordner liegt etwas Eigenes.';
    exit;
  end;

  // ERST DER RUECKWEG, DANN DER ERSTE SCHRITT. Geht hier gleich der Strom aus, macht Windows beim
  // naechsten Anmelden mit genau diesem Setup weiter. Mehr als 260 Zeichen nimmt es nicht.
  if not Weiter() then
  begin
    Befehl := '"' + ExpandConstant('{srcexe}') + '" /SILENT /SUPPRESSMSGBOXES /NORESTART' +
      ' /NOCANCEL /NOCLOSEAPPLICATIONS /CURRENTUSER /BITDMWEITER=1';
    if (Length(Befehl) > 260) or
       not RegWriteStringValue(HKCU, Einmal, EinmalName, Befehl) then
    begin
      Result := 'Der Rueckweg laesst sich nicht vermerken.';
      exit;
    end;
    RegFlushKey($80000001); // HKEY_CURRENT_USER
  end;

  if not WirfWeg(Daneben) then
    Result := 'Daneben liegt noch ein alter Ordner.'
  else if DirExists(Programmordner) then
  begin
    if BenenneUm(Programmordner, Daneben) then
      Beiseite := Daneben
    else
      Result := 'Der Programmordner ist nicht frei.';
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Antwort: Integer;
begin
  // STARTET DIE NEUE HIER UEBERHAUPT? Sie laedt nur ihre Bibliotheken und endet wieder
  // (runner\update_setup.cpp, Startprobe). Die Datenbank fasst sie dabei nicht an: danach kaeme
  // die alte vielleicht nicht mehr hinein.
  if (CurStep = ssPostInstall) and AusDerApp() then
    Laeuft := Exec(ExpandConstant('{app}\{#ExeName}'), '--startprobe', ExpandConstant('{app}'),
                   SW_HIDE, ewWaitUntilTerminated, Antwort) and (Antwort = 0);
  if (CurStep = ssPostInstall) and not AusDerApp() then
    RaeumeHalbesUpdate();
end;

procedure StarteBitdm(const Argument: String);
var
  Antwort: Integer;
begin
  // Mit dem eigenen Ordner als Arbeitsordner: in dem des Pakets stuende es sich selbst im Weg, wenn
  // es ihn gleich leert.
  if Programmordner <> '' then
    Exec(Programmordner + '\{#ExeName}', Argument, Programmordner, SW_SHOWNORMAL, ewNoWait, Antwort);
end;

// Beim Weitermachen loescht Windows den Vermerk selbst; anfassen soll man ihn dann nicht.
procedure LoescheVermerk();
begin
  if not Weiter() then
    RegDeleteValue(HKCU, Einmal, EinmalName);
end;

// Die neue Fassung weg, die alte zurueck an ihren Platz. BEIDES ZUSAMMEN IMMER WIEDER, eine Minute
// lang: solange jemand auch nur eine der neuen Dateien offen hat, wird der Platz nicht frei.
function HoleZurueck(): Boolean;
var
  I: Integer;
begin
  for I := 1 to 240 do
  begin
    if DirExists(Programmordner) then
      DelTree(Programmordner, True, True, True);
    Result := RenameFile(Beiseite, Programmordner);
    if Result then
      exit;
    Sleep(250);
  end;
end;

procedure ZeigeImStartmenue();
begin
  try
    ForceDirectories(ExpandConstant('{group}'));
    CreateShellLink(ExpandConstant('{group}\{#Name}.lnk'), '', Programmordner + '\{#ExeName}',
                    '', Programmordner, '', 0, SW_SHOWNORMAL);
  except
    // Ohne Symbol geht es auch. BitDM muss jetzt vor allem wieder aufgehen.
  end;
end;

// Laeuft immer, auch nach einem Abbruch und nachdem Inno seine eigenen Dateien schon wieder
// weggeraeumt hat. ERST HIER steht fest, ob es die neue wird oder die alte bleibt.
//
// DER VERMERK FUERS ANMELDEN geht erst, wenn am Platz wieder ein ganzes BitDM liegt. Dann aber
// immer, auch nach einem Fehlschlag: sonst liefe das Setup beim naechsten Anmelden ungefragt.
procedure DeinitializeSetup();
begin
  if not AusDerApp() or Ueberholt then
    exit;
  // BitDM ging gar nicht erst zu: dann laeuft es ja noch.
  if CheckForMutexes(Mutex) then
  begin
    if Laeuft or (Beiseite = '') then
      LoescheVermerk();
    exit;
  end;

  if Laeuft then
  begin
    LoescheVermerk();
    if Beiseite <> '' then
      WirfWeg(Beiseite);
    StarteBitdm('--nach-update');
    exit;
  end;

  if Beiseite = '' then
    LoescheVermerk()
  else
  begin
    if HoleZurueck() then
      LoescheVermerk()
    else
      // LETZTER AUSWEG: der Platz wird nicht frei. Dann laeuft die alte von nebenan, bis Windows
      // beim naechsten Anmelden noch einmal dieses Setup ruft.
      Programmordner := Beiseite;
    StelleEintragZurueck();
    // Mit seinen Dateien nahm Inno vielleicht auch das Symbol wieder weg.
    ZeigeImStartmenue();
  end;
  StarteBitdm('--update-misslungen');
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

  if CurUninstallStep = usPostUninstall then
  begin
    RaeumeHalbesUpdate();
    // Was ein abgebrochenes Setup liegen liess, kennt Inno nicht. Liegt etwas Eigenes dabei, bleibt
    // der Ordner stehen.
    WirfWeg(RemoveBackslashUnlessRoot(ExpandConstant('{app}')));
  end;

  if (CurUninstallStep = usPostUninstall) and DatenLoeschen then
    if not DelTree(DatenOrdner(), True, True, True) then
      MsgBox(FmtMessage(CustomMessage('DatenRest'), [DatenOrdner()]),
             mbError, MB_OK);
end;
