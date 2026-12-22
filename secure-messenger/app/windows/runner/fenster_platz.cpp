#include "fenster_platz.h"

namespace {

// In Punkten bei 100 %, samt Rahmen und Titelleiste.
constexpr LONG kBreite = 1280;
constexpr LONG kHoehe = 720;
constexpr LONG kMindestBreite = 376;
constexpr LONG kMindestHoehe = 520;

// Passt die Wunschgroesse nicht, bleibt beim ersten Start ringsum etwas frei —
// man soll sehen, dass es ein Fenster ist.
constexpr LONG kAnteilProzent = 92;

constexpr wchar_t kSchluessel[] = L"Software\\BitDM";
constexpr wchar_t kWert[] = L"Fenster";

// So liegt es in der Registrierung. [fassung] steigt, wenn sich das aendert;
// alles andere wird nicht gelesen.
struct Gemerkt {
  LONG fassung;
  LONG links;
  LONG oben;
  LONG breite;
  LONG hoehe;
  LONG gross;
};
constexpr LONG kFassung = 1;

LONG Kleiner(LONG a, LONG b) { return a < b ? a : b; }
LONG Groesser(LONG a, LONG b) { return a > b ? a : b; }
LONG Zwischen(LONG w, LONG von, LONG bis) {
  return Groesser(von, Kleiner(w, bis));
}

LONG Punkte(HWND fenster, LONG wert) {
  const UINT dpi = GetDpiForWindow(fenster);
  return MulDiv(static_cast<int>(wert), dpi == 0 ? 96 : static_cast<int>(dpi),
                96);
}

bool Arbeitsbereich(HMONITOR schirm, RECT* bereich, RECT* ganz) {
  MONITORINFO info = {};
  info.cbSize = sizeof(info);
  if (!GetMonitorInfoW(schirm, &info)) return false;
  *bereich = info.rcWork;
  if (ganz != nullptr) *ganz = info.rcMonitor;
  return bereich->right > bereich->left && bereich->bottom > bereich->top;
}

bool LiesGemerkt(Gemerkt* g) {
  DWORD groesse = sizeof(*g);
  const LSTATUS stand =
      RegGetValueW(HKEY_CURRENT_USER, kSchluessel, kWert, RRF_RT_REG_BINARY,
                   nullptr, g, &groesse);
  if (stand != ERROR_SUCCESS || groesse != sizeof(*g)) return false;
  return g->fassung == kFassung && g->breite > 0 && g->hoehe > 0 &&
         g->breite <= 32767 && g->hoehe <= 32767 && g->links >= -32768 &&
         g->links <= 32767 && g->oben >= -32768 && g->oben <= 32767;
}

void Setze(HWND fenster, LONG x, LONG y, LONG b, LONG h) {
  const UINT art = SWP_NOZORDER | SWP_NOACTIVATE;
  // ZWEIMAL, MIT ABSICHT. Liegt der Ort auf einem Bildschirm mit anderer
  // Skalierung, schickt Windows beim ersten Mal WM_DPICHANGED, und die
  // Vorlage rechnet die Groesse um — das Fenster wuerde mit jedem Start
  // groesser. Beim zweiten Mal ist es schon dort, und es bleibt dabei.
  SetWindowPos(fenster, nullptr, x, y, b, h, art);
  SetWindowPos(fenster, nullptr, x, y, b, h, art);
}

}  // namespace

int StelleFensterEin(HWND fenster) {
  Gemerkt g = {};
  RECT bereich = {};
  if (LiesGemerkt(&g)) {
    const RECT war = {g.links, g.oben, g.links + g.breite, g.oben + g.hoehe};
    // Der naechstgelegene, wenn es den alten Bildschirm nicht mehr gibt.
    if (Arbeitsbereich(MonitorFromRect(&war, MONITOR_DEFAULTTONEAREST),
                       &bereich, nullptr)) {
      const LONG b = Kleiner(g.breite, bereich.right - bereich.left);
      const LONG h = Kleiner(g.hoehe, bereich.bottom - bereich.top);
      Setze(fenster, Zwischen(g.links, bereich.left, bereich.right - b),
            Zwischen(g.oben, bereich.top, bereich.bottom - h), b, h);
      return g.gross != 0 ? SW_SHOWMAXIMIZED : SW_SHOWNORMAL;
    }
  }

  // Der Hauptbildschirm: dort wurde das Fenster angelegt, seine Skalierung
  // stimmt also schon.
  const POINT null_punkt = {0, 0};
  if (Arbeitsbereich(MonitorFromPoint(null_punkt, MONITOR_DEFAULTTOPRIMARY),
                     &bereich, nullptr)) {
    const LONG platz_b = bereich.right - bereich.left;
    const LONG platz_h = bereich.bottom - bereich.top;
    const LONG b =
        Kleiner(Punkte(fenster, kBreite), platz_b * kAnteilProzent / 100);
    const LONG h =
        Kleiner(Punkte(fenster, kHoehe), platz_h * kAnteilProzent / 100);
    Setze(fenster, bereich.left + (platz_b - b) / 2,
          bereich.top + (platz_h - h) / 2, b, h);
  }
  return SW_SHOWNORMAL;
}

void MerkeFenster(HWND fenster) {
  // Nie gezeigt, nie bewegt: dann gibt es nichts zu merken.
  if (!IsWindowVisible(fenster)) return;
  WINDOWPLACEMENT platz = {};
  platz.length = sizeof(platz);
  if (!GetWindowPlacement(fenster, &platz)) return;

  RECT r = platz.rcNormalPosition;
  // rcNormalPosition zaehlt ab der Ecke des ARBEITSBEREICHS, nicht des
  // Bildschirms. Mit einer Taskleiste oben oder links waere das ein Versatz
  // bei jedem Start.
  RECT bereich = {}, ganz = {};
  if (Arbeitsbereich(MonitorFromWindow(fenster, MONITOR_DEFAULTTONEAREST),
                     &bereich, &ganz)) {
    OffsetRect(&r, bereich.left - ganz.left, bereich.top - ganz.top);
  }

  const bool gross =
      platz.showCmd == SW_SHOWMAXIMIZED ||
      (platz.showCmd == SW_SHOWMINIMIZED &&
       (platz.flags & WPF_RESTORETOMAXIMIZED) != 0);
  const Gemerkt g = {kFassung,          r.left, r.top, r.right - r.left,
                     r.bottom - r.top, gross ? 1 : 0};
  if (g.breite <= 0 || g.hoehe <= 0) return;
  // Geht das Schreiben schief, kommt das Fenster eben wie beim ersten Mal.
  RegSetKeyValueW(HKEY_CURRENT_USER, kSchluessel, kWert, REG_BINARY, &g,
                  sizeof(g));
}

void SetzeMindestgroesse(HWND fenster, MINMAXINFO* grenzen) {
  LONG b = Punkte(fenster, kMindestBreite);
  LONG h = Punkte(fenster, kMindestHoehe);
  RECT bereich = {};
  if (Arbeitsbereich(MonitorFromWindow(fenster, MONITOR_DEFAULTTONEAREST),
                     &bereich, nullptr)) {
    b = Kleiner(b, bereich.right - bereich.left);
    h = Kleiner(h, bereich.bottom - bereich.top);
  }
  grenzen->ptMinTrackSize.x = b;
  grenzen->ptMinTrackSize.y = h;
}
