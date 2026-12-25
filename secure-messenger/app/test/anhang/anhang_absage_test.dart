// anhang_absage_test.dart — warum ein Anhang nicht hinausging, und was dann
// auf dem Bildschirm steht.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/errors.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/data.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart' show SqliteException;

class _Kern extends FakeMessengerCore {
  Object? absage;
  int gesendet = 0;

  /// Wird gerufen, waehrend der Upload laeuft.
  Future<void> Function()? unterwegs;

  @override
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name,
      int? groesse,
      bool einmal = false,
      bool weitergeleitet = false}) async {
    await unterwegs?.call();
    final a = absage;
    if (a != null) throw a;
    gesendet++;
    return Message(
        id: 'neu-$gesendet',
        chatId: contactId,
        senderId: myId,
        text: name ?? 'datei',
        kind: MessageKind.anhang,
        isMine: true,
        timestamp: DateTime.now(),
        weitergeleitet: weitergeleitet);
  }

  /// Woran das Holen scheitert.
  Object? holFehler;

  @override
  Future<AnhangEintrag> holeAnhang(String contactId, String messageId) async {
    final f = holFehler;
    if (f != null) throw f;
    return super.holeAnhang(contactId, messageId);
  }

  /// Die Datei fehlt: wie der echte Kern, der den Stand dabei berichtigt.
  bool dateiWeg = false;

  @override
  Future<File> entschluesselterAnhang(String contactId, String messageId) async {
    if (!dateiWeg) return super.entschluesselterAnhang(contactId, messageId);
    throw const AnhangFehltException();
  }

  @override
  Future<Map<String, AnhangEintrag>> getAnhaenge(String contactId) async {
    final alle = await super.getAnhaenge(contactId);
    return !dateiWeg
        ? alle
        : alle.map((k, a) => MapEntry(k, a.copyWith(zustand: AnhangZustand.weg)));
  }

  /// Einer, der wirklich im Verlauf steht, mit Datei.
  Future<Message> echterAnhang(String contactId, File datei) =>
      super.sendeAnhang(contactId, datei, name: 'notiz.txt', groesse: 5);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory ordner;
  late File datei;
  late _Kern kern;
  late AppState st;
  late String chat;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    ordner = Directory.systemTemp.createTempSync('bitdm-absage');
    datei = File('${ordner.path}/notiz.txt')..writeAsStringSync('hallo');
    kern = _Kern();
    st = AppState(kern)..updateBenachrichtigen = false;
    await st.boot();
    await st.identitaetAnlegen();
    chat = st.aktiveKontakte
        .map((k) => k.id)
        .firstWhere((id) => !st.istNotizen(id));
  });

  tearDown(() {
    st.dispose();
    ordner.deleteSync(recursive: true);
  });

  test('EIN SERVER OHNE ZWISCHENLAGER ist kein Netzfehler', () async {
    kern.absage = const RelayException('Zwischenlager nicht eingerichtet');
    await st.anhangSenden(chat, datei, name: 'notiz.txt', groesse: 5);
    expect(st.letzterFehler, 'relay.lagerFehlt');
    for (final lang in ['de', 'en']) {
      expect(textFuer(lang, 'relay.lagerFehlt'),
          isNot(textFuer(lang, 'attachNet')));
      expect(textFuer(lang, 'attachQuota'), contains('25 GB'),
          reason: 'relay_server.py BLOB_TAGESMENGE');
    }
    kern.absage = const RelayException('Tagesmenge erschoepft');
    await st.anhangSenden(chat, datei, name: 'notiz.txt', groesse: 5);
    expect(st.letzterFehler, 'tagesmenge');
  });

  test('DIE MELDUNG BLEIBT IN IHREM CHAT und ist beim Wechsel weg', () async {
    final anderer = await st.notizenOeffnen();
    await st.unterhaltungOeffnen(chat);
    st.offeneUnterhaltung = chat; // Sonst sagt es die Oberflaeche.
    kern.absage = const RelayException('Zwischenlager nicht eingerichtet');
    await st.anhangSenden(chat, datei, name: 'notiz.txt', groesse: 5);
    expect(st.letzterFehler, 'relay.lagerFehlt');
    expect(st.fehlerGehoertZu(chat), isTrue);
    expect(st.fehlerGehoertZu(anderer), isFalse);
    await st.unterhaltungOeffnen(anderer);
    expect(st.letzterFehler, isNull);
  });

  test('NOCH EINMAL SENDEN, aber die Datei ist nicht mehr da', () async {
    final m = Message(
        id: 'alt',
        chatId: chat,
        senderId: st.meineAdresse,
        text: 'gross.mp4',
        kind: MessageKind.anhang,
        isMine: true,
        timestamp: DateTime.now());
    st.verlaeufe[chat] = [m];
    st.anhaenge[chat] = {
      'alt': AnhangEintrag(
          messageId: 'alt',
          chatId: chat,
          senderId: st.meineAdresse,
          name: 'gross.mp4',
          groesse: 5,
          zustand: AnhangZustand.da)
    };
    await st.nochmalSenden(chat, m);
    expect(st.letzterFehler, 'relay.anhangFehlt');
    expect(kern.gesendet, 0);
  });

  /// Ein Anhang, der nie ankam und dessen Datei noch da ist.
  Future<Message> alterAnhang() async {
    final m = await kern.echterAnhang(chat, datei);
    await st.unterhaltungOeffnen(chat);
    expect(st.anhangZu(chat, m.id)?.pfad, isNotNull);
    return m;
  }

  /// Nach dem Loeschen liest die App den Verlauf neu; so lange warten.
  Future<bool> nochDa(Message m) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return st.verlaufVon(chat).any((x) => x.id == m.id);
  }

  test('SCHEITERT DER UPLOAD, BLEIBT DIE ALTE DA, auch wenn man inzwischen '
      'etwas anderes geschrieben hat', () async {
    final m = await alterAnhang();
    kern
      ..unterwegs = (() => st.senden(chat, 'schreibe derweil weiter'))
      ..absage = const RelayException('Verbindung verloren');
    await st.nochmalSenden(chat, m);
    expect(st.verlaufVon(chat).map((x) => x.text),
        contains('schreibe derweil weiter'));
    expect(await nochDa(m), isTrue,
        reason: 'die Datei ist weg, und nichts ging hinaus');

    kern
      ..unterwegs = null
      ..absage = null;
    await st.nochmalSenden(chat, m);
    expect(kern.gesendet, 1);
    expect(await nochDa(m), isFalse, reason: 'das Bild steht zweimal da');
  });

  test('IST DIE DATEI INZWISCHEN WEG, steht der richtige Grund da', () async {
    final m = await alterAnhang();
    kern.dateiWeg = true;
    // Beim ersten Mal merkt es erst der Kern, danach steht es schon fest.
    for (var i = 0; i < 2; i++) {
      st.letzterFehler = null;
      await st.nochmalSenden(chat, m);
      expect(st.letzterFehler, 'relay.anhangFehlt', reason: 'Versuch ${i + 1}');
    }
    expect(kern.gesendet, 0);
    expect(await nochDa(m), isTrue);
  });

  test('BEIM HOLEN IST DER DATENTRAEGER VOLL, und zuerst merkt es die Datenbank',
      () async {
    for (final (code, was) in [
      (13, 'anhangKeinPlatz'),
      (4874, 'anhangKeinPlatz'),
      (1, 'anhangFehler'),
    ]) {
      kern.holFehler = SqliteException(
          extendedResultCode: code,
          message: 'database or disk is full',
          causingStatement: 'UPDATE anhaenge',
          parametersToStatement: ['geheime-kennung']);
      await st.anhangHolen(chat, 'x');
      expect(st.letzterFehler, was, reason: '$code');
      expect(st.letzteTechnischeMeldung, isNot(contains('geheime-kennung')));
    }
  });

  test('DOPPELT GETIPPT geht sie einmal hinaus', () async {
    final m = await alterAnhang();
    await Future.wait(
        [st.nochmalSenden(chat, m), st.nochmalSenden(chat, m)]);
    expect(kern.gesendet, 1);
    expect(st.letzterFehler, isNull);
  });
}
