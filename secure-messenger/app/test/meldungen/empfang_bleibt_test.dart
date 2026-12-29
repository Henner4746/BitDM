// empfang_bleibt_test.dart — bei BitDM darf nie still nichts ankommen.
//
// Der Nachttest vom 22.12.2026 fand drei Wege dorthin: nach "Zurueck" oder
// Wegwischen war Dart weg und die Meldung sagte trotzdem "Empfangsbereit";
// ab Android 15 endete der Dienst nach sechs Stunden, und niemand horchte auf
// den Ruf; und mit der App-Sperre verfiel jeder Anstoss.
//
// HIER WIRD DIE DART-SEITE GEPRUEFT: der Plan, den Android bekommt, der Blick,
// das Zurueckfallen und was dabei gesagt wird. Dass die Flutter-Maschine das
// Schliessen wirklich ueberlebt, geht nur auf einem Geraet.

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/empfang.dart';
import 'package:bitdm/core/empfangswecker.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/push.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hilfen.dart';

class _Push extends PushAnbindung {
  _Push() : super(beiEndpunkt: (_) {}, beiAnstoss: () {}, beiAbmeldung: () {});
  PushHindernis? hindernis;
  int gemeldet = 0;
  bool deinstalliert = false;

  @override
  Future<bool> appFehlt({required bool warAngemeldet}) async => deinstalliert;

  /// Was der Verteiler tut, noch bevor die Anmeldung zurueckkehrt.
  void Function()? beimMelden;
  @override
  Future<void> starte() async {}
  @override
  Future<void> melde({String? verteilerName}) async {
    gemeldet++;
    final h = hindernis;
    if (h != null) throw PushException(h);
    beimMelden?.call();
  }

  @override
  Future<void> melde_ab() async {}
}

