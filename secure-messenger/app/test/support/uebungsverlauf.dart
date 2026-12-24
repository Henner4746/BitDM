// uebungsverlauf.dart — ein Verlauf zum Ansehen: Anna schreibt mit Ben, dazu ein
// paar weitere Chats, eine Gruppe und eine offene Anfrage.
//
// Fuer die Bilder am Mac (integration_test/apple_glas_test.dart) und fuer Tests,
// die eine volle Unterhaltung brauchen. Alles erfunden, nichts geht ins Netz.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';

/// Erfundene Adressen, so lang wie echte.
String _adresse(String anfang) =>
    '${anfang.toLowerCase()}${'k7qp2m5x4tvb3hrsj3nc5wdy6zfmq2lxb3xk7qmd2ftv5sln4hrw6jyc'}'
        .substring(0, 56);

class Uebungsverlauf {
  Uebungsverlauf(this.st, this.kern, {DateTime? jetzt})
      : jetzt = (jetzt ?? DateTime.now()).toUtc();

  final AppState st;
  final FakeMessengerCore kern;
  final DateTime jetzt;

  late final String ben = st.aktiveKontakte.first.id;

  int _nr = 0;

  Message _m(String chat, String text, bool ich, Duration her,
          {MessageKind art = MessageKind.text,
          String? auf,
          bool bearbeitet = false,
          DateTime? stern,
          MessageStatus? stand}) =>
      Message(
        id: 'u${_nr++}',
        chatId: chat,
        senderId: ich ? st.meineAdresse : chat,
        text: text,
        kind: art,
        isMine: ich,
        timestamp: jetzt.subtract(her),
        status: stand ?? (ich ? MessageStatus.read : MessageStatus.delivered),
        antwortAuf: auf,
        bearbeitet: bearbeitet,
        sternAm: stern,
      );

  /// Legt alles an. [foto] und [sprache] sind Dateien, die es wirklich gibt;
  /// ohne sie fehlen die zwei Anhaenge.
  Future<void> fuelle({String? foto, String? sprache}) async {
    await kern.leereChat(ben);
    await st.setzeSpitzname(ben, 'Ben Hartmann');
    for (final (anfang, name, text, her) in const [
      ('clar', 'Clara Winter', 'Perfekt, dann bis Samstag', Duration(minutes: 38)),
      ('davi', 'David', 'Hast du die Unterlagen gesehen?', Duration(hours: 3)),
      ('emil', 'Emilia Sander', 'Danke dir!', Duration(hours: 20)),
      ('fran', 'Frank vom Radladen', 'Das Rad ist fertig, du kannst es bis 18 Uhr abholen.', Duration(days: 2)),
      ('gret', 'Oma Grete', 'Hab euch lieb', Duration(days: 3)),
      ('hann', 'Hannes', 'Foto kommt gleich', Duration(days: 5)),
    ]) {
      final id = _adresse(anfang);
      kern
        ..simuliereAnfrage(id)
        ..simuliereKontaktZustand(id, ContactState.active)
        ..simuliereNachricht(_m(id, 'Moin!', true, her + const Duration(minutes: 9)))
        ..simuliereNachricht(_m(id, text, false, her));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      await st.setzeSpitzname(id, name);
    }
    final gruppe = await st.legeGruppeAn('Wochenende am See', [ben, _adresse('clar')]);
    kern.simuliereNachricht(Message(
        id: 'u${_nr++}', chatId: gruppe, senderId: _adresse('clar'),
        text: 'Ich bringe den Grill mit', isMine: false,
        timestamp: jetzt.subtract(const Duration(minutes: 12)),
        status: MessageStatus.delivered));

    final gestern = const Duration(days: 1);
    Duration vor(int minuten) => Duration(minutes: minuten);
    final erste = [
      _m(ben, 'Hey Anna, bist du am Wochenende wieder am See?', false, gestern + vor(95)),
      _m(ben, 'Ja, Samstag ab Mittag. Komm doch dazu!', true, gestern + vor(93)),
      _m(ben, 'Klingt gut', false, gestern + vor(92)),
      _m(ben, 'Soll ich etwas mitbringen?', false, gestern + vor(92)),
      _m(ben, 'Nur gute Laune. Und vielleicht die große Decke, unsere ist seit dem letzten Mal nicht mehr zu retten.', true, gestern + vor(90)),
      _m(ben, 'Die Decke liegt schon im Auto.', false, gestern + vor(88)),
      _m(ben, 'Der Zug hat zwanzig Minuten Verspätung, ich melde mich, sobald ich in Köln umgestiegen bin. Falls es ganz schlimm wird, nehme ich den Bus ab Deutz, der fährt noch bis kurz nach elf.', false, gestern + vor(30)),
      _m(ben, 'Kein Stress', true, gestern + vor(28)),
      _m(ben, 'Wir warten mit dem Essen', true, gestern + vor(28)),
    ];
    for (final m in erste) {
      kern.simuliereNachricht(m);
    }
    if (foto != null) {
      final m = _m(ben, 'Abend am See.png', false, vor(190), art: MessageKind.anhang);
      kern.simuliereAnhang(m, AnhangEintrag(
          messageId: m.id, chatId: ben, senderId: ben, name: m.text,
          groesse: 1840000, zustand: AnhangZustand.da, pfad: foto));
    }
    final frage = _m(ben, 'So sah es gestern Abend aus. Kommt das Boot morgen mit?', false, vor(189));
    final zweite = [
      frage,
      _m(ben, 'Wow', true, vor(180)),
      _m(ben, 'Na klar, das Boot ist geladen', true, vor(179), auf: frage.id),
      _m(ben, 'Super!', false, vor(170)),
      _m(ben, 'Ich hole dich um zehn ab', false, vor(170), stern: jetzt),
      _m(ben, 'Zehn ist gut. Klingel zweimal, die Glocke spinnt.', true, vor(168), bearbeitet: true),
    ];
    for (final m in zweite) {
      kern.simuliereNachricht(m);
    }
    if (sprache != null) {
      final m = _m(ben, 'Sprachnachricht-20261224-091500.m4a', false, vor(60), art: MessageKind.anhang);
      kern.simuliereAnhang(m, AnhangEintrag(
          messageId: m.id, chatId: ben, senderId: ben, name: m.text,
          groesse: 48000, zustand: AnhangZustand.da, pfad: sprache));
    }
    final letzte = [
      _m(ben, 'Hab ich gehört', true, vor(55)),
      _m(ben, 'Den Schlüssel lege ich unter den Topf links neben der Tür.', true, vor(54)),
      _m(ben, 'Alles klar', false, vor(50)),
      _m(ben, 'Bringst du noch Brot mit? Wir sind zu sechst, zwei Laibe sollten reichen, und ein paar Brötchen für die Kinder.', false, vor(20)),
      _m(ben, 'Mach ich', true, vor(18)),
      _m(ben, 'Und Kaffee', true, vor(18)),
      _m(ben, 'Du bist die Beste', false, vor(15)),
      _m(ben, 'Bis morgen um zehn!', true, vor(4), stand: MessageStatus.delivered),
    ];
    for (final m in letzte) {
      kern.simuliereNachricht(m);
    }
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await st.reagiere(ben, frage.id, '❤️');
    await st.reagiere(ben, letzte[6].id, '😂');
    await Future<void>.delayed(const Duration(milliseconds: 60));
  }
}
