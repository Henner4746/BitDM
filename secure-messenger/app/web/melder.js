// melder.js — zeigt Meldungen von BitDM im Browser und holt beim Antippen das
// Fenster. Ein Service Worker mit genau zwei Aufgaben; er haelt keine Dateien
// vor und sieht keine Anfragen (kein "fetch").
//
// ZWEI WEGE FUEHREN HIERHER:
//   * BitDM ist offen, aber niemand sieht hin: die App zeigt die Meldung selbst
//     (lib/core/browser/melder_web.dart).
//   * BitDM ist zu, und der Nutzer hat das eingeschaltet: der Push-Dienst des
//     Browsers weckt nur diese Datei. Der Anstoss ist LEER, also steht hier
//     auch nur, dass vielleicht etwas wartet.
//
// Bis 25.12.2026 kam der Service Worker aus flutter_local_notifications_web. Der
// oeffnete bei geschlossener App die Startseite von bitdm.net statt der App und
// holte bei offener App das Fenster nicht nach vorn.
'use strict';

// Diese Datei liegt neben index.html; ihr Geltungsbereich ist ein leerer
// Unterordner, damit sie der App nie in die Quere kommt.
const APP = new URL('./', self.location.href).href;

const ERSATZ = /^de/i.test(self.navigator.language || '')
  ? 'Vielleicht wartet eine neue Nachricht.'
  : 'A new message may be waiting.';

// Der Satz in der Sprache, die in BitDM eingestellt ist. Er liegt im
// Zwischenspeicher des Browsers und verraet nichts.
async function satz() {
  try {
    const da = await (await caches.open('bitdm-melder')).match(APP + 'melder-text');
    return (da && (await da.text())) || ERSATZ;
  } catch (_) {
    return ERSATZ;
  }
}

self.addEventListener('push', (e) => {
  // IMMER ZEIGEN: Safari entzieht die Anmeldung, wenn ein Anstoss unsichtbar
  // bleibt. Der Inhalt des Anstosses wird nicht einmal angesehen.
  e.waitUntil(satz().then((text) => self.registration.showNotification('BitDM', {
    body: text,
    tag: 'bitdm-anstoss',
    icon: APP + 'icons/Icon-192.png',
    data: {},
  })));
});

self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  const daten = e.notification.data || {};
  e.waitUntil((async () => {
    const offen = (await self.clients.matchAll({ type: 'window', includeUncontrolled: true }))
      .filter((c) => c.url.startsWith(APP));
    if (offen.length === 0) return self.clients.openWindow(APP);
    const c = offen.find((x) => x.focused) || offen[0];
    try {
      await c.focus();
    } catch (_) {
      // Manche Browser lassen es nicht zu; die App erfaehrt es trotzdem.
    }
    c.postMessage({ bitdm: 'angeklickt', marke: daten.marke || '' });
  })());
});

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));
