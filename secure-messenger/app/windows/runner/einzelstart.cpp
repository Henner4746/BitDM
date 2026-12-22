#include "einzelstart.h"

namespace {

// Gilt je Windows-Sitzung (ohne "Global\"), also je angemeldetem Benutzer.
// Der Installer kennt denselben Namen (windows/bitdm.iss).
constexpr wchar_t kMutex[] = L"BitDM.Messenger.Instanz";

// Kennung im WM_COPYDATA ("BitD").
constexpr ULONG_PTR kKennung = 0x42697444;

// Wie einladungHoechstLaenge in lib/core/einladung_eingang.dart.
constexpr DWORD kHoechstLaenge = 512;

// So lange wird versucht, das laufende BitDM zu erreichen. Es kann gerade
// erst starten (noch kein Fenster) oder gerade enden (Fenster schon weg, die
// Datenbank noch nicht zu).
constexpr ULONGLONG kGeduldMs = 10000;

bool Uebergib(HWND fenster, const std::string& link) {
  // Nur wer selbst vorn ist, darf bestimmen, wer nach vorn kommt. Dieser
  // Prozess wurde gerade vom Menschen gestartet und darf es weitergeben; ohne
  // das blinkte das alte Fenster nur in der Taskleiste.
  DWORD prozess = 0;
  GetWindowThreadProcessId(fenster, &prozess);
  if (prozess != 0) AllowSetForegroundWindow(prozess);

  COPYDATASTRUCT paket = {};
  paket.dwData = kKennung;
  paket.cbData = static_cast<DWORD>(link.size());
  paket.lpData = link.empty() ? nullptr : const_cast<char*>(link.data());
  DWORD_PTR antwort = 0;
  // Mit Frist: haengt das andere Fenster, soll dieser Start nicht mithaengen.
  const LRESULT ging = SendMessageTimeoutW(
      fenster, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&paket),
      SMTO_ABORTIFHUNG, 3000, &antwort);
  return ging != 0 && antwort == static_cast<DWORD_PTR>(kUebergabeAngenommen);
}

}  // namespace

std::string LinkAusArgumenten(const std::vector<std::string>& argumente) {
  for (const std::string& a : argumente) {
    if (a.size() <= kHoechstLaenge && a.find("://") != std::string::npos) {
      return a;
    }
  }
  return std::string();
}

bool EinzigerStart(const std::string& link) {
  // DER GRIFF BLEIBT OFFEN, bis der Prozess endet: der Mutex ist die
  // Anmeldung. Windows gibt ihn auch nach einem Absturz von selbst frei.
  HANDLE mutex = CreateMutexW(nullptr, FALSE, kMutex);
  // Kein Zugriff heisst: es laeuft eines mit anderen Rechten (als
  // Administrator gestartet). Dessen Fenster naehme von hier nichts an.
  if (mutex == nullptr) return true;

  const ULONGLONG schluss = GetTickCount64() + kGeduldMs;
  for (;;) {
    // Warten statt nur nachsehen: endet das andere gerade, geht es hier
    // sofort weiter.
    const DWORD stand = WaitForSingleObject(mutex, 200);
    // WAIT_ABANDONED: das andere endete, ohne ihn zurueckzugeben. Das ist der
    // Normalfall — niemand gibt ihn zurueck.
    if (stand != WAIT_TIMEOUT) return true;

    HWND fenster = FindWindowW(kHauptfensterKlasse, nullptr);
    if (fenster != nullptr && Uebergib(fenster, link)) {
      CloseHandle(mutex);
      return false;
    }
    if (GetTickCount64() >= schluss) {
      CloseHandle(mutex);
      return true;
    }
  }
}

bool LiesUebergabe(LPARAM lparam, std::string* link) {
  const auto* paket = reinterpret_cast<const COPYDATASTRUCT*>(lparam);
  if (paket == nullptr || paket->dwData != kKennung) return false;
  link->clear();
  // Jedes Programm darf WM_COPYDATA schicken. Mehr als ein Link in
  // vernuenftiger Laenge kommt hier nicht durch, und der fuellt nur ein Feld.
  if (paket->lpData != nullptr && paket->cbData > 0 &&
      paket->cbData <= kHoechstLaenge) {
    link->assign(static_cast<const char*>(paket->lpData), paket->cbData);
  }
  return true;
}

void HoleNachVorn(HWND fenster) {
  if (!IsWindowVisible(fenster)) return;
  if (IsIconic(fenster)) ShowWindow(fenster, SW_RESTORE);
  SetForegroundWindow(fenster);
}
