// apple_glas_test.dart — das Thema "Liquid Glass" am echten Mac, zum Ansehen.
//
// Gestartet von tools/apple_glas.sh, einmal hell und einmal dunkel. Rechnen und
// Schalten prueft test/oberflaeche/glas_test.dart; hier entstehen die Bilder, und hier
// wird gemessen, ob es fluessig laeuft.
//
// WAS UNTER DEM GLAS LIEGT, ENTSCHEIDET, ob man die Schrift darauf lesen kann. Deshalb
// steht der Verlauf je einmal so, dass ein buntes, ein weisses und ein schwarzes Foto
// unter Kopf- und Schreibzeile liegen.
//
// Mit dem Uebungskern und erfundenen Chats, ohne Relay.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/fenster.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/messenger_core.dart' hide ConnectionState;
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/main.dart' as app;
import 'package:bitdm/oberflaeche/apple_stil.dart';
import 'package:bitdm/oberflaeche/glas_ebene.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:window_manager/window_manager.dart';

import '../test/support/uebungsverlauf.dart';

final _art = Platform.environment['BITDM_ART'] ?? 'hell';

Future<void> _ruf(String art, String weg, [String was = '']) async {
  final r = await HttpClient().openUrl(art, Uri.parse('http://127.0.0.1:8613$weg'));
  r.write(was);
  await (await r.close()).drain<void>();
}

