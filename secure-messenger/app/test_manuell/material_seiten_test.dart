// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
// material_seiten_test.dart: die Unterseiten und Fenster der Einstellungen im Thema "Material",
// zum Ansehen. Gebaut und aufgerufen wie material_bilder_test.dart; dazu die Lage "lang" (die ganze
// Seite auf einmal) und TEIL=seiten, fenster oder karten.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/empfang.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/lock/key_vault.dart';
import 'package:bitdm/core/net/eigener_server.dart';
import 'package:bitdm/core/net/server_pruefung.dart';
import 'package:bitdm/core/real_messenger_core.dart' show GeraetAnzeige, ListenStand;
import 'package:bitdm/core/verbindungstest.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'm3_bilder_hilfe.dart';

const _teil = String.fromEnvironment('TEIL');
const _passwort = 'Kupfer-Regen-Turm-Zaun-9042';

/// Mit zwei Geraeten und einem Server, den man pruefen kann.
class _Stand extends AppState {
  _Stand(super.core, {super.tresor, super.ablagen});

  ListenStand stand = ListenStand.mitglied;
  bool neues = false, aelter = false;
  String? code;
  EigenerServer? server;

  void setze(void Function() tun) {
    tun();
    notifyListeners();
  }

  @override
  bool get hatGeraeteliste => true;
  @override
  ListenStand get geraeteStand => stand;
  @override
  bool get neuesGeraetDa => neues;
  @override
  String? get neuesGeraetName => 'Android';
  @override
  bool get listeBeimServerAelter => aelter;
  @override
  String? get beitrittscode => code;
  @override
  DateTime? get beitrittscodeBis => DateTime.now().add(const Duration(minutes: 8));
  @override
  Future<String?> starteHinzufuegen() async {
    setze(() => code = 'K7QP-2M5X-4TVB-3HRS');
    return code;
  }

  @override
  void beendeHinzufuegen() => setze(() => code = null);
  @override
  List<GeraetAnzeige> get eigeneGeraete => [
        GeraetAnzeige(id: 1, istDieses: true, name: 'Android', seit: DateTime.utc(2026, 11, 3, 9, 12)),
        GeraetAnzeige(id: 2, istDieses: false, name: 'Windows', eigenerName: 'Arbeitszimmer', seit: DateTime.utc(2026, 12, 1, 18, 40)),
      ];
  @override
  EigenerServer? get eigenerServer => server;
  @override
  Future<ServerErgebnis> pruefeServerAdresse(EigenerServer s) async =>
      ServerErgebnis(ServerBefund.gut, s, anhaenge: true, push: false);
}

AppState _baue(FakeMessengerCore kern,
        {VaultSecretStore? tresor, SchluesselAblage Function(UnlockFactorKind)? ablagen}) =>
    _Stand(kern, tresor: tresor, ablagen: ablagen);

void main() => jedeLage(_runde, lang: true, state: _baue);

