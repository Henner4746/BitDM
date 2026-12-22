// n_tasten_suche_test.dart — eine offene Suche findet auch, was gerade erst
// ankommt (r8-linux der Nacht 2026-12-22, Fund 13).

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Kern extends FakeMessengerCore {
  final _strom = StreamController<Message>.broadcast();
  final _da = <Message>[];
  int gesucht = 0;

  @override
  Stream<Message> get incomingMessages => _strom.stream;

  void herein(String text) {
    final m = Message(
      id: 'm${_da.length}',
      chatId: 'chat',
      senderId: 'chat',
      text: text,
      isMine: false,
      timestamp: DateTime.now().toUtc(),
      status: MessageStatus.delivered,
    );
    _da.add(m);
    _strom.add(m);
  }

  @override
  Future<List<Message>> suche(String text, {String? contactId, int limit = 100}) async {
    gesucht++;
    return [for (final m in _da) if (m.text.contains(text)) m];
  }

  @override
  Future<void> dispose() async {
    await _strom.close();
    await super.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const fenster = MethodChannel('bitdm/fenster');
  late _Kern kern;
  late AppState st;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(fenster, (_) async => true);
    kern = _Kern()..simulateExistingIdentity = true;
    st = AppState(kern)..empfangsDienst = null;
    await st.boot();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(fenster, null);
    st.dispose();
  });

  Future<void> kurz() => Future<void>.delayed(const Duration(milliseconds: 450));

  test('WAS WAEHREND DER SUCHE KOMMT, STEHT IN DEN TREFFERN', () async {
    await st.suche('Kuchen');
    expect(st.suchTreffer, isEmpty);
    kern.herein('Es gibt Kuchen');
    await kurz();
    expect([for (final m in st.suchTreffer) m.text], ['Es gibt Kuchen'],
        reason: '"Nichts gefunden" blieb stehen');
  });

  test('HUNDERT AUF EINMAL SIND EINE SUCHE, OHNE SUCHE KEINE', () async {
    kern.herein('Kuchen');
    await kurz();
    expect(kern.gesucht, 0);
    await st.suche('Kuchen');
    kern.gesucht = 0;
    for (var i = 0; i < 100; i++) {
      kern.herein('Kuchen $i');
    }
    await kurz();
    expect(kern.gesucht, 1);
    expect(st.suchTreffer.length, 101);
  });
}
