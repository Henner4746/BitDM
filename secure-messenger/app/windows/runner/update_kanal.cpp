#include "update_kanal.h"

#include <flutter/standard_method_codec.h>

#include <thread>
#include <utility>

#include "update_setup.h"

using flutter::EncodableMap;
using flutter::EncodableValue;

namespace {

std::wstring Breit(const std::string& s) {
  const int n = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, s.data(),
                                    static_cast<int>(s.size()), nullptr, 0);
  if (n <= 0) return std::wstring();
  std::wstring w(static_cast<size_t>(n), L'\0');
  MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, s.data(),
                      static_cast<int>(s.size()), w.data(), n);
  return w;
}

const EncodableValue* Feld(const EncodableValue* angaben, const char* name) {
  if (angaben == nullptr) return nullptr;
  const auto* karte = std::get_if<EncodableMap>(angaben);
  if (karte == nullptr) return nullptr;
  const auto it = karte->find(EncodableValue(name));
  return it == karte->end() ? nullptr : &it->second;
}

std::string Text(const EncodableValue* angaben, const char* name) {
  const EncodableValue* w = Feld(angaben, name);
  const auto* s = w == nullptr ? nullptr : std::get_if<std::string>(w);
  return s == nullptr ? std::string() : *s;
}

}  // namespace

UpdateKanal::UpdateKanal(flutter::BinaryMessenger* messenger,
                         std::function<HWND()> fenster)
    : fenster_(std::move(fenster)) {
  kanal_ = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      messenger, "bitdm/update", &flutter::StandardMethodCodec::GetInstance());
  kanal_->SetMethodCallHandler(
      [this](const flutter::MethodCall<EncodableValue>& aufruf,
             std::unique_ptr<flutter::MethodResult<EncodableValue>> ergebnis) {
        if (aufruf.method_name() == "mitSetup") {
          ergebnis->Success(EncodableValue(MitSetupInstalliert()));
          return;
        }
        if (aufruf.method_name() != "starteSetup") {
          ergebnis->NotImplemented();
          return;
        }
        const std::wstring pfad = Breit(Text(aufruf.arguments(), "pfad"));
        const std::string sha256 = Text(aufruf.arguments(), "sha256");
        const EncodableValue* g = Feld(aufruf.arguments(), "groesse");
        if (wartend_ != nullptr || pfad.empty() || sha256.size() != 64 ||
            g == nullptr) {
          ergebnis->Success(EncodableValue("aufruf"));
          return;
        }
        wartend_ = std::move(ergebnis);
        lauf_ = std::make_shared<Lauf>();
        // AUF EINEM EIGENEN FADEN: 15 MB pruefen und zwei Sekunden zusehen, ob
        // das Setup laeuft. Das Fenster stuende sonst solange.
        const HWND hwnd = fenster_();
        const int64_t groesse = g->LongValue();
        std::thread([hwnd, pfad, groesse, sha256, lauf = lauf_]() {
          const std::string antwort = StarteSetup(pfad, groesse, sha256);
          {
            const std::lock_guard<std::mutex> halt(lauf->sperre);
            lauf->antwort = antwort;
          }
          PostMessageW(hwnd, kFertig, 0, 0);
        }).detach();
      });
}

void UpdateKanal::Fertig() {
  if (wartend_ == nullptr || lauf_ == nullptr) return;
  std::string antwort;
  {
    const std::lock_guard<std::mutex> halt(lauf_->sperre);
    antwort = lauf_->antwort;
  }
  if (antwort.empty()) return;
  lauf_ = nullptr;
  std::exchange(wartend_, nullptr)->Success(EncodableValue(antwort));
}
