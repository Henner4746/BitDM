// chat_export_test.dart — das Format des Chat-Exports (Text und HTML) und der
// Weg bis zur Datei (AppState.exportiereChat).
//
// Das Format ist reine Zeichenkettenarbeit und laeuft ohne Geraet. Der Weg zur
// Datei laeuft gegen den Entwurfskern und eine DateiWahl-Attrappe: der
// Speichern-Dialog gehoert dem System, BitDM beginnt dahinter.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/chat_export.dart';
import 'package:bitdm/core/dateien.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _texte = ChatExportTexte(
  kopf: 'BitDM-Chat mit Anna',
  exportiertAm: 'Exportiert am {zeit}',
  hinweis: 'ACHTUNG: Diese Datei ist NICHT verschlüsselt.',
  ohneEinmal: 'Einmal-Ansichten sind nicht enthalten.',
  ich: 'Ich',
  anhang: 'Anhang',
  umfrage: 'Umfrage',
  zahlung: 'Zahlung',
  geloescht: 'Für alle gelöscht',
  leer: 'Keine Nachrichten.',
);

Message _nachricht(String id, String text,
        {bool ich = false,
        MessageKind kind = MessageKind.text,
        DateTime? zeit,
        bool widerrufen = false,
        DateTime? geplantFuer,
        DateTime? verfaelltAm,
        int? fristSekunden,
        String von = 'anna'}) =>
    Message(
      id: id,
      chatId: 'anna',
      senderId: ich ? 'ich' : von,
      text: text,
      kind: kind,
      isMine: ich,
      // Ortszeit, damit die Ausgabe auf jedem Rechner dieselbe ist.
      timestamp: zeit ?? DateTime(2026, 12, 20, 14, 3),
      widerrufen: widerrufen,
      geplantFuer: geplantFuer,
      verfaelltAm: verfaelltAm,
      fristSekunden: fristSekunden,
    );

String _absender(Message m) => m.isMine ? 'Ich' : 'Anna';

