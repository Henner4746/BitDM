#include "update_setup.h"

#include <bcrypt.h>

#include <vector>

namespace {

// Hier traegt Inno Setup die Installation ein. Dieselbe Kennung wie AppId in
// windows/bitdm.iss.
constexpr wchar_t kEintrag[] =
    L"Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\"
    L"{7E2A9C41-5B3D-4F18-9A6C-BD1E0F3A8C52}_is1";

// Endet das Setup schneller, war es keines, oder etwas hat es gesperrt.
constexpr DWORD kProbezeitMs = 2000;

std::wstring Programm() {
  std::vector<wchar_t> p(32768);
  const DWORD n =
      GetModuleFileNameW(nullptr, p.data(), static_cast<DWORD>(p.size()));
  return n == 0 || n >= p.size() ? std::wstring() : std::wstring(p.data(), n);
}

std::wstring Ordner(const std::wstring& pfad) {
  const size_t s = pfad.find_last_of(L"\\/");
  return s == std::wstring::npos ? std::wstring() : pfad.substr(0, s);
}

// Ob beide Wege zum selben Ordner fuehren. Verglichen wird der Ordner und nicht
// die Schreibweise: gross und klein, kurze Namen, ein Strich am Ende.
bool DerselbeOrdner(const std::wstring& a, const std::wstring& b) {
  BY_HANDLE_FILE_INFORMATION info[2] = {};
  const std::wstring* wege[2] = {&a, &b};
  for (int i = 0; i < 2; i++) {
    const HANDLE h = CreateFileW(
        wege[i]->c_str(), 0,
        FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr,
        OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, nullptr);
    if (h == INVALID_HANDLE_VALUE) return false;
    const BOOL ging = GetFileInformationByHandle(h, &info[i]);
    CloseHandle(h);
    if (!ging) return false;
  }
  return info[0].dwVolumeSerialNumber == info[1].dwVolumeSerialNumber &&
         info[0].nFileIndexHigh == info[1].nFileIndexHigh &&
         info[0].nFileIndexLow == info[1].nFileIndexLow;
}

bool IstDa(const std::wstring& pfad) {
  return GetFileAttributesW(pfad.c_str()) != INVALID_FILE_ATTRIBUTES;
}

// Alles, was unter Windows zu BitDM gehoert und in data liegt
// (windows/CMakeLists.txt; test/update/update_einrichter_test.dart vergleicht).
// Dazu kommen oben das Programm selbst, data, die *.dll und was Inno Setup
// dazulegt. DIESELBE LISTE STEHT IN windows/bitdm.iss.
constexpr const wchar_t* kInData[] = {L"app.so", L"icudtl.dat",
                                      L"flutter_assets"};

// Ob [gehoert_dazu] zu jedem Eintrag in [ordner] ja sagt.
template <typename F>
bool JederEintrag(const std::wstring& ordner, F gehoert_dazu) {
  WIN32_FIND_DATAW f = {};
  const HANDLE suche = FindFirstFileW((ordner + L"\\*").c_str(), &f);
  if (suche == INVALID_HANDLE_VALUE) return false;
  bool gut = true;
  do {
    const std::wstring n = f.cFileName;
    if (n != L"." && n != L"..") gut = gehoert_dazu(n);
  } while (gut && FindNextFileW(suche, &f));
  if (gut && GetLastError() != ERROR_NO_MORE_FILES) gut = false;
  FindClose(suche);
  return gut;
}

// Ob im Programmordner [hier] NUR LIEGT, WAS BitDM MITBRINGT. Das Setup legt
// ihn beiseite und wirft ihn danach weg: eine Sicherung, die jemand dort
// hingelegt hat, ginge mit, und erst recht die Fotos, neben die jemand BitDM
// eingerichtet hat.
bool NurMitgebrachtes(const std::wstring& hier, const std::wstring& programm) {
  const auto gleich = [](const std::wstring& a, const std::wstring& b) {
    return _wcsicmp(a.c_str(), b.c_str()) == 0;
  };
  return JederEintrag(hier,
                      [&](const std::wstring& n) {
                        return gleich(n, L"data") || gleich(n, programm) ||
                               (n.size() > 4 &&
                                gleich(n.substr(n.size() - 4), L".dll")) ||
                               _wcsnicmp(n.c_str(), L"unins0", 6) == 0;
                      }) &&
         JederEintrag(hier + L"\\data", [&](const std::wstring& n) {
           for (const wchar_t* d : kInData) {
             if (gleich(n, d)) return true;
           }
           return false;
         });
}

// SHA-256 ueber den ganzen Inhalt von [datei], als kleine Hexzeichen.
std::string Pruefwert(HANDLE datei) {
  BCRYPT_ALG_HANDLE art = nullptr;
  BCRYPT_HASH_HANDLE summe = nullptr;
  std::string aus;
  if (BCryptOpenAlgorithmProvider(&art, BCRYPT_SHA256_ALGORITHM, nullptr, 0) !=
      0) {
    return aus;
  }
  if (BCryptCreateHash(art, &summe, nullptr, 0, nullptr, 0, 0) == 0) {
    std::vector<UCHAR> stueck(1 << 18);
    bool gut = false;
    for (;;) {
      DWORD n = 0;
      if (!ReadFile(datei, stueck.data(), static_cast<DWORD>(stueck.size()),
                    &n, nullptr)) {
        break;
      }
      if (n == 0) {
        gut = true;
        break;
      }
      if (BCryptHashData(summe, stueck.data(), n, 0) != 0) break;
    }
    UCHAR wert[32];
    if (gut && BCryptFinishHash(summe, wert, sizeof(wert), 0) == 0) {
      constexpr char kHex[] = "0123456789abcdef";
      for (const UCHAR b : wert) {
        aus += kHex[b >> 4];
        aus += kHex[b & 15];
      }
    }
    BCryptDestroyHash(summe);
  }
  BCryptCloseAlgorithmProvider(art, 0);
  return aus;
}

std::string Grund(const char* was, DWORD zahl) {
  return std::string(was) + " " + std::to_string(zahl);
}

}  // namespace

