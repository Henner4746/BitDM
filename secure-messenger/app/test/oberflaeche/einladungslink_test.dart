// einladungslink_test.dart — ein Einladungslink oeffnet "Kontakt hinzufuegen"
// (Paket "einladungslink_app", Dezember 2026).
//
// WAS FESTGENAGELT WIRD
//
//   * Der Link fuellt das Feld vor und fuegt NIE von selbst hinzu: erst
//     "Anfrage senden" fragt an.
//   * Gesperrt oder ohne Identitaet wartet er, bis die App offen bzw.
//     eingerichtet ist, und unterbricht die zwoelf Woerter nicht.
//   * Vor der Sperre steht nur, DASS ein Link wartet, nicht die ID.
//   * Nach dem Loeschen der Identitaet wartet nichts mehr.
//
// Wie ein Link hereinkommt (Startargumente, Web-Adresse, Android-Kanal):
// test/core/einladung_eingang_test.dart.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/adress_wechsel.dart';
import 'package:bitdm/core/einladung.dart';
import 'package:bitdm/core/einladung_eingang.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/woerter_probe_hilfe.dart';

class FakeBasis implements SecretStore {
  Uint8List? inhalt = Uint8List.fromList(List.generate(16, (i) => i + 7));
  @override
  Future<Uint8List?> read() async => inhalt;
  @override
  Future<void> write(Uint8List e) async => inhalt = e;
  @override
  Future<void> delete() async => inhalt = null;
}

class FakeAblage implements SchluesselAblage {
  final Map<String, String> daten = {};
  @override
  Future<String?> lies(String k) async => daten[k];
  @override
  Future<void> schreibe(String k, String v) async => daten[k] = v;
  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

const echtes = 'Kupfer-Regen-Turm-Zaun-9042';

/// Eine ID, die der Uebungskern annimmt und die noch niemand hat.
const neu = 'abcdefghijklmnopqrstuvwxyz0123456789';

void main() {
  late Directory verzeichnis;
  late AppState st;
  late Einladungseingang eingang;
  const einladungsKanal = MethodChannel('bitdm/einladung');
  // Als Getter: das Binding gibt es erst, wenn testWidgets laeuft.
  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final formatiert = adresseFormatiert(neu);

  String en(String k) => textFuer('en', k, telefon: true);

  /// Mit Identitaet und Tresor, damit sich die App sperren laesst.
  AppState mitIdentitaet() {
    final kern = FakeMessengerCore()..simulateExistingIdentity = true;
    final ablage = FakeAblage();
    return AppState(
      kern,
      tresor: VaultSecretStore(
        datei: vaultDateiIn(verzeichnis.path),
        basis: FakeBasis(),
        jetzt: () => 1000,
      ),
      ablagen: (_) => ablage,
    );
  }

  setUp(() {
    bote().setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    verzeichnis = Directory.systemTemp.createTempSync('bitdm-einladung');
    eingang = Einladungseingang();
  });

  tearDown(() {
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    bote().setMockMethodCallHandler(einladungsKanal, null);
    st.dispose();
    try {
      verzeichnis.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Future<void> starte(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() => st.boot());
    await tester.pumpWidget(BitApp(state: st, einladungen: eingang));
    await warte(tester);
  }

  /// Das Eingabefeld, in dem [text] steht.
  Finder feldMit(String text) => find.byWidgetPredicate(
      (w) => w is TextField && w.controller?.text == text);

  bool istKontakt(String id) =>
      st.kontakte.any((k) => k.id.toLowerCase() == id);

  /// Bestaetigte Kontakte und eigene Anfragen — was die App selbst angelegt
  /// haben kann. OHNE die eingehenden: der Uebungskern meldet 1,3 s nach dem
  /// Verbinden von sich aus eine, in echter Zeit, und auf einem langsamen
  /// Rechner fiel sie mitten in den Test (3 statt 2 Kontakte, 21.12.2026).
  int selbstHinzugefuegt() =>
      st.aktiveKontakte.length + st.eigeneAnfragen.length;

  testWidgets('OFFENE APP: der Link fuellt das Feld vor und fuegt NICHTS hinzu',
      (tester) async {
    st = mitIdentitaet();
    await starte(tester);
    final vorher = selbstHinzugefuegt();

    eingang.nimmLink(einladungsAppLink(neu));
    await warte(tester);

    expect(find.text(en('addTitle').toUpperCase()), findsOneWidget);
    expect(feldMit(formatiert), findsOneWidget);
    expect(find.text(en('einladungslink_app.vorausgefuellt')), findsOneWidget);
    expect(istKontakt(neu), isFalse,
        reason: 'ein Link darf niemanden von selbst anfragen');
    expect(selbstHinzugefuegt(), vorher);

    // Erst "Anfrage senden" fragt an — mit genau der ID aus dem Link.
    await tester.tap(find.text(en('sendReq').toUpperCase()));
    await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 50)));
    await warte(tester);
    expect(istKontakt(neu), isTrue);
    expect(find.text(en('einladungslink_app.vorausgefuellt')), findsNothing,
        reason: 'nach dem Senden spricht der Ergebnis-Kasten');
    // Der Uebungskern nimmt nach 1,2 s von selbst an.
    await tester.pump(const Duration(seconds: 2));
  });

