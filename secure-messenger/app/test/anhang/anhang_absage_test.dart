// anhang_absage_test.dart — warum ein Anhang nicht hinausging, und was dann
// auf dem Bildschirm steht.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/data.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Kern extends FakeMessengerCore {
  Object? absage;
  int gesendet = 0;

  @override
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name,
      int? groesse,
      bool einmal = false,
      bool weitergeleitet = false}) async {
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
}
