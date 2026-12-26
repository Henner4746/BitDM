#include "update_tausch.h"

#include <dirent.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <ftw.h>
#include <grp.h>
#include <limits.h>
#include <poll.h>
#include <pwd.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#include <vector>

// DER ABLAUF VON `<neu>/bitdm --tausche <programmordner>`:
//
//   1. Nachsehen, ob die neue Fassung hier laeuft und tauschen darf. Dann
//      "bereit 1" sagen. Kommt das nie, ist noch nichts passiert.
//   2. Warten, bis die alte weg ist: ihre Leitung geht zu. Kam vorher kein
//      "los", ist sie abgestuerzt, und getauscht wird nichts.
//   3. Beide Ordner wechseln IN EINEM SCHRITT die Namen (RENAME_EXCHANGE).
//      Einen Augenblick ohne BitDM gibt es nicht, auch nicht bei Stromausfall.
//   4. Die neue starten und auf ihr Zeichen warten. Es kommt, bevor sie die
//      Datenbank oeffnet (lib/main.dart).
//   5. Kommt es, wird die alte geloescht. Endet sie ohne, geht es zurueck.
//
// DAS ERSTE WORT UND "los" SIND DIE ABSPRACHE MIT ALTEN FASSUNGEN. 3.0.0 kennt
// genau diese; wer sie aendert, dessen Update kommt dort nie an.

