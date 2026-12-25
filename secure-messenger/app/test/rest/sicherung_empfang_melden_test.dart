// sicherung_empfang_melden_test.dart — was im Nachttest vom 22.12.2026 still
// schiefging: die abgeschnittene Sicherung, der abgeschaltete Empfang nach
// einem Blick auf "Anstoss", die fehlende Frage nach dem Umzug, das Melden
// nach einem Kaltstart.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/dateien.dart';
import 'package:bitdm/core/empfang.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/models.dart' show AnhangEintrag, AnhangZustand;
import 'package:bitdm/core/nutzungsregeln.dart';
import 'package:bitdm/core/push.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../meldungen/hilfen.dart';

import '../support/einst.dart';

/// Der "Speichern unter"-Dialog und der Dateiwaehler.
class _Wahl extends DateiWahl {
  /// Was das Speichern antwortet: ein Name, null (abgebrochen) oder ein Fehler.
  Object? antwort;

  /// false: ein Cloud-Ordner, der sich nicht nachlesen laesst.
  bool geprueft = true;
  GewaehlteDatei? waehlt;
  int gefragt = 0;

  @override
  Future<GewaehlteDatei?> waehlen() async {
    gefragt++;
    return waehlt;
  }

  @override
  Future<void> gibFrei(String zettel) async {}
  @override
  Future<bool> oeffne(String pfad, {String? name}) async => true;
  @override
  Future<String?> speichere(String quelle, String name) async {
    final a = antwort;
    if (a is Exception) throw a;
    return a as String?;
  }
  @override
  Future<({String wo, bool geprueft})?> speichereSicherung(
      String quelle, String name) async {
    final s = await super.speichereSicherung(quelle, name);
    return s == null ? null : (wo: s.wo, geprueft: geprueft);
  }
}

/// Auf dem Geraet ist keine App, die Anstoesse weitergibt (ntfy).
class _OhnePushApp extends PushAnbindung {
  _OhnePushApp() : super(beiEndpunkt: (_) {}, beiAnstoss: () {}, beiAbmeldung: () {});
  @override
  Future<void> starte() async {}
  @override
  Future<void> melde({String? verteilerName}) async =>
      throw const PushException(PushHindernis.keinVerteiler);
  @override
  Future<void> melde_ab() async {}
}

/// Eine Push-App ist da, sagt aber Nein.
class _PushAppLehntAb extends _OhnePushApp {
  @override
  Future<void> melde({String? verteilerName}) async =>
      throw const PushException(PushHindernis.abgelehnt);
}

/// Eine Push-App nimmt die Anmeldung an und lehnt sie sofort danach ab.
class _PushAppSagtSofortAb extends _OhnePushApp {
  _PushAppSagtSofortAb(this.absage);
  final void Function() absage;
  @override
  Future<void> melde({String? verteilerName}) async => absage();
}

/// Zwei Push-Apps, noch keine gewaehlt.
class _ZweiPushApps extends PushAnbindung {
  _ZweiPushApps() : super(beiEndpunkt: (_) {}, beiAnstoss: () {}, beiAbmeldung: () {});
  final gewaehlt = <String>[];
  @override
  Future<void> starte() async {}
  @override
  Future<List<String>> verteiler() async => ['io.heckel.ntfy', 'org.beispiel.push'];
  @override
  Future<String?> aktuellerVerteiler() async => null;
  @override
  Future<void> melde({String? verteilerName}) async {
    if (verteilerName == null) return super.melde();
    gewaehlt.add(verteilerName);
  }

  @override
  Future<void> melde_ab() async {}
}

/// In die Sicherung passte nicht alles.
class _ZuVielDrin extends AppState {
  _ZuVielDrin(super.core, {super.dateien});
  @override
  List<AnhangEintrag> get sicherungOhne => [
        for (var i = 1; i <= 10; i++)
          AnhangEintrag(
              messageId: 'm$i',
              chatId: 'c',
              senderId: 's',
              name: 'film-$i.mp4',
              groesse: i * 11000000,
              zustand: AnhangZustand.da),
      ];
}

