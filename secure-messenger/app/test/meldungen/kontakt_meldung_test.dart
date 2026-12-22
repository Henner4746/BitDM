// kontakt_meldung_test.dart — neue Anfrage und Zusage melden sich.
//
// Bis 22.12.2026 kam bei beidem nichts: wer jemanden einlud, erfuhr erst beim
// naechsten Oeffnen, dass es geklappt hatte.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/kontakt_meldung.dart';
import 'package:bitdm/core/melde_ziele.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hilfen.dart';

const _alice = 'bitdmDEMOalice7qp2m9x4tvb8hrsj3nc5wdy6zfmq2lx';
const _bob = 'bitdmDEMObob4rb9nkm3jwd7xlp2qcv8hfy5ztb8vqd';
const _neu = 'bitdmDEMOneu5qp2m9x4tvb8hrsj3nc5wdy6zfmq2lx';

Contact _k(String id, ContactState z) =>
    Contact(id: id, addedAt: DateTime(2026), state: z);

void main() {
  group('Was neu ist', () {
    test('nur wer vorher nicht dastand, ist eine neue Anfrage', () {
      final alt = [_k(_alice, ContactState.incomingPending)];
      expect(neuAnKontakten(alt, alt).anfragen, isEmpty);
      final n = neuAnKontakten(alt, [...alt, _k(_neu, ContactState.incomingPending)]);
      expect(n.anfragen.single.id, _neu);
      expect(n.zusagen, isEmpty);
    });

    test('Zusage nur nach einer EIGENEN Anfrage', () {
      expect(
          neuAnKontakten([_k(_bob, ContactState.outgoingPending)],
                  [_k(_bob, ContactState.active)])
              .zusagen
              .single
              .id,
          _bob);
      // Selbst angenommen: darueber muss einen niemand benachrichtigen.
      expect(
          neuAnKontakten([_k(_bob, ContactState.incomingPending)],
                  [_k(_bob, ContactState.active)])
              .zusagen,
          isEmpty);
    });
  });

  group('Die Kennung in der Meldung', () {
    test('verraet nichts und gilt einmal', () {
      final z = MeldeZiele();
      final m = z.merke(_alice);
      expect(m, isNot(contains('bitdm')));
      expect(m, matches(RegExp(r'^[0-9a-f]{16}$')));
      expect(z.merke(_alice), isNot(m));
      expect(z.loese(m)?.chatId, _alice);
      expect(z.loese(m), isNull);
      expect(z.loese(null), isNull);
    });

    test('es bleiben hoechstens 16 stehen', () {
      final z = MeldeZiele();
      final erste = z.merke(_alice);
      for (var i = 0; i < MeldeZiele.hoechstens; i++) {
        z.merke(_bob);
      }
      expect(z.loese(erste), isNull);
    });
  });

  group('Im Zustand', () {
    late Aufbau a;

    setUp(() async {
      a = await Aufbau.neu();
      await a.st.boot();
      // Der Entwurfskern bringt selbst eine Anfrage mit; die ist hier alt.
      await ruhig(1700);
      a.st.vordergrund(false);
      await ruhig(600);
      a.meldungen.gezeigt.clear();
    });
    tearDown(() => a.raeumeAuf());

    test('eine neue Anfrage: eine neutrale Meldung, dieselbe nicht noch einmal',
        () async {
      a.kern.simuliereAnfrage(_neu);
      await ruhig();
      a.kern.simuliereAnfrage(_neu);
      await ruhig();
      expect(a.meldungen.texte, [a.st.meldetexte.anfrage]);
      expect(a.meldungen.gezeigt.single.marke, isNot(contains('DEMO')));
    });

    test('die Zusage, und ihr Antippen fuehrt in den Chat', () async {
      a.kern.simuliereKontaktZustand(_bob, ContactState.outgoingPending);
      await ruhig();
      expect(a.meldungen.gezeigt, isEmpty);
      a.kern.simuliereKontaktZustand(_bob, ContactState.active);
      await ruhig();
      expect(a.meldungen.texte, [a.st.meldetexte.zusage]);
      a.st.nimmAntippen(a.meldungen.gezeigt.single.marke);
      expect(a.st.sprungziel?.chatId, _bob);
    });

    test('nicht, wenn jemand hinsieht', () async {
      a.st.vordergrund(true);
      a.kern.simuliereAnfrage(_neu);
      await ruhig();
      expect(a.meldungen.gezeigt, isEmpty);
    });

    test('nicht in der Ruhezeit', () async {
      final jetzt = DateTime.now();
      final m = jetzt.hour * 60 + jetzt.minute;
      await a.st.setzeEinstellungen(a.st.einstellungen.copyWith(
          ruheAn: true, ruheVon: (m + 1430) % 1440, ruheBis: (m + 10) % 1440));
      a.kern.simuliereAnfrage(_neu);
      await ruhig();
      expect(a.meldungen.gezeigt, isEmpty);
    });

    test('nie von jemandem, der blockiert ist', () async {
      await a.st.blockiere(_neu);
      a.kern.simuliereAnfrage(_neu);
      await ruhig();
      expect(a.meldungen.gezeigt, isEmpty);
    });

    test('Nachrichten: aus EINEM Chat dorthin, aus mehreren zur Liste', () async {
      Message von(String wer) => Message(
          id: 'm-$wer-${a.meldungen.gezeigt.length}',
          chatId: wer,
          senderId: wer,
          text: 'Geheim',
          isMine: false,
          timestamp: DateTime.now(),
          status: MessageStatus.delivered);
      a.kern.simuliereNachricht(von(_alice));
      await ruhig();
      final erste = a.meldungen.gezeigt.last;
      expect(erste.text, isNot(contains('Geheim')));
      expect(erste.marke, isNot(contains('DEMO')));
      a.st.nimmAntippen(erste.marke);
      expect(a.st.sprungziel?.chatId, _alice);

      a.st.sprungziel = null;
      a.kern.simuliereNachricht(von(_bob));
      await ruhig();
      a.st.nimmAntippen(a.meldungen.gezeigt.last.marke);
      expect(a.st.sprungziel, isNotNull);
      expect(a.st.sprungziel?.chatId, isNull);
    });

    test('eine fremde oder alte Kennung bewegt nichts', () {
      a.st.nimmAntippen('0123456789abcdef');
      a.st.nimmAntippen(null);
      expect(a.st.sprungziel, isNull);
    });
  });
}
