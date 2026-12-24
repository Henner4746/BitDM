// reisepaket_test.dart — sieht ein Fremder dem Paket an, was darin ist oder
// wen es angeht?
//
// Die Vektoren unten kommen aus einer unabhaengigen Rechnung in Python
// (hmac, hashlib und das Paket `cryptography`), nicht aus diesem Code. Dass
// zwei Seiten DESSELBEN Codes sich verstehen, beweist sonst nur, dass sie
// denselben Fehler machen; in leuchtfeuer.dart ist genau das einmal passiert.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/crypto/signal_identity.dart';
import 'package:bitdm/core/nah/leuchtfeuer.dart';
import 'package:bitdm/core/nah/reisepaket.dart';
import 'package:bitdm/core/net/envelope.dart';
import 'package:bitdm/core/store/signal_store.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libsignal/libsignal.dart';

import '../support/handyfeld.dart';
import '../support/signal_hilfe.dart'
    show adr, bauerVon, chiffreVon, neuerKyber, neuerSpk;

Uint8List ausHex(String s) => Uint8List.fromList([
      for (var i = 0; i < s.length; i += 2)
        int.parse(s.substring(i, i + 2), radix: 16)
    ]);

void main() {
  late Handy anna, bert, fremder;
  final r = Random(7);

  /// So sieht [ich] den Kontakt [er].
  NahKontakt sicht(Handy ich, Handy er) =>
      ich.kontakte.firstWhere((k) => k.adresse == er.name);

  Future<Reisepaket> vonAnnaAnBert(Uint8List u, {int spruenge = 5}) =>
      Reisepaket.packe(
          umschlag: u,
          an: sicht(anna, bert),
          eigenerOeffentlicher: anna.oeffentlich,
          spruenge: spruenge);

  setUpAll(() async {
    anna = await Handy.neu('anna');
    bert = await Handy.neu('bert');
    fremder = await Handy.neu('fremder');
    for (final a in [anna, bert, fremder]) {
      for (final b in [anna, bert, fremder]) {
        if (a != b) await a.kennt(b);
      }
    }
  });

  test('FESTE VEKTOREN aus einer unabhaengigen Python-Rechnung', () async {
    final a = ausHex(
        '07a37cbc142093c8b755dc1b10e86cb426374ad16aa853ed0bdfc0b2b86d1c7c');
    final b = ausHex(
        '5714769d116bf76436ae74bc793d2c30ad1903c59ac5273805c7e2698b410c36');
    final g = ausHex(
        'c9ea6a3f79a000b60b076d4afc990b272f3f0b5aaa3f0b8713c209273e363863');
    final p = await Reisepaket.packe(
      umschlag: Uint8List.fromList(utf8.encode('Signal-Umschlag')),
      an: NahKontakt(adresse: 'B', identitaet: b, geheimnis: g),
      eigenerOeffentlicher: a,
      spruenge: 6,
      zufallszahl:
          Uint8List.fromList([for (var i = 0xA0; i < 0xB0; i++) i]),
    );
    expect(hex(p.bytes.sublist(18, 26)), '56baa7500f690b7a');
    expect(hex(p.schloss), '1a14e18f4b6184cd2a98be48c7eb9ca7');
    expect(hex(p.bytes.sublist(4080)), '2a094a320a72b93d17f4b3570806cae6');
    expect(hex(const DartSha256().hashSync(p.bytes).bytes),
        '223d22699611b286bf3bc99ab23c3c2ccd99195e3b8eedaa0447276673517bdf');
    expect(hex(p.id), '9b153c2c09cd82dc946db94a7d76938d');
    final vonA = NahKontakt(adresse: 'A', identitaet: a, geheimnis: g);
    expect(hex(p.quittungFuer(vonA, b)), 'd580bd60f1ec5c59770008673819757f');
  });

  group('Der Empfaenger', () {
    test('erkennt es und bekommt den Umschlag Byte fuer Byte', () async {
      for (final laenge in [1, 364, 2019, Reisepaket.umschlagMax]) {
        final u = umschlag(r, laenge);
        final p = Reisepaket.lies((await vonAnnaAnBert(u)).bytes)!;
        expect(p.istVon(sicht(bert, anna), bert.oeffentlich), isTrue);
        expect(await p.oeffne(sicht(bert, anna), bert.oeffentlich), u);
      }
    });

    test('haelt es nicht fuer eines von jemand anderem', () async {
      final p = await vonAnnaAnBert(umschlag(r));
      expect(p.istVon(sicht(bert, fremder), bert.oeffentlich), isFalse);
      expect(await p.oeffne(sicht(bert, fremder), bert.oeffentlich), isNull);
    });

    test('erkennt es auch nach allen Spruengen', () async {
      final u = umschlag(r);
      final p = (await vonAnnaAnBert(u, spruenge: 7)).mitSpruengen(1);
      expect(await p.oeffne(sicht(bert, anna), bert.oeffentlich), u);
    });
  });

  group('Der Fremde', () {
    test('kann nicht nachrechnen, fuer wen es ist, auch als Kontakt beider',
        () async {
      final p = await vonAnnaAnBert(umschlag(r));
      for (final k in fremder.kontakte) {
        expect(p.istVon(k, fremder.oeffentlich), isFalse);
        expect(await p.oeffne(k, fremder.oeffentlich), isNull);
      }
    });

    test('sieht immer dieselbe Groesse', () async {
      for (final laenge in [1, 364, 2019, Reisepaket.umschlagMax]) {
        expect((await vonAnnaAnBert(umschlag(r, laenge))).bytes,
            hasLength(Reisepaket.groesse));
      }
    });

    test('zwei Pakete derselben Leute haben nichts gemeinsam', () async {
      // Derselbe Umschlag, zweimal gepackt: der schwerste Fall.
      final u = umschlag(r);
      final a = await vonAnnaAnBert(u), b = await vonAnnaAnBert(u);
      expect(gemeinsamesStueck(a.bytes, b.bytes, 6), isFalse,
          reason: 'sechs gleiche Byte am Stueck kommen bei Zufall nicht vor');
      expect(a.id, isNot(b.id));
    });

    test('findet weder Adresse noch Leuchtfeuer noch Umschlag darin', () async {
      final u = umschlag(r);
      final p = await vonAnnaAnBert(u);
      expect(enthaelt(p.bytes, anna.oeffentlich), isFalse);
      expect(enthaelt(p.bytes, bert.oeffentlich), isFalse);
      expect(enthaelt(p.bytes, u.sublist(0, 16)), isFalse);
      final jetzt = DateTime.now();
      for (final l in [
        ...await Leuchtfeuer.erwarteteVon(
            geheimnis: sicht(anna, bert).geheimnis,
            seinOeffentlicher: anna.oeffentlich,
            zeit: jetzt),
        ...await Leuchtfeuer.erwarteteVon(
            geheimnis: sicht(anna, bert).geheimnis,
            seinOeffentlicher: bert.oeffentlich,
            zeit: jetzt),
      ]) {
        expect(enthaelt(p.bytes, l), isFalse);
      }
    });

    test('eine veraenderte Kopie oeffnet sich nicht und ist ein anderes Paket',
        () async {
      final p = await vonAnnaAnBert(umschlag(r));
      // Fassung und Sprungzaehler (0, 1) ausgenommen, sonst jede Stelle.
      for (final stelle in [2, 17, 18, 25, 26, 41, 42, 2000, 4079, 4095]) {
        final b = Uint8List.fromList(p.bytes)..[stelle] ^= 1;
        final kaputt = Reisepaket.lies(b)!;
        expect(await kaputt.oeffne(sicht(bert, anna), bert.oeffentlich), isNull,
            reason: 'Stelle $stelle');
        expect(kaputt.id, isNot(p.id), reason: 'Stelle $stelle');
      }
    });

    test('der Sprungzaehler aendert die Kennung nicht', () async {
      final p = await vonAnnaAnBert(umschlag(r));
      expect(p.mitSpruengen(2).id, p.id);
    });
  });

  test('Richtung: was Anna schickt, laesst sich ihr nicht unterschieben',
      () async {
    final p = await vonAnnaAnBert(umschlag(r));
    expect(p.istVon(sicht(anna, bert), anna.oeffentlich), isFalse);
    expect(await p.oeffne(sicht(anna, bert), anna.oeffentlich), isNull);
  });

  test('die Quittung passt zum Schloss, eine andere nicht', () async {
    final p = await vonAnnaAnBert(umschlag(r));
    final q = p.quittungFuer(sicht(bert, anna), bert.oeffentlich);
    expect(Reisepaket.schlossZu(q), p.schloss);
    final falsch = p.quittungFuer(sicht(bert, fremder), bert.oeffentlich);
    expect(Reisepaket.schlossZu(falsch), isNot(p.schloss));
    expect(enthaelt(p.bytes, q), isFalse, reason: 'sie steht nicht im Paket');
  });

  test('zu gross wird abgewiesen, Unsinn nicht gelesen', () async {
    await expectLater(vonAnnaAnBert(umschlag(r, Reisepaket.umschlagMax + 1)),
        throwsA(isA<ReisepaketZuGross>()));
    expect(Reisepaket.lies(Uint8List(0)), isNull);
    expect(Reisepaket.lies(Uint8List(4095)), isNull);
    expect(Reisepaket.lies(Uint8List(4096)), isNull, reason: 'Fassung 0');
    expect(
        Reisepaket.lies(Uint8List(4096)
          ..[0] = 1
          ..[1] = Reisepaket.spruengeMax + 1),
        isNull);
  });

  test('ECHTE SIGNAL-UMSCHLAEGE: was offen darin steht, steht nicht im Paket',
      () async {
    // Was im geoeffneten Umschlag steht, ist die Messlatte: davon darf im
    // Paket nichts wiederzufinden sein.
    Future<BitdmSignalStore> neu() async {
      final keys = await KeyDerivation.fromMnemonic(Bip39.generate());
      return BitdmSignalStore(
          identity: SignalIdentityBridge.fromDerived(keys,
              registrationId: SignalIdentityBridge.newRegistrationId()));
    }

    final a = await neu(), b = await neu();
    final paar = b.identity.keyPair;
    final spk = neuerSpk(paar, 1), ky = neuerKyber(paar, 1);
    await b.storeSignedPreKey(1, spk);
    await b.storeLastResortKyberPreKey(1, ky);
    await bauerVon(a).processPreKeyBundle(
        adr(b.identity.address),
        PreKeyBundle(
          registrationId: b.identity.registrationId,
          deviceId: 1,
          signedPreKeyId: 1,
          signedPreKeyPublic: spk.publicKey(),
          signedPreKeySignature: spk.signature(),
          identityKey: paar.publicKey,
          kyberPreKeyId: 1,
          kyberPreKeyPublic: ky.getPublicKey().serialize(),
          kyberPreKeySignature: ky.signature(),
        ));
    final text = Uint8List(256);
    Future<Uint8List> schreibe(BitdmSignalStore von, BitdmSignalStore an) async =>
        Envelope.of(await chiffreVon(von)
                .encrypt(adr(an.identity.address), text))
            .toBytes();
    Future<Uint8List> lies(BitdmSignalStore ich, BitdmSignalStore von, Uint8List u) =>
        Envelope.fromBytes(u).decrypt(chiffreVon(ich), adr(von.identity.address));

    final erste = await schreibe(a, b);
    expect(enthaelt(erste, a.identity.rawPublicKey), isTrue);
    final ersteReise = await vonAnnaAnBert(erste);
    expect(enthaelt(ersteReise.bytes, a.identity.rawPublicKey), isFalse);

    // Durch das Paket hindurch bleibt es dieselbe Signal-Nachricht.
    final heraus =
        await ersteReise.oeffne(sicht(bert, anna), bert.oeffentlich);
    expect(await lies(b, a, heraus!), text);
    await lies(a, b, await schreibe(b, a));

    final zwei = await schreibe(a, b), drei = await schreibe(a, b);
    expect(gemeinsamesStueck(zwei, drei, 32), isTrue,
        reason: 'derselbe Ratchet-Schluessel in beiden');
    expect(
        gemeinsamesStueck((await vonAnnaAnBert(zwei)).bytes,
            (await vonAnnaAnBert(drei)).bytes, 6),
        isFalse);
  });
}
