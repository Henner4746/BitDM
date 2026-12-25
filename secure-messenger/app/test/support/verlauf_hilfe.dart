// verlauf_hilfe.dart — gemeinsamer Boden fuer die Tests des Chats selbst
// (Paket "verlauf", Dezember 2026): ein Kern mit beliebig langem Verlauf, der
// auf Wunsch beim Senden scheitert, und der Weg bis in die Unterhaltung.

import 'dart:async';
import 'dart:convert' show utf8;
import 'dart:ui' show PointerDeviceKind;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide ConnectionState;
import 'package:flutter_test/flutter_test.dart';

import 'sende_stelle.dart';
import 'woerter_probe_hilfe.dart';

export 'sende_stelle.dart';

class FunkAttrappe implements Nahfunk {
  @override
  Future<Funkzustand> zustand() async => const Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 20);
  @override
  Future<Rechtelage> fordereRechte() async => Rechtelage.erteilt;
  @override
  Future<void> oeffneEinstellungen() async {}
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

/// Der Entwurfskern mit einem Verlauf nach Mass.
///
/// Der gewoehnliche antwortet auf alles nach 1,1 Sekunden selbst; hier kommt
/// nur an, was der Test mit [empfange] schickt.
class VerlaufKern extends FakeMessengerCore {
  /// Der erste Demo-Kontakt; sein Verlauf steht in [verlauf].
  String? partner;
  final List<Message> verlauf = [];

  /// Was das naechste [sendMessage] wirft, oder null.
  Object? wirf;

  /// Womit `getMessages` gerufen wurde — um zu sehen, wie viel geladen wird.
  final List<int> mengen = [];

  final _ein = StreamController<Message>.broadcast();
  final _wechsel = StreamController<String>.broadcast();
  final _status = StreamController<MessageStatusUpdate>.broadcast();
  int _nr = 0;

  /// Laeuft einmal, gleich nachdem [getMessages] gelesen hat und bevor der
  /// Aufrufer es bekommt.
  void Function()? nachDemLesen;

  @override
  Stream<Message> get incomingMessages => _ein.stream;

  @override
  Stream<String> get verlaufGeaendert => _wechsel.stream;

  void meldeWechsel() => _wechsel.add(partner!);

  @override
  Stream<MessageStatusUpdate> get messageStatusUpdates => _status.stream;

  void setzeStatus(String id, MessageStatus status) {
    final i = verlauf.indexWhere((m) => m.id == id);
    verlauf[i] = verlauf[i].copyWith(status: status);
    _status.add(MessageStatusUpdate(
        messageId: id, chatId: partner!, status: status, at: DateTime.now().toUtc()));
  }

  Message baue(String text,
          {String? id,
          bool eigene = false,
          DateTime? um,
          String? antwortAuf,
          DateTime? angeheftetAm,
          MessageStatus status = MessageStatus.delivered}) =>
      Message(
          id: id ?? 'v${_nr++}',
          chatId: partner!,
          senderId: eigene ? 'ich' : partner!,
          text: text,
          isMine: eigene,
          timestamp: (um ?? DateTime.now()).toUtc(),
          status: status,
          antwortAuf: antwortAuf,
          angeheftetAm: angeheftetAm);

  /// [n] Nachrichten, abwechselnd fremd und eigen: "Zeile 0" ist die aelteste.
  void fuelle(int n, {DateTime Function(int i)? um}) {
    for (var i = 0; i < n; i++) {
      verlauf.add(baue('Zeile $i', id: 'z$i', eigene: i.isOdd, um: um?.call(i)));
    }
  }

  void empfange(Message m) {
    verlauf.add(m);
    _ein.add(m);
  }

  @override
  Future<List<Message>> getMessages(String contactId,
      {int limit = 50, DateTime? before}) async {
    if (contactId != partner) {
      return super.getMessages(contactId, limit: limit, before: before);
    }
    mengen.add(limit);
    final gelesen = List<Message>.unmodifiable(
        verlauf.length > limit ? verlauf.sublist(verlauf.length - limit) : verlauf);
    final danach = nachDemLesen;
    nachDemLesen = null;
    danach?.call();
    return gelesen;
  }

  @override
  Future<List<Message>> getEinzelne(String contactId, Set<String> ids) async => [
        for (final m in contactId == partner ? verlauf : const <Message>[])
          if (ids.contains(m.id) || m.angeheftetAm != null) m,
      ];

  /// Was "Fuer mich loeschen" weggenommen hat.
  final List<String> geloescht = [];

