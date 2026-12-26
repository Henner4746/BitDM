// update_art.dart — was der Updater auf welchem System tut, und wo er eingeschaltet ist.

/// Wie dieses BitDM an eine neue Fassung kommt.
enum UpdateArt {
  /// Windows, mit dem Setup fuer dieses Konto installiert: laden, pruefen, Setup starten.
  windowsSetup('windows-setup'),

  /// Linux, ausgepackt in einem eigenen Ordner: laden, pruefen, Ordner tauschen.
  linuxOrdner('linux-x64'),

  /// Mac: laden, pruefen, das Paket oeffnen. Den Rest macht der Mensch (docs/APPLE.md).
  macPaket('mac'),

  /// Android, nicht aus einem Store: laden, pruefen, an Android geben.
  androidPaket('android'),

  /// Nur sagen, dass es etwas gibt: ZIP, Scoop, F-Droid, ein fremder Ordner …
  hinweis(null),

  /// iPhone und Browser: dort kuemmern sich SideStore und der Browser.
  keine(null);

  const UpdateArt(this.system);

  /// So heisst das System in der Liste (update_liste.dart). Null: dort steht nichts dazu.
  final String? system;

  /// Ob BitDM hier selbst an eine neue Fassung kommt, mit oder ohne Hilfe.
  bool get laedt => system != null;

  /// Ob es von selbst laden darf. Auf dem Handy und am Mac nur auf Tipp.
  bool get vonSelbst => this == windowsSetup || this == linuxOrdner;

  /// DEN NAMEN BILDET DIE APP, nicht die Liste. Genau so heissen die Dateien am Release.
  String dateiname(String fassung) => switch (this) {
        windowsSetup => 'bitdm-windows-setup-$fassung.exe',
        linuxOrdner => 'bitdm-linux-x64-$fassung.tar.gz',
        macPaket => 'BitDM-$fassung-mac.dmg',
        androidPaket => 'bitdm-$fassung.apk',
        hinweis || keine => throw StateError('$name hat keine Datei'),
      };
}

/// EIN SCHALTER JE SYSTEM. Ist einer aus, zeigt BitDM dort nur den Hinweis wie bisher.
///
/// Was in einer Fassung falsch ist, laesst sich beim ersten Update nicht mehr nachbessern: es
/// laeuft ja noch die alte. Deshalb ist ein System erst an, wenn sein Weg einmal ganz
/// durchgelaufen ist. Testbauten fragen hier nicht (update_schluessel.dart, `updateProbe`).
const Map<UpdateArt, bool> updateFreigegeben = {
  // ERST NACH EINEM GRUENEN LAUF von .github/workflows/windows-pruefung.yml auf true. Bis dahin
  // lief nur das Setup, und nur unter Wine (tools/windows_setup_probe.py).
  UpdateArt.windowsSetup: false,
  // tools/windows_pruefung.py --nur-update, 26.12.2026.
  UpdateArt.linuxOrdner: true,
  // Mit einem Testbau am echten Mac, 26.12.2026: Laden, Fortsetzen, falsche Unterschrift, andere
  // Datei, abgelaufene Liste, und das Paket geht auf. Ersetzt wird von Hand.
  UpdateArt.macPaket: true,
  // tools/android_update_lauf.py im Emulator, 26.12.2026.
  UpdateArt.androidPaket: true,
};

/// [art], oder nur der Hinweis, wenn der Weg dort noch nicht freigegeben ist.
UpdateArt freigegebeneArt(UpdateArt art, {bool probe = false}) =>
    !art.laedt || probe || (updateFreigegeben[art] ?? false) ? art : UpdateArt.hinweis;
