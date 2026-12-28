// passwortmanager_attrappe.dart — ein Passwortmanager, der nur mitschreibt.
import 'package:bitdm/core/passwortmanager.dart';

class AttrappenManager extends Passwortmanager {
  AttrappenManager([this.weg = PmWeg.system]);

  @override
  PmWeg weg;

  /// Was uebergeben wurde: Name, Woerter, ob ueber das Formular.
  final gespeichert = <(String, String, bool)>[];
  int geholt = 0;
  int abgebrochen = 0;

  /// Wie oft davon, weil geloescht wurde.
  int beimLoeschen = 0;

  /// Das Formular beim letzten Holen.
  PmFormular? formular;

  PmStand antwort = PmStand.gespeichert;
  ({PmStand stand, String? text}) eintrag = (stand: PmStand.nichtsDa, text: null);

  /// Laeuft, waehrend der Passwortmanager offen ist.
  Future<void> Function()? unterwegs;

  @override
  Future<void> frage() async {}

  @override
  void brichAb({bool geloescht = false}) {
    abgebrochen++;
    if (geloescht) beimLoeschen++;
  }

  @override
  Future<PmStand> gibWeiter(String name, String woerter, {PmFormular? formular}) async {
    gespeichert.add((name, woerter, formular != null));
    await unterwegs?.call();
    return antwort;
  }

  @override
  Future<({PmStand stand, String? text})> laesstWaehlen({PmFormular? formular}) async {
    geholt++;
    this.formular = formular;
    await unterwegs?.call();
    return eintrag;
  }
}
