#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/encodable_value.h>

#include <memory>

#include "datei_kanal.h"
#include "einladung_kanal.h"
#include "geheime_ablage.h"
#include "update_kanal.h"
#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Kanal "bitdm/fenster" — auf Windows die Screenshot-Sperre und "nach vorn
  // holen". Die Gegenstelle ist lib/core/fenster.dart.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> fenster_kanal_;

  // Kanal "bitdm/dateien" — Dateiauswahl und Oeffnen, siehe datei_kanal.cpp.
  std::unique_ptr<DateiKanal> datei_kanal_;

  // Kanal "bitdm/ablage" — die zwoelf Woerter ohne Verlauf und Cloud in die
  // Zwischenablage, siehe geheime_ablage.cpp.
  std::unique_ptr<GeheimeAblage> geheime_ablage_;

  // Kanal "bitdm/einladung" — Links, die ein zweiter Start mitbringt, siehe
  // einladung_kanal.cpp.
  std::unique_ptr<EinladungKanal> einladung_kanal_;

  // Kanal "bitdm/update" — das Setup einer neuen Fassung starten, siehe
  // update_kanal.cpp.
  std::unique_ptr<UpdateKanal> update_kanal_;

  // Womit das Fenster zum ersten Mal gezeigt wird (fenster_platz.h).
  int zeige_mit_ = SW_SHOWNORMAL;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
