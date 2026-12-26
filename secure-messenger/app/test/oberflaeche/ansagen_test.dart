// Am Mac sagt BitDM selbst an, was als `liveRegion` neu dasteht (lib/core/ansagen.dart,
// Funktionstest vom 25.12.2026, AP-030). Ob macOS die Ansage bekommt, zeigt nur ein Mac.

import 'package:bitdm/core/ansagen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  RenderView ansicht() => RendererBinding.instance.renderViews.first;
  List<String> da() => Ansagen.lies(ansicht()).values.toList();

  Widget seite(List<Widget> kinder) =>
      MaterialApp(home: Scaffold(body: Column(children: kinder)));

  testWidgets('NUR, WAS SICH MELDET, mit seinem ganzen Satz', (tester) async {
    final griff = tester.ensureSemantics();
    await tester.pumpWidget(seite([
      const Text('steht nur da'),
      Semantics(container: true, liveRegion: true, child: const Text('Damit ging es nicht auf.')),
      Semantics(
          container: true, liveRegion: true, label: 'Gegenüber: hallo', child: const SizedBox(width: 1, height: 1)),
      // Mit Knopf darin: der Satz, nicht der Knopf.
      Semantics(
        container: true,
        liveRegion: true,
        explicitChildNodes: true,
        child: Row(children: [
          const Text('Chat gelöscht'),
          TextButton(onPressed: () {}, child: const Text('Rückgängig')),
        ]),
      ),
      ExcludeSemantics(child: Semantics(liveRegion: true, label: 'verborgen', child: const SizedBox())),
    ]));
    expect(da(), ['Damit ging es nicht auf.', 'Gegenüber: hallo', 'Chat gelöscht']);
    griff.dispose();
  });

  test('NEU HEISST: neuer Knoten oder anderer Satz, alles in einer Ansage', () {
    expect(Ansagen.neues(null, {1: 'stand schon da'}), '');
    expect(Ansagen.neues({1: 'a'}, {1: 'a'}), '');
    expect(Ansagen.neues({1: 'a'}, {1: 'b'}), 'b');
    expect(Ansagen.neues({1: 'a'}, {1: 'a', 2: 'a'}), 'a');
    expect(Ansagen.neues({}, {1: 'a', 2: '', 3: 'c'}), 'a\nc');
    expect(Ansagen.neues({1: 'a'}, {}), '');
  });

  testWidgets('AM MAC GEHT ES HINAUS, einmal, und ohne Zuhoerer nie', semanticsEnabled: false, (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final gesagt = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
        SystemChannels.accessibility, (m) async {
      final f = m! as Map;
      if (f['type'] == 'announce') gesagt.add((f['data'] as Map)['message'] as String);
      return null;
    });
    Ansagen.horche();
    final satz = ValueNotifier<String?>(null);
    addTearDown(satz.dispose);
    await tester.pumpWidget(seite([
      ValueListenableBuilder(
        valueListenable: satz,
        builder: (_, s, _) => s == null
            ? const SizedBox()
            : Semantics(container: true, liveRegion: true, child: Text(s)),
      ),
    ]));
    satz.value = 'niemand hört zu';
    await tester.pump();
    expect(gesagt, isEmpty);

    final griff = tester.ensureSemantics();
    await tester.pump();
    await tester.pump();
    expect(gesagt, isEmpty, reason: 'das stand schon da');
    satz.value = 'Code falsch';
    await tester.pump();
    await tester.pump();
    expect(gesagt, ['Code falsch']);
    satz.value = null;
    await tester.pump();
    satz.value = 'Code falsch';
    await tester.pump();
    expect(gesagt, ['Code falsch', 'Code falsch']);
    griff.dispose();
    tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(SystemChannels.accessibility, null);
    debugDefaultTargetPlatformOverride = null;
  });
}
