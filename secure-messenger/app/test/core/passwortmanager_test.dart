// passwortmanager_test.dart — was in den Passwortmanager geht und was herauskommt
// (core/passwortmanager.dart). Die Woerter sind BIP39-Testvektoren, kein Geheimnis.
import 'dart:async';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/passwortmanager.dart';
import 'package:bitdm/core/passwortmanager_geraet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/passwortmanager_attrappe.dart';

final _elf = List.filled(11, 'abandon');
final _gut = [..._elf, 'about'];
const _id = 'abcdefghijklmnopqrstuvwxyz234567abcdefghijklmnopqrstwxyz';

class _Wirft extends AttrappenManager {
  @override
  Future<PmStand> gibWeiter(String name, String woerter, {PmFormular? formular}) =>
      throw StateError(woerter);
  @override
  Future<({PmStand stand, String? text})> laesstWaehlen({PmFormular? formular}) =>
      throw StateError(_gut.join(' '));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('DER NAME VERRAET NUR ACHT ZEICHEN DER ID', () {
    expect(Passwortmanager.eintragsName(_id), 'BitDM ABCD…WXYZ');
    expect(Passwortmanager.eintragsName('ABCD-EFGH-IJKL'), 'BitDM ABCD…IJKL');
    expect(Passwortmanager.eintragsName(''), 'BitDM');
  });

  group('strengeWoerter', () {
    List<String>? lies(String? s) => Passwortmanager.strengeWoerter(s);

    test('nimmt genau das zurueck, was gespeichert wird', () {
      expect(lies(_gut.join(' ')), _gut);
      expect(lies('  ${_gut.join(' ')}\n'), _gut);
      expect(lies(_gut.join('\n')), _gut);
      for (var i = 0; i < 50; i++) {
        final w = Bip39.generate();
        expect(lies(w.join(' ')), w);
      }
    });

    test('ALLES ANDERE NICHT', () {
      final schlecht = <String, String?>{
        'nichts': null,
        'leer': '',
        'nur Leerraum': '   ',
        'elf': _elf.join(' '),
        'dreizehn': [..._gut, 'about'].join(' '),
        'falsche Pruefsumme': [..._elf, 'abandon'].join(' '),
        'vertauscht': ['about', ..._elf].join(' '),
        'nicht in der Liste': [..._elf, 'bitdm'].join(' '),
        'gross': _gut.join(' ').toUpperCase(),
        'nummeriert': [for (var i = 0; i < 12; i++) '${i + 1}. ${_gut[i]}'].join(' '),
        'mit Komma': _gut.join(', '),
        'mit Bindestrich': _gut.join('-'),
        'Text darum': 'Woerter: ${_gut.join(' ')}',
        'Passwort': 'Tr0ub4dor&3',
        'riesig': '${' ' * 5000}${_gut.join(' ')}',
      };
      schlecht.forEach((was, s) => expect(lies(s), isNull, reason: was));
      // Das Eingabefeld nimmt die Nummern an (dort zerlegt jeder Nichtbuchstabe).
      // Waeren beide gleich streng, waere diese Pruefung ueberfluessig.
      expect(schlecht['nummeriert']!.split(RegExp('[^a-z]+')).where((w) => w.isNotEmpty), _gut);
    });
  });

  test('HOLEN: was nicht stimmt, sieht auch der Aufrufer nicht', () async {
    final m = AttrappenManager();
    m.eintrag = (stand: PmStand.geholt, text: _gut.join(' '));
    expect((await m.hole()).woerter, _gut);

    m.eintrag = (stand: PmStand.geholt, text: 'geheimes anderes Passwort');
    final g = await m.hole();
    expect((g.stand, g.woerter), (PmStand.ungueltig, null));

    // Ein Text neben einer Absage zaehlt nicht.
    m.eintrag = (stand: PmStand.abgebrochen, text: _gut.join(' '));
    expect((await m.hole()).woerter, isNull);
  });

  test('SPEICHERN: einfache Leerzeichen, und nichts, was nicht zurueckkaeme', () async {
    final m = AttrappenManager();
    expect(await m.speichere(_id, _gut), PmStand.gespeichert);
    expect(m.gespeichert.single, ('BitDM ABCD…WXYZ', _gut.join(' '), false));
    expect(await m.speichere(_id, _elf), PmStand.fehler);
    expect(await m.speichere(_id, const []), PmStand.fehler);
    expect(m.gespeichert, hasLength(1));
  });

