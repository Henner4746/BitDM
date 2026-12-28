// passwortmanager_js_test.dart — das Formular aus web/passwortmanager.js, unveraendert durch
// node. Der Browser ist eine Attrappe: sie haelt nur fest, was im Dokument steht, wann es
// verschwindet und was dann noch in den Feldern ist. Ob ein echter Browser fragt, zeigt sie nicht.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _attrappe = r'''
  const zeiten = [], fensterHoert = {}, weg = [];
  const setTimeout = (f, ms) => zeiten.push([f, ms]);
  class Element {
    constructor(art) {
      Object.assign(this, { tagName: art.toUpperCase(), nodeType: 1, style: {}, kinder: [], hoert: {}, attr: {}, value: '' });
    }
    setAttribute(n, w) { this.attr[n] = w; }
    getAttribute(n) { return this.attr[n] ?? null; }
    append(...k) { this.kinder.push(...k); }
    addEventListener(a, f) { (this.hoert[a] ||= []).push(f); }
    loese(a, e = {}) { (this.hoert[a] || []).forEach((f) => f({ preventDefault() {}, stopPropagation() {}, ...e })); }
    remove() {
      const i = document.body.kinder.indexOf(this);
      if (i < 0) return;
      document.body.kinder.splice(i, 1);
      weg.push(alle(this).filter((e) => e.tagName === 'INPUT').map((e) => e.value));
    }
    focus() { document.activeElement = this; }
    get children() { return this.kinder; }
    get isConnected() { return alle(document.body).includes(this); }
    contains(e) { return alle(this).includes(e); }
  }
  const alle = (e) => [e, ...e.kinder.filter((k) => k instanceof Element).flatMap(alle)];
  const document = {
    body: new Element('body'), documentElement: new Element('html'), activeElement: null,
    visibilityState: 'visible', createElement: (a) => new Element(a),
    addEventListener() {}, removeEventListener() {},
  };
  const window = {
    addEventListener: (a, f) => { (fensterHoert[a] ||= []).push(f); },
    removeEventListener: (a, f) => { fensterHoert[a] = (fensterHoert[a] || []).filter((x) => x !== f); },
  };
  const navigator = { userAgent: 'Firefox/140.0' };
  const history = { state: null, replaceState() {} };
  class MutationObserver { observe() {} }
  const abfragen = [];
  const fetch = () => new Promise((ja) => abfragen.push(() => ja({ ok: true })));
''';

const _hilfen = r'''
  const pm = window.bitdmPasswortmanager;
  const t = { titel: 'T', text: 'X', name: 'N', woerter: 'W', ja: 'Ja', nein: 'Nein' };
  const offen = () => document.body.kinder.length;
  // Eine Taste, wie sie am Fenster ankommt, bevor Flutter sie sieht. Zurueck kommt, ob Flutter
  // sie danach noch zu sehen bekommt.
  const taste = (key, ziel, a = 'keydown') => {
    let weiter = true;
    const halt = () => { weiter = false; };
    for (const f of [...(fensterHoert[a] || [])]) {
      f({ type: a, key, target: ziel, preventDefault() {}, stopPropagation: halt, stopImmediatePropagation: halt });
    }
    return weiter;
  };
  const im = (art, i = 0) => alle(document.body.kinder.at(-1)).filter((e) => e.tagName === art)[i];
  const ruhe = () => new Promise((r) => setImmediate(r));
  const speichern = () => {
    const a = { stand: null };
    pm.formularSpeichern(t, 'BitDM ABCD…WXYZ', 'zwoelf woerter').then((x) => { a.stand = x.stand; });
    return a;
  };
