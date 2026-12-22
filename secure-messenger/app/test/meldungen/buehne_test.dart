// buehne_test.dart — die Oberflaeche geht mit dem Fenster, BitDM bleibt.

import 'package:bitdm/oberflaeche/buehne.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hilfen.dart';

class _Zeuge extends StatefulWidget {
  const _Zeuge(this.buch);
  final List<String> buch;
  @override
  State<_Zeuge> createState() => _ZeugeState();
}

class _ZeugeState extends State<_Zeuge> {
  @override
  void initState() {
    super.initState();
    widget.buch.add('auf');
  }

  @override
  void dispose() {
    widget.buch.add('ab');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      const Directionality(textDirection: TextDirection.ltr, child: Text('BitDM'));
}

void main() {
  late Aufbau a;
  setUp(() async => a = await Aufbau.neu());
  tearDown(() => a.raeumeAuf());

  void melde(WidgetTester t, AppLifecycleState z) =>
      t.binding.handleAppLifecycleStateChanged(z);

  testWidgets('Fenster zu: die alte Oberflaeche ist weg, BEVOR ein neues kommt',
      (tester) async {
    final buch = <String>[];
    await tester.pumpWidget(
        Buehne(state: a.st, oberflaeche: (_) => _Zeuge(buch)));
    expect(buch, ['auf']);

    melde(tester, AppLifecycleState.detached);
    await Future<void>.microtask(() {});
    // OHNE pump: ohne Fenster gibt es kein Bild.
    expect(buch, ['auf', 'ab'],
        reason: 'sonst nimmt die alte Oberflaeche den Einladungslink entgegen');

    melde(tester, AppLifecycleState.resumed);
    await tester.pump();
    expect(buch, ['auf', 'ab', 'auf']);
    expect(find.text('BitDM'), findsOneWidget);
  });

  testWidgets('Start ohne Oberflaeche: leer, bis ein Fenster kommt', (tester) async {
    final buch = <String>[];
    melde(tester, AppLifecycleState.detached);
    await tester.pumpWidget(Buehne(
        state: a.st, offen: false, oberflaeche: (_) => _Zeuge(buch)));
    // Ohne Fenster zeichnet Flutter nicht von selbst. In der App baut runApp
    // die Buehne trotzdem sofort auf; hier muss man nachhelfen, sonst entstuende
    // sie erst, wenn das Fenster schon da ist.
    tester.binding.scheduleForcedFrame();
    await tester.pump();
    expect(find.byType(Buehne), findsOneWidget);
    expect(buch, isEmpty);
    melde(tester, AppLifecycleState.resumed);
    await tester.pump();
    expect(buch, ['auf']);
  });

  testWidgets('Das Fenster war schneller als main(): die App bleibt nicht leer',
      (tester) async {
    // MUTATION: die Frage nach lifecycleState in initState streichen. Wer
    // gleich nach einem Update auf "Oeffnen" tippt, saehe eine leere Seite.
    final buch = <String>[];
    a.st.vordergrund(false); // wie nach starteImHintergrund
    final vorher = a.dienst.gestoppt;
    melde(tester, AppLifecycleState.resumed);
    await tester.pumpWidget(Buehne(
        state: a.st, offen: false, oberflaeche: (_) => _Zeuge(buch)));
    expect(buch, ['auf']);
    expect(find.text('BitDM'), findsOneWidget);
    expect(a.dienst.gestoppt, greaterThan(vorher),
        reason: 'auch der Zustand muss wissen, dass jemand hinsieht');
  });

  testWidgets('verdeckt ist nicht zu', (tester) async {
    final buch = <String>[];
    await tester.pumpWidget(
        Buehne(state: a.st, oberflaeche: (_) => _Zeuge(buch)));
    melde(tester, AppLifecycleState.paused);
    await tester.pump();
    melde(tester, AppLifecycleState.resumed);
    await tester.pump();
    expect(buch, ['auf']);
  });
}
