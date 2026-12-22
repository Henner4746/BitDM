#ifndef RUNNER_FENSTER_PLATZ_H_
#define RUNNER_FENSTER_PLATZ_H_

#include <windows.h>

// Groesse, Ort und Mindestgroesse des Fensters. Das Gegenstueck unter Linux
// ist linux/runner/fenster.cc. Ohne Flutter, nur Win32, wie einzelstart.cpp.
//
// Gemerkt wird unter HKCU\Software\BitDM, Wert "Fenster": fuenf Zahlen. Der
// Installer nimmt den Schluessel beim Deinstallieren mit.

// Stellt [fenster] vor dem ersten Zeigen dorthin, wo es zuletzt war — oder
// beim ersten Start mitten auf den Bildschirm. NIE GROESSER ALS DER
// ARBEITSBEREICH: 1280x720 bei 150 % sind 1920x1080 Bildpunkte, auf Full HD
// lag das Eingabefeld damit unter der Taskleiste.
//
// Zurueck kommt, womit ShowWindow es zeigen soll: SW_SHOWNORMAL, oder
// SW_SHOWMAXIMIZED, wenn es zuletzt gross war.
int StelleFensterEin(HWND fenster);

// Merkt sich Groesse und Ort. Ist das Fenster gross oder in der Taskleiste,
// zaehlt der Platz davor.
void MerkeFenster(HWND fenster);

// Fuellt die Mindestgroesse in die Antwort auf WM_GETMINMAXINFO.
void SetzeMindestgroesse(HWND fenster, MINMAXINFO* grenzen);

#endif  // RUNNER_FENSTER_PLATZ_H_