namespace {

// Alles, was in einem ausgepackten BitDM liegt, oben und in data
// (linux/CMakeLists.txt; test/update/update_linux_test.dart vergleicht). In lib
// liegen nur Bibliotheken. LIEGT ETWAS ANDERES DABEI, WIRD NICHT GETAUSCHT: bei
// manchen steckt dort bitdm.db mit allen Nachrichten (docs/LINUX.md) oder eine
// Sicherung, und der alte Ordner wird danach geloescht.
//
// FAELLT IN EINER FASSUNG EIN NAME WEG, BLEIBT ER HIER STEHEN: geprueft wird
// auch der Ordner der alten.
constexpr const char* kMitgebracht[] = {
    "bitdm",      "lib",           "data",
    "README.txt", "menu-entry.sh", "com.bitdm.bitdm.desktop"};
constexpr const char* kInData[] = {"flutter_assets", "icudtl.dat", "bitdm.png"};

// So heissen die Ordner, die lib/core/update/update_linux.dart daneben anlegt;
// dahinter sechs zufaellige Zeichen.
constexpr char kTauschordner[] = ".bitdm-tausch-";

// Was erst spaeter geladen wird: BitDM selbst, Datenbank und Verschluesselung.
// Alles andere laedt schon mit diesem Programm. NICHT libdartjni.so: der fehlt
// fast ueberall libjvm.so, und BitDM braucht sie nicht.
constexpr const char* kBibliotheken[] = {"libapp.so", "libsqlite3.so",
                                         "liblibsignal_frb.so"};

// Hier steht im neuen BitDM, welche Leitung auf sein Zeichen wartet.
constexpr char kUmgebung[] = "BITDM_STARTZEICHEN";

// So lange darf die neue Fassung bis zu ihrem Zeichen brauchen. Der Test
// uebersetzt mit weniger.
#ifndef BITDM_UPDATE_GEDULD
#define BITDM_UPDATE_GEDULD 60
#endif
constexpr int kGeduldSekunden = BITDM_UPDATE_GEDULD;

// So alt muss ein liegengebliebener Ordner sein: ein anderes BitDM desselben
// Kontos packt dort vielleicht gerade aus.
#ifndef BITDM_UPDATE_RESTE
#define BITDM_UPDATE_RESTE 600
#endif
constexpr int kResteSekunden = BITDM_UPDATE_RESTE;

// Endwerte von `--tausche`. Sie liest niemand ausser den Tests.
enum {
  kGut = 0,
  kFalscherOrt = 3,
  kOrdnerTaugtNicht = 4,
  kLaedtNicht = 5,
  kTauschGehtNicht = 6,
  kNichtGetauscht = 7,
  kZurueckgetauscht = 8,
  kNichtZurueck = 9,
  kAnderesKonto = 10,
};

int startzeichen = -1;

std::string elter(const std::string& pfad) {
  const size_t s = pfad.rfind('/');
  return s == std::string::npos ? "" : s == 0 ? "/" : pfad.substr(0, s);
}

std::string name(const std::string& pfad) {
  const size_t s = pfad.rfind('/');
  return s == std::string::npos ? pfad : pfad.substr(s + 1);
}

bool ist_tauschordner(const std::string& pfad) {
  const std::string n = name(pfad);
  const size_t davor = sizeof(kTauschordner) - 1;
  return n.compare(0, davor, kTauschordner) == 0 && n.size() == davor + 6;
}

// Die eigene Gruppe, in der sonst niemand ist. Ubuntu und andere geben jedem
// Konto eine und lassen sie ueberall schreiben (umask 002); das ist kein
// Fremder.
bool gruppe_nur_ich(gid_t gruppe) {
  const passwd* ich = getpwuid(geteuid());
  if (ich == nullptr || ich->pw_gid != gruppe) return false;
  const std::string mein_name = ich->pw_name;
  const group* g = getgrgid(gruppe);
  if (g == nullptr || mein_name != g->gr_name) return false;
  for (char** m = g->gr_mem; m != nullptr && *m != nullptr; m++) {
    if (mein_name != *m) return false;
  }
  return true;
}

bool nur_ich_schreibe(const struct stat& s) {
  return s.st_uid == geteuid() && (s.st_mode & S_IWOTH) == 0 &&
         ((s.st_mode & S_IWGRP) == 0 || gruppe_nur_ich(s.st_gid));
}

// Ruft [pruefe] fuer jeden Eintrag in [ordner] auf. False, wenn einer nein
// sagt oder sich der Ordner nicht lesen laesst.
template <typename F>
bool jeder_eintrag(const std::string& ordner, F pruefe) {
  DIR* d = opendir(ordner.c_str());
  if (d == nullptr) return false;
  bool gut = true;
  errno = 0;
  while (const dirent* e = readdir(d)) {
    const std::string n = e->d_name;
    if (n == "." || n == "..") continue;
    if (!pruefe(n)) {
      gut = false;
      break;
    }
    errno = 0;
  }
  if (errno != 0) gut = false;
  closedir(d);
  return gut;
}

template <size_t N>
bool steht_in(const char* const (&liste)[N], const std::string& n) {
  for (const char* m : liste) {
    if (n == m) return true;
  }
  return false;
}

bool ist_bibliothek(const std::string& n) {
  return n.find(".so.") != std::string::npos ||
         (n.size() > 3 && n.compare(n.size() - 3, 3, ".so") == 0);
}

// Ob in [ordner] nur liegt, was BitDM mitbringt. Tiefer als data und lib sieht
// das nicht nach: in flutter_assets heissen die Dateien je Fassung anders.
bool nur_mitgebrachtes(const std::string& ordner) {
  const std::string data = ordner + "/data", lib = ordner + "/lib";
  // Fehlen darf beides: vielleicht kam ein Loeschen nur halb durch.
  const auto fehlt = [](const std::string& o) {
    return access(o.c_str(), F_OK) != 0 && errno == ENOENT;
  };
  return jeder_eintrag(ordner,
                       [](const std::string& n) {
                         return steht_in(kMitgebracht, n);
                       }) &&
         (fehlt(data) || jeder_eintrag(data,
                                       [](const std::string& n) {
                                         return steht_in(kInData, n);
                                       })) &&
         (fehlt(lib) || jeder_eintrag(lib, ist_bibliothek));
}

int loesche_eines(const char* pfad, const struct stat*, int, struct FTW*) {
  remove(pfad);
  return 0;
}

// Loescht einen Tauschordner samt Inhalt. NUR EINEN SOLCHEN, und nur, wenn
// nichts Fremdes darin liegt. Links wird nicht gefolgt.
void loesche(const std::string& ordner) {
  if (!ist_tauschordner(ordner) || !nur_mitgebrachtes(ordner)) return;
  nftw(ordner.c_str(), loesche_eines, 16, FTW_DEPTH | FTW_PHYS | FTW_MOUNT);
}

// Ob gerade ein anderer Prozess mit dem Programm [pfad] laeuft. Nur die des
// eigenen Kontos: bei fremden sagt Linux nicht, welches Programm es ist
// (update_offen_bei_anderen).
bool laeuft(const std::string& pfad) {
  struct stat gesucht;
  if (stat(pfad.c_str(), &gesucht) != 0) return false;
  const std::string ich = std::to_string(getpid());
  bool da = false;
  jeder_eintrag("/proc", [&](const std::string& n) {
    if (n[0] < '1' || n[0] > '9' || n == ich) return true;
    struct stat s;
    if (stat(("/proc/" + n + "/exe").c_str(), &s) == 0 &&
        s.st_dev == gesucht.st_dev && s.st_ino == gesucht.st_ino) {
      da = true;
      return false;
    }
    return true;
  });
  return da;
}

// Der erste Teil des Aufrufs von Prozess [nr], bei BitDM der Weg zum Programm.
std::string aufruf(const std::string& nr) {
  char text[PATH_MAX] = {0};
  const int d = open(("/proc/" + nr + "/cmdline").c_str(), O_RDONLY | O_CLOEXEC);
  if (d < 0) return "";
  const ssize_t n = read(d, text, sizeof(text) - 1);
  close(d);
  return n > 0 ? text : "";
}

bool bibliotheken_da(const std::string& ordner) {
  for (const char* b : kBibliotheken) {
    if (dlopen((ordner + "/lib/" + b).c_str(), RTLD_NOW | RTLD_LOCAL) ==
        nullptr) {
      fprintf(stderr, "BitDM: %s\n", dlerror());
      return false;
    }
  }
  return true;
}

bool tausche_namen(const std::string& a, const std::string& b) {
  if (renameat2(AT_FDCWD, a.c_str(), AT_FDCWD, b.c_str(), RENAME_EXCHANGE) !=
      0) {
    return false;
  }
  // Damit der Wechsel auch einen Stromausfall gleich danach uebersteht.
  const int o = open(elter(b).c_str(), O_RDONLY | O_DIRECTORY | O_CLOEXEC);
  if (o >= 0) {
    fsync(o);
    close(o);
  }
  return true;
}

// Ob dieses Dateisystem zwei Ordner in einem Schritt tauschen kann. NFS und
// manche andere koennen es nicht. Probiert wird es im neuen Ordner.
bool kann_tauschen(const std::string& ordner) {
  const std::string a = ordner + "/.a", b = ordner + "/.b";
  const bool kann = mkdir(a.c_str(), 0700) == 0 &&
                    mkdir(b.c_str(), 0700) == 0 && tausche_namen(a, b);
  rmdir(a.c_str());
  rmdir(b.c_str());
  return kann;
}

// Startet [programm] und laesst es los. [leitung]: worauf es sein Zeichen gibt,
// oder -1.
pid_t starte(const std::string& programm, const char* argument, int leitung) {
  const pid_t kind = fork();
  if (kind != 0) return kind;
  setsid();
  // NICHT DIE LEITUNGEN VON HIER: die alte Fassung ist weg, und die erste
  // Warnung von GTK liefe in ein gebrochenes Rohr.
  const int leer = open("/dev/null", O_RDWR);
  if (leer >= 0) {
    dup2(leer, 0);
    dup2(leer, 1);
    dup2(leer, 2);
    if (leer > 2) close(leer);
  }
  signal(SIGPIPE, SIG_DFL);
  signal(SIGHUP, SIG_DFL);
  if (leitung >= 0) {
    fcntl(leitung, F_SETFD, 0);
    setenv(kUmgebung, std::to_string(leitung).c_str(), 1);
  } else {
    unsetenv(kUmgebung);
  }
  execl(programm.c_str(), programm.c_str(), argument,
        static_cast<char*>(nullptr));
  _exit(127);
}

enum class Start { da, weg, unklar };

Start starte_und_warte(const std::string& programm) {
  int rohr[2];
  if (pipe2(rohr, O_CLOEXEC) != 0) return Start::weg;
  const pid_t kind = starte(programm, "--nach-update", rohr[1]);
  close(rohr[1]);
  if (kind < 0) {
    close(rohr[0]);
    return Start::weg;
  }
  timespec anfang;
  clock_gettime(CLOCK_MONOTONIC, &anfang);
  Start s = Start::unklar;
  for (;;) {
    timespec jetzt;
    clock_gettime(CLOCK_MONOTONIC, &jetzt);
    const long rest =
        kGeduldSekunden * 1000L - (jetzt.tv_sec - anfang.tv_sec) * 1000L;
    if (rest <= 0) break;
    pollfd p = {rohr[0], POLLIN, 0};
    if (poll(&p, 1, static_cast<int>(rest)) < 0 && errno != EINTR) break;
    if (p.revents == 0) continue;
    char zeichen;
    const ssize_t n = read(rohr[0], &zeichen, 1);
    if (n < 0 && errno == EINTR) continue;
    // Zu, ohne dass etwas kam: das Programm ist zu Ende.
    s = n > 0 ? Start::da : Start::weg;
    break;
  }
  close(rohr[0]);
  return s;
}

int tausche(const std::string& ziel) {
  const std::string neu = update_programmordner();
  struct stat zs, ns;
  // NUR NEBENEINANDER, und nur so benannt, wie es das alte BitDM macht. Von
  // Hand aufgerufen passiert nichts.
  if (!ist_tauschordner(neu) || ist_tauschordner(ziel) ||
      elter(neu) != elter(ziel) || lstat(ziel.c_str(), &zs) != 0 ||
      lstat(neu.c_str(), &ns) != 0 || zs.st_dev != ns.st_dev) {
    return kFalscherOrt;
  }
  if (!update_ordner_taugt(ziel) || !update_ordner_taugt(neu)) {
    return kOrdnerTaugtNicht;
  }
  if (!bibliotheken_da(neu)) return kLaedtNicht;
  if (!kann_tauschen(neu)) return kTauschGehtNicht;
  if (update_offen_bei_anderen(ziel + "/bitdm")) return kAnderesKonto;
  // Ausgepackt wurde nur fuer mich. Wer BitDM bisher starten durfte, darf es
  // weiter.
  if (chmod(neu.c_str(), zs.st_mode & 0777) != 0) return kOrdnerTaugtNicht;

  // Das alte BitDM endet gleich, und mit ihm vielleicht sein Terminal.
  signal(SIGPIPE, SIG_IGN);
  signal(SIGHUP, SIG_IGN);
  if (chdir("/") != 0) return kFalscherOrt;
  printf("bereit 1\n");
  fflush(stdout);

  std::string wort;
  char stueck[64];
  for (;;) {
    const ssize_t n = read(0, stueck, sizeof(stueck));
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) break;
    if (wort.size() < 1000) wort.append(stueck, static_cast<size_t>(n));
  }
  const std::string programm = ziel + "/bitdm";
  // ABGESTUERZT, bevor alles zu war. Oder jemand hat BitDM in diesem Augenblick
  // schon wieder gestartet: dem ziehen wir den Ordner nicht weg.
  if (wort != "los\n" || laeuft(programm)) {
    loesche(neu);
    return kNichtGetauscht;
  }

