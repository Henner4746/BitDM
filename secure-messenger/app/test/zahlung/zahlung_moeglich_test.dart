// zahlung_moeglich_test.dart — wann "Bezahlen" angeboten wird.
//
// Erst annehmen, dann bezahlen — auch in einer Gruppe: dort zaehlt der
// ABSENDER, nicht die Gruppe (Review von PR #50).

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const freund = 'freund', fremder = 'fremder', anfrage = 'anfrage';
  const gid = 'g-AAAAAAAAAAAAAAAAAAAAAA';
  final t = DateTime.utc(2026, 11, 30);

  Message zahlung(String chat, String von, {bool meine = false}) => Message(
      id: 'm', chatId: chat, senderId: von, text: '{}', isMine: meine,
      timestamp: t, kind: MessageKind.zahlung);

  late AppState st;
  setUp(() {
    st = AppState(FakeMessengerCore())
      ..kontakte = [
        Contact(id: freund, addedAt: t),
        Contact(id: anfrage, addedAt: t, state: ContactState.incomingPending),
      ]
      ..gruppen = [
        const Gruppe(id: gid, name: 'G', admin: freund, mitglieder: [freund, fremder, 'ich']),
      ];
  });

  test('Einzelchat: nur ein angenommener Kontakt', () {
    expect(st.zahlungMoeglich(freund, zahlung(freund, freund)), isTrue);
    expect(st.zahlungMoeglich(anfrage, zahlung(anfrage, anfrage)), isFalse);
    expect(st.zahlungMoeglich(fremder, zahlung(fremder, fremder)), isFalse);
  });

  test('Gruppe: der Absender muss ein angenommener Kontakt sein', () {
    expect(st.zahlungMoeglich(gid, zahlung(gid, freund)), isTrue);
    expect(st.zahlungMoeglich(gid, zahlung(gid, fremder)), isFalse,
        reason: 'ein Mitglied, das kein Kontakt ist, ist hier ein Fremder');
  });

  test('nie die eigene, nie eine andere Art', () {
    expect(st.zahlungMoeglich(freund, zahlung(freund, 'ich', meine: true)), isFalse);
    expect(
        st.zahlungMoeglich(freund, Message(id: 'x', chatId: freund, senderId: freund,
            text: 'hi', isMine: false, timestamp: t)),
        isFalse);
  });
}