  @override
  Future<void> loescheFuerMich(String contactId, String messageId) async {
    geloescht.add(messageId);
    verlauf.removeWhere((m) => m.id == messageId);
    meldeWechsel();
  }

  @override
  Future<bool> loescheGeplante(String contactId, String messageId) async {
    final da = verlauf.any((m) =>
        m.id == messageId &&
        m.status == MessageStatus.sending &&
        (m.geplantFuer?.isAfter(DateTime.now()) ?? false));
    if (da) await loescheFuerMich(contactId, messageId);
    return da;
  }

  /// Was "Erneut senden" angefasst hat, und ob es daran etwas zu holen gibt.
  final List<String> nochmal = [];
  bool nochmalGeht = true;

  @override
  Future<bool> sendeErneut(String contactId, String messageId) async {
    nochmal.add(messageId);
    if (!nochmalGeht) return false;
    // Wie der echte Kern: nur eine gescheiterte.
    if (verlauf.firstWhere((m) => m.id == messageId).status != MessageStatus.failed) {
      return false;
    }
    setzeStatus(messageId, MessageStatus.sending);
    return true;
  }

  @override
  Future<Message> sendMessage(String contactId, String text,
      {String? antwortAuf,
      DateTime? um,
      bool geheim = false,
      bool weitergeleitet = false}) async {
    final w = wirf;
    if (w != null) {
      wirf = null;
      throw w;
    }
    if (contactId != partner) {
      return super.sendMessage(contactId, text,
          antwortAuf: antwortAuf, um: um, geheim: geheim, weitergeleitet: weitergeleitet);
    }
    final bytes = utf8.encode(text).length;
    if (bytes > kMaxTextBytes) throw MessageTooLargeException(bytes, kMaxTextBytes);
    final m = baue(text, eigene: true, antwortAuf: antwortAuf, status: MessageStatus.sending);
    verlauf.add(m);
    return m;
  }

  @override
  Future<void> dispose() async {
    await _ein.close();
    await _wechsel.close();
    await _status.close();
    await super.dispose();
  }
}

/// `pumpAndSettle` geht nicht, weil der Einbrennschutz einen Dauerwecker hat.
Future<void> warte(WidgetTester tester, [int ms = 400]) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(Duration(milliseconds: ms ~/ 2));
  }
}

void stelleGroesse(WidgetTester tester, Size groesse, {double schrift = 1.0}) {
  tester.view.physicalSize = groesse;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = schrift;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void meldeFensterkanal() {
  final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  bote.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
}

void raeumeFensterkanal() {
  final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  bote.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
}

Finder zeileMit(String teil) =>
    find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains(teil));

final schreibfeld = find.byKey(const ValueKey('schreibfeld'));
final sendeknopf = find.byKey(const ValueKey('senden-knopf'));

/// Tippt auf "Senden" (siehe sende_stelle.dart).
Future<void> tippeSenden(WidgetTester tester,
        {PointerDeviceKind art = PointerDeviceKind.touch}) =>
    tester.tapAt(tester.getTopLeft(sendeknopf) + amSendeRand, kind: art);

/// Vom ersten Start bis zur Chatliste.
Future<void> bisZurListe(WidgetTester tester, AppState st) async {
  await tester.runAsync(() async => st.boot());
  await tester.pumpWidget(BitApp(state: st));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.text('CREATE IDENTITY'));
  await tester.pump(const Duration(milliseconds: 600));
  await warte(tester, 600);
  await woerterNotiert(tester);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.text('SKIP FOR NOW'));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.text('CHATS').first);
  await tester.pump(const Duration(milliseconds: 400));
}

/// Merkt sich den ersten Demo-Kontakt als Partner. Danach kann der Test den
/// Verlauf fuellen und die Unterhaltung mit [oeffnePartner] oeffnen.
Future<void> bisZumPartner(WidgetTester tester, AppState st, VerlaufKern kern) async {
  await bisZurListe(tester, st);
  kern.partner =
      st.kontakte.firstWhere((k) => adresseFormatiert(k.id).contains('2L-X')).id;
  // Sonst steht eine neue Nachricht erst als Zeichensalat da.
  await st.setzeEinstellungen(st.einstellungen.copyWith(entschluesseln: false));
}

Future<void> oeffnePartner(WidgetTester tester) async {
  await tester.tap(zeileMit('2L-X').first, warnIfMissed: false);
  await warte(tester, 600);
}
