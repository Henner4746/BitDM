// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
// galerie_buehne.dart: die Buehne fuer die Bilder auf bitdm.net, in der README und bei F-Droid.
// Die Motive stehen in galerie_bilder_test.dart, die Geschichte dazu (Namen, Chats) hier.
//
// ALLES ERFUNDEN: Menschen, IDs, Bilder. Die zwoelf Woerter ergeben keine gueltige Pruefsumme, nichts
// geht ins Netz. Gezeichnet wird alles von der App selbst.

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/material_farben.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/eigener_server.dart';
import 'package:bitdm/core/net/server_pruefung.dart';
import 'package:bitdm/core/passwortmanager.dart';
import 'package:bitdm/core/real_messenger_core.dart' show GeraetAnzeige, ListenStand;
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/glas_eigen.dart';
import 'package:bitdm/oberflaeche/glas_guete.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/oberflaeche/m3_stil.dart';
import 'package:bitdm/themen.dart' show bauThemen;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/support/n_dialoge_hilfe.dart' show NahfunkAttrappe;
import '../test/support/passwortmanager_attrappe.dart';

const bilderZiel = String.fromEnvironment('ZIEL', defaultValue: '/tmp/galerie');

/// Dieselben erfundenen Woerter wie in einstieg_bilder_test.dart.
const erfundeneWoerter = [
  'velvet', 'orbit', 'maple', 'cinnamon', 'harbor', 'puzzle', //
  'lantern', 'gravity', 'meadow', 'rocket', 'pepper', 'island',
];

const _entwurfsIch = 'bitdmDEMOme2f7k9x3q4tvb8hrsj3nc5wdy6zfmq2lx';
const _fremdeAnfrage = 'bitdmDEMOcarol9hc4lpm8xkv2wrt6ndb3jqy7fszm4kp';

/// Eine erfundene ID, so lang wie eine echte und je Name immer dieselbe.
String erfundeneId(String name) {
  const zeichen = 'abcdefghijklmnopqrstuvwxyz234567';
  var h = 0x811c9dc5;
  for (final c in 'bitdm-galerie-$name'.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
  }
  final aus = StringBuffer();
  for (var i = 0; i < 56; i++) {
    h = (h * 1664525 + 1013904223) & 0xFFFFFFFF;
    aus.write(zeichen[(h >> 24) & 31]);
  }
  return '$aus';
}

final ich = erfundeneId('ich');
final mara = erfundeneId('mara'), nele = erfundeneId('nele'), theo = erfundeneId('theo');
final milo = erfundeneId('milo'), ida = erfundeneId('ida'), oskar = erfundeneId('oskar');
final jule = erfundeneId('jule'), tilda = erfundeneId('tilda'), amira = erfundeneId('amira');
final greta = erfundeneId('greta'), samir = erfundeneId('samir');

/// Heute (oder [tage] Tage frueher) um [std]:[min].
DateTime um(int std, int min, {int tage = 0}) {
  final j = DateTime.now();
  return DateTime(j.year, j.month, j.day - tage, std, min).toUtc();
}

class GalerieKern extends FakeMessengerCore {
  GalerieKern(this.sprache, {this.neu = false, this.gelesen = true}) {
    simulateExistingIdentity = !neu;
  }

  final String sprache;

  /// Noch keine Identitaet, noch keine Chats.
  final bool neu;

  /// Ob schon alles gelesen ist: dann geht ein Chat am Ende auf, statt bei "Neue Nachrichten".
  final bool gelesen;

  /// Die Kennungen der Nachrichten, auf die ein Motiv zeigt.
  final merk = <String, String>{};
  late String wandern, haus;
  bool _erzaehlt = false;

  String s(String de, String en) => sprache == 'de' ? de : en;
  static String _um(String a) => a == _entwurfsIch ? ich : a;

  @override
  String get myId => _um(super.myId);
  @override
  Future<List<String>> createIdentity() async {
    await super.createIdentity();
    return erfundeneWoerter;
  }

  @override
  Future<List<String>> getRecoveryPhrase() async => erfundeneWoerter;
  @override
  Future<List<Contact>> getContacts() async =>
      [for (final k in await super.getContacts()) if (!k.id.startsWith('bitdmDEMO')) k];
  @override
  Future<List<BlockierteAdresse>> getBlockierte() async => const [];
  @override
  Future<void> connect() async {
    // Sonst fragt der Entwurfskern nach einer Sekunde selbst an.
    await blockiere(_fremdeAnfrage);
    await super.connect();
  }

  @override
  Future<List<Gruppe>> getGruppen() async => [
        for (final g in await super.getGruppen())
          Gruppe(
              id: g.id, name: g.name, admin: _um(g.admin), mitglieder: [for (final m in g.mitglieder) _um(m)],
              version: g.version, aktiv: g.aktiv, angeheftet: g.angeheftet, archiviert: g.archiviert,
              stumm: g.stumm, fristSekunden: g.fristSekunden, verlassen: g.verlassen, aufgenommen: g.aufgenommen),
      ];
  @override
  Future<Map<String, Reaktionen>> getReaktionen(String c) async => {
        for (final e in (await super.getReaktionen(c)).entries)
          e.key: {for (final r in e.value.entries) _um(r.key): r.value},
      };
  @override
  Future<Map<String, Stimmen>> getStimmen(String c) async => {
        for (final e in (await super.getStimmen(c)).entries)
          e.key: {for (final r in e.value.entries) _um(r.key): r.value},
      };