  // Alles Ausgepackte auf die Platte, BEVOR es am Platz des alten steht.
  const int o = open(neu.c_str(), O_RDONLY | O_DIRECTORY | O_CLOEXEC);
  if (o >= 0) {
    syncfs(o);
    close(o);
  }
  if (!tausche_namen(neu, ziel)) {
    starte(programm, "--update-misslungen", -1);
    loesche(neu);
    return kNichtGetauscht;
  }

  // AB JETZT liegt in [ziel] die neue Fassung und in [neu] die alte.
  switch (starte_und_warte(programm)) {
    case Start::da:
      loesche(neu);
      return kGut;
    case Start::unklar:
      // Sie laeuft und ist nur langsam, oder sie haengt. Niemand weiss es, also
      // bleibt alles, wie es ist. Den alten Ordner raeumt ein spaeterer Start.
      return kGut;
    case Start::weg:
      break;
  }
  // Sie endete ohne ein Zeichen. LAEUFT TROTZDEM EINE, hat jemand BitDM eben
  // selbst gestartet, und die zweite hat sich an sie gewandt und ging.
  if (laeuft(programm)) return kGut;
  if (!tausche_namen(neu, ziel)) return kNichtZurueck;
  starte(programm, "--update-misslungen", -1);
  loesche(neu);
  return kZurueckgetauscht;
}

}  // namespace

