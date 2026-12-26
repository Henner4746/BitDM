#ifndef RUNNER_UPDATE_SETUP_H_
#define RUNNER_UPDATE_SETUP_H_

#include <windows.h>

#include <cstdint>
#include <string>

// DAS UPDATE UNTER WINDOWS, die Haelfte der ALTEN Fassung: die gepruefte Datei
// festhalten und das Setup starten. Alles Weitere, auch der Rueckweg, steht in
// windows/bitdm.iss und kommt damit aus der NEUEN: was hier falsch ist, laesst
// sich beim naechsten Update nicht mehr nachbessern.
//
// Ohne Flutter, nur Win32: so laesst sich diese Datei auch allein uebersetzen
// und pruefen (tools/windows_setup_probe.py).

// Ob dieses BitDM mit dem Setup fuer dieses Konto installiert wurde und in
// seinem Ordner nichts Eigenes liegt. Falsch bei ZIP, Scoop und "fuer alle
// Benutzer".
bool MitSetupInstalliert();

// Prueft [pfad] und startet es als Setup. Dauert gut zwei Sekunden, also nicht
// auf dem Faden des Fensters rufen. Antwortet mit
//   "laeuft"        das Setup laeuft und wartet darauf, dass BitDM endet
//   "falscheDatei"  Groesse oder Pruefwert stimmen nicht
//   sonst           ein kurzer Grund; BitDM laeuft weiter wie vorher
std::string StarteSetup(const std::wstring& pfad, int64_t groesse,
                        const std::string& sha256);

// `bitdm.exe --startprobe`: laedt hier alles? 0 heisst ja. Gerufen vom Setup
// der neuen Fassung, bevor es die alte wegwirft.
int Startprobe();

#endif  // RUNNER_UPDATE_SETUP_H_
