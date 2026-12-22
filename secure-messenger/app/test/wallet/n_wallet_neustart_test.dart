// n_wallet_neustart_test.dart — "schon bezahlt" uebersteht einen Neustart,
// im echten Kern mit echter Datenbank (t03 Fund 1).
//
// Ohne Netz: es entsteht kein Relay, und der Esplora-Server ist eine Attrappe.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/esplora.dart';
import 'package:bitdm/core/wallet/sendefehler.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/esplora_attrappe.dart';

const _ziel = 'bcrt1q6rz28mcfaxtmd6v789l9rrlrusdprr9pz3cppk';

class SpeicherImKopf implements SecretStore {
  Uint8List? _inhalt;
  @override
  Future<Uint8List?> read() async => _inhalt;
  @override
  Future<void> write(Uint8List e) async => _inhalt = e;
  @override
  Future<void> delete() async => _inhalt = null;
}

class _Stumm extends EsploraAttrappe {
  /// Gesetzt: der Server antwortet erst dann, und zwar gut.
  Completer<void>? halt;

  @override
  Future<String> senden(String roh) async {
    gesendet.add(roh);
    if (halt == null) throw TimeoutException('30 s');
    await halt!.future;
    return txidAusRoh(roh);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('unklar bleibt unklar, bezahlt bleibt bezahlt', () async {
    final ordner = await Directory.systemTemp.createTemp('bitdm-vermerk');
    final pfad = '${ordner.path}${Platform.pathSeparator}t.db';
    final tresor = SpeicherImKopf();
    final wallets = SpeicherWalletAblage();
    final netz = _Stumm();
    RealMessengerCore neuerKern() => RealMessengerCore(
        secretStore: tresor,
        databasePath: pfad,
        relayUri: Uri.parse('http://127.0.0.1:1'),
        relayFactory: (_, _) => throw StateError('kein Relay in diesem Test'));
    AppState zustand(RealMessengerCore k) => AppState(k)
      ..walletAblage = wallets
      ..walletZugang = ((_) => netz);

    var kern = neuerKern();
    await kern.initialize();
    await kern.createIdentity();
    var st = zustand(kern);
    await st.ladeWallet();
    await st.legeWalletAn(BitcoinNetz.regtest);
    final a0 = st.wallet!.adresse(0, 0);
    netz.anzahl[a0] = 1;
    netz.muenzen[a0] = [Utxo('11' * 32, 0, 25000000, true)];
    await st.aktualisiereWallet();
    final z = st.wallet!.baue(ziel: _ziel, betrag: 100000, satProVbyte: 2);
    await expectLater(
        st.sendeAusWallet(z, chatId: 'c', zielAdresse: _ziel, anfrageId: 'a1'),
        throwsA(isA<ZahlungUnklar>()));

    Future<void> neustart() async {
      st.dispose();
      await kern.dispose();
      kern = neuerKern();
      await kern.initialize();
      st = zustand(kern);
      await st.ladeWallet();
    }

    await neustart();
    expect(st.bezahltStand('c', 'a1')!.sicher, isFalse);
    expect(st.unklareZahlungen.single.hex, z.hex);

    // Sie kam doch an: das naechste Nachsehen loest es auf.
    netz.txs[z.txid] = {'txid': z.txid};
    await st.aktualisiereWallet();
    for (var i = 0; i < 50 && st.unklareZahlungen.isNotEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await neustart();
    final b = st.bezahltStand('c', 'a1')!;
    expect([b.sicher, b.sat, b.unklar], [true, 100000, null]);

    // GESPERRT, WAEHREND DIE ZAHLUNG HINAUSGEHT: die Antwort laesst sich nicht
    // mehr festhalten. Danach muss trotzdem noch gewarnt werden.
    await st.aktualisiereWallet();
    netz.halt = Completer<void>();
    final z2 = st.wallet!.baue(ziel: _ziel, betrag: 200000, satProVbyte: 2);
    final laeuft = st.sendeAusWallet(z2, chatId: 'c', zielAdresse: _ziel, anfrageId: 'a2');
    while (netz.gesendet.length < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await kern.lock();
    netz.halt!.complete();
    expect(await laeuft, z2.txid, reason: 'gesendet ist gesendet');
    await neustart();
    expect(st.bezahltStand('c', 'a2')!.sicher, isFalse);
    netz.txs[z2.txid] = {'txid': z2.txid};
    await st.aktualisiereWallet();
    expect(st.bezahltStand('c', 'a2')!.sicher, isTrue);
    expect(st.bezahltStand('c', 'a1')!.sicher, isTrue);

    // Wen man bezahlt hat, steht nirgends im Klartext.
    st.dispose();
    await kern.dispose();
    for (final f in ordner.listSync().whereType<File>()) {
      final roh = String.fromCharCodes(await f.readAsBytes());
      expect(roh.contains(_ziel) || roh.contains(z.txid), isFalse, reason: f.path);
    }
    await ordner.delete(recursive: true);
  });
}
