// gruppen_meldung_test.dart — wer in eine Gruppe aufgenommen wird oder sie auf
// einmal verwaltet, erfaehrt es (T08, Funde 7 und 13).

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/gruppen_meldung.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/texte/n_gruppen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hilfen.dart';

const _alice = 'bitdmDEMOalice7qp2m9x4tvb8hrsj3nc5wdy6zfmq2lx';
const _bob = 'bitdmDEMObob4rb9nkm3jwd7xlp2qcv8hfy5ztb8vqd';
const _ich = 'ich';
const _gid = 'g-abcdefghijklmnopqrstuv';

Gruppe _g(String admin, {bool aktiv = true, int version = 1, String ich = _ich, bool stumm = false}) =>
    Gruppe(
        id: _gid, name: 'Geheime Runde', admin: admin, aktiv: aktiv,
        version: version, stumm: stumm, mitglieder: [_alice, _bob, ich]);

void main() {
  group('Was neu ist', () {
    test('aufgenommen und wieder aufgenommen, aber nicht selbst angelegt', () {
      expect(neuAnGruppen([], [_g(_alice)], _ich).neue.single.id, _gid);
      expect(neuAnGruppen([_g(_alice, aktiv: false)], [_g(_alice, version: 3)], _ich).neue,
          hasLength(1));
      expect(neuAnGruppen([], [_g(_ich)], _ich).neue, isEmpty);
      // Eine Umbenennung ist keine neue Gruppe.
      expect(neuAnGruppen([_g(_alice)], [_g(_alice, version: 2)], _ich).neue, isEmpty);
    });

    test('ich verwalte sie jetzt — nur beim Wechsel', () {
      expect(neuAnGruppen([_g(_alice)], [_g(_ich)], _ich).uebernommen, hasLength(1));
      expect(neuAnGruppen([_g(_ich)], [_g(_ich, version: 2)], _ich).uebernommen, isEmpty);
      expect(neuAnGruppen([_g(_alice)], [_g(_bob)], _ich).uebernommen, isEmpty);
    });
  });

  group('Im Zustand', () {
    late Aufbau a;
    setUp(() async {
      a = await Aufbau.neu();
      await a.st.boot();
      await ruhig(1700);
      a.st.vordergrund(false);
      await ruhig(600);
      a.meldungen.gezeigt.clear();
    });
    tearDown(() => a.raeumeAuf());

    test('eine neutrale Meldung, und ihr Antippen fuehrt in die Gruppe', () async {
      final ich = a.st.meineAdresse;
      a.kern.simuliereStand(_g(_alice, ich: ich));
      await ruhig();
      expect(a.meldungen.texte, [a.st.meldetexte.neueGruppe]);
      expect(a.meldungen.texte.single, isNot(contains('Geheime Runde')));
      a.st.nimmAntippen(a.meldungen.gezeigt.single.marke);
      expect(a.st.sprungziel?.chatId, _gid);

      a.meldungen.gezeigt.clear();
      a.kern.simuliereStand(_g(ich, ich: ich, version: 2));
      await ruhig();
      expect(a.meldungen.texte, [a.st.meldetexte.gruppeUebernommen]);
    });

    test('nicht, wenn jemand hinsieht', () async {
      a.st.vordergrund(true);
      a.kern.simuliereStand(_g(_alice, ich: a.st.meineAdresse));
      await ruhig();
      expect(a.meldungen.gezeigt, isEmpty);
    });
  });

  test('Texte: dieselben Schluessel, kein "Telefon", dieselben Platzhalter', () {
    final en = texteNGruppen['en']!, de = texteNGruppen['de']!;
    expect(de.keys.toSet(), en.keys.toSet());
    final platz = RegExp(r'\{[a-z]+\}');
    for (final k in en.keys) {
      expect(k, startsWith('n_gruppen.'));
      expect(platz.allMatches(de[k]!).map((m) => m[0]).toSet(),
          platz.allMatches(en[k]!).map((m) => m[0]).toSet(), reason: k);
      for (final t in [en[k]!, de[k]!]) {
        expect(t.toLowerCase(), isNot(contains('telefon')));
        expect(t.toLowerCase(), isNot(contains('phone')));
      }
    }
  });
}