''';

String? _node() {
  for (final name in ['node', 'nodejs']) {
    try {
      if (Process.runSync(name, ['--version']).exitCode == 0) return name;
    } on ProcessException {
      // gibt es hier nicht
    }
  }
  return null;
}

void main() {
  /// Was [ablauf] zurueckgibt.
  Object? laeuft(String ablauf) {
    final aus = Process.runSync(_node()!, ['-e', '''
      $_attrappe
      ${File('web/passwortmanager.js').readAsStringSync()}
      $_hilfen
      (async () => { $ablauf })().then((x) => process.stdout.write(JSON.stringify(x)));
    '''], stdoutEncoding: utf8, stderrEncoding: utf8);
    expect(aus.exitCode, 0, reason: '${aus.stderr}');
    return jsonDecode(aus.stdout as String);
  }

  group('DAS FORMULAR', () {
    test('GESPEICHERT: beim Verschwinden stehen die Woerter noch darin, sonst merkt es der Browser nicht',
        () {
      expect(laeuft('''
        const a = speichern();
        im('FORM').loese('submit');
        abfragen[0]();
        await ruhe();
        return [a.stand, offen(), weg];
      '''), ['browserFragt', 0, [['BitDM ABCD…WXYZ', 'zwoelf woerter']]]);
    });

    test('ABGEBROCHEN: die Felder sind leer, bevor es verschwindet', () {
      expect(laeuft('''
        const a = speichern();
        im('BUTTON', 1).loese('click');
        const b = speichern();
        pm.brichAb();
        await ruhe();
        return [a.stand, b.stand, offen(), weg];
      '''), ['abgebrochen', 'abgebrochen', 0, [['', ''], ['', '']]]);
    });

    test('EINE SPAETE ANTWORT gehoert zu ihrem Formular, das naechste bleibt schliessbar', () {
      expect(laeuft('''
        speichern();
        im('FORM').loese('submit');
        im('BUTTON', 1).loese('click');
        const b = speichern();
        abfragen[0]();
        await ruhe();
        const da = offen();
        pm.brichAb();
        await ruhe();
        return [da, offen(), b.stand];
      '''), [1, 0, 'abgebrochen']);
    });

    test('HAENGT DAS NETZ, verschwindet es trotzdem; zweimal tippen fragt nur einmal', () {
      expect(laeuft('''
        const a = speichern();
        im('FORM').loese('submit');
        im('FORM').loese('submit');
        for (const [f, ms] of zeiten) if (ms <= 5000) f();
        await ruhe();
        return [a.stand, offen(), abfragen.length];
      '''), ['browserFragt', 0, 1]);
    });

    test('ZURUECK SCHLIESST ES, beim Speichern und beim Holen', () {
      expect(laeuft('''
        const a = speichern();
        [...(fensterHoert.popstate || [])].forEach((f) => f());
        await ruhe();
        const nachSpeichern = offen();
        pm.brichAb();
        pm.formularHolen(t);
        [...(fensterHoert.popstate || [])].forEach((f) => f());
        await ruhe();
        return [a.stand, nachSpeichern, offen(), (fensterHoert.popstate || []).length];
      '''), ['abgebrochen', 0, 0, 0]);
    });

    test('TASTEN IM FORMULAR GEHOEREN DEM FORMULAR: Escape schliesst es, Flutter sieht keine davon', () {
      expect(laeuft('''
        const flutter = new Element('flutter-view');
        document.body.append(flutter);
        const vorher = taste('Escape', flutter);
        const a = speichern();
        const feld = im('INPUT', 1);
        const da = ['Tab', 'Enter', 'x', ' '].map((k) => taste(k, feld));
        const los = taste('x', feld, 'keyup');
        const daneben = taste('x', document.body);
        const fremd = taste('x', new Element('bitwarden-menue'));
        const esc = taste('Escape', feld);
        await ruhe();
        return [vorher, da, los, daneben, fremd, esc, a.stand, offen(), taste('Escape', flutter)];
      '''), [true, [false, false, false, false], false, false, true, false, 'abgebrochen', 1, true]);
    });

    test('DIE APP DAHINTER IST SO LANGE STILL: Tab kommt nicht hinein, danach geht sie wieder', () {
      expect(laeuft('''
        const flutter = new Element('flutter-view'), schon = new Element('div');
        schon.inert = true;
        document.body.append(flutter, schon);
        const stand = () => [!!flutter.inert, !!schon.inert];
        const aus = [stand()];
        flutter.focus();
        speichern();
        aus.push(stand(), !!document.body.kinder.at(-1).inert);
        pm.brichAb();
        aus.push(stand(), document.activeElement === flutter);
        pm.formularHolen(t);
        aus.push(stand());
        im('FORM').loese('submit');
        aus.push(stand());
        return aus;
      '''), [
        [false, true],
        [true, true],
        false,
        [false, true],
        true,
        [true, true],
        [false, true],
      ]);
    });
  }, skip: _node() == null ? 'node fehlt auf diesem Rechner' : false);
}