bool MitSetupInstalliert() {
  const std::wstring programm = Programm(), hier = Ordner(programm);
  if (hier.empty()) return false;
  // NUR HKCU: eine Installation fuer alle Benutzer steht in HKLM und braucht
  // Adminrechte.
  std::vector<wchar_t> ort(32768);
  DWORD groesse = static_cast<DWORD>(ort.size() * sizeof(wchar_t));
  if (RegGetValueW(HKEY_CURRENT_USER, kEintrag, L"InstallLocation",
                   RRF_RT_REG_SZ, nullptr, ort.data(),
                   &groesse) != ERROR_SUCCESS ||
      ort[0] == L'\0') {
    return false;
  }
  return DerselbeOrdner(hier, ort.data()) &&
         IstDa(hier + L"\\unins000.exe") &&
         NurMitgebrachtes(hier, programm.substr(hier.size() + 1));
}

std::string StarteSetup(const std::wstring& pfad, int64_t groesse,
                        const std::string& sha256) {
  const std::wstring programm = Programm();
  const std::wstring hier = Ordner(programm), daneben = Ordner(pfad);
  if (hier.empty() || daneben.empty() || !MitSetupInstalliert()) return "ort";

  // FESTHALTEN, DANN PRUEFEN, DANN STARTEN, alles mit demselben Griff. Ohne
  // FILE_SHARE_WRITE und FILE_SHARE_DELETE kann ab hier niemand die Datei
  // aendern, umbenennen oder loeschen. Der Griff wird vererbt: so bleibt sie
  // gesperrt, solange das Setup lebt, auch wenn BitDM schon weg ist.
  SECURITY_ATTRIBUTES vererbt = {sizeof(vererbt), nullptr, TRUE};
  const HANDLE datei =
      CreateFileW(pfad.c_str(), GENERIC_READ, FILE_SHARE_READ, &vererbt,
                  OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (datei == INVALID_HANDLE_VALUE) return Grund("lesen", GetLastError());
  LARGE_INTEGER da = {};
  if (!GetFileSizeEx(datei, &da) || da.QuadPart != groesse ||
      Pruefwert(datei) != sha256) {
    CloseHandle(datei);
    return "falscheDatei";
  }

  // Was die Schalter heissen, steht in windows/bitdm.iss bei [Code]. Mit
  // Balken (/SILENT statt /VERYSILENT): sonst sieht man nur ein Programm
  // verschwinden. /NOCLOSEAPPLICATIONS: das Setup soll nie von sich aus ein
  // BitDM beenden.
  std::wstring befehl =
      L"\"" + pfad +
      L"\" /SILENT /SUPPRESSMSGBOXES /NORESTART /NOCANCEL"
      L" /NOCLOSEAPPLICATIONS /CURRENTUSER /DIR=\"" +
      hier + L"\" /LOG=\"" + daneben + L"\\setup.log\" /BITDMUPDATE=\"" +
      programm + L"\"";

  // NUR DIESER EINE GRIFF geht mit, nicht jede offene Leitung von BitDM.
  SIZE_T platz = 0;
  InitializeProcThreadAttributeList(nullptr, 1, 0, &platz);
  std::vector<BYTE> liste(platz);
  STARTUPINFOEXW start = {};
  start.StartupInfo.cb = sizeof(start);
  start.lpAttributeList =
      reinterpret_cast<LPPROC_THREAD_ATTRIBUTE_LIST>(liste.data());
  HANDLE griffe[] = {datei};
  if (!InitializeProcThreadAttributeList(start.lpAttributeList, 1, 0,
                                         &platz)) {
    CloseHandle(datei);
    return Grund("liste", GetLastError());
  }
  PROCESS_INFORMATION prozess = {};
  // Arbeitsordner ist der des Pakets. NICHT DER PROGRAMMORDNER: den will das
  // Setup umbenennen, und solange jemand darin steht, geht das nicht.
  const BOOL ging =
      UpdateProcThreadAttribute(start.lpAttributeList, 0,
                                PROC_THREAD_ATTRIBUTE_HANDLE_LIST, griffe,
                                sizeof(griffe), nullptr, nullptr) &&
      CreateProcessW(pfad.c_str(), befehl.data(), nullptr, nullptr, TRUE,
                     EXTENDED_STARTUPINFO_PRESENT, nullptr, daneben.c_str(),
                     &start.StartupInfo, &prozess);
  const DWORD fehler = GetLastError();
  DeleteProcThreadAttributeList(start.lpAttributeList);
  if (!ging) {
    CloseHandle(datei);
    return Grund("starten", fehler);
  }
  CloseHandle(prozess.hThread);
  const bool vorbei =
      WaitForSingleObject(prozess.hProcess, kProbezeitMs) != WAIT_TIMEOUT;
  CloseHandle(prozess.hProcess);
  if (vorbei) {
    CloseHandle(datei);
    return "gleich zu Ende";
  }
  // [datei] bleibt offen, bis dieser Prozess endet.
  return "laeuft";
}

int Startprobe() {
  const std::wstring hier = Ordner(Programm());
  // Kein Fenster von Windows, wenn eine Bibliothek fehlt.
  SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOOPENFILEERRORBOX);
  for (const wchar_t* datei :
       {L"\\data\\app.so", L"\\data\\icudtl.dat", L"\\data\\flutter_assets"}) {
    if (!IstDa(hier + datei)) return 2;
  }
  WIN32_FIND_DATAW f = {};
  const HANDLE suche = FindFirstFileW((hier + L"\\*.dll").c_str(), &f);
  if (suche == INVALID_HANDLE_VALUE) return 3;
  int antwort = 0;
  do {
    // Ihr fehlt fast ueberall jvm.dll, und BitDM braucht sie nicht.
    if (_wcsicmp(f.cFileName, L"dartjni.dll") == 0) continue;
    if (LoadLibraryExW((hier + L"\\" + f.cFileName).c_str(), nullptr,
                       LOAD_WITH_ALTERED_SEARCH_PATH) == nullptr) {
      antwort = 4;
    }
  } while (antwort == 0 && FindNextFileW(suche, &f));
  FindClose(suche);
  return antwort;
}
