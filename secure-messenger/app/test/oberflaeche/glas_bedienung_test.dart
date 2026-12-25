// glas_bedienung_test.dart — das Thema "Liquid Glass" auf Mac und iPhone, bedient statt
// angesehen: mit Fingertipp, Tastatur und Vorlesefunktion.
//
// JEDER DIESER FAELLE GING SCHON EINMAL SCHIEF (gefunden am 25.12.2026), und kein Test sah
// es: das Mikrofon hatte seinen Namen und nahm keinen Tipp an.

import 'dart:async';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/dateien.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/feldnamen.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/lock/key_vault.dart' show KeySlot, UnlockFactorKind;
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/messenger_core.dart'
    show AnhangEintrag, AnhangZustand, ContactState, Message, MessageKind, MessageStatus;
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/esplora.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_bogen.dart';
import 'package:bitdm/oberflaeche/apple_halten.dart';
import 'package:bitdm/oberflaeche/apple_teile.dart';
import 'package:bitdm/oberflaeche/glas_ebene.dart';
import 'package:bitdm/oberflaeche/home.dart' show liesTag, liesUhr, planVorschlaege, tagText;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide showDialog;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/esplora_attrappe.dart';
import '../support/grosses_png.dart';
import '../support/hand_farben.dart';
import '../support/mac_farben.dart';
import '../support/uebungsverlauf.dart';
import '../support/woerter_probe_hilfe.dart';

class _Basis implements SecretStore {
  Uint8List? inhalt = Uint8List.fromList(List.generate(16, (i) => i + 3));
  @override
  Future<Uint8List?> read() async => inhalt;
  @override
  Future<void> write(Uint8List e) async => inhalt = e;
  @override
  Future<void> delete() async => inhalt = null;
}

class _Ablage implements SchluesselAblage {
  final Map<String, String> daten = {};

  /// Wie oft jemand das Fach lesen wollte: dann fragt iOS nach dem Gesicht.
  int gelesen = 0;
  bool verweigert = false;

  @override
  Future<String?> lies(String k) async {
    gelesen++;
    return verweigert ? null : daten[k];
  }

