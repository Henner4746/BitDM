// pc_fenster_fokus_test.dart — am PC meldet sich BitDM, sobald das Fenster
// den Fokus verliert, nicht erst, wenn es verkleinert ist.
//
// Am Rechner liegt ein Fenster oft offen HINTER anderen. Flutter meldet das als
// `inactive`; das zaehlt fuer die Sperre nicht als weggelegt (home.dart), und
// bis Dezember 2026 zaehlte es auch fuers Melden nicht. Wer im Browser schrieb,
// bekam fuer eine neue Nachricht keinen Hinweis.
//
// GEMESSEN WIE IN spiegel_meldet_nicht_test.dart: am Zaehler ueber
// `mehrereNeuText`. Die Meldung selbst geht an ein Plugin, das es im Test nicht
// gibt; der Text wird aber ausgerechnet, bevor sie wegfaellt — ab der zweiten
// ungelesenen ueber die von aussen setzbare Funktion.

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ein Kern, dessen Eingangsstrom der Test in der Hand hat, und der
/// mitschreibt, wofuer eine Lesebestaetigung rausginge.
class FokusKern extends FakeMessengerCore {
  final _strom = StreamController<Message>.broadcast();
  final List<String> gelesen = [];

  @override
  Stream<Message> get incomingMessages => _strom.stream;

  void herein(Message m) => _strom.add(m);

  @override
  Future<void> markRead(String contactId) async => gelesen.add(contactId);

  /// Wie oft getrennt bzw. zugesperrt wurde.
  int getrennt = 0;
  int gesperrt = 0;

  @override
  Future<void> disconnect() {
    getrennt++;
    return super.disconnect();
  }

  @override
  Future<void> lock() {
    gesperrt++;
    return super.lock();
  }

  @override
  Future<void> dispose() async {
    await _strom.close();
    await super.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FokusKern kern;
  late AppState st;
  late List<int> gezaehlt;
  var nr = 0;

  Message vonAnna() => Message(
        id: 'm${nr++}',
        chatId: 'chat',
        senderId: 'chat',
        text: 'von Anna',
        isMine: false,
        timestamp: DateTime.now().toUtc(),
        status: MessageStatus.delivered,
      );

  Future<void> zweiNeue() async {
    kern.herein(vonAnna());
    kern.herein(vonAnna());
    await Future<void>.delayed(Duration.zero);
  }

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = FokusKern()..simulateExistingIdentity = true;
    gezaehlt = [];
    st = AppState(kern)
      ..empfangsDienst = null
      ..mehrereNeuText = (n) {
        gezaehlt.add(n);
        return '$n neue Nachrichten';
      };
    await st.boot();
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
    await kern.dispose();
  });

  test('GEGENPROBE: Fenster vorne und im Fokus — keine Meldung', () async {
    expect(st.fensterImFokus, isTrue, reason: 'ab Start hat das Fenster den Fokus');
    await zweiNeue();
    expect(gezaehlt, isEmpty,
        reason: 'wer hinsieht, bekommt keine Meldung — gezaehlt=$gezaehlt');
  });

  test('FENSTER OHNE FOKUS MELDET SICH, OHNE WEGGELEGT ZU SEIN', () async {
    // MUTATION: in app_state `if (!_siehtHin && …)` -> `if (!_imVordergrund && …)`
    st.fensterFokus(false);
    expect(st.fensterImFokus, isFalse);
    await zweiNeue();
    expect(gezaehlt, [2],
        reason: 'das Fenster liegt hinter dem Browser: zwei neue sind zwei '
            'Meldungen wert — gezaehlt=$gezaehlt');
  });

  test('ZURUECK IM FENSTER: Zaehler auf null', () async {
    // MUTATION: in fensterFokus `_ungelesen = 0;` streichen
    st.fensterFokus(false);
    await zweiNeue();
    st.fensterFokus(true);
    st.fensterFokus(false);
    await zweiNeue();
    expect(gezaehlt, [2, 2],
        reason: 'nach dem Zurueckkommen zaehlt es von vorn, nicht weiter '
            '(sonst [2, 3, 4]) — gezaehlt=$gezaehlt');
  });

  test('OHNE FOKUS KEINE LESEBESTAETIGUNG — MIT FOKUS SOFORT', () async {
    // MUTATION: in app_state `m.chatId == offeneUnterhaltung && _siehtHin`
    //           -> `… && _imVordergrund`
    st.offeneUnterhaltung = 'chat';

    // Gegenprobe: im Fokus ist eine Nachricht in der offenen Unterhaltung
    // gelesen, sobald sie da ist.
    kern.herein(vonAnna());
    await Future<void>.delayed(Duration.zero);
    expect(kern.gelesen, ['chat']);
    expect(st.ungelesen['chat'], isNull);

    kern.gelesen.clear();
    st.fensterFokus(false);
    kern.herein(vonAnna());
    await Future<void>.delayed(Duration.zero);
    expect(kern.gelesen, isEmpty,
        reason: 'niemand sieht hin — die Gegenseite darf kein "gelesen" sehen');
    expect(st.ungelesen['chat'], 1);

    st.fensterFokus(true);
    await Future<void>.delayed(Duration.zero);
    expect(kern.gelesen, ['chat'],
        reason: 'zurueck im Fenster mit offener Unterhaltung: jetzt gelesen');
    expect(st.ungelesen['chat'], isNull);
  });

  test('FOKUSVERLUST TRENNT NICHT UND SPERRT NICHT', () async {
    // Gemessen am Kern, nicht am Verbindungszustand: der wandert im
    // Entwurfskern nach dem Start von allein weiter.
    final getrenntVorher = kern.getrennt;
    final gesperrtVorher = kern.gesperrt;
    st.fensterFokus(false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    st.fensterFokus(true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(kern.getrennt, getrenntVorher,
        reason: 'ein Fenster ohne Fokus ist nicht weggelegt');
    expect(kern.gesperrt, gesperrtVorher);
    expect(st.gesperrt, isFalse);
  });
}