void main() {
  late Aufbau a;

  setUp(() async => a = await Aufbau.neu());
  tearDown(() => a.raeumeAuf());

  group('Der Plan fuer Android', () {
    test('ohne Sperre: alle 15 Minuten wecken, Dart bleibt, Neustart lohnt', () async {
      await a.st.boot();
      final p = a.wecker.plan;
      expect(p.minuten, 15);
      expect(p.behalten, isTrue,
          reason: 'sonst stirbt Dart mit "Zurueck", und "Empfangsbereit" ist gelogen');
      expect(p.kaltstart, isTrue);
      expect(p.dienst, isTrue);
    });

    test('vor dem ersten boot() wird nichts gemeldet', () async {
      // MUTATION: `|| !bereit` in _meldePlan streichen — dann stellte jeder
      // Kaltstart den Wecker ab, der ihn gerade geweckt hat.
      a.st.einNeuText = 'x';
      a.st.fensterFokus(false);
      a.st.nimmAntippen(a.st.meldeZiele.merke(null));
      expect(a.wecker.plaene, isEmpty);
    });

    test('Frist "sofort": nichts wecken, nichts behalten', () async {
      await a.st.boot();
      await a.st.fuegeBiometrieHinzu();
      await a.st.setzeSperrfrist(0);
      expect(a.wecker.plan.minuten, 0);
      expect(a.wecker.plan.behalten, isFalse);
    });

    test('Frist 5 Minuten: Dart bleibt, aber ein neuer Prozess lohnt nicht', () async {
      await a.st.boot();
      await a.st.fuegeBiometrieHinzu();
      await a.st.setzeSperrfrist(300);
      expect(a.wecker.plan.behalten, isTrue);
      expect(a.wecker.plan.kaltstart, isFalse,
          reason: 'er waere gesperrt und fuehre alle 15 Minuten umsonst hoch');
      expect(a.wecker.plan.text, a.st.meldetexte.bisSperre);
    });

    test('der Text verspricht nur, was stimmt', () async {
      await a.st.boot();
      expect(a.wecker.plan.text, isNot(a.st.empfangLaeuftText));
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.staendig);
      expect(a.wecker.plan.text, a.st.empfangLaeuftText);
      expect(a.wecker.plan.minuten, 15, reason: 'auch "Staendig" hat einen Gurt');
    });

    test('Anstoss: kein Dienst, aber alle vier Stunden selbst nachsehen', () async {
      await a.st.boot();
      a.st.push = _Push();
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.push);
      expect(a.wecker.plan.dienst, isFalse);
      expect(a.wecker.plan.minuten, 240);
      a.st.pushFehlgeschlagen();
      expect(a.wecker.plan.minuten, 15,
          reason: 'geht der Anstoss nicht, muss BitDM selbst nachsehen');
    });

    test('Ruhezeit reist mit; gesperrt bleibt stehen, was Android weiss', () async {
      await a.st.boot();
      await a.st.setzeEinstellungen(a.st.einstellungen
          .copyWith(ruheAn: true, ruheVon: 1300, ruheBis: 400));
      expect(a.wecker.plan.ruheVon, 1300);
      expect(a.wecker.plan.ruheBis, 400);

      a.neuerProzess();
      a.kern.verschlossen = true;
      await a.st.boot();
      expect(a.st.gesperrt, isTrue);
      expect(a.wecker.plan.ruheVon, isNull);
      expect(a.wecker.plan.sprache, isNull);
    });
  });

  group('Der Blick', () {
    test('verbindet, wartet kurz und trennt wieder', () async {
      await a.st.boot();
      await ruhig(500);
      a.st.vordergrund(false);
      await ruhig();
      a.kern.verbunden = a.kern.getrennt = 0;
      await a.st.blick();
      expect(a.kern.verbunden, 1);
      expect(a.kern.getrennt, 1);
      expect(a.st.verbindung, ConnectionState.disconnected);
    });

    test('versucht es mehrmals, wenn das Netz noch schlaeft', () async {
      await a.st.boot();
      await ruhig(500);
      a.st.vordergrund(false);
      await ruhig();
      a.kern
        ..netz = false
        ..verbunden = 0;
      await a.st.blick();
      expect(a.kern.verbunden, 3);
    });

    test('zwei zugleich sind einer', () async {
      await a.st.boot();
      await ruhig(500);
      a.st.vordergrund(false);
      await ruhig();
      a.kern.verbunden = 0;
      await Future.wait([a.st.blick(), a.st.blick()]);
      expect(a.kern.verbunden, 1);
    });

    test('im Vordergrund tut er nichts', () async {
      await a.st.boot();
      await ruhig(500);
      a.kern.getrennt = 0;
      await a.st.blick();
      expect(a.kern.getrennt, 0, reason: 'er kappte die Leitung der offenen App');
    });

    test('nach einem Start ohne Oberflaeche holt er ab', () async {
      await a.st.starteImHintergrund();
      expect(a.st.bereit, isTrue);
      expect(a.kern.verbunden, greaterThan(0));
      expect(a.st.verbindung, ConnectionState.disconnected);
      expect(a.dienst.laeuft, isTrue);
      expect(a.meldungen.gezeigt, isEmpty);
    });

    test('verbindet der Start schon, wartet der Blick darauf', () async {
      // Vom Wecker gestartet: BitDM verbindet beim Aufgehen, und der Blick
      // kommt dazu. Im schwachen Netz oder ueber Tor dauert das laenger als
      // seine Pausen (hier 400 gegen 10 ms) — dann riss er sie wieder ab.
      final stand = <ConnectionState>[];
      a.kern.connectionStateChanges.listen(stand.add);
      final start = a.st.starteImHintergrund();
      await a.st.blick();
      await start;
      await ruhig(500);
      expect(stand, [
        ConnectionState.connecting,
        ConnectionState.online,
        ConnectionState.disconnected,
      ]);
    });

    test('kommt sie nicht zustande, wartet er nicht ewig', () async {
      a.st.blickGeduld = const Duration(milliseconds: 20);
      unawaited(a.st.starteImHintergrund());
      final uhr = Stopwatch()..start();
      await a.st.blick();
      expect(uhr.elapsedMilliseconds, lessThan(350));
      // Einmal der Start, einmal der Blick. Weitere Versuche warteten nur noch
      // einmal ebenso lange, und Android laesst ihm keine Minute.
      expect(a.kern.verbunden, 2);
      expect(a.kern.getrennt, greaterThan(0));
    });

    test('oeffnet jemand die App waehrend des Starts, geht der Dienst aus', () async {
      // Gestartet hat ihn Android (nach Neustart oder Update), nicht Dart:
      // `laeuft` ist also false. MUTATION: in _beendeHintergrundempfang wieder
      // danach fragen — dann bliebe die dauerhafte Meldung neben der offenen App.
      final start = a.st.starteImHintergrund();
      a.st.vordergrund(true);
      await start;
      expect(a.dienst.laeuft, isFalse);
      expect(a.dienst.gestoppt, greaterThan(0));
      final bisher = a.dienst.gestoppt;
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.aus);
      expect(a.dienst.gestoppt, greaterThan(bisher));
    });
  });

  group('Bis zur Sperre', () {
    test('5 Minuten Frist: die Leitung bleibt offen, statt nie etwas zu holen', () async {
      // MUTATION: `|| empfangEndetMitFrist` in _leitungBleibt streichen. Der
      // erste Blick kaeme dann nach 15 Minuten, gesperrt wird nach 5.
      await a.st.boot();
      await a.st.fuegeBiometrieHinzu();
      await a.st.setzeSperrfrist(300);
      await ruhig(500);
      a.kern.getrennt = 0;
      a.st.vordergrund(false);
      await ruhig();
      expect(a.kern.getrennt, 0);
      expect(a.st.verbindung, ConnectionState.online);
      expect(a.dienst.texte.last, a.st.meldetexte.bisSperre);
    });

    test('reisst sie im Hintergrund ab, wird neu verbunden', () async {
      await a.st.boot();
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.staendig);
      await ruhig(500);
      a.st.vordergrund(false);
      await ruhig();
      a.kern.verbunden = 0;
      await a.kern.disconnect();
      await ruhig(1800);
      expect(a.kern.verbunden, greaterThan(0),
          reason: 'bis 22.12.2026 blieb "Staendig" nach dem ersten Netzwechsel stumm');
    });

    test('im 15-Minuten-Takt nicht', () async {
      await a.st.boot();
      await ruhig(500);
      a.st.vordergrund(false);
      await ruhig();
      a.kern.verbunden = 0;
      await ruhig(1800);
      expect(a.kern.verbunden, 0);
    });
  });

  group('Android beendet den Empfang', () {
    test('"Staendig" faellt auf 15 Minuten zurueck und sagt es einmal', () async {
      await a.st.boot();
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.staendig);
      await ruhig(500);
      a.st.vordergrund(false);
      await ruhig();
      a.st.empfangBeendet('zeitAbgelaufen');
      a.st.empfangBeendet('zeitAbgelaufen');
      await ruhig();
      expect(a.st.empfangsHindernis, 'zeitAbgelaufen');
      expect(a.meldungen.texte, [a.st.meldetexte.schwaecher]);
      expect(a.wecker.plan.minuten, 15);
      expect(a.wecker.plan.text, isNot(a.st.empfangLaeuftText));
      expect(a.st.empfangsTakt, EmpfangsTakt.staendig,
          reason: 'die Wahl des Nutzers bleibt stehen');
    });

    test('laesst Android den Dienst gar nicht erst zu, ebenso', () async {
      await a.st.boot();
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.staendig);
      await ruhig(500);
      a.dienst.erlaubt = false;
      a.st.vordergrund(false);
      await ruhig();
      expect(a.st.empfangsHindernis, 'nichtErlaubt');
      expect(a.meldungen.texte, [a.st.meldetexte.schwaecher]);

      // Beim naechsten Weglegen klappt es wieder.
      a.dienst.erlaubt = true;
      a.st.vordergrund(true);
      a.st.vordergrund(false);
      await ruhig();
      expect(a.st.empfangsHindernis, isNull);
      // Und die dauerhafte Meldung sagt es auch: sonst stuende dort weiter
      // "Sieht alle 15 Minuten nach", obwohl laengst alles sofort kommt.
      expect(a.dienst.texte.last, a.st.empfangLaeuftText);
      expect(a.wecker.plan.text, a.st.empfangLaeuftText);
    });

    test('im Takt ist es kein Alarm: der Wecker klingelt ja weiter', () async {
      await a.st.boot();
      await ruhig(500);
      a.st.vordergrund(false);
      await ruhig();
      a.st.empfangBeendet('zeitAbgelaufen');
      await ruhig();
      expect(a.meldungen.gezeigt, isEmpty);
    });

    test('EmpfangsDienst glaubt Android, statt sich fuer laufend zu halten', () async {
      const kanal = MethodChannel('bitdm/empfang');
      final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      m.setMockMethodCallHandler(kanal, (_) async => false);
      final d = EmpfangsDienst();
      await d.starte(titel: 'a', text: 'b');
      expect(d.laeuft, isFalse);
      m.setMockMethodCallHandler(kanal, (_) async => true);
      await d.starte(titel: 'a', text: 'b');
      expect(d.laeuft, isTrue);
      m.setMockMethodCallHandler(kanal, null);
    });

    test('Dart horcht auf die Rufe von Android', () async {
      const kanal = MethodChannel('bitdm/empfang');
      final rufe = <String>[];
      Empfangswecker().horche(
          blick: () async => rufe.add('blick'), beiEnde: (w) => rufe.add(w));
      final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      for (final was in ['blick', 'zeitAbgelaufen', 'nichtErlaubt']) {
        await m.handlePlatformMessage(kanal.name,
            const StandardMethodCodec().encodeMethodCall(MethodCall(was)), (_) {});
      }
      expect(rufe, ['blick', 'zeitAbgelaufen', 'nichtErlaubt']);
      kanal.setMethodCallHandler(null);
    });
  });

  group('Gesperrt', () {
    test('ein Anstoss ergibt eine neutrale Meldung, immer dieselbe', () async {
      await a.st.boot();
      a.st.push = _Push();
      await a.st.fuegeBiometrieHinzu();
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.push);
      a.st.vordergrund(false); // Frist "sofort"
      await ruhig();
      expect(a.st.gesperrt, isTrue);
      await a.st.beiAnstoss();
      await a.st.beiAnstoss();
      expect(a.meldungen.texte.toSet(), {a.st.meldetexte.vielleicht});
      expect(a.meldungen.gezeigt.map((m) => m.id).toSet(), hasLength(1),
          reason: 'hoechstens eine gleichzeitig');

      // Beim Oeffnen ist sie erledigt.
      a.st.vordergrund(true);
      await ruhig();
      expect(a.meldungen.weg, contains(a.meldungen.gezeigt.first.id));

      // Und wer schon vor dem Sperrbildschirm steht, braucht keine.
      final bisher = a.meldungen.gezeigt.length;
      expect(a.st.gesperrt, isTrue);
      await a.st.beiAnstoss();
      expect(a.meldungen.gezeigt, hasLength(bisher));
    });

    test('nicht in der Ruhezeit — auch nach einem Neustart des Prozesses', () async {
      await a.st.boot();
      a.st.push = _Push();
      await a.st.fuegeBiometrieHinzu();
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.push);
      a.neuerProzess();
      a.kern.verschlossen = true;
      final jetzt = DateTime.now();
      final m = jetzt.hour * 60 + jetzt.minute;
      a.wecker.zettel =
          Merkzettel(ruheVon: (m + 1430) % 1440, ruheBis: (m + 10) % 1440);
      await a.st.starteImHintergrund();
      await a.st.beiAnstoss();
      expect(a.st.gesperrt, isTrue);
      expect(a.meldungen.gezeigt, isEmpty);
    });

    test('ohne Anstoss als Empfangsart kommt keine', () async {
      await a.st.boot();
      await a.st.fuegeBiometrieHinzu();
      a.st.vordergrund(false);
      await ruhig();
      await a.st.beiAnstoss();
      expect(a.meldungen.gezeigt, isEmpty);
    });

    test('"Nie sperren" nach einem Neustart: einmal sagen, dann Ruhe', () async {
      await a.st.boot();
      await a.st.fuegeBiometrieHinzu();
      await a.st.setzeSperrfrist(-1);
      expect(a.wecker.plan.kaltstart, isFalse,
          reason: 'ein neuer Prozess waere gesperrt; das sagt Android selbst');
      expect(a.wecker.plan.hinweis, a.st.meldetexte.gesperrtSeitNeustart);
      expect(a.wecker.plan.minuten, 15, reason: 'solange er laeuft, empfaengt er');

      a.neuerProzess();
      a.kern.verschlossen = true;
      await a.st.starteImHintergrund();
      expect(a.meldungen.texte, [a.st.meldetexte.gesperrtSeitNeustart]);
      expect(a.wecker.plan.minuten, 0, reason: 'sonst kaeme sie alle 15 Minuten');
      expect(a.dienst.gestoppt, greaterThan(0),
          reason: 'der Dienst, den Android von selbst startete, darf nicht '
              'weiter "Empfangsbereit" zeigen');
    });
  });

  group('Anstoss (Push)', () {
    Future<_Push> anstoss() async {
      await a.st.boot();
      final p = _Push();
      a.st.push = p;
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.push);
      await ruhig(500);
      return p;
    }

    test('beim Weglegen wird getrennt, sonst stoesst der Relay nie an', () async {
      await anstoss();
      a.st.vordergrund(false);
      await ruhig(200);
      expect(a.st.verbindung, ConnectionState.disconnected);
    });

    test('ein Anstoss holt ab und trennt wieder', () async {
      await anstoss();
      a.st.vordergrund(false);
      await ruhig(200);
      a.kern.verbunden = 0;
      await a.st.beiAnstoss();
      expect(a.kern.verbunden, 1);
      expect(a.st.verbindung, ConnectionState.disconnected);
    });

    test('die Anmeldung wird bei jedem Start erneuert', () async {
      await anstoss();
      a.neuerProzess();
      final p = _Push();
      a.st.push = p;
      await a.st.boot();
      await ruhig();
      expect(p.gemeldet, 1);
    });

    test('ist die Push-App weg, sieht BitDM selbst nach und sagt es', () async {
      await anstoss();
      a.neuerProzess();
      a.st.push = _Push()..hindernis = PushHindernis.keinVerteiler;
      await a.st.boot();
      await ruhig();
      expect(a.st.pushGestoert, isTrue);
      expect(a.wecker.plan.minuten, 15);
    });

    test('lehnt die Push-App gleich beim Einschalten ab, steht es da', () async {
      await a.st.boot();
      a.st.push = _Push()..beimMelden = a.st.pushFehlgeschlagen;
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.push);
      expect(a.st.empfangsTakt, EmpfangsTakt.push);
      expect(a.st.pushGestoert, isTrue);
      expect(a.wecker.plan.minuten, 15);
      // Eine andere Wahl macht es hinfaellig.
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.stunde);
      a.st.pushFehlgeschlagen();
      expect(a.st.pushGestoert, isFalse);
      expect(a.wecker.plan.minuten, 60);
    });

    test('schweigt die Push-App, steht es nach einer Weile da', () async {
      // Laenger als das Umstellen selbst auf einem lahmen Rechner braucht: mit
      // 300 ms war die Geduld bei GitHub manchmal schon um (26.12.2026).
      a.st.pushGeduld = const Duration(seconds: 3);
      await a.st.boot();
      a.st.push = _Push();
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.push);
      expect(a.st.pushGestoert, isFalse, reason: 'noch kann sie antworten');
      for (var i = 0; i < 40 && !a.st.pushGestoert; i++) {
        await ruhig(250);
      }
      expect(a.st.pushGestoert, isTrue);
      expect(a.wecker.plan.minuten, 15);
      // Antwortet sie doch noch, ist alles gut.
      await a.st.nimmPushEndpunkt('https://push.bitdm.net/upAbc');
      expect(a.st.pushGestoert, isFalse);
      expect(a.wecker.plan.minuten, 240);
    });

    test('hat sie geantwortet, bleibt es dabei', () async {
      a.st.pushGeduld = const Duration(milliseconds: 300);
      await a.st.boot();
      a.st.push = _Push()
        ..beimMelden =
            () => unawaited(a.st.nimmPushEndpunkt('https://push.bitdm.net/upAbc'));
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.push);
      await ruhig(500);
      expect(a.st.pushGestoert, isFalse);
      expect(a.wecker.plan.minuten, 240);
    });

    test('abgemeldet heisst 15 Minuten, nicht "aus"', () async {
      await anstoss();
      await a.st.pushAbgemeldet();
      expect(a.st.empfangsTakt, EmpfangsTakt.viertelstunde);
      expect(a.meldungen.texte, [a.st.meldetexte.anstossWeg]);
    });

    test('kam die Abmeldung anderswo an, gelten Anzeige und Wecker trotzdem', () async {
      await anstoss();
      final offen = a.st;
      final wecker = a.wecker;
      offen.vordergrund(false);
      await ruhig(200);
      expect(wecker.plan.minuten, 240);

      // Ein zweiter Lauf auf denselben Dateien nimmt sie entgegen und speichert.
      a.neuerProzess();
      a.st.push = _Push();
      await a.st.boot();
      await a.st.pushAbgemeldet();
      expect(a.meldungen.texte, [a.st.meldetexte.anstossWeg]);

      offen.vordergrund(true);
      await ruhig(200);
      expect(offen.empfangsTakt, EmpfangsTakt.viertelstunde);
      expect(wecker.plan.minuten, 15);
      // Und es haelt: nichts schreibt den alten Stand zurueck.
      a.neuerProzess();
      await a.st.boot();
      expect(a.st.empfangsTakt, EmpfangsTakt.viertelstunde);
    });

    test('... auch ohne dass jemand BitDM oeffnet, beim naechsten Blick', () async {
      await anstoss();
      final offen = a.st;
      final wecker = a.wecker;
      final dienst = a.dienst;
      offen.vordergrund(false);
      await ruhig(200);
      a.neuerProzess();
      a.st.push = _Push();
      await a.st.boot();
      await a.st.pushAbgemeldet();

      await offen.blick();
      await ruhig(200);
      expect(wecker.plan.minuten, 15);
      expect(dienst.laeuft, isTrue);
    });

    test('ist die Push-App weg und niemand sagt es, faellt es trotzdem auf', () async {
      for (final oeffnen in [true, false]) {
        final p = await anstoss();
        a.st.vordergrund(false);
        await ruhig(200);
        expect(a.wecker.plan.minuten, 240);
        p.deinstalliert = true;
        oeffnen ? a.st.vordergrund(true) : await a.st.blick();
        await ruhig(200);
        expect(a.st.pushGestoert, isTrue, reason: 'geoeffnet: $oeffnen');
        expect(a.wecker.plan.minuten, 15, reason: 'geoeffnet: $oeffnen');
        a.neuerProzess();
      }
    });

    // Android ruft, sobald eine App entfernt ist (Empfangswecker.kt).
    test('... auch mitten in einem Blick und bei offener App', () async {
      for (final offen in [true, false]) {
        final p = await anstoss();
        a.st.blickOffen = const Duration(seconds: 1);
        if (!offen) {
          a.st.vordergrund(false);
          await ruhig(100);
        }
        p.deinstalliert = true;
        unawaited(a.st.blick());
        await ruhig(200);
        expect(a.st.pushGestoert, isTrue, reason: 'offen: $offen');
        expect(a.wecker.plan.minuten, 15, reason: 'offen: $offen');
        await ruhig(1200);
        a.neuerProzess();
      }
    });

    test('der Satz kommt erst, wenn der Wecker steht', () async {
      await anstoss();
      a.st.vordergrund(false);
      await ruhig(200);
      final zuFrueh = <bool>[];
      a.wecker.beimPlanen = () async {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        zuFrueh.add(a.meldungen.texte.isNotEmpty);
      };
      await a.st.pushAbgemeldet();
      expect(a.wecker.plan.minuten, 15);
      expect(a.meldungen.texte, [a.st.meldetexte.anstossWeg]);
      expect(zuFrueh, isNotEmpty);
      expect(zuFrueh, everyElement(isFalse));
    });

    test('ist die Push-App wieder da, genuegt es, BitDM zu oeffnen', () async {
      final p = await anstoss();
      a.st.pushFehlgeschlagen();
      a.st.vordergrund(false);
      await ruhig(200);
      p.beimMelden =
          () => unawaited(a.st.nimmPushEndpunkt('https://push.bitdm.net/upNeu'));
      a.st.vordergrund(true);
      await ruhig(200);
      expect(a.st.pushGestoert, isFalse);
      expect(a.wecker.plan.minuten, 240);
    });

    test('die eigene Abmeldung wirft die neue Wahl nicht um', () async {
      await anstoss();
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.staendig);
      await a.st.pushAbgemeldet();
      expect(a.st.empfangsTakt, EmpfangsTakt.staendig);
      expect(a.meldungen.gezeigt, isEmpty);
    });
  });
}