void main() {
  late Aufbau a;
  late _Wahl wahl;
  const pfade = MethodChannel('plugins.flutter.io/path_provider');
  String en(String k) => textFuer('en', k);

  setUp(() async {
    a = await Aufbau.neu();
    wahl = _Wahl();
    a
      ..dateien = wahl
      ..neuerProzess();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pfade, (_) async => a.verzeichnis.path);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pfade, null);
    a.raeumeAuf();
  });

  Future<void> warte(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => ruhig(20));
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  /// Bis [f] dasteht: Dateien laufen in echter Zeit, je Schritt eine Runde.
  Future<void> bis(WidgetTester t, Finder f) async {
    for (var i = 0; i < 60 && f.evaluate().isEmpty; i++) {
      await t.runAsync(() => ruhig(20));
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump(const Duration(seconds: 1));
    expect(f, findsOneWidget);
  }

  Future<void> starte(WidgetTester t, {Size groesse = const Size(420, 1800)}) async {
    await t.binding.setSurfaceSize(groesse);
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(() => a.st.boot());
    await t.runAsync(() =>
        a.st.setzeEinstellungen(a.st.einstellungen.copyWith(sprache: 'en')));
    await t.pumpWidget(BitApp(state: a.st));
    await warte(t);
  }

  Future<void> tippe(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await warte(t);
  }

  Future<void> sichere(WidgetTester t) async {
    await tippe(t, find.text(en('backupCreate').toUpperCase()));
    await t.tap(find.text(en('backupNoFiles')));
    await warte(t);
  }

  testWidgets('SICHERUNG IN EINEN VOLLEN SPEICHER: Fehler, zaehlt nicht, und '
      'nach dem Erfolg ist er weg', (t) async {
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'sicherung');
    final vorher = a.st.einstellungen.sicherungSeit;

    wahl.antwort = const FileSystemException('voll');
    await sichere(t);
    await bis(t, find.text(en('backupFailed')));
    expect(a.st.einstellungen.sicherungSeit, vorher,
        reason: 'eine kaputte Datei zaehlt nicht als Sicherung');
    expect(a.verzeichnis.listSync().where((d) => d.path.endsWith('.bitdm')), isEmpty,
        reason: 'im Zwischenspeicher blieb eine Kopie');

    wahl.antwort = 'mein name (1).bitdm';
    await sichere(t);
    // Der gewaehlte Name, nicht der vorgeschlagene.
    await bis(t, find.text('${en('backupSaved')} mein name (1).bitdm'));
    expect(find.text(en('backupFailed')), findsNothing);
    expect(a.st.einstellungen.sicherungSeit, isNot(vorher));
  });

  testWidgets('SICHERUNG MIT DATEIEN UEBER DER GRENZE: ein Fenster nennt, was fehlt; ohne '
      'Dateien sagt niemand etwas', (t) async {
    final st = _ZuVielDrin(FakeMessengerCore()..simulateExistingIdentity = true, dateien: wahl);
    addTearDown(st.dispose);
    await t.binding.setSurfaceSize(const Size(420, 5000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(() => st.boot());
    await t.pumpWidget(BitApp(state: st));
    await warte(t);
    await tippe(t, find.text('SETTINGS'));
    await oeffneGruppe(t, 'sicherung');
    wahl.antwort = 'gut.bitdm';
    await tippe(t, find.text(en('backupCreate').toUpperCase()));
    await t.tap(find.text(en('backupWithFiles')));
    await bis(t, find.byKey(const ValueKey('sicherung-ohne')));
    expect(find.text('${en('backupSaved')} gut.bitdm'), findsOneWidget);
    expect(find.textContaining('film-10.mp4'), findsOneWidget, reason: 'die groesste zuerst');
    expect(find.textContaining('film-1.mp4'), findsNothing);
    expect(find.text('and 2 more'), findsOneWidget);
    await t.tap(find.text(en('close')));
    await warte(t);

    await tippe(t, find.text(en('backupCreate').toUpperCase()));
    await t.tap(find.text(en('backupNoFiles')));
    await bis(t, find.text('${en('backupSaved')} gut.bitdm'));
    expect(find.byKey(const ValueKey('sicherung-ohne')), findsNothing);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('SICHERUNG IN DIE CLOUD, die sich nicht nachlesen laesst: '
      'kein "Gespeichert", sondern die Bitte nachzusehen', (t) async {
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'sicherung');
    wahl
      ..antwort = 'x.bitdm'
      ..geprueft = false;
    await sichere(t);
    await bis(t, find.text(en('n_rest.sicherungOffen').replaceAll('{name}', 'x.bitdm')));
    expect(find.textContaining(en('backupSaved')), findsNothing);
  });

  testWidgets('DER ROTE SATZ "gehoert zu einer anderen Identitaet" verschwindet '
      'nach einem geglueckten Versuch', (t) async {
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'sicherung');
    final datei = File('${a.verzeichnis.path}/x.bitdm')..writeAsStringSync('quatsch');
    wahl.waehlt = GewaehlteDatei(
        pfad: datei.path, name: 'x.bitdm', groesse: 7, zettel: 'z', kopiert: false);
    await tippe(t, find.text(en('backupRestore').toUpperCase()));
    expect(find.text(en('backupWrong')), findsOneWidget);

    wahl.antwort = 'gut.bitdm';
    await sichere(t);
    await bis(t, find.text('${en('backupSaved')} gut.bitdm'));
    expect(find.text(en('backupWrong')), findsNothing);
  });

  testWidgets('... und steht nicht in jedem Chat ueber der Eingabe', (t) async {
    await starte(t);
    a.st.letzterFehler = 'sicherungPasstNicht';
    final id = a.st.aktiveKontakte.firstWhere((k) => !a.st.istNotizen(k.id)).id;
    await t.tap(find.byKey(ValueKey('chat-$id')));
    await warte(t);
    expect(a.st.letzterFehler, 'sicherungPasstNicht');
    expect(find.text(en('backupWrong')), findsNothing);
  });

  testWidgets('NACH DEM UMZUG WIRD GEFRAGT, ob BitDM melden darf', (t) async {
    a.meldungen.android.an = false;
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'sicherung');
    final daten = await t.runAsync(() => a.kern.erstelleSicherung()) as Uint8List;
    final datei = File('${a.verzeichnis.path}/x.bitdm')..writeAsBytesSync(daten);
    wahl.waehlt = GewaehlteDatei(
        pfad: datei.path, name: 'x.bitdm', groesse: daten.length, zettel: 'z', kopiert: false);
    await tippe(t, find.text(en('backupRestore').toUpperCase()));
    await bis(t, find.byKey(const ValueKey('hinweis-frage')));
    expect(find.text(en('n_meldungen.erlaubnisUmzug')), findsOneWidget);
    await t.tap(find.text(en('n_meldungen.erlaubnisJa').toUpperCase()));
    await warte(t);
    expect(a.meldungen.android.gefragt, 1);
  });

  testWidgets('BEIM EINSPIELEN STEHT DA, DASS ES LAEUFT, und ein zweiter Klick '
      'tut nichts', (t) async {
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'sicherung');
    final daten = await t.runAsync(() => a.kern.erstelleSicherung()) as Uint8List;
    final datei = File('${a.verzeichnis.path}/x.bitdm')..writeAsBytesSync(daten);
    wahl.waehlt = GewaehlteDatei(
        pfad: datei.path, name: 'x.bitdm', groesse: daten.length, zettel: 'z', kopiert: false);
    // Damit die Frage nach den Meldungen kommt.
    a.meldungen.android.an = false;
    final laeuft = find.text(en('sicherung.laeuftEin'));
    final knopf = find.text(en('backupRestore').toUpperCase());

    for (final daten in [null, 'quatsch']) {
      if (daten != null) datei.writeAsStringSync(daten);
      a.kern
        ..eingespielt = 0
        ..einspielenHaelt = Completer<void>();
      expect(laeuft, findsNothing);
      await tippe(t, knopf);
      await bis(t, laeuft);
      await tippe(t, knopf);
      expect(wahl.gefragt, 1, reason: 'die Dateiauswahl ging noch einmal auf');
      expect(a.kern.eingespielt, 1);

      a.kern.einspielenHaelt!.complete();
      for (var i = 0; i < 60 && laeuft.evaluate().isNotEmpty; i++) {
        await warte(t);
      }
      expect(laeuft, findsNothing, reason: 'auch nach einem Fehler geht es weiter');
      if (daten == null) {
        await bis(t, find.byKey(const ValueKey('hinweis-frage')));
        await t.tap(find.text(en('n_meldungen.erlaubnisJa').toUpperCase()));
        await warte(t);
      }
      wahl.gefragt = 0;
    }
    expect(find.text(en('backupWrong')), findsOneWidget);
  });

  testWidgets('"ANSTOSS" OHNE PUSH-APP: die Anleitung kommt, der Empfang bleibt',
      (t) async {
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'meldungen');
    expect(a.st.empfangsTakt, EmpfangsTakt.viertelstunde);
    a.st.push = _OhnePushApp();
    await tippe(t, find.text(en('bgPush')));
    await bis(t, find.text(en('pushGuideTitle').toUpperCase()));
    expect(a.st.empfangsTakt, EmpfangsTakt.viertelstunde,
        reason: 'wer nur die Anleitung ansah, bekam danach nichts mehr');
  });

  testWidgets('"NTFY OEFFNEN" OHNE NTFY: es steht in der offenen Anleitung',
      (t) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => false);
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'meldungen');
    a.st.push = _OhnePushApp();
    await tippe(t, find.text(en('bgPush')));
    await tippe(t, find.text(en('pushOpenNtfy').toUpperCase()));
    expect(find.text(en('pushNoNtfy')).hitTestable(), findsOneWidget);
    await tippe(t, find.text(en('close').toUpperCase()).last);
    expect(find.text(en('pushGuideTitle').toUpperCase()), findsNothing);
    expect(find.text(en('pushNoNtfy')), findsNothing,
        reason: 'der Satz tauchte danach unter "Zugriff" auf');
  });

  testWidgets('DIE PUSH-APP LEHNT AB: es steht beim Empfang, nicht beim Zugriff',
      (t) async {
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'meldungen');
    a.st.push = _PushAppLehntAb();
    await tippe(t, find.text(en('bgPush')));
    final satz = find.text(en('pushFailed'));
    expect(satz, findsOneWidget);
    expect(t.getTopLeft(satz).dy, greaterThan(t.getTopLeft(find.text(en('bgPush'))).dy));

    await tippe(t, find.text(en('bg15')));
    expect(satz, findsNothing, reason: 'eine andere Wahl macht ihn hinfaellig');
  });

  testWidgets('DIE PUSH-APP SAGT SOFORT AB: der Kasten steht gleich da', (t) async {
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'meldungen');
    a.st.push = _PushAppSagtSofortAb(a.st.pushFehlgeschlagen);
    await tippe(t, find.text(en('bgPush')));
    await bis(t, find.text(en('n_meldungen.pushGestoert')));
    expect(a.st.empfangsTakt, EmpfangsTakt.push);
    expect(a.wecker.plan.minuten, 15);
  });

  testWidgets('FREMDER PUSH-SERVER: es steht bei der Einstellung', (t) async {
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'meldungen');
    a.st.push = _ZweiPushApps();
    await t.runAsync(() async {
      await a.st.push!.melde(verteilerName: 'io.heckel.ntfy');
      a.st.empfangsTakt = EmpfangsTakt.push;
      await a.st.nimmPushEndpunkt('https://ntfy.sh/upAbc');
    });
    await warte(t);
    final satz = find.text(en('n_meldungen.pushFremd'));
    expect(satz, findsOneWidget);
    expect(a.wecker.plan.minuten, 15,
        reason: 'ohne Anstoss muss BitDM selbst nachsehen');

    await t.runAsync(() => a.st.nimmPushEndpunkt('https://push.bitdm.net/upAbc'));
    await warte(t);
    expect(satz, findsNothing);
  });

  testWidgets('ZWEI PUSH-APPS: man waehlt eine', (t) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'),
            (c) async => c.method == 'appName' &&
                    (c.arguments as Map)['paket'] == 'io.heckel.ntfy'
                ? 'ntfy'
                : null);
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'meldungen');
    final apps = _ZweiPushApps();
    a.st.push = apps;
    await tippe(t, find.text(en('bgPush')));
    expect(find.text(en('pushGuideTitle').toUpperCase()), findsNothing,
        reason: 'die Anleitung zum Installieren hilft hier nicht');
    expect(find.text(en('n_meldungen.pushWahl')), findsOneWidget);
    expect(find.text('ntfy'), findsOneWidget);
    expect(find.text('org.beispiel.push'), findsOneWidget,
        reason: 'ohne Namen steht die Kennung da');

    // Abbrechen aendert nichts.
    await t.tap(find.text(en('cancel')));
    await warte(t);
    expect(apps.gewaehlt, isEmpty);
    expect(a.st.empfangsTakt, EmpfangsTakt.viertelstunde);

    await tippe(t, find.text(en('bgPush')));
    await t.tap(find.text('ntfy'));
    await warte(t);
    expect(apps.gewaehlt, ['io.heckel.ntfy']);
    // Gespeichert wird in echter Zeit.
    for (var i = 0; i < 60 && a.st.empfangsTakt != EmpfangsTakt.push; i++) {
      await warte(t);
    }
    expect(a.st.empfangsTakt, EmpfangsTakt.push);
    // Die gewaehlte App antwortet.
    await t.runAsync(() => a.st.nimmPushEndpunkt('https://push.bitdm.net/upAbc'));
  });

  testWidgets('"STICK PRUEFEN" ist fuer Vorlesehilfen ein Knopf', (t) async {
    final semantik = t.ensureSemantics();
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'sperre');
    await tippe(t, find.text(en('hw')));
    expect(t.getSemantics(find.bySemanticsLabel(en('fidoProbe'))),
        isSemantics(label: en('fidoProbe'), isButton: true, hasTapAction: true));
    semantik.dispose();
  });

  testWidgets('MELDEN NACH EINEM KALTSTART: alle Nachrichten stehen zur Wahl',
      (t) async {
    await starte(t);
    final alice = a.st.aktiveKontakte.firstWhere((k) => k.id.endsWith('q2lx')).id;
    final alle = await t.runAsync(() => a.kern.getMessages(alice));
    expect(alle!.length, greaterThan(1));
    expect(a.st.verlaeufe[alice]?.length ?? 0, lessThan(alle.length),
        reason: 'der Chat war offen — dann prueft dieser Test nichts');

    await t.longPress(find
        .byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('2L-X'))
        .first);
    await warte(t);
    await tippe(t, find.text(en('melden.knopf')));
    for (final m in alle.where((m) => m.text.trim().isNotEmpty)) {
      expect(find.byKey(ValueKey('melden-nachricht-${m.id}')), findsOneWidget,
          reason: m.text);
    }
  });

  testWidgets('MELDEN OHNE GRUND: der Hinweis kommt ins Bild', (t) async {
    await starte(t, groesse: const Size(360, 640));
    final alice = a.st.aktiveKontakte.firstWhere((k) => k.id.endsWith('q2lx')).id;
    await t.runAsync(() async {
      for (var i = 0; i < 12; i++) {
        await a.kern.sendMessage(alice, 'Nachricht $i\nzweite Zeile');
      }
    });
    await t.longPress(find
        .byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('2L-X'))
        .first);
    await warte(t);
    await tippe(t, find.text(en('melden.knopf')));
    final senden = find.byKey(const ValueKey('melden-senden'));
    await tippe(t, senden);
    final hinweis = find.byKey(const ValueKey('melden-grund-fehlt'));
    expect(hinweis.hitTestable(), findsOneWidget,
        reason: 'der Hinweis steht ausserhalb des Bildes, der Knopf wirkt tot');
  });

  testWidgets('DATENSCHUTZERKLAERUNG steht unter "About BitDM"', (t) async {
    expect(datenschutzUrl, 'https://bitdm.net/privacy');
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'ueber');
    final zeile = find.byKey(const ValueKey('datenschutz-zeile'));
    await t.ensureVisible(zeile);
    expect(find.descendant(of: zeile, matching: find.text(en('n_rest.datenschutz'))),
        findsOneWidget);
  });
}
