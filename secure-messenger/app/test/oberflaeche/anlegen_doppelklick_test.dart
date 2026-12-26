// anlegen_doppelklick_test.dart — aus "Identität wird angelegt" fuehrt immer
// ein Weg heraus.
//
// Zweiertest der Web-Fassung am 21.12.2026: ein Doppelklick auf "Identität
// erstellen", und die App blieb dort stehen. Der zweite Aufruf warf im Kern
// ("es gibt bereits eine Identitaet"), und niemand fing es.
//
// WANN DER ZWEITE KLICK KOMMT, IST DER PUNKT. Im Browser rechnet das Anlegen
// auf dem Faden, der auch zeichnet: der zweite Klick wartet, bis alles fertig
// ist, und trifft dann noch den alten Knopf. Deshalb gibt es hier zwei Faelle,
// und der spaete ist der, der haengenblieb. `tester.binding.delayed` laesst
// die Uhr laufen, OHNE ein Bild zu zeichnen.
//
// Dieselbe Falle stand beim Wiederherstellen und beim Loeschen: alle drei
// setzen den Bildschirm auf 'creating'.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/dateisystem.dart' show BrowserDateienNochDa;
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/errors.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/fach_ablage.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

String en(String k) => textFuer('en', k);

/// Der Uebungskern, der auf Wunsch scheitert, und mitzaehlt.
class StolperKern extends FakeMessengerCore {
  Object? wurfBeimAnlegen;
  Object? wurfBeimWiederherstellen;
  Object? wurfBeimLoeschen;
  int angelegt = 0;
  int wiederhergestellt = 0;
  int geloescht = 0;

  @override
  Future<List<String>> createIdentity() async {
    angelegt++;
    if (wurfBeimAnlegen case final e?) throw e;
    return super.createIdentity();
  }

  @override
  Future<String> restoreIdentity(List<String> words) async {
    wiederhergestellt++;
    if (wurfBeimWiederherstellen case final e?) throw e;
    return super.restoreIdentity(words);
  }

  @override
  Future<void> wipeEverything() async {
    geloescht++;
    if (wurfBeimLoeschen case final e?) throw e;
    return super.wipeEverything();
  }
}

/// Eine Fachdatei, die ein anderes Programm festhaelt.
class _Klemmt implements FachAblage {
  @override
  bool existiert() => false;
  @override
  Future<String> lies() async => '';
  @override
  Future<void> schreibe(String inhalt) async {}
  @override
  void loesche() => throw StateError('in Benutzung');
}

VaultSecretStore _klemmenderTresor() => VaultSecretStore(
    ablage: _Klemmt(), basis: InMemorySecretStore(), jetzt: () => 1);

