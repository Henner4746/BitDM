// n_bedienung_leeren_test.dart — "Chat leeren" und der Hinweis "neue
// Nachrichten": er darf nicht auf Nachrichten zeigen, die es nicht mehr gibt.

import 'package:flutter_test/flutter_test.dart';

import 'hilfen.dart';

void main() {
  late Aufbau a;
  setUp(() async => a = await Aufbau.neu());
  tearDown(() => a.raeumeAuf());

  test('ERST MIT DEM LETZTEN UNGELESENEN CHAT GEHT DER HINWEIS WEG', () async {
    await a.st.boot();
    final [eins, zwei, ...] = [for (final k in a.st.aktiveKontakte) k.id];
    a.st.ungelesen = {eins: 2, zwei: 1};
    a.meldungen.weg.clear();
    await a.st.leereChat(eins);
    await ruhig();
    expect(a.meldungen.weg, isEmpty, reason: 'in $zwei wartet noch etwas');
    await a.st.leereChat(zwei);
    await ruhig();
    expect(a.meldungen.weg, contains(1));
  });
}
