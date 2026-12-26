#ifndef RUNNER_UPDATE_TAUSCH_H_
#define RUNNER_UPDATE_TAUSCH_H_

#include <string>

// DER TAUSCH UNTER LINUX, die Haelfte der NEUEN Fassung. Die andere steht in
// lib/core/update/update_linux.dart.
//
// Ohne Flutter und ohne GTK, nur Linux: so laesst sich diese Datei auch allein
// uebersetzen und mit erfundenen Programmen pruefen
// (test/update/update_linux_test.dart).
//
// WARUM DIE NEUE TAUSCHT UND NICHT DIE ALTE: was die alte falsch macht, laesst
// sich nicht mehr nachbessern, sie ist ja schon draussen. Was hier falsch ist,
// behebt die naechste Fassung.

// Fuehrt einen der Auftraege aus und gibt den Endwert des Programms zurueck,
// oder -1, wenn keiner dasteht und BitDM einfach starten soll:
//   --tausche <programmordner>  vom alten BitDM gerufen, siehe update_tausch.cc
//   --startprobe                nur nachsehen, ob hier alles laedt
int update_auftrag(int argc, char** argv);

// Der Ordner, in dem dieses Programm liegt, ohne Links. Leer, wenn unbekannt.
std::string update_programmordner();

// Ob sich [ordner] als Ganzes tauschen laesst: er gehoert mir, niemand sonst
// schreibt hinein, und darin liegt nur, was BitDM mitbringt.
bool update_ordner_taugt(const std::string& ordner);

// Ob ein ANDERES KONTO dieses Rechners das Programm [pfad] offen hat. Zu sehen
// ist davon nur der Aufruf: wer es mit einem Weg startet, der nicht mit "/"
// anfaengt, faellt nicht auf.
bool update_offen_bei_anderen(const std::string& pfad);

// Raeumt neben dem Programmordner weg, was ein abgebrochener Tausch liegen
// liess.
void update_raeume();

// Ob nach einem Tausch jemand auf ein Zeichen dieses Starts wartet. Vor allem
// anderen aufzurufen: danach erbt es kein Kindprozess mehr.
void update_merke_startzeichen();

// Gibt es: "ich laufe". Ohne Wartenden passiert nichts.
void update_gestartet();

#endif  // RUNNER_UPDATE_TAUSCH_H_