  // Browserpruefung vom 22.12.2026: im ersten Tab erledigt, im zweiten "Hier
  // benutzen" gedrueckt, und "Kontakt hinzufuegen" ging mit jemandem auf, der
  // laengst Kontakt war.
  testWidgets('SCHON KONTAKT: der Link oeffnet den Chat statt "Kontakt hinzufuegen"',
      (tester) async {
    st = mitIdentitaet();
    await starte(tester);
    final da = st.aktiveKontakte.first.id;
    eingang.nimmLink(einladungsAppLink(da));
    await warte(tester);
    expect(find.text(en('addTitle').toUpperCase()), findsNothing);
    expect(st.offeneUnterhaltung, da);
    expect(eingang.wartend, isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  // Im Browser aendert sich dabei nur, was hinter dem # steht. Flutter reicht
  // es als Weg weiter; bis 22.12.2026 warf der Navigator daran ("Null check
  // operator used on a null value"), und der Link war weg.
  testWidgets('BROWSER, OFFENER TAB: ein neuer Link hinter dem # kommt an',
      (tester) async {
    st = mitIdentitaet();
    final horcher = AdressWechsel(eingang.nimmId);
    tester.binding.addObserver(horcher);
    addTearDown(() => tester.binding.removeObserver(horcher));
    await starte(tester);

    await tester.binding.handlePushRoute('add=$neu');
    await warte(tester);
    expect(tester.takeException(), isNull);
    expect(feldMit(formatiert), findsOneWidget);
    expect(istKontakt(neu), isFalse);

    // Alles andere hinter dem # bewirkt nichts, auch keinen Fehler.
    for (final weg in ['', '/', 'quatsch', 'add=', '/?mehr=1']) {
      await tester.binding.handlePushRoute(weg);
      await warte(tester);
      expect(tester.takeException(), isNull, reason: weg);
    }
    expect(eingang.wartend, isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('EIN NAME FUER DIE ID DAVOR geht nicht auf die aus dem Link ueber',
      (tester) async {
    st = mitIdentitaet();
    await starte(tester);
    final name = find.byKey(const ValueKey('neuer-name'));
    eingang.nimmLink(einladungsAppLink('zyxwvutsrqponmlkjihgfedcba9876543210'));
    await warte(tester);
    await tester.enterText(name, 'Oma Erna');
    await tester.pump();

    eingang.nimmLink(einladungsAppLink(neu));
    await warte(tester);
    expect(feldMit(formatiert), findsOneWidget);
    expect(tester.widget<TextField>(name).controller!.text, isEmpty,
        reason: 'wer den Link geschickt hat, hiesse sonst "Oma Erna"');
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('ANDROID: der Link vom Start kommt ueber den Kanal',
      (tester) async {
    String? link = einladungsLink(neu);
    bote().setMockMethodCallHandler(einladungsKanal, (aufruf) async {
      if (aufruf.method != 'holeLink') return null;
      final l = link;
      link = null;
      return l;
    });
    st = mitIdentitaet();
    await starte(tester);

    expect(feldMit(formatiert), findsOneWidget);
    expect(istKontakt(neu), isFalse);
    // Der Uebungskern verbindet mit Verzoegerung (connect, 0,9 s).
    await tester.pump(const Duration(seconds: 2));
  });

  for (final plattform in const [TargetPlatform.linux, TargetPlatform.windows]) {
    testWidgets('${plattform.name}: EIN ZWEITER START mit Link landet im offenen '
        'Fenster', (tester) async {
      // Der zweite Prozess reicht den Link nur weiter und endet; das
      // Startprogramm stoesst mit 'neu' an (linux/runner/einladung_kanal.cc,
      // windows/runner/einladung_kanal.cpp).
      debugDefaultTargetPlatformOverride = plattform;
      try {
        String? link;
        bote().setMockMethodCallHandler(einladungsKanal, (aufruf) async {
          if (aufruf.method != 'holeLink') return null;
          final l = link;
          link = null;
          return l;
        });
        st = mitIdentitaet();
        await starte(tester);
        expect(feldMit(formatiert), findsNothing);

        link = einladungsAppLink(neu);
        await bote().handlePlatformMessage(
            einladungsKanal.name,
            einladungsKanal.codec.encodeMethodCall(const MethodCall('neu')),
            (_) {});
        await warte(tester);
        expect(feldMit(formatiert), findsOneWidget);
        expect(istKontakt(neu), isFalse);
        await tester.pump(const Duration(seconds: 2));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets('GESPERRT: der Link wartet bis nach dem Entsperren, ohne die ID',
      (tester) async {
    st = mitIdentitaet();
    await starte(tester);
    await tester.runAsync(() => st.fuegePasswortHinzu(echtes));
    await warte(tester);
    await tester.runAsync(() => st.sperreWieder());
    await warte(tester);
    expect(find.text('LOCKED'), findsOneWidget);

    eingang.nimmLink(einladungsAppLink(neu));
    await warte(tester);

    expect(find.text('LOCKED'), findsOneWidget,
        reason: 'ein Link darf die Sperre nicht umgehen');
    expect(find.text(en('einladungslink_app.wartetSperre')), findsOneWidget);
    expect(feldMit(formatiert), findsNothing);
    expect(find.textContaining(formatiert.substring(0, 9)), findsNothing,
        reason: 'vor der Sperre steht nicht, wen jemand anfragen will');
    expect(eingang.wartend, neu);

    expect(await tester.runAsync(() => st.entsperreMitPasswort(echtes)),
        isTrue);
    await warte(tester);

    expect(feldMit(formatiert), findsOneWidget);
    expect(find.text(en('einladungslink_app.wartetSperre')), findsNothing);
    expect(eingang.wartend, isNull, reason: 'genau einmal, nicht bei jedem Entsperren');
    expect(istKontakt(neu), isFalse);
  });

  testWidgets(
      'OHNE IDENTITAET: der Link vom Start wartet bis nach dem Einrichten '
      'und unterbricht die zwoelf Woerter nicht', (tester) async {
    st = AppState(FakeMessengerCore());
    eingang.nimmId(idAusStartargumenten([einladungsAppLink(neu)]));
    await starte(tester);

    expect(find.text(en('einladungslink_app.wartetEinrichtung')),
        findsOneWidget);

    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('I WROTE THEM DOWN'), findsOneWidget,
        reason: 'die zwoelf Woerter bleiben stehen');
    expect(feldMit(formatiert), findsNothing);

    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(feldMit(formatiert), findsNothing,
        reason: 'auch das Absichern wird nicht unterbrochen');
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await warte(tester);

    expect(feldMit(formatiert), findsOneWidget);
    expect(find.text(en('einladungslink_app.vorausgefuellt')), findsOneWidget);
    expect(istKontakt(neu), isFalse);
    // Der Uebungskern verbindet nach dem Anlegen mit Verzoegerung.
    await tester.pump(const Duration(seconds: 2));
  });

  // iPhone (das BitDM vom Home-Bildschirm kennt die Einladung aus Safari
  // nicht), PC, oder nach dem Installieren nicht zurueckgefunden: der Link
  // liegt nur in der Zwischenablage.
  group('ICH HABE EINE EINLADUNG', () {
    /// Was die Zwischenablage hergibt; null wirft, wie im Browser, wenn der
    /// Mensch das Lesen ablehnt.
    void ablage(String? text) {
      bote().setMockMethodCallHandler(SystemChannels.platform, (aufruf) async {
        if (aufruf.method != 'Clipboard.getData') return null;
        if (text == null) throw PlatformException(code: 'paste_fail');
        return <String, dynamic>{'text': text};
      });
      addTearDown(() => bote()
          .setMockMethodCallHandler(SystemChannels.platform, null));
    }

    final knopf = find.byKey(const ValueKey('onboard-einladung'));
    Finder verweis() =>
        find.text(en('n_einladen.habeEinladung').toUpperCase());

    testWidgets('liest erst auf Tipp und wartet dann wie ein Link',
        (tester) async {
      var gelesen = 0;
      st = AppState(FakeMessengerCore());
      await starte(tester);
      bote().setMockMethodCallHandler(SystemChannels.platform, (aufruf) async {
        if (aufruf.method != 'Clipboard.getData') return null;
        gelesen++;
        return <String, dynamic>{
          'text': 'Schreib mir auf BitDM: ${einladungsLink(neu)}&n=Ben.'
        };
      });
      addTearDown(() => bote()
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await warte(tester);
      expect(knopf, findsOneWidget);
      expect(gelesen, 0, reason: 'die Zwischenablage nie von selbst lesen');

      await tester.tap(verweis());
      await warte(tester);
      expect(gelesen, 1);
      expect(eingang.wartend, neu);
      expect(find.text(en('einladungslink_app.wartetEinrichtung')),
          findsOneWidget);
      expect(find.text(en('n_einladen.einladungGenommen')), findsOneWidget);
      expect(knopf, findsNothing, reason: 'eine Einladung ist ja da');
      expect(find.textContaining(formatiert.substring(0, 9)), findsNothing);
    });

    for (final (name, text) in [
      ('leer', ''),
      ('etwas anderes', 'Milch, Brot, Eier'),
      ('Lesen abgelehnt', null),
    ]) {
      testWidgets('$name: der Hinweis sagt, was zu tun ist', (tester) async {
        st = AppState(FakeMessengerCore());
        await starte(tester);
        ablage(text);

        await tester.tap(verweis());
        await warte(tester);
        expect(eingang.wartend, isNull);
        expect(find.text(en('n_einladen.keineEinladungInAblage')),
            findsOneWidget);
        expect(knopf, findsOneWidget, reason: 'noch einmal versuchen');
      });
    }

    for (final sprache in ['de', 'en']) {
      testWidgets('$sprache, 360x640, Schrift 2.0: kein Überlauf',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        st = AppState(FakeMessengerCore());
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.runAsync(() => st.boot());
        await tester.runAsync(() async => st.setzeEinstellungen(
            st.einstellungen.copyWith(sprache: sprache)));
        await tester.pumpWidget(BitApp(state: st, einladungen: eingang));
        await warte(tester);
        ablage(einladungsLink(neu));

        final wort = find.text(
            textFuer(sprache, 'n_einladen.habeEinladung', telefon: true)
                .toUpperCase());
        await tester.ensureVisible(wort);
        await tester.pump();
        expect(tester.getTopLeft(wort).dx, lessThan(30),
            reason: 'links am Rand, wie der Text darüber');
        await tester.tap(wort);
        await warte(tester);
        expect(eingang.wartend, neu);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('"Einfügen" bleibt nicht stumm, wenn das Lesen abgelehnt wird',
        (tester) async {
      st = mitIdentitaet();
      await starte(tester);
      eingang.nimmLink(einladungsAppLink(neu));
      await warte(tester);
      ablage(null);
      await tester.tap(find.text(en('paste').toUpperCase()));
      await warte(tester);
      expect(find.text(en('qr_am_pc.keineIdInAblage')), findsOneWidget);
      // Der Uebungskern verbindet mit Verzoegerung (connect, 0,9 s).
      await tester.pump(const Duration(seconds: 2));
    });
  });

  // Den Link kann die blockierte Person selbst geschickt haben. Bis
  // 21.12.2026 hob "Anfrage senden" die Blockierung dann still auf.
  testWidgets('BLOCKIERTE ID IM LINK: Hinweis, Rueckfrage, und Abbrechen laesst sie',
      (tester) async {
    st = mitIdentitaet();
    await starte(tester);
    await tester.runAsync(() => st.blockiere(neu));
    await warte(tester);

    eingang.nimmLink(einladungsAppLink(neu));
    await warte(tester);

    expect(feldMit(formatiert), findsOneWidget);
    expect(find.text(en('blockieren.einladungBlockiert')), findsOneWidget);
    expect(find.text(en('einladungslink_app.vorausgefuellt')), findsNothing);

    await tester.tap(find.text(en('sendReq').toUpperCase()));
    await warte(tester);
    expect(find.byKey(const ValueKey('blockiert-hinzufuegen-frage')),
        findsOneWidget);
    await tester.tap(find.text(en('cancel')).last);
    await warte(tester);

    expect(st.istBlockiert(neu), isTrue);
    expect(istKontakt(neu), isFalse, reason: 'abgebrochen und doch angefragt');
  });

  testWidgets('KAPUTTER LINK: der Hinweis sagt es, bevor jemand sendet',
      (tester) async {
    st = mitIdentitaet();
    await starte(tester);

    eingang.nimmLink('bitdm://add/abcd1234');
    await warte(tester);

    expect(feldMit(adresseFormatiert('abcd1234')), findsOneWidget);
    expect(find.text(en('einladungslink_app.linkKaputt')), findsOneWidget);
    expect(find.text(en('einladungslink_app.vorausgefuellt')), findsNothing);

    // Steht etwas anderes im Feld, gilt der Hinweis nicht mehr.
    await tester.enterText(feldMit(adresseFormatiert('abcd1234')), neu);
    await tester.pump();
    expect(find.text(en('einladungslink_app.linkKaputt')), findsNothing);
  });

  testWidgets('NACH DEM LOESCHEN wartet kein Link mehr', (tester) async {
    st = mitIdentitaet();
    await starte(tester);
    await tester.runAsync(() => st.fuegePasswortHinzu(echtes));
    await warte(tester);
    await tester.runAsync(() => st.sperreWieder());
    await warte(tester);
    eingang.nimmLink(einladungsAppLink(neu));
    await warte(tester);
    expect(eingang.wartend, neu);

    await tester.runAsync(() => st.allesLoeschen());
    await warte(tester);

    expect(st.hatIdentitaet, isFalse);
    expect(eingang.wartend, isNull,
        reason: 'eine geloeschte App soll aussehen wie frisch installiert');
    expect(find.text(en('einladungslink_app.wartetEinrichtung')), findsNothing);
  });
}
