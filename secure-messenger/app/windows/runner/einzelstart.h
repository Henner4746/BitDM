#ifndef RUNNER_EINZELSTART_H_
#define RUNNER_EINZELSTART_H_

#include <windows.h>

#include <string>
#include <vector>

// EIN BITDM JE BENUTZER (seit 22.12.2026). Das Gegenstueck unter Linux ist
// my_application_command_line in linux/runner/my_application.cc.
//
// Ohne Flutter, nur Win32: so laesst sich diese Datei auch allein uebersetzen
// und pruefen.

// Der Klassenname des Hauptfensters. EIGEN, nicht der aus der Vorlage: den
// ("FLUTTER_RUNNER_WIN32_WINDOW") haben alle Flutter-Programme, und ein
// zweiter Start faende sonst das Fenster eines fremden.
constexpr wchar_t kHauptfensterKlasse[] = L"BITDM_HAUPTFENSTER";

// Was der Empfaenger auf eine angenommene Uebergabe antwortet. Kein schlichtes
// TRUE, damit eine zufaellige Antwort nicht als Ja gilt.
constexpr LRESULT kUebergabeAngenommen = 0x42D1;

// Der erste Link in [argumente] ("...://..."), oder leer. Ob er eine Einladung
// ist, entscheidet die Dart-Seite (lib/core/einladung_eingang.dart).
std::string LinkAusArgumenten(const std::vector<std::string>& argumente);

// Ob dieser Prozess weiterlaufen soll. false heisst: BitDM laeuft schon, sein
// Fenster ist vorn und hat [link] bekommen — dieser Prozess ist fertig.
//
// Im Zweifel true. Laeuft dann doch ein zweites BitDM, haelt es die Sperrdatei
// im Dart-Kern an (lib/core/store/instanz_sperre.dart), und es sagt, warum.
bool EinzigerStart(const std::string& link);

// Liest aus einem WM_COPYDATA, was ein zweiter Start geschickt hat. false,
// wenn die Nachricht nicht von BitDM kommt. [link] ist oft leer: dann soll das
// Fenster nur nach vorn.
bool LiesUebergabe(LPARAM lparam, std::string* link);

// Holt [fenster] nach vorn, auch aus der Taskleiste. Ist es noch nicht zu
// sehen (das erste Bild steht aus), passiert nichts.
void HoleNachVorn(HWND fenster);

#endif  // RUNNER_EINZELSTART_H_