void main() {
  late StolperKern kern;
  late AppState st;

  final arbeitet = find.text(en('creating').toUpperCase());
  final anlegen = find.text(en('create').toUpperCase());
  final woerterDa = find.text(en('phraseTitle').toUpperCase());

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = StolperKern();
    st = AppState(kern);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester, [int ms = 2400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 4));
    }
  }

  /// Laesst Zeit vergehen, ohne zu zeichnen: auf dem Schirm steht das alte
  /// Bild, waehrend dahinter alles fertig wird.
  Future<void> ohneBild(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.binding.delayed(const Duration(milliseconds: 300));
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
    }
  }

  Future<void> starte(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
  }

  group('IDENTITAET ERSTELLEN', () {
    testWidgets('ZWEITER KLICK SOFORT: angelegt wird einmal', (tester) async {
      await starte(tester);
      await tester.tap(anlegen);
      await tester.tap(anlegen);
      await warte(tester);

      expect(tester.takeException(), isNull);
      expect(kern.angelegt, 1);
      expect(woerterDa, findsOneWidget);
    });

    testWidgets('ZWEITER KLICK, WENN SCHON ALLES FERTIG IST: die zwoelf '
        'Woerter stehen da', (tester) async {
      await starte(tester);
      await tester.tap(anlegen);
      await ohneBild(tester);
      expect(st.frischePhrase, isNotNull,
          reason: 'die Voraussetzung stimmt nicht: noch nicht fertig');
      await tester.tap(anlegen);
      await warte(tester);

      expect(tester.takeException(), isNull);
      expect(arbeitet, findsNothing,
          reason: 'die Ansicht haengt bei "Identität wird angelegt"');
      expect(woerterDa, findsOneWidget);
      expect(kern.angelegt, 1);
    });

    testWidgets('EIN FEHLER fuehrt an den Anfang zurueck, mit einem Satz '
        'dazu, und der naechste Versuch geht', (tester) async {
      await starte(tester);
      expect(find.text(en('createFailed')), findsNothing);

      kern.wurfBeimAnlegen =
          const SchluesselspeicherException('nicht beschreibbar');
      await tester.tap(anlegen);
      await warte(tester);
      expect(tester.takeException(), isNull);
      expect(arbeitet, findsNothing, reason: 'Sackgasse');
      expect(find.text(en('createFailed')), findsOneWidget);

      kern.wurfBeimAnlegen = null;
      await tester.tap(anlegen);
      await warte(tester);
      expect(woerterDa, findsOneWidget);
      expect(find.text(en('createFailed')), findsNothing);
    });
  });

  group('WIEDERHERSTELLEN', () {
    final los = find.text(en('restoreDo').toUpperCase());

    Future<void> mitWoertern(WidgetTester tester) async {
      await starte(tester);
      await tester.tap(find.text(en('restoreLink').toUpperCase()));
      await warte(tester);
      await tester.enterText(
          find.byType(TextField).first, Bip39.generate().join(' '));
      await tester.pump(const Duration(milliseconds: 200));
    }

    testWidgets('DOPPELKLICK: einmal wiederhergestellt, dann der Schutz-Schritt '
        'und die Chatliste', (tester) async {
      await mitWoertern(tester);
      await tester.tap(los.last);
      await tester.tap(los.last);
      await warte(tester);

      expect(tester.takeException(), isNull);
      expect(kern.wiederhergestellt, 1);
      expect(arbeitet, findsNothing);
      // Der Schutz-Schritt kommt seit dem 22.12.2026 auch hier.
      for (final f in [
        find.text('SKIP FOR NOW'),
        find.byKey(const ValueKey('ohne-schutz-weiter')),
      ]) {
        await tester.ensureVisible(f);
        await tester.tap(f);
        await warte(tester);
      }
      expect(find.byKey(const ValueKey('sicherung-angebot')), findsOneWidget,
          reason: 'wir stehen nicht auf der Chatliste');
    });

    testWidgets('EIN FEHLER DES GERAETS: zurueck zu den Woertern, und sie '
        'sind nicht schuld', (tester) async {
      await mitWoertern(tester);
      kern.wurfBeimWiederherstellen =
          const SchluesselspeicherException('nicht beschreibbar');
      await tester.tap(los.last);
      await warte(tester);

      expect(tester.takeException(), isNull);
      expect(arbeitet, findsNothing, reason: 'Sackgasse');
      expect(find.text(en('restoreFailed')), findsOneWidget);
      expect(find.text(en('restoreChecksum')), findsNothing,
          reason: 'die Pruefsumme stimmte — der Fehler lag am Geraet');

      // Die Woerter stehen noch im Feld: ein zweiter Druck genuegt.
      kern.wurfBeimWiederherstellen = null;
      await tester.tap(los.last);
      await warte(tester);
      expect(st.hatIdentitaet, isTrue);
      expect(find.text(en('restoreFailed')), findsNothing);
    });

    testWidgets('KLEMMT DER ORDNER, steht da, was hilft', (tester) async {
      await mitWoertern(tester);
      kern.wurfBeimWiederherstellen = const OrdnerFestException();
      await tester.tap(los.last);
      await warte(tester);
      expect(arbeitet, findsNothing, reason: 'Sackgasse');
      expect(find.text(en('n_sicher.ordnerFest')), findsOneWidget);
      expect(find.text(en('restoreFailed')), findsNothing);
      kern.wurfBeimWiederherstellen = null;
      await tester.tap(los.last);
      await warte(tester);
      expect(st.hatIdentitaet, isTrue);
    });

    testWidgets('AUCH EIN StateError haelt die Ansicht nicht fest',
        (tester) async {
      await mitWoertern(tester);
      kern.wurfBeimWiederherstellen =
          StateError('es gibt bereits eine Identitaet');
      await tester.tap(los.last);
      await warte(tester);
      expect(tester.takeException(), isNull);
      expect(arbeitet, findsNothing, reason: 'Sackgasse');
      expect(find.text(en('restoreFailed')), findsOneWidget);
    });
  });

  group('ALLES LOESCHEN', () {
    final loeschen = find.text(en('delete').toUpperCase());

    Future<void> zurRueckfrage(WidgetTester tester) async {
      kern.simulateExistingIdentity = true;
      await starte(tester);
      await tester.tap(find.text(en('navSet').toUpperCase()));
      await warte(tester);
      final knopf = find.text(en('panic'));
      await tester.ensureVisible(knopf);
      await warte(tester);
      await tester.tap(knopf);
      await warte(tester);
      expect(loeschen, findsOneWidget);
    }

    testWidgets('BRICHT ES AB, sagt die App es und bietet es noch einmal an',
        (tester) async {
      await zurRueckfrage(tester);
      expect(find.text(en('wipeFailed')), findsNothing);
      kern.wurfBeimLoeschen =
          const SchluesselspeicherException('nicht loeschbar');
      await tester.tap(loeschen);
      await warte(tester);

      expect(tester.takeException(), isNull);
      expect(arbeitet, findsNothing, reason: 'Sackgasse');
      expect(find.text(en('wiped')), findsNothing,
          reason: '"Alles gelöscht" waere gelogen');
      expect(find.text(en('wipeFailed')), findsOneWidget);

      kern.wurfBeimLoeschen = null;
      await tester.tap(loeschen);
      await warte(tester);
      expect(find.text(en('wiped')), findsOneWidget);
      expect(kern.geloescht, 2);
    });

    for (final (name, stoere) in <(String, void Function())>[
      ('Datenbank oder Dateien',
          () => kern.wurfBeimLoeschen = const BrowserDateienNochDa('IndexedDB')),
      ('Fachdatei', () => st = AppState(kern, tresor: _klemmenderTresor())),
    ]) {
      testWidgets('IM BROWSER BLEIBT ETWAS LIEGEN ($name): kein Erfolg, der Dialog sagt es',
          (tester) async {
        imBrowserFuerTests = true;
        addTearDown(() => imBrowserFuerTests = null);
        final vorher = st;
        stoere();
        if (!identical(vorher, st)) vorher.dispose();
        await zurRueckfrage(tester);
        await tester.tap(loeschen);
        await warte(tester);
        expect(tester.takeException(), isNull);
        expect(find.text(en('wiped')), findsNothing, reason: 'es liegt noch etwas da');
        expect(find.text(en('n_browser.dateienNochDa')), findsOneWidget);
        expect(loeschen, findsOneWidget, reason: 'von hier geht es noch einmal');
        expect(st.hatIdentitaet, isFalse);
        if (kern.wurfBeimLoeschen == null) return;
        kern.wurfBeimLoeschen = null;
        await tester.tap(loeschen);
        await warte(tester);
        expect(find.text(en('wiped')), findsOneWidget);
        expect(find.text(en('n_browser.dateienNochDa')), findsNothing);
      });
    }

    testWidgets('BLEIBT EINE DATEI LIEGEN, sagt die App es', (tester) async {
      st.dispose();
      st = AppState(kern, tresor: _klemmenderTresor());
      await zurRueckfrage(tester);
      await tester.tap(loeschen);
      await warte(tester);
      expect(find.text(en('wiped')), findsOneWidget);
      expect(find.text(en('n_notfall.restBlieb')), findsOneWidget);
      await warte(tester, 9000);
    });

    testWidgets('ohne den Knopf (Panik-Wort, Fernloeschung) sagt sie nichts',
        (tester) async {
      st.dispose();
      st = AppState(kern, tresor: _klemmenderTresor());
      await zurRueckfrage(tester);
      final fertig = st.allesLoeschen();
      await warte(tester);
      await fertig;
      await warte(tester);
      expect(st.tresor!.restGeblieben, isTrue, reason: 'Voraussetzung');
      expect(st.hatIdentitaet, isFalse);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text(en('n_notfall.restBlieb')), findsNothing);
    });

    testWidgets('DOPPELKLICK: einmal geloescht', (tester) async {
      await zurRueckfrage(tester);
      await tester.tap(loeschen);
      await tester.tap(loeschen, warnIfMissed: false);
      await warte(tester);
      expect(tester.takeException(), isNull);
      expect(kern.geloescht, 1);
      expect(find.text(en('wiped')), findsOneWidget);
    });
  });
}
