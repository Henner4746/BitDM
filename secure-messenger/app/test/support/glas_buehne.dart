// glas_buehne.dart — die ganze App im Thema "Glas" / "Liquid Glass", und was das Geraet dabei
// tippt. Fuer apple_gleiten_test.dart und apple_haptik_test.dart.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/glas_eigen.dart';
import 'package:bitdm/oberflaeche/glas_guete.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/themen.dart' show bauThemen;
import 'package:bitdm/oberflaeche/apple_stil.dart' show liquidGlassId;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Was ans System ging, ohne "HapticFeedbackType.". Langes Halten unter Android: "vibrate".
class Tippschreiber {
  final List<String> ticks = [];

  /// Liest und leert.
  List<String> nimm() {
    final aus = [...ticks];
    ticks.clear();
    return aus;
  }

  void horche() {
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'HapticFeedback.vibrate') {
        ticks.add('${c.arguments ?? 'vibrate'}'.replaceFirst('HapticFeedbackType.', ''));
      }
      return null;
    });
    bote.setMockMethodCallHandler(const MethodChannel('bitdm/glas'), (c) async {
      if (c.method == 'haptik') ticks.add('trackpad');
      return null;
    });
    addTearDown(() {
      bote.setMockMethodCallHandler(SystemChannels.platform, null);
      bote.setMockMethodCallHandler(const MethodChannel('bitdm/glas'), null);
    });
  }
}

Future<void> warteKurz(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

/// Startet [st] im Thema und raeumt danach auf.
Future<void> aufDerBuehne(WidgetTester tester, AppState st, Future<void> Function() pruefe,
    {TargetPlatform art = TargetPlatform.android,
    bool hand = true,
    bool browser = false,
    Size groesse = const Size(412, 915),
    String thema = liquidGlassId,
    bool dunkel = false,
    double dichte = 1,
    Future<void> Function()? vorher}) async {
  debugDefaultTargetPlatformOverride = art;
  if (browser) imBrowserFuerTests = true;
  try {
    tester.view
      ..devicePixelRatio = dichte
      ..physicalSize = groesse * dichte;
    if (hand) {
      final rand = FakeViewPadding(top: 24 * dichte, bottom: 24 * dichte);
      tester.view
        ..padding = rand
        ..viewPadding = rand;
    }
    addTearDown(tester.view.reset);
    GlasGuete.nimm('');
    GlasGuete.stufe.value = GlasStufe.brechend;
    // Gilt fuer die ganze Datei: sonst faengt der naechste Test mit dem Thema des letzten an.
    anzeigeThema.value = bauThemen().first;
    Glas.instanz = Glas();
    Glas.instanz.stand.value =
        GlasStand(moeglich: true, eigen: true, hand: hand, systemDeckt: hand, buendig: true, dunkel: dunkel);
    await tester.runAsync(() async {
      await EigeneGlasEbene.lade();
      await GlasSchriften.lade();
      await st.boot();
      await st.setzeEinstellungen(
          st.einstellungen.copyWith(thema: thema, sprache: 'de', entschluesseln: false));
      await vorher?.call();
    });
    await tester.pumpWidget(BitApp(state: st));
    await warteKurz(tester);
    await pruefe();
    await warteKurz(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  } finally {
    debugDefaultTargetPlatformOverride = null;
    imBrowserFuerTests = null;
    GlasGuete.halt();
    Glas.instanz = Glas();
  }
}
