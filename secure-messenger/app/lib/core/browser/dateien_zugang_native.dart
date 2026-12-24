// Geraetefassung von dateien_zugang.dart: hier gibt es ein echtes Dateisystem.
import '../dateien.dart';

Future<void> browserDateienBereit() async {}

DateiWahl browserDateiWahl() => const SystemDateiWahl();