int update_auftrag(int argc, char** argv) {
  if (argc == 3 && strcmp(argv[1], "--tausche") == 0) return tausche(argv[2]);
  if (argc == 2 && strcmp(argv[1], "--startprobe") == 0) {
    return bibliotheken_da(update_programmordner()) ? kGut : kLaedtNicht;
  }
  return -1;
}

std::string update_programmordner() {
  char pfad[PATH_MAX];
  const ssize_t n = readlink("/proc/self/exe", pfad, sizeof(pfad));
  if (n <= 0 || n >= static_cast<ssize_t>(sizeof(pfad))) return "";
  return elter(std::string(pfad, static_cast<size_t>(n)));
}

bool update_ordner_taugt(const std::string& ordner) {
  struct stat s;
  if (ordner.empty() || lstat(ordner.c_str(), &s) != 0 ||
      !S_ISDIR(s.st_mode) || !nur_ich_schreibe(s)) {
    return false;
  }
  bool programm = false;
  const bool nur_eigenes = jeder_eintrag(ordner, [&](const std::string& n) {
    struct stat e;
    if (lstat((ordner + "/" + n).c_str(), &e) != 0 ||
        !(S_ISREG(e.st_mode) || S_ISDIR(e.st_mode)) || !nur_ich_schreibe(e)) {
      return false;
    }
    if (n == "bitdm") {
      programm = S_ISREG(e.st_mode) && (e.st_mode & S_IXUSR) != 0;
    }
    return true;
  });
  return nur_eigenes && programm && nur_mitgebrachtes(ordner);
}