void main() {
  final heute = DateTime(2026, 12, 21, 9, 5);

  group('Text-Format', () {
    test('Kopf, Hinweis und eine Zeile je Nachricht mit Datum, Uhrzeit, Absender', () {
      final t = ChatExport.alsText(
        nachrichten: [
          _nachricht('1', 'Hallo!'),
          _nachricht('2', 'Hi Anna', ich: true, zeit: DateTime(2026, 12, 20, 14, 4)),
        ],
        absender: _absender,
        texte: _texte,
        exportiertAm: heute,
      );
      expect(t, contains('BitDM-Chat mit Anna'));
      expect(t, contains('Exportiert am 2026-12-21 09:05'));
      expect(t, contains('NICHT verschlüsselt'));
      expect(t, contains('[2026-12-20 14:03] Anna: Hallo!'));
      expect(t, contains('[2026-12-20 14:04] Ich: Hi Anna'));
      // Der Hinweis steht VOR den Nachrichten.
      expect(t.indexOf('NICHT verschlüsselt'), lessThan(t.indexOf('Hallo!')));
    });

    test('mehrzeilige Texte bleiben ein Block (Folgezeilen eingerückt)', () {
      final t = ChatExport.alsText(
        nachrichten: [_nachricht('1', 'eins\r\nzwei\ndrei')],
        absender: _absender,
        texte: _texte,
        exportiertAm: heute,
      );
      expect(t, contains('Anna: eins\n    zwei\n    drei\n'));
    });

    test('leerer Chat sagt es, statt eine leere Datei zu liefern', () {
      final t = ChatExport.alsText(
          nachrichten: const [],
          absender: _absender,
          texte: _texte,
          exportiertAm: heute);
      expect(t, contains('Keine Nachrichten.'));
    });
  });

  group('Inhalte', () {
    test('Anhang: nur der Dateiname', () {
      final m = _nachricht('1', 'urlaub.jpg', kind: MessageKind.anhang);
      expect(ChatExport.inhalt(m, _texte), '[Anhang] urlaub.jpg');
    });

    test('Umfrage: nur die Frage, keine Rohdaten', () {
      final m = _nachricht('1', const Umfrage('Pizza?', ['ja', 'nein']).alsText(),
          kind: MessageKind.umfrage);
      expect(ChatExport.inhalt(m, _texte), '[Umfrage] Pizza?');
    });

    test('Zahlung und Beleg: nur ein Vermerk, nichts aus den Rohdaten', () {
      for (final k in [MessageKind.zahlung, MessageKind.zahlungsbeleg]) {
        final m = _nachricht('1', '{"betrag":"0.001","adresse":"bc1qgeheim"}', kind: k);
        final s = ChatExport.inhalt(m, _texte);
        expect(s, '[Zahlung]');
        expect(s, isNot(contains('bc1q')));
      }
    });

    test('für alle gelöscht: nur ein Vermerk', () {
      final m = _nachricht('1', '', widerrufen: true);
      expect(ChatExport.inhalt(m, _texte), '[Für alle gelöscht]');
    });
  });

  group('Auswahl', () {
    AnhangEintrag eintrag(String id, {required bool einmal, AnhangZustand z = AnhangZustand.da}) =>
        AnhangEintrag(
            messageId: id,
            chatId: 'anna',
            senderId: 'anna',
            name: 'x.jpg',
            groesse: 1,
            zustand: z,
            einmal: einmal);

    test('Einmal-Ansichten fehlen, auch angesehene; normale Anhänge bleiben', () {
      final alle = [
        _nachricht('a', 'normal.jpg', kind: MessageKind.anhang),
        _nachricht('b', 'einmal.jpg', kind: MessageKind.anhang),
        _nachricht('c', 'gesehen.jpg', kind: MessageKind.anhang),
        _nachricht('d', 'Text'),
      ];
      final karte = {
        'a': eintrag('a', einmal: false),
        'b': eintrag('b', einmal: true),
        'c': eintrag('c', einmal: true, z: AnhangZustand.verbraucht),
      };
      final ids = ChatExport.auswahl(alle, karte, jetzt: heute).map((m) => m.id);
      expect(ids, ['a', 'd']);
    });

    test('noch nicht gesendete geplante Nachrichten fehlen', () {
      final alle = [
        _nachricht('a', 'geplant', ich: true, geplantFuer: heute.add(const Duration(days: 1))),
        _nachricht('b', 'schon raus', ich: true, geplantFuer: heute.subtract(const Duration(days: 1))),
      ];
      final ids = ChatExport.auswahl(alle, const {}, jetzt: heute).map((m) => m.id);
      expect(ids, ['b']);
    });

    // Dieselbe Regel wie beim Weiterleiten und bei der Sicherung: eine Kopie
    // in einer Klartext-Datei lebte nach der Frist weiter.
    test('Nachrichten mit Löschfrist fehlen, eigene wie empfangene', () {
      final alle = [
        _nachricht('a', 'bleibt'),
        _nachricht('b', 'verfällt', verfaelltAm: heute.add(const Duration(hours: 1))),
        _nachricht('c', 'eigene mit Frist', ich: true, fristSekunden: 3600),
        _nachricht('d', 'eigene ohne Frist', ich: true, fristSekunden: 0),
        _nachricht('e', 'bild.jpg',
            kind: MessageKind.anhang, verfaelltAm: heute.add(const Duration(days: 1))),
      ];
      final ids = ChatExport.auswahl(alle, const {}, jetzt: heute).map((m) => m.id);
      expect(ids, ['a', 'd']);
    });

    test('Teile der zwölf Wörter fehlen, in jeder Schreibweise', () {
      final alle = [
        _nachricht('a', 'BITDM-TEIL-1-2-3-abcdef'),
        _nachricht('b', 'bitdm teil 1 abcdef', ich: true),
        _nachricht('c', 'Bitte aufheben:\nBITDM_TEIL_1_xyz'),
        _nachricht('d', 'BitDM, Teil zwei kommt morgen'),
      ];
      final ids = ChatExport.auswahl(alle, const {}, jetzt: heute).map((m) => m.id);
      expect(ids, ['d'], reason: 'ein Satz ohne Formatversion ist kein Teil');
    });
  });

  group('HTML-Format', () {
    test('Nachrichtentext wird maskiert, kein fremdes Element kommt durch', () {
      final h = ChatExport.alsHtml(
        nachrichten: [_nachricht('1', '<script>alert("x")</script> & mehr')],
        absender: (_) => '<b>Anna</b>',
        texte: _texte,
        exportiertAm: heute,
        sprache: 'de',
      );
      expect(h, isNot(contains('<script')));
      expect(h, contains('&lt;script&gt;alert(&quot;x&quot;)&lt;/script&gt; &amp; mehr'));
      expect(h, contains('&lt;b&gt;Anna&lt;/b&gt;'));
      expect(h, contains('<meta charset="utf-8">'));
      expect(h, contains('NICHT verschlüsselt'));
      // Nichts, was nach draussen greift.
      expect(h, isNot(contains('http')));
      expect(h, isNot(contains('<img')));
      expect(h, isNot(contains('<link')));
    });
  });

  group('Dateiname', () {
    test('nur a-z, 0-9 und Bindestrich, mit Datum und Endung', () {
      expect(ChatExport.dateiname('Anna Müller', DateTime(2026, 12, 20), html: false),
          'bitdm-chat-anna-mueller-2026-12-20.txt');
      expect(ChatExport.dateiname('Anna', DateTime(2026, 1, 5), html: true),
          'bitdm-chat-anna-2026-01-05.html');
    });

    test('Pfadzeichen und leere Namen sind harmlos', () {
      final n = ChatExport.dateiname('../../etc/passwd', DateTime(2026, 12, 20), html: false);
      expect(n, isNot(contains('/')));
      expect(n, isNot(contains('..')));
      expect(ChatExport.dateiname('', DateTime(2026, 12, 20), html: false),
          'bitdm-chat-chat-2026-12-20.txt');
      expect(ChatExport.dateiname('😀😀', DateTime(2026, 12, 20), html: false),
          'bitdm-chat-chat-2026-12-20.txt');
    });

    test('der Hinweis beim Spitznamen nennt den Export', () {
      // Der Spitzname steht im Klartext in der Datei und in ihrem Namen.
      // Bis 21.12.2026 sagte der Hinweis, nur die Sicherung nehme ihn mit.
      expect(textFuer('de', 'spitznamen.hinweis'), contains('Chat-Export'));
      expect(textFuer('en', 'spitznamen.hinweis'), contains('chat export'));
    });
  });

  group('AppState.exportiereChat', () {
    late Directory tmp;
    late FakeMessengerCore core;
    late AppState st;
    late _SpeicherAttrappe speicher;

    setUpAll(() {
      TestWidgetsFlutterBinding.ensureInitialized();
    });

    setUp(() async {
      tmp = Directory.systemTemp.createTempSync('bitdm_export');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/path_provider'),
              (call) async => tmp.path);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('bitdm/fenster'), (_) async => true);
      core = FakeMessengerCore()..simulateExistingIdentity = true;
      await core.initialize();
      speicher = _SpeicherAttrappe();
      st = AppState(core, dateien: speicher);
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/path_provider'), null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('bitdm/fenster'), null);
      st.dispose();
      core.dispose();
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });

    Future<String> chat() async =>
        (await core.getContacts()).first.id;

    test('Text: Datei kommt am Speichern-Weg an, mit Absendern und ohne Einmal-Ansicht', () async {
      final id = await chat();
      await core.sendMessage(id, 'Mein Satz zum Testen');
      final bild = File('${tmp.path}/geheim.jpg')..writeAsBytesSync([1, 2, 3]);
      await core.sendeAnhang(id, bild, name: 'normal.jpg');
      await core.sendeAnhang(id, bild, name: 'einmal-ansicht.jpg', einmal: true);

      final wo = await st.exportiereChat(id, texte: _texte, sprache: 'de');

      expect(wo, speicher.name);
      expect(speicher.name, startsWith('bitdm-chat-'));
      expect(speicher.name, endsWith('.txt'));
      final s = speicher.inhalt!;
      expect(s, contains('NICHT verschlüsselt'));
      expect(s, contains('Ich: Mein Satz zum Testen'));
      expect(s, contains('Did you get the file?'), reason: 'fremde Nachricht');
      expect(s, contains(shortId(adresseFormatiert(id))),
          reason: 'ohne Spitznamen steht die Kurz-ID');
      expect(s, contains('[Anhang] normal.jpg'));
      expect(s, isNot(contains('einmal-ansicht')),
          reason: 'Einmal-Ansichten werden nicht exportiert');
      expect(s, isNot(contains('geheim.jpg')), reason: 'nie ein Pfad');
    });

    test('ein Teil der zwölf Wörter kommt nicht in die Datei', () async {
      final id = await chat();
      await core.sendMessage(id, 'BITDM-TEIL-2-3-1-GEHEIMNUTZLAST');
      await core.sendMessage(id, 'Normaler Satz');

      await st.exportiereChat(id, texte: _texte, sprache: 'de');

      final s = speicher.inhalt!;
      expect(s, contains('Ich: Normaler Satz'));
      expect(s, isNot(contains('GEHEIMNUTZLAST')));
    });

    test('HTML: andere Endung, ein HTML-Dokument', () async {
      final id = await chat();
      await st.exportiereChat(id, texte: _texte, sprache: 'en', html: true);
      expect(speicher.name, endsWith('.html'));
      expect(speicher.inhalt, startsWith('<!DOCTYPE html>'));
      expect(speicher.inhalt, contains('<html lang="en">'));
    });

    test('abgebrochen: null, und die Klartext-Kopie im Zwischenspeicher ist weg', () async {
      final id = await chat();
      speicher.abbrechen = true;
      final wo = await st.exportiereChat(id, texte: _texte, sprache: 'de');
      expect(wo, isNull);
      final uebrig = tmp.listSync().where((f) => f.path.contains('bitdm-chat-'));
      expect(uebrig, isEmpty);
    });
  });
}

/// Nimmt die Datei an der Stelle entgegen, an der sonst der Speichern-Dialog
/// des Systems steht, und liest sie, bevor sie wieder gelöscht wird.
class _SpeicherAttrappe extends DateiWahl {
  String? name;
  String? inhalt;
  bool abbrechen = false;

  @override
  Future<GewaehlteDatei?> waehlen() async => null;
  @override
  Future<void> gibFrei(String zettel) async {}
  @override
  Future<bool> oeffne(String pfad, {String? name}) async => false;
  @override
  Future<String?> speichere(String quelle, String name) async {
    if (abbrechen) return null;
    this.name = name;
    inhalt = utf8.decode(File(quelle).readAsBytesSync());
    return name;
  }
}