  @override
  Future<bool> initialize() async {
    final da = await super.initialize();
    if (da && !_erzaehlt) {
      _erzaehlt = true;
      await _erzaehle();
    }
    return da;
  }

  int _nr = 0;

  String sagt(String chat, String? von, String de, String en, DateTime wann,
      {MessageKind art = MessageKind.text,
      String? auf,
      bool bearbeitet = false,
      bool nah = false,
      DateTime? stern,
      DateTime? weg,
      DateTime? geplant,
      MessageStatus? stand}) {
    final id = 'g${_nr++}';
    simuliereNachricht(Message(
        id: id, chatId: chat, senderId: von ?? ich, text: s(de, en), kind: art, isMine: von == null,
        timestamp: wann, status: stand ?? (von == null ? MessageStatus.read : MessageStatus.delivered),
        antwortAuf: auf, bearbeitet: bearbeitet, ueberNaehe: nah, sternAm: stern, verfaelltAm: weg,
        geplantFuer: geplant));
    return id;
  }

  /// Ein Anhang. [pfad]: die Datei auf der Platte, wenn sie schon da ist.
  String schickt(String chat, String? von, String de, String en, DateTime wann,
      {String? pfad, int? groesse, bool einmal = false, AnhangZustand stand = AnhangZustand.da}) {
    final id = 'g${_nr++}';
    final m = Message(
        id: id, chatId: chat, senderId: von ?? ich, text: s(de, en), kind: MessageKind.anhang, isMine: von == null,
        timestamp: wann, status: von == null ? MessageStatus.read : MessageStatus.delivered);
    simuliereAnhang(
        m,
        AnhangEintrag(
            messageId: id, chatId: chat, senderId: m.senderId, name: m.text,
            groesse: groesse ?? File(pfad!).lengthSync(), zustand: stand, pfad: pfad, einmal: einmal));
    return id;
  }

  /// Wo die gemalten Fotos und die Tonspuren liegen.
  late String ordner;

