// Browserfassung von melder.dart. Die Gegenseite ist web/melder.js.
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_local_notifications_platform_interface/flutter_local_notifications_platform_interface.dart';
import 'package:web/web.dart' as web;

import '../web_push.dart';
import 'browser_zugang_web.dart' show browserAlsApp;

/// Meldungen im Browser ueber den eigenen Service Worker statt ueber den des
/// Pakets (warum: web/melder.js). Vor [Benachrichtigungen.starte] rufen.
void browserMelderEinsetzen() =>
    FlutterLocalNotificationsPlatform.instance = BrowserMelder();

WebPush? browserWebPush() => _BrowserPush();

const String _anstossTag = 'bitdm-anstoss';

bool get _kannMelden =>
    web.window.has('Notification') && web.window.navigator.has('serviceWorker');

Future<web.ServiceWorkerRegistration>? _anmeldung;

/// Der Service Worker, einmal je Seite angemeldet und bereit.
Future<web.ServiceWorkerRegistration> _melder() => _anmeldung ??= () async {
      final alle = web.window.navigator.serviceWorker;
      final r = await alle
          .register('melder.js'.toJS, web.RegistrationOptions(scope: './melden/'))
          .toDart;
      // `ready` hilft hier nicht: das wartet auf den Service Worker DIESER
      // Seite, und die liegt ausserhalb seines Bereichs.
      for (var i = 0; r.active == null && i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      unawaited(_raeumeAltenWeg(alle));
      return r;
    }()
        .onError<Object>((e, s) {
      _anmeldung = null;
      Error.throwWithStackTrace(e, s);
    });

/// Den Service Worker des Pakets, der bis 25.12.2026 hier meldete.
Future<void> _raeumeAltenWeg(web.ServiceWorkerContainer alle) async {
  try {
    for (final r in (await alle.getRegistrations().toDart).toDart) {
      if (r.scope.contains('flutter_local_notifications_web')) {
        await r.unregister().toDart;
      }
    }
  } catch (_) {
    // Er stoert nicht, solange er nichts mehr zu melden hat.
  }
}

class BrowserMelder extends WebFlutterLocalNotificationsPlugin {
  @override
  Future<bool?> initialize({
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
  }) async {
    if (!_kannMelden) return false;
    try {
      await _melder();
    } catch (_) {
      return false;
    }
    web.window.navigator.serviceWorker.addEventListener(
        'message',
        ((web.MessageEvent e) {
          final d = e.data;
          if (d == null || !d.isA<JSObject>()) return;
          final o = d as JSObject;
          if ((o['bitdm'] as JSString?)?.toDart != 'angeklickt') return;
          // Nur dieser Tab antwortet; ein wartender zweiter hoert nicht zu.
          e.ports.toDart.firstOrNull?.postMessage('hier'.toJS);
          final marke = (o['marke'] as JSString?)?.toDart ?? '';
          onDidReceiveNotificationResponse?.call(NotificationResponse(
            notificationResponseType: NotificationResponseType.selectedNotification,
            payload: marke.isEmpty ? null : marke,
          ));
        }).toJS);
    web.window.navigator.serviceWorker.startMessages();
    return true;
  }

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    String? payload,
    WebNotificationDetails? notificationDetails,
  }) async {
    if (permissionStatus != WebNotificationPermission.granted) return;
    await (await _melder())
        .showNotification(
            title ?? 'BitDM',
            web.NotificationOptions(
              body: body ?? '',
              tag: 'bitdm-$id',
              icon: 'icons/Icon-192.png',
              data: JSObject()..['marke'] = (payload ?? '').toJS,
            ))
        .toDart;
  }

  @override
  Future<void> cancel({required int id}) => _nimmWeg('bitdm-$id');

  @override
  Future<void> cancelAll() => _nimmWeg(null);
}

Future<void> _nimmWeg(String? tag) async {
  if (!_kannMelden) return;
  final r = await _melder();
  final da = await (tag == null
          ? r.getNotifications()
          : r.getNotifications(web.GetNotificationOptions(tag: tag)))
      .toDart;
  for (final n in da.toDart) {
    n.close();
  }
}

class _BrowserPush implements WebPush {
  /// Auf dem iPhone ist jeder Browser Safari, auch einer, der Chrome heisst.
  static bool get _iPhone {
    final n = web.window.navigator;
    return RegExp('iPhone|iPad|iPod').hasMatch(n.userAgent) ||
        (n.userAgent.contains('Macintosh') && n.maxTouchPoints > 1);
  }

  @override
  WebPushLage get lage {
    if (_iPhone && !browserAlsApp()) return WebPushLage.erstHomeBildschirm;
    // Edge geht ueber Microsoft. Den nimmt der Relay nicht an (WEBPUSH_HOSTS).
    if (web.window.navigator.userAgent.contains('Edg')) return WebPushLage.gehtNicht;
    return _kannMelden && web.window.has('PushManager')
        ? WebPushLage.geht
        : WebPushLage.gehtNicht;
  }