  test('OHNE WEG wird niemand gefragt', () async {
    final m = AttrappenManager(PmWeg.keiner);
    expect(await m.speichere(_id, _gut), PmStand.fehler);
    expect((await m.hole()).stand, PmStand.nichtsDa);
    expect(m.gespeichert, isEmpty);
    expect(m.geholt, 0);
  });

  test('EIN FEHLER TRAEGT KEIN WORT NACH AUSSEN, auch nicht ins Protokoll', () async {
    final alt = debugPrint;
    final zeilen = <String?>[];
    debugPrint = (s, {wrapWidth}) => zeilen.add(s);
    try {
      expect(await _Wirft().speichere(_id, _gut), PmStand.fehler);
      final g = await _Wirft().hole();
      expect(g.stand, PmStand.fehler);
      expect('${PmGeholt(PmStand.geholt, _gut)}', isNot(contains('about')));
      expect(zeilen, isEmpty);
    } finally {
      debugPrint = alt;
    }
  });

  group('ANDROID', () {
    const kanal = MethodChannel('bitdm/passwortmanager');
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final aufrufe = <MethodCall>[];
    late Object? antwort;

    setUp(() {
      aufrufe.clear();
      bote.setMockMethodCallHandler(kanal, (c) async {
        aufrufe.add(c);
        return c.method == 'geht' ? true : antwort;
      });
    });
    tearDown(() => bote.setMockMethodCallHandler(kanal, null));

    test('nur wenn das System ja sagt', () async {
      final m = GeraetePasswortmanager();
      expect(m.weg, PmWeg.keiner);
      await m.frage();
      expect(m.weg, PmWeg.system);

      // Android 13 und aelter, und jede Fassung ohne Gegenstelle.
      bote.setMockMethodCallHandler(kanal, (_) async => false);
      await m.frage();
      expect(m.weg, PmWeg.keiner);
      bote.setMockMethodCallHandler(kanal, null);
      await m.frage();
      expect(m.weg, PmWeg.keiner);
    });

    test('hin und zurueck', () async {
      final m = GeraetePasswortmanager();
      await m.frage();
      antwort = {'stand': 'gespeichert', 'text': null};
      expect(await m.speichere(_id, _gut), PmStand.gespeichert);
      expect(aufrufe.last.arguments, {'name': 'BitDM ABCD…WXYZ', 'woerter': _gut.join(' ')});

      antwort = {'stand': 'geholt', 'text': _gut.join(' ')};
      expect((await m.hole()).woerter, _gut);
      expect(await m.speichere(_id, _gut), PmStand.fehler);

      for (final (s, soll) in [
        ('abgebrochen', PmStand.abgebrochen),
        ('nichtsDa', PmStand.nichtsDa),
        ('etwas Neues', PmStand.fehler),
      ]) {
        antwort = {'stand': s};
        expect(await m.speichere(_id, _gut), soll);
        expect((await m.hole()).stand, soll);
      }
      antwort = null;
      expect(await m.speichere(_id, _gut), PmStand.fehler);
    });

    test('SPERREN LAESST DAS FENSTER DES SYSTEMS OFFEN, erst Loeschen schliesst es', () async {
      final m = GeraetePasswortmanager();
      await m.frage();
      aufrufe.clear();
      final offen = Completer<Object?>();
      bote.setMockMethodCallHandler(kanal, (c) async {
        aufrufe.add(c);
        // Was beim Schliessen schiefgeht, haelt das Loeschen nicht auf und steht nirgends.
        if (c.method == 'brichAb') throw PlatformException(code: 'x');
        return offen.future;
      });
      List<String> namen() => [for (final a in aufrufe) a.method];

      // Kein Fenster offen: das Loeschen fragt niemanden.
      m.brichAb(geloescht: true);
      await pumpEventQueue();
      expect(namen(), isEmpty);

      final speichert = m.speichere(_id, _gut);
      m.brichAb();
      await pumpEventQueue();
      expect(namen(), ['speichere']);
      m.brichAb(geloescht: true);
      await pumpEventQueue();
      expect(namen(), ['speichere', 'brichAb']);
      expect(aufrufe.last.arguments, isNull);

      offen.complete({'stand': 'abgebrochen'});
      expect(await speichert, PmStand.abgebrochen);
      m.brichAb(geloescht: true);
      await pumpEventQueue();
      expect(aufrufe, hasLength(2));
    });

    test('NUR AUF ANDROID: sonst wird nicht einmal gefragt', () {
      try {
        for (final p in TargetPlatform.values) {
          debugDefaultTargetPlatformOverride = p;
          expect(passwortmanagerHier(),
              p == TargetPlatform.android ? isA<GeraetePasswortmanager>() : isA<KeinPasswortmanager>());
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}
