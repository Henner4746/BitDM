#ifndef RUNNER_UPDATE_KANAL_H_
#define RUNNER_UPDATE_KANAL_H_

#include <flutter_linux/flutter_linux.h>

// Kanal "bitdm/update" unter Linux. Die Gegenstelle ist LinuxEinrichter in
// lib/core/update/update_linux.dart, die Arbeit steckt in update_tausch.cc.
//   ordner     der Programmordner, wenn BitDM ihn tauschen kann, sonst null
//   gestartet  nach einem Tausch: diese Fassung laeuft
//   raeume     Reste eines abgebrochenen Tauschs weg
FlMethodChannel* update_kanal_neu(FlBinaryMessenger* messenger);

#endif  // RUNNER_UPDATE_KANAL_H_