  @override
  String get dienst {
    final ua = web.window.navigator.userAgent;
    if (_iPhone) return 'Apple';
    if (ua.contains('Firefox/')) return 'Mozilla';
    return ua.contains('Chrome/') ? 'Google' : 'Apple';
  }

  @override
  bool get erlaubt => _kannMelden && web.Notification.permission == 'granted';

  /// Nur die drei, die der Relay annimmt und die der Schalter nennt. Ein
  /// umgebauter Browser kann zu einem ganz anderen Dienst fuehren.
  static const _dienste = {
    'Apple': 'web.push.apple.com',
    'Google': 'fcm.googleapis.com',
    'Mozilla': 'updates.push.services.mozilla.com',
  };

  static Uint8List _bytes(String s) =>
      base64Url.decode(s.padRight((s.length + 3) ~/ 4 * 4, '='));

  @override
  Future<String> melde(String schluessel) async {
    // ZUERST FRAGEN: das muss noch zum Tippen gehoeren, sonst schweigt Safari.
    final erlaubt = (await web.Notification.requestPermission().toDart).toDart;
    if (erlaubt != 'granted') {
      throw const WebPushException(WebPushHindernis.keineErlaubnis);
    }
    final a = await _abonniere(schluessel, frisch: true);
    if (a == null) throw const WebPushException(WebPushHindernis.gescheitert);
    return a;
  }

  /// [frisch]: eine Adresse, die es vorher nicht gab. Wer den Push einschaltet, faengt
  /// neu an, gleich was der Browser von frueher noch hat.
  Future<String?> _abonniere(String schluessel, {bool frisch = false}) async {
    try {
      final soll = _bytes(schluessel);
      final alt = await (await _melder()).pushManager.getSubscription().toDart;
      if (alt != null) {
        final ist = alt.options.applicationServerKey?.toDart.asUint8List();
        if (!frisch && ist != null && _gleich(ist, soll)) return alt.endpoint;
        // Auch bei einem neuen Schluessel des Betreibers: zwei Anmeldungen zugleich
        // laesst der Browser nicht zu, er gaebe die alte noch einmal her.
        if (!await _werdeLos(alt)) return null;
      }
      final neu = await (await _melder())
          .pushManager
          .subscribe(web.PushSubscriptionOptionsInit(
              userVisibleOnly: true, applicationServerKey: soll.toJS))
          .toDart;
      if (Uri.parse(neu.endpoint).host != _dienste[dienst]) {
        await neu.unsubscribe().toDart;
        return null;
      }
      return neu.endpoint;
    } catch (_) {
      return null;
    }
  }

  /// Hebt [alt] auf. Will der Push-Dienst nicht, geht der Service Worker mit und kommt
  /// gleich neu: mit ihm faellt auch seine Anmeldung. Rueckgabe: ob keine mehr da ist.
  static Future<bool> _werdeLos(web.PushSubscription alt) async {
    try {
      await alt.unsubscribe().toDart;
    } catch (_) {
      // Dann der andere Weg.
    }
    Future<bool> weg() async =>
        await (await _melder()).pushManager.getSubscription().toDart == null;
    if (await weg()) return true;
    final r = await _melder();
    _anmeldung = null;
    await r.unregister().toDart;
    return weg();
  }

  static bool _gleich(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Future<String?> aktuell(String schluessel) async =>
      lage == WebPushLage.geht && erlaubt ? _abonniere(schluessel) : null;

  @override
  Future<void> meldeAb() async {
    if (lage != WebPushLage.geht) return;
    try {
      final da = await (await _melder()).pushManager.getSubscription().toDart;
      if (da != null) await _werdeLos(da);
      await web.window.caches.delete('bitdm-melder').toDart;
    } catch (_) {
      // Beim naechsten Start oder Verbinden noch einmal (AppState).
    }
  }

  @override
  Future<void> setzeMeldung(String text,
      {required int ruheVon, required int ruheBis}) async {
    try {
      final c = await web.window.caches.open('bitdm-melder').toDart;
      final ort = Uri.base.resolve('melder-text').removeFragment().replace(query: '');
      await c
          .put(ort.toString().replaceAll('?', '').toJS, web.Response(
              jsonEncode({'text': text, 'von': ruheVon, 'bis': ruheBis}).toJS))
          .toDart;
    } catch (_) {
      // Dann nimmt melder.js seinen eigenen Satz.
    }
  }

  @override
  Future<void> raeumeAuf() async {
    try {
      await _nimmWeg(_anstossTag);
    } catch (_) {}
  }
}