/// Ein Foto zum Danebenhalten: Streifen in allen Farben, oder eine Flaeche.
Future<String> _foto(String art) async {
  final r = ui.PictureRecorder();
  final c = Canvas(r);
  if (art == 'bunt') {
    for (var i = 0; i < 40; i++) {
      c.drawRect(
          Rect.fromLTWH(i * 24.0, 0, 24, 640),
          Paint()
            ..color = HSVColor.fromAHSV(1, (i * 57) % 360, i.isEven ? .9 : .3, i % 3 == 0 ? .4 : 1)
                .toColor());
    }
  } else {
    c.drawRect(const Rect.fromLTWH(0, 0, 900, 640),
        Paint()..color = art == 'weiss' ? Colors.white : Colors.black);
  }
  final bild = await r.endRecording().toImage(900, 640);
  final png = await bild.toByteData(format: ui.ImageByteFormat.png);
  final f = File('${Directory.systemTemp.path}/glas-$art.png');
  await f.writeAsBytes(png!.buffer.asUint8List());
  return f.path;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Liquid Glass', (tester) async {
    Future<void> ruhe([int ms = 700]) => tester.pump(Duration(milliseconds: ms));
    Future<void> bild(String name) async {
      await Fenster.nachVorn();
      await ruhe();
      await _ruf('PUT', '/bild/$_art-$name');
    }

    Finder text(String was) => find.byWidgetPredicate(
        (w) => w is Text && (w.data ?? '').toLowerCase() == was.toLowerCase());
    Future<void> tippe(Finder was, {int knopf = kPrimaryButton}) async {
      await tester.tap(was, buttons: knopf, kind: PointerDeviceKind.mouse, warnIfMissed: false);
      await ruhe();
    }

    var gut = false;
    try {
      final kern = FakeMessengerCore()..simulateExistingIdentity = true;
      // Auch die Wallet nur im Speicher: ganz unten wird alles geloescht.
      final st = AppState(kern)..walletAblage = SpeicherWalletAblage();
      await Glas.instanz.frage();
      await st.boot();
      // Mit dem Screenshot-Schutz waeren die Bilder leer.
      await st.setzeEinstellungen(st.einstellungen.copyWith(
          blockScreenshots: false, sprache: 'de', entschluesseln: false, thema: 'nocturne'));
      await windowManager.ensureInitialized();
      await windowManager.setSize(const Size(1280, 760));
      // IM STAGE MANAGER ist ein Fenster, das nicht vorn liegt, nur ein Daumennagel am
      // Rand. Schwebende Fenster laesst er in Ruhe.
      await windowManager.setAlwaysOnTop(true);
      runApp(app.BitApp(state: st));
      await ruhe(2500);
      final stand = Glas.instanz.stand.value;
      expect(stand.moeglich, isTrue, reason: 'macOS vor 26?');
      expect(stand.dunkel, _art == 'dunkel');
      AppleFarben? thema() => AppleStil.von(tester.element(find.byType(Scaffold).first));
      expect(thema(), isNull, reason: 'ab Werk nicht gewaehlt');

      final verlauf = Uebungsverlauf(st, kern);
      final fotos = [for (final a in const ['bunt', 'weiss', 'schwarz']) await _foto(a)];
      await verlauf.fuelle(foto: fotos.first);
      await st.setzeEinstellungen(st.einstellungen.copyWith(thema: 'liquidGlass'));
      await ruhe(1500);
      expect(thema(), isNotNull);
      await bild('liste');
      await tippe(text('Ben Hartmann').first);
      await bild('chat');

      final liste = find.byKey(const ValueKey('verlaufsliste'));
      ScrollPosition rolle() =>
          tester.state<ScrollableState>(find.descendant(of: liste, matching: find.byType(Scrollable)).first).position;
      // Je Farbe zwei Fotos und genug Text darunter, dass sie bis unter den Kopf kommen.
      for (final (i, art) in const ['bunt', 'weiss', 'schwarz'].indexed) {
        for (final ich in [false, true]) {
          final id = 'foto-$art-$ich';
          kern.simuliereAnhang(
              Message(
                  id: id, chatId: verlauf.ben, senderId: ich ? st.meineAdresse : verlauf.ben,
                  text: '$art.png', kind: MessageKind.anhang, isMine: ich,
                  timestamp: DateTime.now().toUtc(), status: MessageStatus.delivered),
              AnhangEintrag(
                  messageId: id, chatId: verlauf.ben, senderId: ich ? st.meineAdresse : verlauf.ben,
                  name: '$art.png', groesse: 90000, zustand: AnhangZustand.da, pfad: fotos[i]));
        }
        for (var n = 0; n < 12; n++) {
          kern.simuliereNachricht(Message(
              id: '$art-$n', chatId: verlauf.ben, senderId: verlauf.ben, text: 'Zeile ${n + 1}',
              isMine: false, timestamp: DateTime.now().toUtc(), status: MessageStatus.delivered));
        }
        await ruhe(900);
        // Erst suchen, dann genau unter das Glas legen: das eine Foto oben, das andere
        // unten.
        for (final (wo, ziel, ich) in [('oben', 26.0, true), ('unten', 730.0, true), ('oben-links', 26.0, false)]) {
          rolle().jumpTo(rolle().minScrollExtent);
          await ruhe(200);
          final foto = find.byKey(ValueKey('bild-foto-$art-$ich'));
          for (var s = 0; s < 40 && foto.evaluate().isEmpty; s++) {
            rolle().jumpTo((rolle().pixels + 120)
                .clamp(rolle().minScrollExtent, rolle().maxScrollExtent));
            await ruhe(60);
          }
          if (foto.evaluate().isEmpty) continue;
          rolle().jumpTo((rolle().pixels + ziel - tester.getCenter(foto).dy)
              .clamp(rolle().minScrollExtent, rolle().maxScrollExtent));
          await bild('chat-$art-$wo');
        }
      }

      // FLUESSIG? Zweimal durch den ganzen Verlauf, und danach soll Ruhe sein.
      final zeiten = <FrameTiming>[];
      void merke(List<FrameTiming> t) => zeiten.addAll(t);
      await Fenster.nachVorn();
      SchedulerBinding.instance.addTimingsCallback(merke);
      for (var i = 0; i < 4; i++) {
        await rolle().animateTo(i.isEven ? rolle().maxScrollExtent : rolle().minScrollExtent,
            duration: const Duration(milliseconds: 1500), curve: Curves.linear);
      }
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      final gerollt = [...zeiten];
      SchedulerBinding.instance.removeTimingsCallback(merke);
      double q(Duration Function(FrameTiming) f, double p) {
        final l = [for (final x in gerollt) f(x).inMicroseconds]..sort();
        return l.isEmpty ? 0 : l[(p * (l.length - 1)).round()] / 1000;
      }

      final werte = {
        'bilder': gerollt.length,
        'bau_p50': q((x) => x.buildDuration, .5), 'bau_p99': q((x) => x.buildDuration, .99),
        'zeichnen_p50': q((x) => x.rasterDuration, .5), 'zeichnen_p99': q((x) => x.rasterDuration, .99),
      };
      stderr.writeln('BILDZEITEN ${jsonEncode(werte)}');
      await _ruf('PUT', '/w/bildzeiten-$_art', jsonEncode(werte));

      // Menue, Rueckfrage, Info-Blatt.
      rolle().jumpTo(rolle().minScrollExtent);
      await ruhe();
      await tippe(text('Zeile 9').last, knopf: kSecondaryButton);
      await bild('menue');
      await tippe(text('Für mich löschen').last);
      await bild('rueckfrage');
      await tippe(text('Abbrechen').last);
      // Das kleine Fenster fuer Tag und Uhrzeit.
      // NICHT `enterText`: das tut in der Release-Fassung nichts (docs/APPLE.md, "Fallen").
      void schreibe(String was) => tester
          .state<EditableTextState>(find.descendant(
              of: find.byKey(const ValueKey('schreibfeld')), matching: find.byType(EditableText)))
          .userUpdateTextEditingValue(
              TextEditingValue(text: was, selection: TextSelection.collapsed(offset: was.length)),
              SelectionChangedCause.keyboard);
      schreibe('Bis dann');
      await ruhe();
      await tippe(find.byWidgetPredicate((w) => w is GlasForm && w.zeichen == 'plus').last);
      await tippe(text('Später senden').last);
      await bild('planen');
      await tippe(text('Abbrechen').last);
      schreibe('');
      Finder reiter(String id) => find.byKey(ValueKey('reiter-$id'));
      await tippe(reiter('set'));
      await bild('einstellungen');
      await tippe(reiter('id'));
      await bild('meine-id');
      await tippe(reiter('chats'));
      await tippe(text('Ben Hartmann').first);
      await windowManager.setSize(const Size(620, 700));
      await ruhe(1200);
      await bild('schmal');
      // Dort ist die Liste der Inhalt und liegt unter der Glasebene.
      await tippe(find.byWidgetPredicate((w) => w is GlasForm && w.zeichen == 'chevron.left').last);
      await bild('schmal-liste');
      await windowManager.setSize(const Size(1280, 760));

      // Und wieder wie vorher.
      await st.setzeEinstellungen(st.einstellungen.copyWith(thema: 'nocturne'));
      await ruhe(1200);
      expect(thema(), isNull);
      await bild('zurueck');

      // Ganz zuletzt die Einrichtung: dafuer geht die Uebungsidentitaet weg.
      await st.allesLoeschen();
      await st.setzeEinstellungen(
          st.einstellungen.copyWith(blockScreenshots: false, sprache: 'de', thema: 'liquidGlass'));
      await ruhe(1500);
      await bild('einrichtung');
      gut = true;
    } catch (e, s) {
      stderr.writeln('FEHLER $e\n$s');
      rethrow;
    } finally {
      await _ruf('PUT', '/w/ergebnis-$_art', gut ? 'gut' : 'schlecht');
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