  @override
  Future<void> schreibe(String k, String v) async => daten[k] = v;
  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

class _Wahl extends DateiWahl {
  int geschlossen = 0;
  @override
  Future<GewaehlteDatei?> waehlen() async => null;
  @override
  Future<void> gibFrei(String zettel) async {}
  @override
  Future<bool> oeffne(String pfad, {String? name}) async => true;
  @override
  Future<void> schliesse() async => geschlossen++;
}

/// Ein Kern, dessen Loeschen auf [beimLoeschen] wartet.
class _Kern extends FakeMessengerCore {
  Completer<void>? beimLoeschen;
  @override
  Future<void> wipeEverything() async {
    await beimLoeschen?.future;
    return super.wipeEverything();
  }
}

const _hand = Size(402, 874), _mac = Size(1280, 800);

void main() {
  late AppState st;
  late _Kern kern;
  late _Ablage ablage;
  late _Wahl wahl;
  final sprache = <String>[];

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> auf(WidgetTester tester, Future<void> Function() pruefe,
      {TargetPlatform wo = TargetPlatform.iOS,
      Size? groesse,
      bool voll = true,
      bool neu = false,
      bool sperre = false,
      Future<void> Function()? vorher}) async {
    final hand = wo == TargetPlatform.iOS;
    final dir = Directory.systemTemp.createTempSync('bitdm-glas-hand');
    sprache.clear();
    ablage = _Ablage();
    wahl = _Wahl();
    Glas.instanz = Glas();
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final kanaele = <MethodChannel, Future<Object?>? Function(MethodCall)?>{
      const MethodChannel('bitdm/glas'): (c) async =>
          c.method == 'stand' || c.method == 'setze' ? (hand ? handStand() : macStand()) : null,
      const MethodChannel('bitdm/fenster'): (_) async => false,
      SystemChannels.platform_views: (_) async => null,
      const MethodChannel('bitdm/sprache'): (c) async {
        sprache.add(c.method);
        switch (c.method) {
          case 'verfuegbar' || 'starte':
            return true;
          case 'rechte':
            return 'ja';
          case 'stoppe':
            final f = File('${dir.path}/aufnahme.m4a')..writeAsBytesSync(List.filled(2048, 1));
            return {'pfad': f.path, 'ms': 3000};
        }
        return null;
      },
    };
    for (final MapEntry(:key, :value) in kanaele.entries) {
      bote.setMockMethodCallHandler(key, value);
    }
    kern = _Kern()..simulateExistingIdentity = !neu;
    st = AppState(kern,
        dateien: wahl,
        tresor: sperre
            ? VaultSecretStore(datei: vaultDateiIn(dir.path), basis: _Basis(), jetzt: () => 1000)
            : null,
        ablagen: (_) => ablage)
      ..walletAblage = SpeicherWalletAblage();
    debugDefaultTargetPlatformOverride = wo;
    try {
      final quer = groesse != null && groesse.width > groesse.height;
      final rand = !hand
          ? FakeViewPadding.zero
          : quer
              ? const FakeViewPadding(left: 59, right: 59, bottom: 21)
              : const FakeViewPadding(top: 62, bottom: 34);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = groesse ?? (hand ? _hand : _mac)
        ..padding = rand
        ..viewPadding = rand;
      addTearDown(tester.view.reset);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.runAsync(() => Glas.instanz.frage());
      await tester.runAsync(() async {
        await st.boot();
        await st.setzeEinstellungen(st.einstellungen
            .copyWith(thema: 'liquidGlass', sprache: 'de', entschluesseln: false));
        await vorher?.call();
      });
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);
      if (voll) {
        await tester.runAsync(() => Uebungsverlauf(st, kern).fuelle());
        await warte(tester);
      }
      await pruefe();
      await warte(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    } finally {
      debugDefaultTargetPlatformOverride = null;
      for (final k in kanaele.keys) {
        // Die Ansichten aus UIKit gehen erst nach dem letzten Bild weg.
        if (k != SystemChannels.platform_views) bote.setMockMethodCallHandler(k, null);
      }
      st.dispose();
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
    }
  }

  Future<void> tippe(WidgetTester tester, Finder was) async {
    await tester.tap(was, warnIfMissed: false);
    await warte(tester);
  }

  Finder mit(String k) => find.byKey(ValueKey(k));
  final zurueck = find.byWidgetPredicate((w) => w is GlasForm && w.zeichen == 'chevron.left');
  final ben = find.text('Ben Hartmann');
  final plus = find.byWidgetPredicate((w) =>
      w is Semantics &&
      w.properties.label == textFuer('de', 'barrierefreiheit_semantik.mehrAnhaengen'));

  bool versteckt(BuildContext c) {
    var v = false;
    c.visitAncestorElements((e) {
      if (e.widget case Offstage(offstage: true)) v = true;
      return !v;
    });
    return v;
  }

  /// Am unteren Rand: darueber liegt der Sprungknopf der Entwicklerfassung (home.dart).
  Future<void> tippeUnten(WidgetTester tester, String k) async {
    await tester.tapAt(tester.getRect(mit(k)).bottomCenter - const Offset(0, .4));
    await warte(tester);
  }

  for (final wo in [TargetPlatform.iOS, TargetPlatform.macOS]) {
    testWidgets('AUFNEHMEN UND SENDEN MIT DEM KNOPF [${wo.name}]', (tester) async {
      await auf(tester, wo: wo, () async {
        await tippe(tester, ben.first);
        expect(st.spracheMoeglich, isTrue);
        await tippeUnten(tester, 'mikro-bereit');
        expect(sprache, containsAllInOrder(['rechte', 'starte']));
        expect(mit('mikro-laeuft'), findsOneWidget);
        await tippeUnten(tester, 'mikro-laeuft');
        for (var i = 0; i < 4; i++) {
          await warte(tester);
        }
        expect(sprache, contains('stoppe'), reason: 'gesendet');
        expect(mit('mikro-laeuft'), findsNothing);
      });
    });

    testWidgets('VORGELESEN WIRD VON OBEN: Kopf, Nachrichten, Schreibzeile [${wo.name}]',
        (tester) async {
      final griff = tester.ensureSemantics();
      await auf(tester, wo: wo, () async {
        await tippe(tester, ben.first);
        final folge = [
          for (final n in tester.semantics.simulatedAccessibilityTraversal())
            n.getSemanticsData().label.replaceAll('\n', '|'),
        ];
        int stelle(bool Function(String) was) => folge.lastIndexWhere(was);
        final infos = stelle((l) => l == 'Infos zum Chat');
        final nachricht = folge.indexWhere((l) => l.contains('Bis morgen um zehn!') && l.contains('|'));
        final plus = stelle((l) => l == textFuer('de', 'barrierefreiheit_semantik.mehrAnhaengen'));
        expect(infos, greaterThanOrEqualTo(0), reason: '$folge');
        expect(infos, lessThan(nachricht), reason: '$folge');
        expect(nachricht, lessThan(plus), reason: '$folge');
        if (wo == TargetPlatform.iOS) expect(folge.first, 'Zurück', reason: '$folge');
      });
      griff.dispose();
    });
  }

  for (final groesse in const [_hand, Size(375, 667), Size(667, 375), Size(874, 402)]) {
    testWidgets('GEDRUECKT HALTEN VERDECKT NICHTS auf ${groesse.width.toInt()}x${groesse.height.toInt()}: '
        'was man haelt, steht frei zwischen Reaktionen und Befehlen', (tester) async {
      await auf(tester, groesse: groesse, () async {
        Future<void> pruefe(RenderAbzug was, {required bool reaktionen}) async {
          final vorher = was.lage;
          await tester.longPressAt(vorher.center);
          await warte(tester);
          expect(mit('maus-menue'), findsOneWidget, reason: '$vorher');
          final tafeln = [
            for (final e in find.byType(GlasTafel).evaluate()) tester.getRect(find.byWidget(e.widget)),
          ];
          expect(tafeln, hasLength(reaktionen ? 2 : 1));
          final bild = tester.getRect(find.byWidgetPredicate((w) =>
              '${w.runtimeType}' == '_Karte' ||
              w is CustomPaint && '${w.painter.runtimeType}' == '_Bild'));
          // Eine Zeile der Liste wird schmaler, nie kleiner: der Name bleibt lesbar.
          if (!reaktionen) expect(bild.height, vorher.height);
          final schirm = Offset.zero & groesse;
          for (final (i, r) in [bild, ...tafeln].indexed) {
            expect(schirm.contains(r.topLeft) && schirm.contains(r.bottomRight), isTrue, reason: '$i: $r');
            for (final (j, q) in [bild, ...tafeln].indexed) {
              if (j > i) expect(r.deflate(1).overlaps(q), isFalse, reason: '$i $r und $j $q');
            }
          }
          // Wieder zu, und es steht, wo es stand.
          await tester.tapAt(Offset(groesse.width - 3, groesse.height - 3));
          await warte(tester);
          expect(mit('maus-menue'), findsNothing);
          expect(was.lage, vorher);
        }

        final id = st.aktiveKontakte.firstWhere((k) => st.spitznameVon(k.id) == 'Ben Hartmann').id;
        // Die Zeile muss unter dem Kopf hervorschauen.
        for (var i = 0; i < 40; i++) {
          final da = RenderAbzug.zu('chat-$id');
          if (da != null && da.lage.top > 120 && da.lage.bottom < groesse.height - 90) break;
          await tester.dragFrom(Offset(groesse.width - 90, groesse.height / 2), const Offset(0, -50));
          await tester.pump(const Duration(milliseconds: 400));
        }
        await pruefe(RenderAbzug.zu('chat-$id')!, reaktionen: false);
        await tippe(tester, ben.first);
        // Eine fremde und eine eigene.
        for (final ich in [false, true]) {
          final m = st.verlaufVon(id).lastWhere((m) =>
              m.isMine == ich && RenderAbzug.zu('nachricht-${m.id}') != null &&
              // Zwischen Kopf und Schreibzeile, dort trifft der Finger sie auch.
              Rect.fromLTRB(0, 124, groesse.width, groesse.height - 90)
                  .contains(RenderAbzug.zu('nachricht-${m.id}')!.lage.center));
          await pruefe(RenderAbzug.zu('nachricht-${m.id}')!, reaktionen: true);
        }
      });
    });
  }

  for (final wo in [TargetPlatform.iOS, TargetPlatform.macOS]) {
    testWidgets('DER VORLESEBAUM HAELT, wenn sich unter einem Blatt oder Chat etwas aendert [${wo.name}]',
        (tester) async {
      await auf(tester, wo: wo, () async {
        final id = st.aktiveKontakte.firstWhere((k) => st.spitznameVon(k.id) == 'Ben Hartmann').id;
        Future<void> unruhe(String was) async {
          for (var i = 0; i < 6; i++) {
            kern.simuliereNachricht(Message(
                id: '$was-$i', chatId: id, senderId: id, text: 'Neu $i', isMine: false,
                timestamp: DateTime.now().toUtc(), status: MessageStatus.delivered));
            if (wo == TargetPlatform.iOS) {
              tester.view.viewInsets = FakeViewPadding(bottom: i.isEven ? 300 : 0);
            } else {
              tester.view.physicalSize = Size(_mac.width - 7 * i, _mac.height);
            }
            await tester.pump(const Duration(milliseconds: 16));
            await tester.pump(const Duration(milliseconds: 200));
            expect(tester.takeException(), isNull, reason: '$was, $i');
          }
        }

        await tippe(tester, ben.first);
        await unruhe('Chat');
        await tippe(tester, find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == 'Infos zum Chat').first);
        expect(mit('blatt-schliessen'), findsOneWidget);
        await unruhe('Blatt');
        await tippe(tester, mit('blatt-schliessen'));
        await unruhe('danach');
      });
    });
  }

