#include "einladung_kanal.h"

#include <flutter/standard_method_codec.h>

#include <utility>

using flutter::EncodableValue;

EinladungKanal::EinladungKanal(flutter::BinaryMessenger* messenger) {
  kanal_ = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      messenger, "bitdm/einladung",
      &flutter::StandardMethodCodec::GetInstance());
  kanal_->SetMethodCallHandler(
      [this](const flutter::MethodCall<EncodableValue>& aufruf,
             std::unique_ptr<flutter::MethodResult<EncodableValue>> ergebnis) {
        if (aufruf.method_name() != "holeLink") {
          ergebnis->NotImplemented();
          return;
        }
        // Wer ihn abholt, nimmt ihn mit — so kommt keiner zweimal an.
        std::string link;
        std::swap(link, wartend_);
        ergebnis->Success(link.empty() ? EncodableValue()
                                       : EncodableValue(link));
      });
}

void EinladungKanal::Nimm(const std::string& link) {
  if (link.empty()) return;
  wartend_ = link;
  kanal_->InvokeMethod("neu", nullptr);
}
