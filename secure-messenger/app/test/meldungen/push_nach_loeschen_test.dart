// Die Adresse fuer den Anstoss gehoert zu EINER Identitaet. Nach "Alles loeschen" und nach
// einer Abmeldung meldet sich BitDM beim Verteiler ab, und die naechste Identitaet bekommt
// eine neue.
//
// Der Verteiler selbst ist eine andere App. Nachgestellt ist, was BitDM von ihm sieht: je
// Anmeldung eine neue Adresse, solange nicht abgemeldet wurde dieselbe
// (connector 3.1.2, DBStore.RegistrationsStore: Token je Anmeldung zufaellig).

import 'dart:async';

import 'package:bitdm/core/empfang.dart';
import 'package:bitdm/core/push.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hilfen.dart';

class _Verteiler extends PushAnbindung {
  _Verteiler(this.nenne) : super(beiEndpunkt: (_) {}, beiAnstoss: () {}, beiAbmeldung: () {});

  final Future<void> Function(String) nenne;
  String? angemeldet;
  int _nr = 0;

  /// Der Kanal zu Android antwortet nicht.
  bool stumm = false;

  /// Das Abmelden kam nie an.
  bool taub = false;
  int abgemeldet = 0;
  String? gemerkterVerteiler;
  final gewaehlt = <String?>[];

  @override
  Future<void> starte() async {}
  @override
  Future<String?> aktuellerVerteiler() async => gemerkterVerteiler;
  @override
  Future<void> melde({String? verteilerName}) async {
    gewaehlt.add(verteilerName);
    gemerkterVerteiler = verteilerName ?? 'ntfy';
    await nenne(angemeldet ??= 'https://push.bitdm.net/upNr${++_nr}');
  }

  @override
  Future<void> melde_ab() async {
    abgemeldet++;
    if (!taub) {
      angemeldet = null;
      gemerkterVerteiler = null;
    }
    if (stumm) await Completer<void>().future;
  }
}

void main() {
  late Aufbau a;
  late _Verteiler v;

  setUp(() async {
    a = await Aufbau.neu();
    v = _Verteiler((e) => a.st.nimmPushEndpunkt(e));
    a.st.push = v;
    await a.st.boot();
    await a.st.setzeEmpfangsTakt(EmpfangsTakt.push);
    await a.st.verbindeJetzt();
    await ruhig();
    expect(a.kern.pushEndpunkt, 'https://push.bitdm.net/upNr1');
  });
  tearDown(() => a.raeumeAuf());

  Future<void> neueIdentitaet() async {
    a.kern.pushEndpunkt = null; // Ein anderes Konto beim Relay.
    await a.st.identitaetAnlegen();
    await a.st.verbindeJetzt();
    await ruhig();
  }

  test('NACH DEM LOESCHEN IST BITDM ABGEMELDET, und alles steht wie ab Werk', () async {
    await a.st.allesLoeschen();
    expect(v.abgemeldet, greaterThan(0));
    expect(v.angemeldet, isNull);
    expect(a.st.pushEndpunkt, isNull);
    expect(a.st.empfangsTakt, EmpfangsTakt.viertelstunde);
  });

  test('DIE NAECHSTE IDENTITAET BEKOMMT DIE ALTE ADRESSE NIE', () async {
    await a.st.allesLoeschen();
    await neueIdentitaet();
    expect(a.kern.pushEndpunkt, isNull, reason: 'von selbst geht gar keine hin');

    await a.st.setzeEmpfangsTakt(EmpfangsTakt.push);
    await ruhig();
    expect(a.kern.pushEndpunkt, 'https://push.bitdm.net/upNr2');
  });

  test('NACH EINER ABMELDUNG DASSELBE', () async {
    await a.kern.wipeEverything(); // Der echte Kern hat die Identitaet da schon vergessen.
    await a.st.nachAbmeldung();
    expect(v.angemeldet, isNull);
    expect(a.st.pushEndpunkt, isNull);
    await neueIdentitaet();
    expect(a.kern.pushEndpunkt, isNull);
  });

  test('ANTWORTET NIEMAND, wartet das Loeschen nicht', () async {
    v.stumm = true;
    await a.st.allesLoeschen().timeout(const Duration(seconds: 5));
    expect(a.st.hatIdentitaet, isFalse);
  });

  test('KAM DAS ABMELDEN NIE AN, gilt die alte trotzdem nicht mehr', () async {
    v.taub = true;
    await a.st.allesLoeschen();
    await neueIdentitaet();
    // Nennt der Verteiler sie noch einmal, von selbst oder auf Nachfrage:
    await a.st.nimmPushEndpunkt('https://push.bitdm.net/upNr1');
    expect(a.kern.pushEndpunkt, isNull);
    await a.st.setzeEmpfangsTakt(EmpfangsTakt.push);
    await a.st.verbindeJetzt();
    await ruhig();
    expect(a.kern.pushEndpunkt, isNull);
    expect(a.st.pushGestoert, isTrue, reason: 'es steht da, und BitDM sieht selbst nach');
  });

  test('VOR DEM EINSCHALTEN FAELLT EIN REST VON FRUEHER, die gewaehlte App bleibt', () async {
    // BitDM wurde beendet, bevor das Abmelden ankam: im neuen Prozess weiss es von der
    // alten Adresse nichts mehr.
    a.neuerProzess();
    a.st.push = v;
    a.kern.simulateExistingIdentity = false;
    v.gemerkterVerteiler = 'andere.app';
    await a.st.boot();
    a.st.empfangsTakt = EmpfangsTakt.viertelstunde;
    await neueIdentitaet();
    await a.st.setzeEmpfangsTakt(EmpfangsTakt.push);
    await ruhig();
    expect(a.kern.pushEndpunkt, 'https://push.bitdm.net/upNr2');
    expect(v.gewaehlt.last, 'andere.app');
  });
}
