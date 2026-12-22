#ifndef RUNNER_EINLADUNG_KANAL_H_
#define RUNNER_EINLADUNG_KANAL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>
#include <string>

// Kanal "bitdm/einladung" auf Windows — dasselbe wie EinladungsKanal.kt unter
// Android und einladung_kanal.cc unter Linux. Die Gegenstelle ist
// EinladungsKanal in lib/core/einladung_eingang.dart.
//
// Er bringt nur Links, die ein ZWEITER Start mitbringt, waehrend BitDM schon
// laeuft (einzelstart.cpp). Den Link vom ersten Start liest main() selbst aus
// den Startargumenten.
class EinladungKanal {
 public:
  explicit EinladungKanal(flutter::BinaryMessenger* messenger);

  // Hebt [link] auf und stoesst Dart an, ihn mit "holeLink" abzuholen. Hoert
  // dort noch niemand zu, wartet er: Dart fragt beim Aufbau einmal nach.
  void Nimm(const std::string& link);

 private:
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> kanal_;
  std::string wartend_;
};

#endif  // RUNNER_EINLADUNG_KANAL_H_
