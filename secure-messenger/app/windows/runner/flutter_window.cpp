#include "flutter_window.h"

#include <dwmapi.h>

#include <optional>

#include <flutter/standard_method_codec.h>

#include "einzelstart.h"
#include "fenster_platz.h"
#include "flutter/generated_plugin_registrant.h"

// Aeltere Windows-SDKs kennen den Wert noch nicht (winuser.h, ab 10.0.19041).
#ifndef WDA_EXCLUDEFROMCAPTURE
#define WDA_EXCLUDEFROMCAPTURE 0x00000011
#endif

// Aeltere Windows-SDKs kennen die beiden noch nicht (dwmapi.h, ab 10.0.22000).
#ifndef DWMWA_CAPTION_COLOR
#define DWMWA_CAPTION_COLOR 35
#endif
#ifndef DWMWA_TEXT_COLOR
#define DWMWA_TEXT_COLOR 36
#endif

namespace {

// Faerbt die Titelleiste wie den Inhalt darunter (Thema "Glas"), oder gibt ihr
// die Farbe von Windows zurueck. Die drei Knoepfe bleiben die von Windows. Vor
// Windows 11 kennt das System die Angabe nicht, dann bleibt sie, wie sie ist.
void SetzeTitelfarbe(HWND fenster, const flutter::EncodableMap& angaben) {
  constexpr COLORREF kVonWindows = 0xFFFFFFFF;  // DWMWA_COLOR_DEFAULT
  COLORREF leiste = kVonWindows, schrift = kVonWindows;
  const auto farbe = angaben.find(flutter::EncodableValue("farbe"));
  if (farbe != angaben.end() && !farbe->second.IsNull()) {
    const int64_t argb = farbe->second.LongValue();
    leiste = RGB((argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF);
    bool dunkel = false;
    const auto art = angaben.find(flutter::EncodableValue("dunkel"));
    if (art != angaben.end()) {
      if (const auto* wert = std::get_if<bool>(&art->second)) dunkel = *wert;
    }
    schrift = dunkel ? RGB(0xF5, 0xF5, 0xF7) : RGB(0x1D, 0x1D, 0x1F);
  }
  DwmSetWindowAttribute(fenster, DWMWA_CAPTION_COLOR, &leiste, sizeof(leiste));
  DwmSetWindowAttribute(fenster, DWMWA_TEXT_COLOR, &schrift, sizeof(schrift));
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  // Vor allem, was die Groesse liest.
  zeige_mit_ = StelleFensterEin(GetHandle());

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // SCREENSHOT-SPERRE AUCH AUF WINDOWS (seit 25.09.2026). Bis dahin gab es
  // den Kanal nur auf Android, und die App zeigte "Screenshot-Schutz aktiv",
  // ohne dass hier etwas geschuetzt war — auch Einmal-Bilder nicht.
  // WDA_EXCLUDEFROMCAPTURE (ab Windows 10 2004) nimmt das Fenster aus
  // Screenshots, Aufnahmen und Bildschirmfreigabe heraus; aeltere Fassungen
  // koennen nur WDA_MONITOR (schwarzes Rechteck). Klappt beides nicht, sagt
  // die Antwort false, und die Oberflaeche verspricht nichts.
  fenster_kanal_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "bitdm/fenster",
      &flutter::StandardMethodCodec::GetInstance());
  fenster_kanal_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& aufruf,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> ergebnis) {
        if (aufruf.method_name() == "nachVorn") {
          // Nach dem Klick auf eine Meldung (lib/core/fenster.dart).
          HoleNachVorn(GetHandle());
          ergebnis->Success(flutter::EncodableValue(true));
          return;
        }
        if (aufruf.method_name() == "titelfarbe") {
          if (const auto* karte = std::get_if<flutter::EncodableMap>(aufruf.arguments())) {
            SetzeTitelfarbe(GetHandle(), *karte);
          }
          ergebnis->Success();
          return;
        }
        if (aufruf.method_name() != "setzeScreenshotSperre") {
          ergebnis->NotImplemented();
          return;
        }
        bool an = false;
        if (const auto* karte = std::get_if<flutter::EncodableMap>(aufruf.arguments())) {
          auto it = karte->find(flutter::EncodableValue("an"));
          if (it != karte->end()) {
            if (const auto* wert = std::get_if<bool>(&it->second)) an = *wert;
          }
        }
        HWND fenster = GetHandle();
        BOOL ok;
        if (an) {
          ok = SetWindowDisplayAffinity(fenster, WDA_EXCLUDEFROMCAPTURE);
          if (!ok) ok = SetWindowDisplayAffinity(fenster, WDA_MONITOR);
        } else {
          ok = SetWindowDisplayAffinity(fenster, WDA_NONE);
        }
        // Beim Ausschalten meldet "true" das Gelingen, nicht einen Schutz.
        ergebnis->Success(flutter::EncodableValue(an ? (ok != FALSE) : false));
      });

  datei_kanal_ = std::make_unique<DateiKanal>(
      flutter_controller_->engine()->messenger(), [this]() { return GetHandle(); });

  geheime_ablage_ = std::make_unique<GeheimeAblage>(
      flutter_controller_->engine()->messenger(), [this]() { return GetHandle(); });

  einladung_kanal_ = std::make_unique<EinladungKanal>(
      flutter_controller_->engine()->messenger());

  update_kanal_ = std::make_unique<UpdateKanal>(
      flutter_controller_->engine()->messenger(), [this]() { return GetHandle(); });

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show(zeige_mit_);
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // VOR DEN PLUGINS. window_manager beantwortet WM_GETMINMAXINFO selbst, und
  // die Engine WM_CLOSE; weiter unten kaemen beide nie an. Beide gehen danach
  // trotzdem ihren Weg — nur das WM_COPYDATA von BitDM ist hier zu Ende.
  switch (message) {
    case WM_COPYDATA: {
      std::string link;
      // Noch nicht so weit, oder schon am Abbauen: keine Zusage, dann versucht
      // es der andere Prozess gleich noch einmal.
      if (!flutter_controller_ || !einladung_kanal_ ||
          !LiesUebergabe(lparam, &link)) {
        break;
      }
      einladung_kanal_->Nimm(link);
      HoleNachVorn(hwnd);
      return kUebergabeAngenommen;
    }
    case UpdateKanal::kFertig:
      if (flutter_controller_ && update_kanal_) update_kanal_->Fertig();
      return 0;
    case WM_GETMINMAXINFO:
      SetzeMindestgroesse(hwnd, reinterpret_cast<MINMAXINFO*>(lparam));
      break;
    case WM_EXITSIZEMOVE:
    case WM_CLOSE:
    case WM_ENDSESSION:
      MerkeFenster(hwnd);
      break;
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