bool update_offen_bei_anderen(const std::string& pfad) {
  struct stat gesucht;
  if (stat(pfad.c_str(), &gesucht) != 0) return false;
  bool da = false;
  jeder_eintrag("/proc", [&](const std::string& n) {
    struct stat s;
    if (n[0] < '1' || n[0] > '9' || stat(("/proc/" + n).c_str(), &s) != 0 ||
        s.st_uid == geteuid()) {
      return true;
    }
    const std::string weg = aufruf(n);
    da = weg[0] == '/' && stat(weg.c_str(), &s) == 0 &&
         s.st_dev == gesucht.st_dev && s.st_ino == gesucht.st_ino;
    return !da;
  });
  return da;
}

void update_raeume() {
  const std::string daneben = elter(update_programmordner());
  if (daneben.empty()) return;
  std::vector<std::string> reste;
  jeder_eintrag(daneben, [&](const std::string& n) {
    const std::string pfad = daneben + "/" + n;
    struct stat s;
    if (ist_tauschordner(pfad) && lstat(pfad.c_str(), &s) == 0 &&
        S_ISDIR(s.st_mode) && s.st_uid == geteuid() &&
        time(nullptr) - s.st_ctime > kResteSekunden && !laeuft(pfad + "/bitdm")) {
      reste.push_back(pfad);
    }
    return true;
  });
  for (const std::string& r : reste) loesche(r);
}

void update_merke_startzeichen() {
  const char* wert = getenv(kUmgebung);
  if (wert == nullptr) return;
  const int leitung = atoi(wert);
  unsetenv(kUmgebung);
  struct stat s;
  if (leitung <= 2 || fstat(leitung, &s) != 0 || !S_ISFIFO(s.st_mode)) return;
  fcntl(leitung, F_SETFD, FD_CLOEXEC);
  startzeichen = leitung;
}

void update_gestartet() {
  if (startzeichen < 0) return;
  // Die Wache kann schon aufgegeben haben. Das soll niemanden umbringen.
  struct sigaction still = {}, vorher = {};
  still.sa_handler = SIG_IGN;
  sigaction(SIGPIPE, &still, &vorher);
  if (write(startzeichen, "da\n", 3) < 0) {
    // Dann wartet niemand mehr.
  }
  sigaction(SIGPIPE, &vorher, nullptr);
  close(startzeichen);
  startzeichen = -1;
}