  testWidgets('AUS DER SUCHE IN DEN CHAT: die Tastatur geht zu, und nichts landet im Suchfeld',
      (tester) async {
    await auf(tester, () async {
      final feld = mit('suchfeld');
      await tester.showKeyboard(feld);
      await tester.enterText(feld, 'Ben');
      await warte(tester);
      expect(tester.testTextInput.isVisible, isTrue);
      await tippe(tester, ben.first);
      expect(mit('verlaufsliste'), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
      await tippe(tester, zurueck.last);
      // Dasselbe bei "Neu".
      await tester.showKeyboard(feld);
      await tippe(tester, mit('neu'));
      expect(tester.testTextInput.isVisible, isFalse);
    });
  });

  testWidgets('TAB BLEIBT IM CHAT, statt durch die verdeckte Liste zu wandern', (tester) async {
    await auf(tester, () async {
      await tippe(tester, ben.first);
      for (var i = 0; i < 40; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump(const Duration(milliseconds: 20));
        final da = FocusManager.instance.primaryFocus?.context;
        expect(da != null && versteckt(da), isFalse, reason: 'beim $i. Mal auf etwas Verdecktem');
      }
    });
  });

  testWidgets('AM MAC ERFAEHRT JEDES TEXTFELD, WIE ES HEISST', (tester) async {
    final griff = tester.ensureSemantics();
    await auf(tester, wo: TargetPlatform.macOS, () async {
      await tippe(tester, ben.first);
      final felder = Feldnamen.lies(tester.binding.renderViews.first);
      final namen = [for (var i = 2; i < felder.length; i += 3) felder[i]];
      expect(namen, containsAll([textFuer('de', 'search'), textFuer('de', 'message')]));
      // Und wo es liegt: der Mac findet es daran wieder.
      final i = namen.indexOf(textFuer('de', 'message')) * 3;
      final feld = tester.getRect(mit('schreibfeld'));
      expect(feld.inflate(4).contains(Offset(felder[i] as double, felder[i + 1] as double)), isTrue,
          reason: '$felder, das Feld liegt bei $feld');
    });
    griff.dispose();
  });

  testWidgets('EIN SATZ BEGINNT AUF DEM iPHONE GROSS', (tester) async {
    for (final (wo, wie) in [
      (TargetPlatform.iOS, TextCapitalization.sentences),
      (TargetPlatform.macOS, TextCapitalization.none),
    ]) {
      await auf(tester, wo: wo, () async {
        await tippe(tester, ben.first);
        expect(tester.widget<TextField>(mit('schreibfeld')).textCapitalization, wie);
      });
    }
  });

  testWidgets('SCHALTER SIND BEDIENBAR, auch fuer die Vorlesefunktion', (tester) async {
    final griff = tester.ensureSemantics();
    await auf(tester, groesse: const Size(402, 6000), voll: false, () async {
      await tippe(tester, mit('reiter-set'));
      var zahl = 0;
      for (final gruppe in ['privat', 'sicherung', 'chats', 'verbindung']) {
        await tippe(tester, mit('einst-$gruppe'));
        for (final n in tester.semantics.simulatedAccessibilityTraversal()) {
          final f = n.getSemanticsData().flagsCollection;
          if (f.isToggled == Tristate.none) continue;
          zahl++;
          expect(f.isEnabled, Tristate.isTrue, reason: n.getSemanticsData().label);
        }
        await tester.binding.handlePopRoute();
        await warte(tester);
      }
      expect(zahl, greaterThan(6));
    });
    griff.dispose();
  });

  testWidgets('SPERREN SCHLIESST DIE OFFENE DATEI', (tester) async {
    await auf(tester, sperre: true, voll: false,
        vorher: () => st.fuegePasswortHinzu('Kupfer-Regen-Turm-Zaun-9042'), () async {
      expect(wahl.geschlossen, 0);
      await tester.runAsync(st.sperreWieder);
      await warte(tester);
      expect(st.gesperrt, isTrue);
      expect(wahl.geschlossen, 1);
    });
  });

  testWidgets('ALLES LOESCHEN SCHLIESST SIE AUCH, bevor der Kern fertig ist', (tester) async {
    await auf(tester, voll: false, () async {
      await tester.runAsync(() async {
        kern.beimLoeschen = Completer<void>();
        final loeschen = st.allesLoeschen();
        expect(wahl.geschlossen, 1);
        kern.beimLoeschen!.complete();
        await loeschen;
      });
      await warte(tester);
      expect(st.hatIdentitaet, isFalse);
    });
  });

  for (final wo in [TargetPlatform.iOS, TargetPlatform.macOS]) {
    testWidgets('EIN BILD, DAS ENTPACKT ZU GROSS WAERE, WIRD NICHT ENTPACKT [${wo.name}]',
        (tester) async {
      final dir = Directory.systemTemp.createTempSync('bitdm-gross');
      addTearDown(() => dir.deleteSync(recursive: true));
      await auf(tester, wo: wo, () async {
        await tippe(tester, ben.first);
        final cid = st.offeneUnterhaltung!;
        final f = File('${dir.path}/x')..writeAsBytesSync(grossesPng(9000, 8000));
        kern.simuliereAnhang(
            Message(
                id: 'gross', chatId: cid, senderId: cid, text: 'flaeche.png',
                kind: MessageKind.anhang, isMine: false, timestamp: DateTime.now(),
                status: MessageStatus.delivered),
            AnhangEintrag(
                messageId: 'gross', chatId: cid, senderId: cid, name: 'flaeche.png',
                groesse: f.lengthSync(), zustand: AnhangZustand.da, pfad: f.path));
        await tester.runAsync(() => st.unterhaltungOeffnen(cid));
        final satz = find.descendant(
            of: mit('bild-gross'), matching: find.text(textFuer('de', 'imageUnreadable')));
        for (var i = 0; i < 40 && satz.evaluate().isEmpty; i++) {
          await warte(tester);
        }
        expect(satz, findsOneWidget);
      });
    });
  }

  testWidgets('FACE ID FRAGT BEIM OEFFNEN EINMAL VON SELBST, danach nur auf Tipp', (tester) async {
    void lebt(AppLifecycleState s) => tester.binding.handleAppLifecycleStateChanged(s);
    await auf(tester, sperre: true, voll: false, vorher: () async {
      await st.fuegePasswortHinzu('Kupfer-Regen-Turm-Zaun-9042');
      await st.bestaetigeMitPasswort('Kupfer-Regen-Turm-Zaun-9042');
      await st.fuegeBiometrieHinzu();
      await st.setzeSperrfrist(0);
    }, () async {
      Future<void> wegUndDa() async {
        lebt(AppLifecycleState.inactive);
        lebt(AppLifecycleState.hidden);
        lebt(AppLifecycleState.paused);
        await warte(tester);
        lebt(AppLifecycleState.hidden);
        lebt(AppLifecycleState.inactive);
        lebt(AppLifecycleState.resumed);
        await warte(tester);
      }

      // Abgebrochen: gesperrt bleibt es, ohne Vorwurf.
      ablage
        ..verweigert = true
        ..gelesen = 0;
      await wegUndDa();
      expect(st.gesperrt, isTrue);
      expect(ablage.gelesen, 1);
      expect(find.text(textFuer('de', 'unlockFailed')), findsNothing);
      // Der Dialog selbst macht BitDM kurz inaktiv. Danach fragt niemand noch einmal.
      lebt(AppLifecycleState.inactive);
      lebt(AppLifecycleState.resumed);
      await warte(tester);
      expect(ablage.gelesen, 1);
      // Beim naechsten Oeffnen wieder, und das richtige Gesicht oeffnet.
      ablage.verweigert = false;
      await wegUndDa();
      expect(ablage.gelesen, 2);
      expect(st.gesperrt, isFalse);
    });
  });

  for (final groesse in const [_hand, Size(375, 667), Size(667, 375), Size(874, 402)]) {
    testWidgets('AUF DER SPERRE SIEHT MAN, WAS MAN TIPPT: Feld, Meldung und Knopf ueber der Tastatur, '
        '${groesse.width.toInt()}x${groesse.height.toInt()}', (tester) async {
      await auf(tester, groesse: groesse, sperre: true, voll: false,
          vorher: () => st.fuegePasswortHinzu('Kupfer-Regen-Turm-Zaun-9042'), () async {
        await tester.runAsync(st.sperreWieder);
        await warte(tester);
        final feld = mit('sperre-passwort'), knopf = find.text('Entsperren');
        final quer = groesse.width > groesse.height;
        final frei = Rect.fromLTRB(0, 0, groesse.width, groesse.height - (quer ? 209 : 336));
        void passt(String wann, List<Finder> was) {
          for (final w in was) {
            final r = tester.getRect(w);
            expect(frei.contains(r.topLeft) && frei.contains(r.bottomRight), isTrue,
                reason: '$wann: $w bei $r, frei $frei');
          }
          expect(tester.getRect(was.first).bottom, lessThanOrEqualTo(tester.getRect(was.last).top));
        }

        await tester.showKeyboard(feld);
        tester.view.viewInsets = FakeViewPadding(bottom: quer ? 209 : 336);
        await warte(tester);
        expect(tester.testTextInput.isVisible, isTrue, reason: 'das Feld behaelt den Fokus');
        passt('getippt', [feld, knopf]);
        await tester.enterText(feld, 'falsch');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        final meldung = find.text(textFuer('de', 'unlockFailed'));
        for (var i = 0; i < 100 && meldung.evaluate().isEmpty; i++) {
          await warte(tester);
        }
        passt('gemeldet', [feld, meldung, knopf]);
        tester.view.resetViewInsets();
        await warte(tester);
        // Die lange Erklaerung steht hinter "Mehr erfahren".
        expect(mit('sperre-mehr-text'), findsNothing);
        await tester.ensureVisible(mit('sperre-mehr'));
        await tippe(tester, mit('sperre-mehr'));
        expect(mit('sperre-mehr-text'), findsOneWidget);
      });
    });
  }

  testWidgets('DIE WALLET AUF DEM iPHONE: Netz waehlen, anlegen, Guthaben, senden', (tester) async {
    final netz = EsploraAttrappe()..echo = true;
    await auf(tester, voll: false, vorher: () async {
      st
        ..walletAblage = SpeicherWalletAblage()
        ..walletZugang = (_) => netz;
    }, () async {
      final laeuft = find.byKey(const ValueKey('wallet-seite'));
      await tippe(tester, mit('reiter-set'));
      await tester.ensureVisible(mit('wallet-zeile'));
      await tippe(tester, mit('wallet-zeile'));
      expect(laeuft, findsOneWidget);
      Future<void> druecke(Finder f) async {
        await tester.ensureVisible(f);
        await warte(tester);
        await tippe(tester, f);
      }

      final anlegen = find.text(textFuer('de', 'walletCreate'));
      // Echtes Geld nur mit dem Schalter.
      await druecke(mit('wallet-wahl-${BitcoinNetz.mainnet.code}'));
      await druecke(anlegen);
      expect(st.wallet, isNull);
      expect(mit('wallet-mainnet-ok'), findsOneWidget);
      await druecke(mit('wallet-wahl-${BitcoinNetz.regtest.code}'));
      expect(mit('wallet-mainnet-ok'), findsNothing);
      await druecke(anlegen);
      expect(st.wallet, isNotNull);
      await tippe(tester, find.text(textFuer('de', 'walletWordsDone')));

      final a0 = st.wallet!.adresse(0, 0);
      netz.anzahl[a0] = 1;
      netz.muenzen[a0] = [Utxo('11' * 32, 0, 25000000, true)];
      await druecke(mit('wallet-aktualisieren'));
      await warte(tester);
      expect(tester.widget<Text>(mit('wallet-guthaben')).data, '0.25 BTC');

      await tester.ensureVisible(mit('wallet-senden-ziel'));
      await tester.enterText(mit('wallet-senden-ziel'), 'keine Adresse');
      await druecke(find.text(textFuer('de', 'walletPrepare')));
      expect(mit('wallet-senden-fehler'), findsOneWidget);
      expect(tester.widget<TextField>(mit('wallet-senden-ziel')).controller!.text, 'keine Adresse');
      await druecke(find.text(textFuer('de', 'walletSendAll')));
      expect(tester.widget<TextField>(mit('wallet-senden-betrag')).enabled, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  for (final wo in [TargetPlatform.iOS, TargetPlatform.macOS]) {
    testWidgets('ECHTES GELD UND DAS LOESCHEN DER WALLET VERLANGEN DAS PASSWORT [${wo.name}]',
        (tester) async {
      const passwort = 'Kupfer-Regen-Turm-Zaun-9042';
      const ziel = 'bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu';
      final netz = EsploraAttrappe()..echo = true;
      final hand = wo == TargetPlatform.iOS;
      await auf(tester, wo: wo, voll: false, sperre: true, vorher: () async {
        st.walletZugang = (_) => netz;
        await st.fuegePasswortHinzu(passwort);
        await st.legeWalletAn(BitcoinNetz.mainnet);
        final a0 = st.wallet!.adresse(0, 0);
        netz.anzahl[a0] = 1;
        netz.muenzen[a0] = [Utxo('11' * 32, 0, 25000000, true)];
        await st.aktualisiereWallet();
      }, () async {
        Future<void> druecke(Finder f) async {
          await tester.ensureVisible(f);
          await warte(tester);
          await tippe(tester, f);
        }

        final titel = find.text(textFuer('de', 'freshAuthTitle'));
        // Auf dem iPhone ein Blatt mit X und Haken, am Mac eine Rueckfrage.
        Future<void> brichAb() => tippe(tester,
            hand ? find.bySemanticsLabel(textFuer('de', 'cancel')).last
                 : find.text(textFuer('de', 'cancel')).last);

        await tippe(tester, mit('reiter-set'));
        await druecke(mit('wallet-zeile'));
        await tester.ensureVisible(mit('wallet-senden-ziel'));
        await tester.enterText(mit('wallet-senden-ziel'), ziel);
        await tester.enterText(mit('wallet-senden-betrag'), '0.001');
        await druecke(find.text(textFuer('de', 'walletPrepare')));
        await tippe(tester, mit('wallet-jetzt-senden'));

        expect(titel, findsOneWidget);
        expect(netz.gesendet, isEmpty);
        await brichAb();
        expect(titel, findsNothing);
        expect(netz.gesendet, isEmpty);
        expect(find.text(textFuer('de', 'n_wallet.nichtsGesendet')).hitTestable(), findsOneWidget);

        Future<void> weiseNach(String wort, bool Function() bis) async {
          await tippe(tester, mit('wallet-jetzt-senden'));
          await tester.enterText(find.byType(TextField).last, wort);
          await tippe(tester,
              hand ? mit('geheimnis-fertig') : find.text(textFuer('de', 'n_notfall.bestaetigen')));
          for (var i = 0; i < 60 && !bis(); i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
            await warte(tester); // Argon2id rechnet in echter Zeit
          }
        }

        // Woran es lag, steht im Fenster und nicht dahinter.
        final falsch = find.text(
            '${textFuer('de', 'unlockFailed')} ${textFuer('de', 'n_wallet.nichtsGesendet')}');
        await weiseNach('falsch-falsch-1', () => falsch.evaluate().isNotEmpty);
        expect(falsch.hitTestable(), findsOneWidget);
        expect(netz.gesendet, isEmpty);

        await weiseNach(passwort, () => netz.gesendet.isNotEmpty);
        expect(netz.gesendet, hasLength(1));
        await tippe(tester, mit('wallet-ergebnis-zu'));

        // Loeschen: Rueckfrage, dann der Ausweis, und abgebrochen bleibt sie.
        final loeschen = find.text(textFuer('de', 'walletDelete'));
        await druecke(loeschen.last);
        await tippe(tester, loeschen.last);
        expect(titel, findsOneWidget);
        await brichAb();
        expect(st.wallet, isNotNull);
        expect(await tester.runAsync(() => st.walletAblage.lies()), isNotNull);
        await warte(tester);
      });
    });
  }

  testWidgets('"EINFÜGEN" SAGT, WENN iOS DIE ZWISCHENABLAGE NICHT HERGAB', (tester) async {
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var da = true;
    bote.setMockMethodCallHandler(SystemChannels.platform, (c) async => switch (c.method) {
          'Clipboard.getData' => null,
          'Clipboard.hasStrings' => {'value': da},
          _ => null,
        });
    addTearDown(() => bote.setMockMethodCallHandler(SystemChannels.platform, null));
    await auf(tester, () async {
      await tippe(tester, mit('neu'));
      await tippe(tester, find.text(textFuer('de', 'paste')));
      expect(find.text(textFuer('de', 'n_apple.einsetzenNein')), findsOneWidget);
      da = false;
      await tippe(tester, find.text(textFuer('de', 'paste')));
      await warte(tester);
      expect(find.text(textFuer('de', 'qr_am_pc.keineIdInAblage')), findsOneWidget);
    });
  });

  testWidgets('"EINFÜGEN" DER ZWOELF WOERTER SAGT ES AUCH', (tester) async {
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var da = true;
    bote.setMockMethodCallHandler(SystemChannels.platform, (c) async => switch (c.method) {
          'Clipboard.getData' => null,
          'Clipboard.hasStrings' => {'value': da},
          _ => null,
        });
    addTearDown(() => bote.setMockMethodCallHandler(SystemChannels.platform, null));
    await auf(tester, voll: false, neu: true, () async {
      await tippe(tester, find.text(textFuer('de', 'restoreLink')));
      expect(find.text(textFuer('de', 'restoreTitle')), findsOneWidget);
      await tippe(tester, find.text(textFuer('de', 'paste')));
      expect(find.text(textFuer('de', 'n_apple.einsetzenNein')), findsOneWidget);
    });
  });

  testWidgets('DIE ZWOELF WOERTER AUF DEM iPHONE: Knopf unten, Zurueck auf Glas, Langes erst auf Tipp',
      (tester) async {
    for (final groesse in const [_hand, Size(375, 667), Size(874, 402)]) {
      await auf(tester, voll: false, neu: true, groesse: groesse, () async {
        final langes = find.text(textFuer('de', 'restoreNote'));
        await tippe(tester, find.text(textFuer('de', 'restoreLink')));
        expect(langes, findsNothing);
        final knopf = tester.getRect(find.text(textFuer('de', 'restoreDo')));
        expect(knopf.bottom, lessThan(groesse.height - 20));
        if (groesse.height > groesse.width) {
          expect(knopf.top, greaterThan(groesse.height - 110), reason: 'fest unten');
        }
        await tester.ensureVisible(mit('woerter-mehr'));
        await warte(tester);
        await tippe(tester, mit('woerter-mehr'));
        expect(langes, findsOneWidget);
        await tippe(tester, zurueck);
        expect(find.text(textFuer('de', 'create')), findsOneWidget);

        // Anlegen, die Liste, die Kontrolle, und zurueck zur Liste.
        await tippe(tester, find.text(textFuer('de', 'create')));
        await warte(tester);
        expect(find.text(textFuer('de', 'phraseTitle')), findsOneWidget);
        expect(zurueck, findsNothing, reason: 'die Woerter stehen nur einmal da');
        await tippe(tester, find.text(textFuer('de', 'phraseDone')));
        expect(find.text(textFuer('de', 'einstieg.probeTitel')), findsOneWidget);
        expect(tester.widget<AppleKapsel>(find.descendant(
            of: mit('probe-pruefen'), matching: find.byType(AppleKapsel))).onTap, isNull);
        await tippe(tester, mit('probe-liste'));
        expect(find.text(textFuer('de', 'phraseTitle')), findsOneWidget);
        await tippe(tester, find.text(textFuer('de', 'phraseDone')));
        await beantworteProbe(tester, List.of(st.frischePhrase!));
        await tippe(tester, mit('probe-pruefen'));
        expect(mit('probe-gut'), findsOneWidget);
      });
    }
  });

  testWidgets('DER HAKEN WIRD ERST BLAU, WENN ALLES DA IST: Umfrage und Gruppe', (tester) async {
    final griff = tester.ensureSemantics();
    await auf(tester, () async {
      final haken = mit('eingabe-tun');
      bool an() => tester.widget<GlasKnopf>(haken).tun != null;
      await tippe(tester, ben.first);
      await tippe(tester, plus.first);
      await tippe(tester, find.text(textFuer('de', 'pollNew')));
      expect(an(), isFalse);
      expect(tester.getSemantics(haken).getSemanticsData().flagsCollection.isEnabled, Tristate.isFalse);
      final felder = find.descendant(of: mit('eingabe-dialog'), matching: find.byType(TextField));
      for (final f in tester.widgetList<TextField>(felder)) {
        expect(f.textCapitalization, TextCapitalization.sentences);
      }
      await tester.enterText(felder.at(0), 'Wann?');
      await tester.enterText(felder.at(1), 'Heute');
      await tester.pump();
      expect(an(), isFalse, reason: 'eine Antwort ist keine Wahl');
      await tester.enterText(felder.at(2), 'Morgen');
      await tester.pump();
      expect(an(), isTrue);
      await tester.enterText(felder.at(0), '  ');
      await tester.pump();
      expect(an(), isFalse);
      await tester.enterText(felder.at(0), 'Wann?');
      await tester.pump();
      await tippe(tester, haken);
      expect(mit('eingabe-dialog'), findsNothing);
      expect(st.verlaeufe.values.expand((v) => v).last.kind, MessageKind.umfrage);
    });
    griff.dispose();
  });

  testWidgets('"SPÄTER SENDEN" OHNE ANDROIDS KALENDER: ein Rad auf dem iPhone, zwei Felder am Mac',
      (tester) async {
    for (final wo in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      await auf(tester, wo: wo, () async {
        await tippe(tester, ben.first);
        Future<void> frage() async {
          await tester.enterText(mit('schreibfeld'), 'Bis dann');
          await warte(tester);
          await tippe(tester, plus.first);
          await tippe(tester, find.text(textFuer('de', 'scheduleTitle')).last);
        }

        await frage();
        expect(find.byType(DatePickerDialog), findsNothing);
        final geplant = st.geplante;
        if (wo == TargetPlatform.iOS) {
          expect(mit('zeit-rad'), findsOneWidget);
          final frueh = planVorschlaege(DateTime.now()).firstWhere((v) => v.um.hour == 8);
          await tippe(tester, find.text(textFuer('de', frueh.text)));
          final um = geplant.values.single.single.geplantFuer!.toLocal();
          expect((um.hour, um.minute), (8, 0));
          expect(um.isAfter(DateTime.now()), isTrue);
          // iOS weckt BitDM nicht. Das muss dastehen.
          expect(find.textContaining(textFuer('de', 'n_zustellung.geplantRechner')), findsOneWidget);
        } else {
          // Das Datum steht mit im Knopf, sobald es nicht heute ist.
          final spaeter = planVorschlaege(DateTime.now()).last;
          final tag = spaeter.um.day == DateTime.now().day
              ? ''
              : '${'${spaeter.um.day}'.padLeft(2, '0')}.${'${spaeter.um.month}'.padLeft(2, '0')}. ';
          expect(
              find.text('${textFuer('de', spaeter.text)}, $tag'
                  '${'${spaeter.um.hour}'.padLeft(2, '0')}:00'),
              findsOneWidget);
          await tester.enterText(mit('zeit-tag'), '31.2.2027');
          await tippe(tester, mit('zeit-fertig'));
          expect(find.text(textFuer('de', 'n_apple.planFalsch')), findsOneWidget);
          final uebermorgen = DateTime.now().add(const Duration(days: 2));
          await tester.enterText(mit('zeit-tag'), tagText(uebermorgen, 'de'));
          await tester.enterText(mit('zeit-uhr'), '7:05');
          await tester.pump();
          // Pfeil nach oben: auf die naechsten vollen fuenf Minuten.
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
          await tester.pump();
          expect(tester.widget<TextField>(mit('zeit-uhr')).controller!.text, '07:10');
          await tippe(tester, mit('zeit-fertig'));
          final um = geplant.values.single.single.geplantFuer!.toLocal();
          expect((um.day, um.hour, um.minute), (uebermorgen.day, 7, 10));
        }
        await tester.pump(const Duration(seconds: 8));
      });
    }
  });

  Future<void> planeBeiBen(WidgetTester tester) async {
    await tippe(tester, ben.first);
    await tester.enterText(mit('schreibfeld'), 'Bis dann');
    await warte(tester);
    await tippe(tester, plus.first);
    await tippe(tester, find.text(textFuer('de', 'scheduleTitle')).last);
  }

  testWidgets('DAS GEDREHTE RAD GILT, auch wenn der andere dabei tippt', (tester) async {
    await auf(tester, () async {
      await planeBeiBen(tester);
      final tage = find
          .descendant(of: mit('zeit-rad'), matching: find.byType(ListWheelScrollView))
          .first;
      await tester.drag(tage, const Offset(0, -96), touchSlopY: 0, warnIfMissed: false);
      await warte(tester);
      final rad = tester.widget<ListWheelScrollView>(tage).controller! as FixedExtentScrollController;
      expect(rad.selectedItem, 3);
      // Jede Meldung baut das offene Blatt neu.
      kern.simuliereTippen(st.offeneUnterhaltung!, true);
      await warte(tester);
      expect(rad.selectedItem, 3);
      await tippe(tester, mit('zeit-fertig'));
      final um = st.geplante.values.single.single.geplantFuer!.toLocal();
      final soll = DateTime.now().add(const Duration(hours: 1));
      expect((um.month, um.day), (
        DateTime(soll.year, soll.month, soll.day + 3).month,
        DateTime(soll.year, soll.month, soll.day + 3).day,
      ));
      await tester.pump(const Duration(seconds: 8));
    });
  });

  testWidgets('MAC: EINE VERGANGENE ZEIT steht im Fenster, und die Eingabe bleibt', (tester) async {
    await auf(tester, wo: TargetPlatform.macOS, () async {
      await planeBeiBen(tester);
      final gestern = tagText(DateTime.now().subtract(const Duration(days: 1)), 'de');
      await tester.enterText(mit('zeit-tag'), gestern);
      await tester.enterText(mit('zeit-uhr'), '7:05');
      await tippe(tester, mit('zeit-fertig'));
      expect(mit('zeit-fenster'), findsOneWidget);
      expect(find.text(textFuer('de', 'schedulePast')), findsOneWidget);
      expect(tester.widget<TextField>(mit('zeit-tag')).controller!.text, gestern);
      expect(tester.widget<TextField>(mit('zeit-uhr')).controller!.text, '7:05');
      expect(st.geplante.values.expand((v) => v), isEmpty);

      final morgen = DateTime.now().add(const Duration(days: 1));
      await tester.enterText(mit('zeit-tag'), tagText(morgen, 'de'));
      await tester.pump();
      expect(find.text(textFuer('de', 'schedulePast')), findsNothing);
      await tippe(tester, mit('zeit-fertig'));
      expect(mit('zeit-fenster'), findsNothing);
      final um = st.geplante.values.single.single.geplantFuer!.toLocal();
      expect((um.day, um.hour, um.minute), (morgen.day, 7, 5));
      await tester.pump(const Duration(seconds: 8));
    });
  });

  test('NACHTS IST DER NAECHSTE MORGEN HEUTE', () {
    List<(String, DateTime)> um(int stunde, [int minute = 0]) => [
          for (final v in planVorschlaege(DateTime(2026, 12, 31, stunde, minute)))
            (textFuer('de', v.text), v.um)
        ];
    final frueh = DateTime(2026, 12, 31, 8), abend = DateTime(2026, 12, 31, 20);
    final morgen = DateTime(2027, 1, 1, 8), morgenAbend = DateTime(2027, 1, 1, 20);
    expect(um(0), [('Heute früh', frueh), ('Heute Abend', abend)]);
    expect(um(4, 59), [('Heute früh', frueh), ('Heute Abend', abend)]);
    expect(um(5), [('Heute Abend', abend), ('Morgen früh', morgen)]);
    expect(um(19, 29), [('Heute Abend', abend), ('Morgen früh', morgen)]);
    expect(um(19, 30), [('Morgen früh', morgen), ('Morgen Abend', morgenAbend)]);
    expect(um(23, 59), [('Morgen früh', morgen), ('Morgen Abend', morgenAbend)]);
  });

  test('TAG UND UHRZEIT, wie Leute sie tippen', () {
    final jetzt = DateTime(2026, 12, 25, 9);
    expect(liesTag('31.12.2026', jetzt: jetzt), DateTime(2026, 12, 31));
    expect(liesTag('2027-01-02', jetzt: jetzt), DateTime(2027, 1, 2));
    expect(liesTag('3.1.27', jetzt: jetzt), DateTime(2027, 1, 3));
    expect(liesTag('26.12.', jetzt: jetzt), DateTime(2026, 12, 26));
    expect(liesTag('3.1.', jetzt: jetzt), DateTime(2027, 1, 3), reason: 'der naechste');
    for (final s in ['', '30.2.2027', '12', 'morgen']) {
      expect(liesTag(s, jetzt: jetzt), isNull, reason: s);
    }
    expect([for (final s in ['8', '8:30', '08.30', '0830', '23:59']) liesUhr(s)],
        [480, 510, 510, 510, 1439]);
    for (final s in ['', '24:00', '8:60', '8:3', 'acht']) {
      expect(liesUhr(s), isNull, reason: s);
    }
  });

  testWidgets('ANGENOMMEN: der grosse Knopf heisst dann "Chat öffnen"', (tester) async {
    await auf(tester, () async {
      await tippe(tester, mit('neu'));
      final neue = 'x' * 56;
      await tester.enterText(mit('neue-id'), neue);
      await warte(tester);
      await tippe(tester, find.text(textFuer('de', 'sendReq')));
      expect(find.text(textFuer('de', 'sendReq')), findsNothing);
      expect(find.text(textFuer('de', 'pending')), findsOneWidget);
      kern.simuliereKontaktZustand(neue, ContactState.active);
      await warte(tester);
      expect(find.text(textFuer('de', 'reqAccepted')), findsOneWidget);
      await tippe(tester, find.text(textFuer('de', 'openChat')));
      expect(st.offeneUnterhaltung, neue);
    });
  });

  for (final wo in [TargetPlatform.iOS, TargetPlatform.macOS]) {
    testWidgets('SAGT DER SCHLUESSELBUND BEIM LOESCHEN NEIN, ist trotzdem kein Chat mehr zu lesen, '
        'und es geht noch einmal [${wo.name}]', (tester) async {
      await auf(tester, wo: wo, () async {
        await tippe(tester, ben.first);
        expect(find.textContaining('Bis morgen um zehn!'), findsWidgets);
        await tippe(tester, wo == TargetPlatform.iOS ? zurueck : mit('reiter-set'));
        if (wo == TargetPlatform.iOS) await tippe(tester, mit('reiter-set'));
        final nein = PlatformException(code: '-128');
        // Nach dem Vergessen gilt wieder das Thema ab Werk, dort steht es in Versalien.
        final loeschen = find.byWidgetPredicate((w) =>
            w is Text && w.data?.toLowerCase() == textFuer('de', 'delete').toLowerCase());
        await tester.scrollUntilVisible(find.text(textFuer('de', 'panic')), 300,
            scrollable: find.byType(Scrollable).last);
        await warte(tester);
        await tippe(tester, find.text(textFuer('de', 'panic')));
        await tester.runAsync(() async {
          kern.beimLoeschen = Completer<void>()
            ..future.ignore()
            ..completeError(nein);
          await tester.tap(loeschen.last);
          await Future<void>.delayed(const Duration(milliseconds: 500));
        });
        await warte(tester);
        expect(ben, findsNothing);
        expect(st.verlaeufe, isEmpty);
        expect(st.hatIdentitaet, isFalse);
        expect(find.text(textFuer('de', 'wipeFailed')), findsOneWidget);
        kern.beimLoeschen = null;
        await tester.runAsync(() async {
          await tester.tap(loeschen.last);
          await Future<void>.delayed(const Duration(milliseconds: 500));
        });
        await warte(tester);
        expect(find.text(textFuer('de', 'wipeFailed')), findsNothing);
        expect(find.text(textFuer('de', 'wiped')), findsOneWidget);
      });
    });
  }

  testWidgets('AN DER SPERRE STEHT NIE DER NAME EINES FEHLERS', (tester) async {
    // Gesperrt, aber ohne Tresor dahinter.
    await auf(tester, voll: false, () async {
      st
        ..faktoren = [
          KeySlot(
              id: 'pw', kind: UnlockFactorKind.passphrase, label: 'Passwort', createdAt: 0,
              nonce: Uint8List(12), cipherText: Uint8List(32), mac: Uint8List(16)),
        ]
        ..gesperrt = true
        ..vergissFehler();
      await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen));
      await warte(tester);
      await tester.enterText(mit('sperre-passwort'), 'egal');
      await tippe(tester, find.text(textFuer('de', 'unlock')));
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.text(textFuer('de', 'n_sperre.nichtPruefbar')), findsOneWidget);
    });
  });

  testWidgets('EIN BLATT, DAS SICH NICHT SCHLIESSEN LAESST, kommt zurueck', (tester) async {
    await auf(tester, voll: false, () async {
      Future<void> zeige({VoidCallback? zu}) async {
        await tester.pumpWidget(MaterialApp(
            home: HandUeberlager(
                key: UniqueKey(),
                grund: const Color(0x55000000),
                zu: zu,
                child: const SizedBox(height: 300, child: Text('Inhalt')))));
        await warte(tester);
      }

      Rect wo() => tester.getRect(find.text('Inhalt'));
      Future<void> ziehe() async {
        await tester.drag(find.text('Inhalt'), const Offset(0, 260));
        for (var i = 0; i < 80; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      var gerufen = 0;
      await zeige(zu: () => gerufen++);
      final ruhe = wo();
      await ziehe();
      expect(gerufen, 1);
      expect(wo(), ruhe, reason: 'es ging nicht zu, also steht es wieder da');
      expect(tester.widget<FadeTransition>(find.byType(FadeTransition).first).opacity.value, 1);
      // Ohne Weg hinaus federt es gleich zurueck.
      await zeige();
      await ziehe();
      expect(wo(), ruhe);
    });
  });

  test('DIE KOPIE GEHT GLEICH WIEDER, wo das System seine eigene hat', () async {
    // Nur, wo [DateiWahl.eigeneKopie] gilt: anderswo liest die fremde App unsere Datei noch.
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(const SystemDateiWahl().eigeneKopie, isTrue);
    expect(const SystemDateiWahl(imBrowser: true).eigeneKopie, isFalse);
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(const SystemDateiWahl().eigeneKopie, isFalse);
    debugDefaultTargetPlatformOverride = null;
  });
}
