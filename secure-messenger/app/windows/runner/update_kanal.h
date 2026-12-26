#ifndef RUNNER_UPDATE_KANAL_H_
#define RUNNER_UPDATE_KANAL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <windows.h>

#include <functional>
#include <memory>
#include <mutex>
#include <string>

// Kanal "bitdm/update" auf Windows. Die Gegenstelle ist WindowsEinrichter in
// lib/core/update/update_einrichter.dart, die Arbeit steckt in
// update_setup.cpp.
//   mitSetup     ob BitDM hier sein Setup selbst starten kann
//   starteSetup  {pfad, groesse, sha256} -> "laeuft" oder warum nicht
class UpdateKanal {
 public:
  // Damit meldet der Faden, der prueft und startet, dem Fenster das Ergebnis.
  static constexpr UINT kFertig = WM_APP + 0x42;

  UpdateKanal(flutter::BinaryMessenger* messenger,
              std::function<HWND()> fenster);

  // Beantwortet den Aufruf. Zu rufen, wenn [kFertig] beim Fenster ankommt:
  // Flutter nimmt Antworten nur auf dessen Faden.
  void Fertig();

 private:
  // Hier hinein legt der Faden sein Ergebnis. NICHT IN DIE NACHRICHT: eine mit
  // dieser Nummer kann jedes Programm schicken, und was darin steht, ist dann
  // kein Zeiger von uns.
  struct Lauf {
    std::mutex sperre;
    std::string antwort;
  };

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> kanal_;
  std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> wartend_;
  std::shared_ptr<Lauf> lauf_;
  std::function<HWND()> fenster_;
};

#endif  // RUNNER_UPDATE_KANAL_H_
