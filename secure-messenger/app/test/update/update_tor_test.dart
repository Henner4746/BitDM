// update_tor_test.dart — Tor oder "Nur in der Naehe" geht an, waehrend BitDM eine neue Fassung laedt.
//
// Mit dem ECHTEN Kern: der kommt von [MessengerCore.setPreferences] erst zurueck, wenn die neue
// Verbindung steht. Antwortet Tor nicht, dauert das Minuten, und so lange darf ueber die alte
// Leitung nichts weiterlaufen.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/net/netzweg.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/update/update_ablauf.dart';
import 'package:bitdm/core/update/update_laden.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/update_hilfe.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Die Testumgebung laesst sonst keine Anfrage hinaus.
  HttpOverrides.global = null;
  const kanal = MethodChannel('bitdm/fenster');
  late WegwerfSchluessel ich;
  late Directory ordner;
  late UpdateServer server;
  late ServerSocket tor;
  late _Kern kern;
  late AppState st;
  late UpdateAblauf u;
  final paket = List.filled(400000, 7);
  var torVerbindungen = 0;

  /// Die direkte Leitung, an einem Durchgang vor dem Server gemessen: wie viele gerade offen sind
  /// und was BitDM ueber sie bekam. Der Server selbst merkt nicht, wenn jemand auflegt.
  late ServerSocket durchgang;
  var offen = 0, geschickt = 0;
  late Completer<void> fliesst;

  setUpAll(() => ich = WegwerfSchluessel.neu());

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, (_) async => true);
    ordner = Directory.systemTemp.createTempSync('bitdm-tor');
    server = await UpdateServer.starte();
    server.gibHeraus(ich, '3.0.1', 'linux-x64', 'bitdm-linux-x64-3.0.1.tar.gz', paket);
    // Ein duenner Server: acht Sekunden fuer das ganze Paket.
    server.antworte = (r) async {
      if (!r.uri.path.endsWith('.gz')) return false;
      r.response
        ..contentLength = paket.length
        ..bufferOutput = false;
      try {
        for (var i = 0; i < paket.length; i += 1000) {
          r.response.add(paket.sublist(i, i + 1000));
          await r.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        await r.response.close();
      } on Object {
        // Die Gegenseite hat zugemacht.
      }
      return true;
    };
    final f = fliesst = Completer<void>();
    offen = geschickt = 0;
    durchgang = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    durchgang.listen((vorn) async {
      offen++;
      final hinten = await Socket.connect(InternetAddress.loopbackIPv4, server.basis.port);
      hinten.listen((b) {
        geschickt += b.length;
        vorn.add(b);
        if (geschickt > 5000 && !f.isCompleted) f.complete();
      }, onError: (_) {}, onDone: vorn.destroy);
      vorn.listen(hinten.add, onError: (_) {}, onDone: () {
        offen--;
        hinten.destroy();
      });
      unawaited(vorn.done.then((_) {}, onError: (_) {}));
      unawaited(hinten.done.then((_) {}, onError: (_) {}));
    });
    // Ein Tor, das annimmt und dann schweigt.
    torVerbindungen = 0;
    tor = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    tor.listen((s) {
      torVerbindungen++;
      s.listen((_) {}, onError: (_) {});
    });

    kern = _Kern(
        secretStore: InMemorySecretStore(Uint8List.fromList(List.generate(16, (i) => i))),
        databasePath: '${ordner.path}${Platform.pathSeparator}bitdm.db',
        relayUri: Uri.parse('http://127.0.0.1:1'));
    st = AppState(kern);
    await st.boot();
    u = UpdateAblauf(
        einrichter: EinrichterAttrappe(wo: ordner),
        lader: UpdateLader(basis: Uri.parse('http://127.0.0.1:${durchgang.port}')),
        schluessel: [ich.oeffentlich],
        eigene: '3.0.0',
        probe: true,
        pause: () => Duration.zero);
    st.update = u;
  });
  tearDown(() async {
    kern.haelt?.complete();
    await tor.close();
    await durchgang.close();
    await server.halt();
    st.dispose();
    Netzweg.proxy = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanal, null);
    try {
      ordner.deleteSync(recursive: true);
    } on FileSystemException {
      // Unter Windows haelt sie vielleicht noch jemand.
    }
  });

  /// Laedt, bis die ersten Bytes da sind.
  Future<void> laedt({required bool still}) async {
    if (!still) await st.setzeEinstellungen(st.einstellungen.copyWith(updateVonSelbst: false));
    await u.angesagt('3.0.1');
    if (!still) unawaited(u.laden());
    await fliesst.future;
    expect((u.lage, u.still), (UpdateLage.laedt, still));
  }

  /// Die direkte Leitung ist zu, und es bleibt dabei.
  Future<void> nichtsMehr() async {
    for (var i = 0; (u.lage == UpdateLage.laedt || offen > 0) && i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect((u.lage, u.still, offen), (UpdateLage.angeboten, false, 0));
    final bis = geschickt;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect((geschickt, offen), (bis, 0));
    expect(geschickt, lessThan(paket.length));
  }

  for (final still in [true, false]) {
    test('TOR GEHT AN, WAEHREND ${still ? 'VON SELBST' : 'AUF TIPP'} GELADEN WIRD: Schluss, sofort',
        () async {
      await laedt(still: still);
      var fertig = false;
      unawaited(st
          .setzeEinstellungen(st.einstellungen.copyWith(tor: true, torPort: tor.port))
          .then((_) => fertig = true, onError: (_) {}));
      await nichtsMehr();
      expect(fertig, isFalse, reason: 'der Kern wartet noch auf Tor, sonst prueft das hier nichts');
      final teil = File('${ordner.path}/update/bitdm-linux-x64-3.0.1.tar.gz.teil');
      expect(teil.lengthSync(), greaterThan(0), reason: 'dort geht es nachher weiter');

      // DER NAECHSTE TIPP GEHT DURCH TOR, auch solange der Kern noch wartet.
      server.anfragen.clear();
      final davor = torVerbindungen;
      unawaited(u.laden());
      for (var i = 0; torVerbindungen == davor && i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(torVerbindungen, greaterThan(davor));
      expect(server.anfragen, isEmpty);
      u.brichAb();
    });
  }

  test('"NUR IN DER NAEHE" GEHT AN: Schluss, bevor der Kern damit fertig ist', () async {
    await laedt(still: false);
    kern.haelt = Completer<void>();
    unawaited(st.setzeEinstellungen(st.einstellungen.copyWith(nurNahbereich: true)));
    await nichtsMehr();
    // Und kein Tipp faengt es wieder an.
    server.anfragen.clear();
    await u.laden();
    expect(server.anfragen, isEmpty);
  });

  test('EINE ANDERE EINSTELLUNG haelt das Laden nicht an', () async {
    await laedt(still: false);
    await st.setzeEinstellungen(st.einstellungen.copyWith(readReceipts: false));
    expect(u.lage, UpdateLage.laedt);
    u.brichAb();
  });

  test('LAESST SICH DIE EINSTELLUNG NICHT SPEICHERN, gilt wieder die alte', () async {
    kern.wirft = StateError('gesperrt');
    await expectLater(
        st.setzeEinstellungen(st.einstellungen.copyWith(nurNahbereich: true)), throwsStateError);
    await laedt(still: true);
    u.brichAb();
  });
}

class _Kern extends RealMessengerCore {
  _Kern({required super.secretStore, required super.databasePath, required super.relayUri});

  /// Haelt [setPreferences] danach an, wie ein Tor, das nicht antwortet.
  Completer<void>? haelt;
  Object? wirft;

  @override
  Future<void> setPreferences(AppPreferences prefs, {bool verbinden = true}) async {
    if (wirft case final w?) {
      wirft = null;
      throw w;
    }
    await super.setPreferences(prefs, verbinden: verbinden);
    await haelt?.future;
  }
}
