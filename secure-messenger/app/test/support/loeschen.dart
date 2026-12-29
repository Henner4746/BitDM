// loeschen.dart — Dateien und Ordner eines Tests wegraeumen, auch unter Windows.

import 'dart:io';

/// Loescht [was] und wartet dabei, bis Windows es losgelassen hat.
///
/// WINDOWS HAELT DATEIEN NOCH EINEN AUGENBLICK FEST, nachdem ihr Prozess beendet
/// ist oder waehrend der Virenscanner hineinsieht (errno 32, seit 26.12.2026 in
/// jedem dritten Lauf auf GitHub). Nur darauf wird gewartet: jeder andere
/// Fehler kommt sofort heraus, und wer die Datei nach [frist] immer noch offen
/// hat, hat vergessen, sie zu schliessen — dann ist der Test zu Recht rot.
Future<void> loescheGeduldig(FileSystemEntity was,
    {Duration frist = const Duration(seconds: 15)}) async {
  final ende = DateTime.now().add(frist);
  while (true) {
    try {
      was.deleteSync(recursive: was is Directory);
      return;
    } on FileSystemException catch (e) {
      // 5: Zugriff verweigert, 32: wird benutzt, 145: Ordner nicht leer. Alle
      // drei meldet Windows, solange ein Handle auf eine Datei darin offen ist.
      final nochOffen =
          Platform.isWindows && const {5, 32, 145}.contains(e.osError?.errorCode);
      if (!nochOffen || DateTime.now().isAfter(ende)) rethrow;
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}