Future<void> _runde(Bilderbuehne b) async {
  final Bilderbuehne(:tester, :warte, :bild) = b;
  final st = b.st as _Stand;
  bool teil(String t) => _teil.isEmpty || _teil.split(',').contains(t);

  Future<void> einst() async {
    for (var i = 0; i < 4 && !b.da('reiter-set'); i++) {
      await b.zurueck();
    }
    await b.tippeKey('reiter-set');
  }

  Future<void> gruppe(String g) async {
    await einst();
    await b.tippeKey('einst-$g');
  }

  if (teil('karten')) {
    final roll = find
        .descendant(of: find.byKey(const PageStorageKey('m3-chatliste')), matching: find.byType(Scrollable))
        .first;
    void oben() => tester.state<ScrollableState>(roll).position.jumpTo(0);
    for (final (name, tun) in [
      ('beitritt', () => st.stand = ListenStand.beitrittNoetig),
      ('beitritt-wartet', () => st.stand = ListenStand.wartetAufBestaetigung),
      ('nach-verlust', () => st.aelter = true),
      ('neues-geraet', () => st.neues = true),
      ('zwoelf-woerter', () => st.einstellungen = st.einstellungen.copyWith(woerterPruefen: true, woerterGefragt: true)),
      ('sicherung', () => st.einstellungen = st.einstellungen.copyWith(sicherungAngebot: true)),
    ]) {
      st.setze(tun);
      await warte(2);
      oben();
      await warte(2);
      await bild('karte-$name');
      st.setze(() {
        st
          ..stand = ListenStand.mitglied
          ..einstellungen = st.einstellungen.copyWith(woerterPruefen: false, sicherungAngebot: false)
          ..aelter = false
          ..neues = false;
      });
      await warte(2);
    }
  }

  if (teil('fenster')) {
    await gruppe('verbindung');
    await b.tippeKey('einstellungen-server');
    await bild('server');
    await tester.enterText(find.byKey(const ValueKey('server-adresse')), 'chat.beispiel.org');
    await warte(1);
    await b.tippeKey('server-pruefen');
    await bild('server-geprueft');
    await b.tippeKey('server-umschalten');
    await bild('server-frage');
    await b.zurueck();
    await b.zurueck();

    await gruppe('konto');
    await b.tippeKey('einstellungen-geraete');
    await bild('geraete');
    await b.tippeKey('umbenennen-2');
    await bild('geraete-name');
    await b.zurueck();
    await b.tippeKey('geraet-hinzufuegen');
    await bild('geraete-code');
    await b.tippeKey('code-schliessen');
    await b.zurueck();

    await gruppe('notfall');
    await b.tippe(find.descendant(
        of: find.byKey(const ValueKey('einst-seite-notfall')), matching: find.text('Einrichten')));
    await bild('fern');
    await b.zurueck();
    await b.tippe(find.text('Codewort festlegen'));
    await bild('codewort');
    await b.zurueck();
    await b.tippe(find.text('Panik-Modus'));
    await bild('panik');
    await b.zurueck();

    await gruppe('sperre');
    await b.tippe(find.text('App-Passwort'));
    await tester.enterText(find.byKey(const ValueKey('passwort-eins')), 'Kupfer-Regen');
    await warte(2);
    await bild('passwort');
    await b.zurueck();
    await b.tippe(find.text('Hardware-Sicherheitsschlüssel'));
    await bild('stick');
    await b.zurueck();
    await b.tippeKey('mehr-dazu-schloss');
    await bild('mehr-dazu');
    await b.zurueck();

    // Push laeuft: der Weg zur Anleitung und sie selbst.
    st.setze(() => st.empfangsTakt = EmpfangsTakt.vonMinuten(-2));
    await gruppe('meldungen');
    await bild('seite-meldungen-push');
    await b.tippe(find.text('Anleitung nochmal zeigen'));
    await bild('push-anleitung');
    await b.zurueck();
    st.setze(() => st.empfangsTakt = EmpfangsTakt.viertelstunde);

    await einst();
    await b.tippeKey('reiter-chats');
    final alice = st.offeneAnfragen.first.id;
    await b.tippeKey('anfrage-mehr-$alice');
    await b.tippeKey('anfrage-melden-$alice');
    await bild('melden');
    await b.zurueck();
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');

    // Eine Fernloeschung laeuft.
    st.setze(() => st.fernloeschung = st.fernloeschung.copyWith(
        an: true, faellig: DateTime.now().toUtc().add(const Duration(minutes: 9))));
    await warte(2);
    await bild('fern-balken');
    st.setze(() => st.fernloeschung = st.fernloeschung.copyWith(an: false, ohneFaellig: true));
    await warte(2);
  }

  if (teil('seiten')) {
    for (final g in ['konto', 'sperre', 'privat', 'sicherung', 'notfall', 'meldungen', 'chats', 'verbindung', 'ueber']) {
      await gruppe(g);
      await bild('seite-$g');
    }
    // Mit allem, was erst nach einer Wahl dasteht.
    await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith(
        naheAn: true, weiterreichen: true, weiterGefragt: true, nurNahbereich: true, ruheAn: true)));
    await gruppe('verbindung');
    final seite = find.byKey(const ValueKey('einst-seite-verbindung'));
    await tester.drag(seite, const Offset(0, -900), warnIfMissed: false);
    await warte(3);
    await bild('seite-verbindung-alles');
    await gruppe('meldungen');
    await bild('seite-meldungen-ruhe');
    await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith(
        naheAn: false, weiterreichen: false, nurNahbereich: false, ruheAn: false)));

    await gruppe('verbindung');
    await b.tippe(find.text('Verbindung prüfen'));
    await warte(8);
    await bild('seite-test-leer');
    st.setze(() => st.testSchritte
      ..clear()
      ..addAll(const [
        Schritt('pruefIdentitaet', Befund.gut, dauer: Duration(milliseconds: 3)),
        Schritt('pruefFunk', Befund.uebersprungen),
        Schritt('pruefRelay', Befund.gut, dauer: Duration(milliseconds: 184)),
        Schritt('pruefAngemeldet', Befund.gut, dauer: Duration(milliseconds: 61)),
        Schritt('pruefLager', Befund.schlecht, rat: 'n_leitung.ratServer', detail: 'HTTP 502'),
      ]));
    await warte(2);
    await bild('seite-test');
    st.setze(() => st.testLaeuft = true);
    await tester.pump(const Duration(milliseconds: 300));
    await bild('seite-test-laeuft');
    st.setze(() => st.testLaeuft = false);

    await einst();
    await b.tippeKey('hilfe-zeile');
    await bild('hilfe');
    await b.tippeKey('hilfe-verloren');
    await bild('hilfe-offen');
    await b.tippeKey('hilfe-lupe');
    await tester.enterText(find.byKey(const ValueKey('hilfe-suche')), 'server');
    await warte();
    await bild('hilfe-suche');
    await tester.enterText(find.byKey(const ValueKey('hilfe-suche')), 'ich will nicht mehr leben');
    await warte(2);
    await bild('beistand');
    await b.zurueck();
    await b.zurueck();

    // Mit Sperre sieht "Zugriff" anders aus.
    await tester.runAsync(() async => st.fuegePasswortHinzu(_passwort));
    await warte(2);
    await gruppe('sperre');
    await bild('seite-sperre-passwort');
  }
}
