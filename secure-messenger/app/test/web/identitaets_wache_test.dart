// identitaets_wache_test.dart — wann der Browser beim Verlassen nachfragen und
// wann er gebeten werden soll, die Daten zu behalten.

import 'package:bitdm/core/browser/identitaets_wache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> getan;
  late IdentitaetsWache wache;
  setUp(() {
    getan = [];
    wache = IdentitaetsWache(
      nurImTab: (nur) => getan.add(nur ? 'nachfragen' : 'nicht nachfragen'),
      behalten: ({required eingerichtet}) =>
          getan.add(eingerichtet ? 'behalten nach Einrichten' : 'behalten beim Start'),
    );
  });
  void ist({bool bereit = true, bool identitaet = true, bool passwort = false}) =>
      wache.pruefe(bereit: bereit, hatIdentitaet: identitaet, hatPasswort: passwort);

  test('ohne Identitaet fragt niemand nach', () {
    ist(bereit: false, identitaet: false);
    expect(getan, isEmpty);
    ist(identitaet: false);
    expect(getan, ['nicht nachfragen']);
  });

  test('ab der Identitaet nachfragen, ab dem App-Passwort nicht mehr', () {
    ist(identitaet: false);
    getan.clear();
    ist();
    ist();
    expect(getan, ['nachfragen'], reason: 'nur beim Wechsel');
    getan.clear();
    ist(passwort: true);
    ist(passwort: true);
    expect(getan, ['nicht nachfragen', 'behalten nach Einrichten']);
    getan.clear();
    ist();
    expect(getan, ['nachfragen'], reason: 'Passwort wieder entfernt');
  });

  test('mit App-Passwort beim Start: nur um Behalten bitten', () {
    ist(bereit: false, identitaet: false, passwort: true);
    ist(passwort: true);
    expect(getan, ['nicht nachfragen', 'behalten beim Start']);
  });

  test('nach dem Loeschen der Identitaet fragt niemand mehr nach', () {
    ist();
    getan.clear();
    ist(identitaet: false);
    expect(getan, ['nicht nachfragen']);
  });
}