  Future<void> _erzaehle() async {
    // Wer zuletzt dazukommt, steht in Auswahllisten oben.
    for (final (id, name) in [
      (samir, 'Samir'), (amira, 'Amira'), (tilda, 'Tilda'), (jule, 'Jule'), (oskar, 'Oskar'), //
      (ida, 'Ida'), (milo, 'Milo'), (nele, 'Nele'), (greta, 'Greta'), (theo, 'Theo'), (mara, 'Mara'),
    ]) {
      simuliereAnfrage(id);
      simuliereKontaktZustand(id, ContactState.active);
      await setzeSpitzname(id, name);
    }
    await setVerified(mara, true);

    // MARA: der Chat, den jedes Thema zeigt.
    merk['foto'] = schickt(mara, mara, 'Morgens an der Hütte.jpg', 'Morning at the hut.jpg', um(7, 48), pfad: '$ordner/gipfel.png');
    merk['blick'] = sagt(mara, mara, 'So sah es heute früh aus', 'This was the view this morning', um(7, 48));
    sagt(mara, null, 'Wow, da will ich auch hin!', 'Wow, I want to go there too!', um(8, 2));
    merk['frage'] = sagt(mara, mara, 'Komm Samstag mit! Um acht am Bahnhof, Gleis 3.', 'Join us on Saturday! At eight at the station.', um(8, 10));
    merk['kaffee'] = sagt(mara, null, 'Bin dabei! Ich bringe Kaffee mit.', 'I’m in! I’ll bring coffee.', um(8, 12), auf: merk['frage']);
    simuliereReaktion(mara, merk['blick']!, ich, '😍');
    simuliereReaktion(mara, merk['kaffee']!, mara, '❤️');

    // WANDERN: die Gruppe mit der Umfrage.
    final g = await legeGruppeAn(s('Wandern', 'Hiking'), [mara, nele, theo, oskar, ida]);
    wandern = g.id;
    sagt(wandern, nele, 'Welche Strecke nehmen wir?', 'Which trail are we taking?', um(16, 40));
    sagt(wandern, mara, 'Zum See hinauf. Drei Stunden, viel Schatten.', 'Up to the lake. Three hours, plenty of shade.', um(16, 44));
    sagt(wandern, null, 'Klingt gut!', 'Sounds good!', um(16, 45));
    final frage = Umfrage(s('Was essen wir oben?', 'What do we eat up there?'),
        sprache == 'de' ? ['Kaiserschmarrn', 'Kartoffelsuppe', 'Brotzeit'] : ['Pancakes', 'Potato soup', 'Sandwiches']);
    merk['umfrage'] = sagt(wandern, mara, frage.alsText(), frage.alsText(), um(17, 2), art: MessageKind.umfrage);
    for (final (wer, wahl) in [(mara, 0), (nele, 0), (theo, 1), (ida, 0), (ich, 0)]) {
      simuliereStimme(wandern, merk['umfrage']!, wer, [wahl]);
    }
    merk['theo'] = sagt(wandern, theo, 'Samstag wird es sonnig. Ich nehme eine Decke mit.', 'Saturday will be sunny. I’ll bring a blanket.', um(17, 20));
    simuliereReaktion(wandern, merk['theo']!, mara, '👍');
    simuliereReaktion(wandern, merk['theo']!, nele, '👍');
    sagt(wandern, oskar, 'Und ich die Karten', 'And I’ve got the cards', um(17, 26));

    final h = await legeGruppeAn(s('Hausgemeinschaft', 'Neighbours'), [greta, samir, amira, tilda]);
    haus = h.id;
    sagt(haus, greta, 'Im Hof stehen Äpfel für alle.', 'There are apples for everyone in the yard.', um(15, 12));

    // THEO: Sprachnachrichten.
    sagt(theo, null, 'Wie war die Probe?', 'How was rehearsal?', um(12, 30));
    merk['ton'] = schickt(theo, theo, 'Sprachnachricht-20260612-123400.m4a', 'Sprachnachricht-20260612-123400.m4a', um(12, 34), pfad: '$ordner/ton-42.m4a');
    sagt(theo, null, 'Das klingt ja großartig!', 'That sounds wonderful!', um(12, 41));
    schickt(theo, null, 'Sprachnachricht-20260612-124300.m4a', 'Sprachnachricht-20260612-124300.m4a', um(12, 43), pfad: '$ordner/ton-18.m4a');
    sagt(theo, theo, 'Genau so machen wir es', 'That’s exactly how we’ll do it', um(12, 50));

    // NELE: Fotos.
    sagt(nele, nele, 'Die Bilder vom Sonntag sind da', 'The photos from Sunday are here', um(10, 4));
    schickt(nele, nele, 'Am See.jpg', 'At the lake.jpg', um(10, 5), pfad: '$ordner/see.png');
    schickt(nele, nele, 'Im Wald.jpg', 'In the forest.jpg', um(10, 5), pfad: '$ordner/wald.png');
    merk['nele'] = sagt(nele, null, 'Das vom See hänge ich mir auf!', 'I’m putting the lake one on my wall!', um(10, 11));
    simuliereReaktion(nele, merk['nele']!, nele, '😊');

    // IDA: einmal ansehen.
    sagt(ida, ida, 'Rate mal, was ich gebacken habe', 'Guess what I baked', um(14, 20));
    merk['einmal'] = schickt(ida, ida, 'Kuchen.jpg', 'Cake.jpg', um(14, 21), pfad: '$ordner/huette.png', einmal: true);
    sagt(ida, null, 'Ich tippe auf Apfelkuchen', 'My guess is apple pie', um(14, 24));
    schickt(ida, null, 'Tipp.jpg', 'Guess.jpg', um(14, 25), pfad: '$ordner/see.png', einmal: true);
    sagt(ida, ida, 'Fast richtig!', 'So close!', um(14, 27));

    // MILO: eine grosse Datei unterwegs.
    sagt(milo, null, 'Hast du den Film von der Wanderung fertig?', 'Is the film of our hike finished?', um(17, 40));
    sagt(milo, milo, 'Ja! Er ist etwas länger geworden.', 'Yes! It turned out a bit longer.', um(17, 46));
    sagt(milo, milo, 'Such dir schon mal Popcorn', 'Get the popcorn ready', um(17, 46));
    merk['film'] = schickt(milo, milo, 'Wanderung.mp4', 'Hike.mp4', um(17, 47), groesse: 4200000000, stand: AnhangZustand.laedt);

    // JULE: ohne Netz.
    sagt(jule, null, 'Kein Netz hier oben. Kommt das an?', 'No signal up here. Does this arrive?', um(14, 31), nah: true);
    sagt(jule, jule, 'Ja! Ich sehe eure Lampen schon.', 'Yes! I can already see your lamps.', um(14, 31), nah: true);
    sagt(jule, null, 'Wir sind an der Brücke', 'We’re at the bridge', um(14, 33), nah: true);
    sagt(jule, jule, 'Bleibt da, ich komme runter', 'Stay there, I’m coming down', um(14, 34), nah: true);
    sagt(jule, jule, 'Die Suppe ist noch heiß', 'The soup is still hot', um(14, 34), nah: true);

    // AMIRA: selbstloeschend, und etwas Geplantes.
    await setzeChatFrist(amira, const Duration(days: 1));
    final j = DateTime.now().toUtc();
    sagt(amira, amira, 'Der Code fürs Gartentor ist diese Woche 4711', 'This week’s code for the garden gate is 4711', um(13, 2), weg: j.add(const Duration(hours: 18, minutes: 20)));
    sagt(amira, null, 'Danke! Ich gieße morgen früh.', 'Thanks! I’ll water the plants tomorrow morning.', um(13, 6), weg: j.add(const Duration(hours: 18, minutes: 24)));
    sagt(amira, amira, 'Du bist ein Schatz. Die Tomaten haben Durst!', 'You’re a star. The tomatoes are thirsty!', um(13, 8), weg: j.add(const Duration(hours: 18, minutes: 26)));

    // TILDA: hat morgen Geburtstag.
    sagt(tilda, tilda, 'Morgen wird gefeiert!', 'We’re celebrating tomorrow!', um(11, 15));
    sagt(tilda, null, 'Ich freue mich schon', 'Can’t wait', um(11, 18));

    sagt(greta, greta, 'Danke fürs Blumengießen!', 'Thanks for watering the plants!', um(18, 30, tage: 1));
    sagt(samir, samir, 'Das Rad ist bis Samstag fertig.', 'The bike will be ready by Saturday.', um(15, 5, tage: 2));
    sagt(oskar, null, 'Bis nächste Woche!', 'See you next week!', um(20, 10, tage: 3));

    for (final c in [
      mara, nele, theo, tilda, jule, amira, greta, samir, oskar, haus, //
      if (gelesen) ...[wandern, milo, ida],
    ]) {
      await markRead(c);
    }
    await setzeOrdnung(mara, angeheftet: true);
    await setzeOrdnung(haus, stumm: true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// Mit zwei Geraeten und einem Server, den man pruefen kann.
class GalerieStand extends AppState {
  GalerieStand(super.core, {super.tresor, super.ablagen});

  String? code;

  @override
  bool get hatGeraeteliste => true;
  @override
  ListenStand get geraeteStand => ListenStand.mitglied;
  @override
  bool get neuesGeraetDa => false;
  @override
  bool get listeBeimServerAelter => false;
  @override
  String? get beitrittscode => code;
  @override
  DateTime? get beitrittscodeBis => DateTime.now().add(const Duration(minutes: 8));
  @override
  Future<String?> starteHinzufuegen() async {
    code = 'K7QP-2M5X-4TVB-3HRS';
    notifyListeners();
    return code;
  }

  @override
  void beendeHinzufuegen() {
    code = null;
    notifyListeners();
  }

  @override
  List<GeraetAnzeige> get eigeneGeraete {
    final de = einstellungen.sprache == 'de';
    return [
      GeraetAnzeige(id: 1, istDieses: true, name: 'Android', seit: um(9, 12, tage: 160)),
      GeraetAnzeige(id: 2, istDieses: false, name: 'Windows', eigenerName: de ? 'Arbeitszimmer' : 'Study', seit: um(18, 40, tage: 92)),
      GeraetAnzeige(id: 3, istDieses: false, name: 'Browser', eigenerName: de ? 'Laptop' : 'Laptop', seit: um(20, 5, tage: 12)),
    ];
  }

  @override
  Future<ServerErgebnis> pruefeServerAdresse(EigenerServer s) async =>
      ServerErgebnis(ServerBefund.gut, s, anhaenge: true, push: true);
}

class _Ablage implements SchluesselAblage {
  final daten = <String, String>{};
  @override
  Future<String?> lies(String k) async => daten[k];
  @override
  Future<void> schreibe(String k, String v) async => daten[k] = v;
  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

/// Womit gezeichnet wird: Groesse, Dichte und System.
enum Schirm {
  handy(Size(360, 800), 3, TargetPlatform.android),
  tablet(Size(1280, 800), 1.5, TargetPlatform.android),
  pc(Size(1280, 800), 1.5, TargetPlatform.windows);

  const Schirm(this.groesse, this.dichte, this.art);
  final Size groesse;
  final double dichte;
  final TargetPlatform art;
}

class Galerie {
  Galerie(this.tester, this.sprache, this.form);

  final WidgetTester tester;
  final String sprache;
  final Schirm form;
  final _k = GlobalKey();
  final ordner = Directory.systemTemp.createTempSync('bitdm-galerie');
  late GalerieKern kern;
  late GalerieStand st;
  bool _laeuft = false;

  String t(String k) => textFuer(sprache, k);
  String s(String de, String en) => sprache == 'de' ? de : en;
  Finder key(String k) => find.byKey(ValueKey(k));
  bool da(String k) => key(k).evaluate().isNotEmpty;
  Finder text(String t) => find.textContaining(RegExp(RegExp.escape(t), caseSensitive: false), findRichText: true);

  Future<void> warte([int runden = 5]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  /// Startet die App. [thema]: eine Id aus [bauThemen]; [farbe]: Androids Farben zu einem Hintergrund.
  Future<void> starte({
    String thema = materialAutoId,
    bool dunkel = false,
    Color? farbe,
    bool neu = false,
    bool gelesen = true,
    bool naheAn = false,
    AppPreferences Function(AppPreferences e)? dazu,
  }) async {
    if (_laeuft) await _halt();
    _laeuft = true;
    debugDisableShadows = false;
    M3Schrift.familie = 'Roboto';
    final d = form.dichte;
    tester.view
      ..devicePixelRatio = d
      ..physicalSize = form.groesse * d;
    if (form != Schirm.pc) {
      final rand = FakeViewPadding(top: 24 * d, bottom: 20 * d);
      tester.view
        ..padding = rand
        ..viewPadding = rand;
    }
    tester.platformDispatcher
      ..localesTestValue = [Locale(sprache)]
      ..localeTestValue = Locale(sprache)
      ..platformBrightnessTestValue = dunkel ? Brightness.dark : Brightness.light;
    tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true)
      ..setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    Passwortmanager.dieser = AttrappenManager(form == Schirm.pc ? PmWeg.keiner : PmWeg.system);
    GlasGuete.nimm('');
    GlasGuete.stufe.value = GlasStufe.brechend;
    final hand = form != Schirm.pc;
    Glas.instanz = Glas();
    Glas.instanz.stand.value = GlasStand(
        moeglich: true, eigen: true, hand: hand, systemDeckt: hand, buendig: true, dunkel: dunkel);
    MaterialFarben.instanz = MaterialFarben();
    MaterialFarben.instanz.stand.value =
        MaterialStand(dunkel: dunkel, farben: farbe == null ? const {} : _tonreihen(farbe));
    kern = GalerieKern(sprache, neu: neu, gelesen: gelesen)..ordner = ordner.path;
    final ablage = _Ablage();
    st = GalerieStand(kern,
        tresor: VaultSecretStore(
            datei: vaultDateiIn(Directory(ordner.path).createTempSync('tresor').path),
            basis: InMemorySecretStore()..write(Uint8List.fromList(List.generate(16, (i) => i + 7))),
            jetzt: () => 1000),
        ablagen: (_) => ablage)
      ..funk = NahfunkAttrappe()
      ..walletAblage = SpeicherWalletAblage();
    await tester.runAsync(() async {
      if (!File('${ordner.path}/gipfel.png').existsSync()) await _maleAlles();
      await st.boot();
      var e = st.einstellungen.copyWith(
          sprache: sprache, thema: thema, entschluesseln: false, materialAngeboten: true, naheAn: naheAn);
      if (dazu != null) e = dazu(e);
      if (neu) {
        st.einstellungen = e;
        await kern.setPreferences(e);
      } else {
        await st.setzeEinstellungen(e);
      }
    });
    final alle = bauThemen(glas: Glas.instanz.stand.value, material: MaterialFarben.instanz.stand.value);
    anzeigeThema.value = alle.firstWhere((x) => x.id == thema, orElse: () => throw 'Thema $thema fehlt');
    await tester.pumpWidget(RepaintBoundary(key: _k, child: BitApp(state: st)));
    await warte(4);
    // Erst jetzt: beim Start fragt die App das Geraet selbst.
    st.spracheMoeglich = form == Schirm.handy;
    st.notifyListeners();
    await warte(4);
  }

  Future<void> _halt() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
    st.dispose();
    _laeuft = false;
  }

  Future<void> schluss() async {
    if (_laeuft) await _halt();
    GlasGuete.halt();
    Glas.instanz = Glas();
    MaterialFarben.instanz = MaterialFarben();
    Passwortmanager.dieser = const KeinPasswortmanager();
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
    debugDisableShadows = true;
    ordner.deleteSync(recursive: true);
  }

  /// `<ziel>/<name>-<sprache>.png`
  Future<void> bild(String name) async {
    await tester.runAsync(() async {
      final i = await (_k.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: form.dichte);
      File('$bilderZiel/$name-$sprache.png')
          .writeAsBytesSync((await i.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
    final f = tester.takeException();
    if (f != null) debugPrint('!! $name-$sprache: ${'$f'.split('\n').first}');
  }

  /// Rollt hin und tippt. Fehlt es, steht es im Protokoll, und es geht weiter.
  Future<bool> tippe(Object was, {int runden = 5, bool lang = false, double wo = .5}) async {
    final f = was is Finder ? was : key('$was');
    if (f.evaluate().isEmpty) {
      debugPrint('?? $sprache: fehlt: $was');
      return false;
    }
    await Scrollable.ensureVisible(tester.element(f.first), alignment: wo);
    await tester.pump(const Duration(milliseconds: 50));
    lang ? await tester.longPress(f.first, warnIfMissed: false) : await tester.tap(f.first, warnIfMissed: false);
    await warte(runden);
    return true;
  }

  Future<void> schreibe(Object wo, String text) async {
    final f = wo is Finder ? wo : key('$wo');
    if (f.evaluate().isEmpty) return debugPrint('?? $sprache: Feld fehlt: $wo');
    await tester.enterText(f.first, text);
    await warte(2);
  }

  Future<void> zurueck() async {
    await tester.binding.handlePopRoute();
    await warte();
  }

  /// Oeffnet einen Chat ueber die Liste.
  Future<void> chat(String id) async {
    final f = key('chat-$id');
    // Die Liste ist der groesste Lauf auf dem Schirm; auch das Suchfeld ist einer.
    final laeufe = find.byType(Scrollable).evaluate().toList()
      ..sort((a, b) => b.size!.height.compareTo(a.size!.height));
    final platz = laeufe.first.renderObject! as RenderBox;
    final mitte = platz.localToGlobal(platz.size.center(Offset.zero));
    for (var i = 0; i < 30 && f.evaluate().isEmpty; i++) {
      await tester.dragFrom(mitte, const Offset(0, -120));
      await warte(1);
    }
    await tippe(f);
    await warte(8); // Die Fotos kommen von der Platte.
  }

  Future<void> einst(String gruppe) async {
    for (var i = 0; i < 4 && !da('reiter-set'); i++) {
      await zurueck();
    }
    await tippe('reiter-set');
    await tippe('einst-$gruppe');
  }

  /// Rollt, bis [f] bei [wo] steht (0 ist oben).
  Future<void> rolle(Finder f, [double wo = 0]) async {
    if (f.evaluate().isEmpty) return debugPrint('?? $sprache: zum Rollen fehlt: $f');
    await Scrollable.ensureVisible(tester.element(f.first), alignment: wo);
    await warte(3);
  }

  /// Kein Zeiger, kein blinkender Strich.
  Future<void> ohneFokus() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await warte(2);
  }

  Future<void> _maleAlles() => maleGalerieBilder(ordner.path);
}

/// Die Fotos und Tonspuren der Geschichte, als Dateien in [ordner].
Future<void> maleGalerieBilder(String ordner) async {
  for (final (name, art) in [('gipfel', 0), ('see', 1), ('wald', 2), ('huette', 3)]) {
    const g = Size(1200, 900);
    final r = ui.PictureRecorder();
    _Landschaft(art).paint(Canvas(r), g);
    final i = await r.endRecording().toImage(g.width.round(), g.height.round());
    File('$ordner/$name.png')
        .writeAsBytesSync((await i.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  }
  for (final sekunden in [18, 42]) {
    File('$ordner/ton-$sekunden.m4a').writeAsBytesSync(_tonspur(sekunden));
  }
}

/// Nur der Kopf einer MPEG-4-Datei: daraus liest die App die Laenge (m4a_dauer.dart).
Uint8List _tonspur(int sekunden) {
  final b = ByteData(8 + 28);
  b
    ..setUint32(0, 36)
    ..setUint32(8, 28)
    ..setUint32(16 + 12, 1000)
    ..setUint32(16 + 16, sekunden * 1000);
  final aus = b.buffer.asUint8List();
  aus.setAll(4, 'moov'.codeUnits);
  aus.setAll(12, 'mvhd'.codeUnits);
  return Uint8List.fromList([...aus, ...List.filled(48000, 0)]);
}

/// Laedt die Schriften, die die App auf Android hat. Roboto und die bunten Emoji liegen beim
/// Flutter-SDK. "sans-serif" heisst dort die Schrift des Geraets (themen.dart, geraeteSchrift).
Future<void> ladeSchriften() async {
  Future<void> lade(String name, Iterable<File> dateien) async {
    final l = FontLoader(name);
    for (final d in dateien) {
      l.addFont(Future.value(d.readAsBytesSync().buffer.asByteData()));
    }
    await l.load();
  }

  for (final (name, datei) in [('Doto', 'Doto'), ('Chivo Mono', 'ChivoMono'), ('BitDM Symbole', 'NotoSansSymbols2-BitDM')]) {
    await lade(name, [File('assets/fonts/$datei.ttf')]);
  }
  final sdk = File(Platform.resolvedExecutable).parent.path.split('/bin/cache/').first;
  final ordner = '$sdk/bin/cache/artifacts/material_fonts';
  for (final name in ['sans-serif', 'Roboto', 'FlutterTest', 'Segoe UI', 'monospace']) {
    await lade(name, [
      for (final s in ['Regular', 'Medium', 'Bold', 'Light', 'Italic']) File('$ordner/Roboto-$s.ttf')
    ]);
  }
  await lade('MaterialIcons', [File('$ordner/MaterialIcons-Regular.otf')]);
  // DIE BUNTEN EMOJI STATT DER RECHENZEICHEN: beide stehen nur als Ersatzschrift da, und eine andere
  // fragt ein Test nicht.
  await lade('BitDM Mathe', [File('$sdk/engine/src/flutter/txt/third_party/fonts/NotoColorEmoji.ttf')]);
  await EigeneGlasEbene.lade();
  await GlasSchriften.lade();
}

/// Gemalte Landschaften statt fremder Fotos: Gipfel am Morgen, See, Wald, Huette am Abend.
class _Landschaft extends CustomPainter {
  const _Landschaft(this.art);
  final int art;

  @override
  void paint(Canvas c, Size g) {
    final w = g.width, h = g.height, zufall = math.Random(40 + art);
    void himmel(List<Color> f, [double bis = 1]) => c.drawRect(
        Rect.fromLTWH(0, 0, w, h * bis),
        Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, h * bis), f, [for (var i = 0; i < f.length; i++) i / (f.length - 1)]));
    void sonne(double x, double y, double r, Color f) {
      c.drawCircle(Offset(w * x, h * y), r * 6,
          Paint()..shader = ui.Gradient.radial(Offset(w * x, h * y), r * 6, [f.withValues(alpha: .55), f.withValues(alpha: 0)]));
      c.drawCircle(Offset(w * x, h * y), r, Paint()..color = f);
    }

    // Ein Bergruecken: mehrere Wellen uebereinander, die feinen schwaecher.
    Path ruecken(double hoehe, double wucht, {double rau = 1}) {
      final phasen = [for (var i = 0; i < 7; i++) zufall.nextDouble() * 6.28];
      final p = Path()..moveTo(0, h);
      for (var x = 0.0; x <= w + 4; x += 4) {
        var y = 0.0, staerke = 1.0, takt = 1.4;
        for (final ph in phasen) {
          y += (1 - (math.sin(x / w * takt * 6.28 + ph)).abs()) * staerke;
          staerke *= .5;
          takt *= 1.9 + rau * .15;
        }
        p.lineTo(x, h * hoehe - y * wucht);
      }
      return p
        ..lineTo(w, h)
        ..close();
    }

    void berge(List<(double, double, Color, Color)> ketten) {
      for (final (hoehe, wucht, oben, unten) in ketten) {
        c.drawPath(ruecken(hoehe, wucht),
            Paint()..shader = ui.Gradient.linear(Offset(0, h * hoehe - wucht * 1.6), Offset(0, h * hoehe + h * .22), [oben, unten]));
      }
    }

    void tanne(double x, double fuss, double hoch, Color f) {
      final p = Path()..moveTo(x, fuss - hoch);
      for (var i = 1; i <= 7; i++) {
        final y = fuss - hoch + hoch * i / 7, b = hoch * .045 * i;
        p
          ..lineTo(x + b, y)
          ..lineTo(x + b * .55, y - hoch * .012);
      }
      for (var i = 7; i >= 1; i--) {
        final y = fuss - hoch + hoch * i / 7, b = hoch * .045 * i;
        p
          ..lineTo(x - b * .55, y - hoch * .012)
          ..lineTo(x - b, y);
      }
      c.drawPath(p..close(), Paint()..color = f);
    }

    void waldrand(double fuss, double hoch, int zahl, Color f) {
      for (var i = 0; i < zahl; i++) {
        tanne(w * (i + zufall.nextDouble()) / zahl, h * fuss + zufall.nextDouble() * h * .02, hoch * (.6 + zufall.nextDouble() * .6), f);
      }
      c.drawRect(Rect.fromLTRB(0, h * fuss - hoch * .24, w, h), Paint()..color = f);
    }

    switch (art) {
      case 0: // Gipfel am Morgen
        himmel(const [Color(0xFF4C6FA5), Color(0xFF9DB4D3), Color(0xFFF7C99B), Color(0xFFFBE3C0)], .75);
        sonne(.66, .4, 34, const Color(0xFFFFF4DC));
        berge(const [
          (.62, 130, Color(0xFFA9A9C6), Color(0xFFE8C9B4)),
          (.7, 120, Color(0xFF7F86AE), Color(0xFFCDB6B9)),
          (.79, 100, Color(0xFF565F8C), Color(0xFF9A93A9)),
          (.9, 90, Color(0xFF343C60), Color(0xFF5C5E7E)),
        ]);
        waldrand(.95, 90, 34, const Color(0xFF1B2138));
      case 1: // See
        himmel(const [Color(0xFF2F7FB5), Color(0xFF8CC3DD), Color(0xFFE3F2F1)], .56);
        c
          ..save()
          ..clipRect(Rect.fromLTWH(0, 0, w, h * .56));
        berge(const [
          (.5, 120, Color(0xFF9DB9CC), Color(0xFFD5E6EA)),
          (.55, 90, Color(0xFF5F8597), Color(0xFF9FC0C2)),
        ]);
        waldrand(.55, 70, 46, const Color(0xFF24504A));
        c.restore();
        c.drawRect(
            Rect.fromLTRB(0, h * .56, w, h),
            Paint()
              ..shader = ui.Gradient.linear(Offset(0, h * .56), Offset(0, h),
                  const [Color(0xFF3F7F83), Color(0xFF6FB3C4), Color(0xFF1F5C7C)], const [0, .35, 1]));
        for (var i = 0; i < 240; i++) {
          final y = h * (.57 + .43 * math.pow(zufall.nextDouble(), 1.4)), tiefe = (y / h - .56) / .44;
          c.drawRect(Rect.fromLTWH(zufall.nextDouble() * w, y, 30 + 160 * tiefe * zufall.nextDouble(), 1 + 3 * tiefe),
              Paint()..color = (i.isEven ? Colors.white : const Color(0xFF123B52)).withValues(alpha: .07 + .1 * zufall.nextDouble()));
        }
        // Der Steg
        final holz = Path()
          ..moveTo(w * .4, h)
          ..lineTo(w * .53, h * .7)
          ..lineTo(w * .57, h * .7)
          ..lineTo(w * .68, h)
          ..close();
        c.drawPath(holz, Paint()..shader = ui.Gradient.linear(Offset(0, h * .7), Offset(0, h), const [Color(0xFF9A7B5B), Color(0xFF6B4E37)]));
        for (var i = 0; i < 13; i++) {
          final f = math.pow(i / 13, 1.7).toDouble(), y = h * (.7 + .3 * f);
          c.drawLine(Offset(w * (.53 - .13 * f), y), Offset(w * (.57 + .11 * f), y),
              Paint()
                ..color = const Color(0x66301F14)
                ..strokeWidth = 1.5 + 4 * f);
        }
      case 2: // Wald im Nebel
        himmel(const [Color(0xFFDDE7D4), Color(0xFFB9CDB4), Color(0xFF8FAE92)]);
        sonne(.3, .22, 40, const Color(0xFFFFFBE6));
        for (final (fuss, hoch, zahl, f) in const [
          (.62, 260.0, 26, Color(0xFFA5BFA5)),
          (.72, 340.0, 20, Color(0xFF7C9F85)),
          (.84, 430.0, 14, Color(0xFF4C7560)),
          (.97, 560.0, 8, Color(0xFF1F4438)),
        ]) {
          waldrand(fuss, hoch, zahl, f);
          c.drawRect(Rect.fromLTRB(0, h * (fuss - .2), w, h),
              Paint()..shader = ui.Gradient.linear(Offset(0, h * (fuss - .2)), Offset(0, h * (fuss + .12)), [const Color(0x00E9F1DF), const Color(0x55E9F1DF)]));
        }
      default: // Huette am Abend
        himmel(const [Color(0xFF17203F), Color(0xFF41446F), Color(0xFFB9748A), Color(0xFFF1B48E)], .72);
        for (var i = 0; i < 90; i++) {
          c.drawCircle(Offset(zufall.nextDouble() * w, zufall.nextDouble() * h * .35), .8 + zufall.nextDouble() * 1.6,
              Paint()..color = Colors.white.withValues(alpha: .3 + .6 * zufall.nextDouble()));
        }
        berge(const [
          (.66, 130, Color(0xFF5B5480), Color(0xFFB7808F)),
          (.76, 100, Color(0xFF34365A), Color(0xFF5A4E70)),
        ]);
        waldrand(.8, 130, 24, const Color(0xFF1B2038));
        c.drawRect(Rect.fromLTRB(0, h * .82, w, h),
            Paint()..shader = ui.Gradient.linear(Offset(0, h * .82), Offset(0, h), const [Color(0xFF3B3D60), Color(0xFF232540)]));
        final haus = Rect.fromLTWH(w * .36, h * .66, w * .26, h * .2);
        c.drawRect(haus, Paint()..color = const Color(0xFF3A2620));
        c.drawPath(
            Path()
              ..moveTo(haus.left - 40, haus.top + 6)
              ..lineTo(haus.center.dx, haus.top - h * .13)
              ..lineTo(haus.right + 40, haus.top + 6)
              ..close(),
            Paint()..color = const Color(0xFF1D1417));
        for (final x in [.24, .62]) {
          final f = Rect.fromLTWH(haus.left + haus.width * x - 22, haus.top + 58, 54, 58);
          c.drawRect(f.inflate(70), Paint()..shader = ui.Gradient.radial(f.center, 110, const [Color(0x88FFC46B), Color(0x00FFC46B)]));
          c.drawRect(f, Paint()..color = const Color(0xFFFFD58A));
          c.drawLine(f.topCenter, f.bottomCenter, Paint()..color = const Color(0xFF3A2620)..strokeWidth = 5);
          c.drawLine(f.centerLeft, f.centerRight, Paint()..color = const Color(0xFF3A2620)..strokeWidth = 5);
        }
    }
  }

  @override
  bool shouldRepaint(_Landschaft alt) => alt.art != art;
}

/// Die Farben, die Android zu einem Hintergrundbild nennt (wie in m3_bilder_hilfe.dart, aus Flutters
/// Umsetzung derselben Rechnung).
Map<String, int> _tonreihen(Color grund) {
  int w(Color c) => c.toARGB32();
  Map<String, int> von(ColorScheme s, String art) => {
        'primary_$art': w(s.primary), 'on_primary_$art': w(s.onPrimary),
        'primary_container_$art': w(s.primaryContainer), 'on_primary_container_$art': w(s.onPrimaryContainer),
        'secondary_$art': w(s.secondary), 'on_secondary_$art': w(s.onSecondary),
        'secondary_container_$art': w(s.secondaryContainer), 'on_secondary_container_$art': w(s.onSecondaryContainer),
        'tertiary_$art': w(s.tertiary), 'on_tertiary_$art': w(s.onTertiary),
        'tertiary_container_$art': w(s.tertiaryContainer), 'on_tertiary_container_$art': w(s.onTertiaryContainer),
        'surface_$art': w(s.surface), 'on_surface_$art': w(s.onSurface), 'on_surface_variant_$art': w(s.onSurfaceVariant),
        'outline_$art': w(s.outline), 'outline_variant_$art': w(s.outlineVariant),
        'surface_bright_$art': w(s.surfaceBright), 'surface_dim_$art': w(s.surfaceDim),
        'surface_container_lowest_$art': w(s.surfaceContainerLowest), 'surface_container_low_$art': w(s.surfaceContainerLow),
        'surface_container_$art': w(s.surfaceContainer), 'surface_container_high_$art': w(s.surfaceContainerHigh),
        'surface_container_highest_$art': w(s.surfaceContainerHighest),
      };
  final hell = ColorScheme.fromSeed(seedColor: grund);
  return {
    'accent1_600': w(hell.primary),
    ...von(hell, 'light'),
    ...von(ColorScheme.fromSeed(seedColor: grund, brightness: Brightness.dark), 'dark'),
  };
}
