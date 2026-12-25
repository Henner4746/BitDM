// Der weggetippte Hinweis "hat die Gruppe noch nicht bestaetigt" bleibt weg, auch
// nach dem Neuladen (Funktionstest vom 25.12.2026, B-011).

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/store/gruppen_ablage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/absender.dart';
import '../support/nutzer.dart';
import '../support/relay_attrappe.dart' show SpeicherImKopf;

/// Ein Zustand, dessen Vermerke den Neustart ueberleben wie in der Datenbank.
class _Zustand extends AppState {
  _Zustand(super.core, this.ablage);
  final Map<String, String> ablage;
  @override
  String? liesVermerk(String name) => ablage[name];
  @override
  void setzeVermerk(String name, String? wert) =>
      wert == null ? ablage.remove(name) : ablage[name] = wert;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Bis das Ereignis des Kerns durch ist.
  Future<void> ruhe() => Future<void>.delayed(const Duration(milliseconds: 50));

  test('WEGGETIPPT BLEIBT WEG, bis jemand Neues fehlt', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    final kern = FakeMessengerCore();
    final ablage = <String, String>{};
    var st = _Zustand(kern, ablage);
    await st.boot();
    await st.identitaetAnlegen();
    final [a, b] = [for (final k in st.aktiveKontakte) k.id];
    final gid = await st.legeGruppeAn('Verein', [a, b]);
    final lange = DateTime.now().subtract(const Duration(hours: 1));
    kern.gruppenWartende[gid] = {a: lange};
    await st.benenneGruppe(gid, 'Verein 2');
    await ruhe();
    expect(st.wartendeFuerHinweis(gid), [a]);
    st.hinweisAufWartendeWeg(gid);
    expect(st.wartendeFuerHinweis(gid), isEmpty);

    // Neu geladen: alles aus dem Kern, nichts mehr im Speicher.
    kern.simulateExistingIdentity = true;
    st = _Zustand(kern, ablage);
    addTearDown(st.dispose);
    await st.boot();
    expect(st.wartendeIn(gid).keys, [a], reason: 'sonst misst der Test nichts');
    expect(st.wartendeFuerHinweis(gid), isEmpty);

    kern.gruppenWartende[gid] = {a: lange, b: lange};
    await st.benenneGruppe(gid, 'Verein 3');
    await ruhe();
    expect(st.wartendeFuerHinweis(gid), unorderedEquals([a, b]));
    st.hinweisAufWartendeWeg(gid);
    expect(st.wartendeFuerHinweis(gid), isEmpty);

    // Und nach einer Woche erinnert er wieder.
    st.gruppenExtra.hinweisWeg[gid] = (
      wer: {a, b},
      am: DateTime.now().subtract(const Duration(days: 8)),
    );
    expect(st.wartendeFuerHinweis(gid), hasLength(2));
  });

  test('MIT ECHTEM KERN UND DATENBANK: nach dem Neustart weg, bis jemand Neues fehlt',
      () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    final tmp = Directory.systemTemp.createTempSync('bitdm_hinweis');
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows gibt Handles verzoegert frei.
      }
    });
    final speicher = SpeicherImKopf();
    Future<(AppState, RealMessengerCore)> starte() async {
      final kern = RealMessengerCore(
          secretStore: speicher,
          databasePath: '${tmp.path}/h.db',
          relayUri: Uri.parse('http://127.0.0.1:1'));
      final st = AppState(kern);
      await st.boot();
      return (st, kern);
    }

    var (st, kern) = await starte();
    await st.identitaetAnlegen();
    final [a, b] = [(await Absender.neu()).adresse, (await Absender.neu()).adresse];
    final lange = DateTime.now().toUtc().subtract(const Duration(hours: 1));
    for (final id in [a, b]) {
      kern.ablageFuerTest.speichereKontakt(Contact(id: id, addedAt: lange));
    }
    final gid = await st.legeGruppeAn('Verein', [a, b]);
    kern.ablageFuerTest
      ..vergissWartende(gid)
      ..merkeWartende(gid, [a], lange);
    await st.benenneGruppe(gid, 'Verein 2');
    await ruhe();
    expect(st.wartendeFuerHinweis(gid), [a]);
    st.hinweisAufWartendeWeg(gid);
    st.dispose();
    await kern.dispose();

    (st, kern) = await starte();
    expect(st.wartendeIn(gid).keys, [a], reason: 'sonst misst der Test nichts');
    expect(st.wartendeFuerHinweis(gid), isEmpty);
    kern.ablageFuerTest.merkeWartende(gid, [b], lange);
    await st.benenneGruppe(gid, 'Verein 3');
    await ruhe();
    expect(st.wartendeFuerHinweis(gid), unorderedEquals([a, b]));
    st.dispose();
    await kern.dispose();
  });

  test('ein Vermerk uebersteht den Neustart des Kerns', () async {
    final tmp = Directory.systemTemp.createTempSync('bitdm_vermerk');
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows gibt Handles verzoegert frei.
      }
    });
    final u = Nutzer('u', '${tmp.path}/u.db', Uri.parse('http://127.0.0.1:1'));
    addTearDown(u.aufraeumen);
    await u.starten();
    await u.core.createIdentity();
    u.core.setzeVermerk('probe', 'Wert');
    await u.neustart();
    expect(u.core.vermerk('probe'), 'Wert');
    u.core.setzeVermerk('probe', null);
    expect(u.core.vermerk('probe'), isNull);
  });
}
