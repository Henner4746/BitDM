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

// Was BitDM dafuer hinterlegt hat (AppState._merkeWebPushMeldung): der Satz in der
// eingestellten Sprache und die Ruhezeit. Es liegt unverschluesselt im
// Zwischenspeicher des Browsers, aber nur, solange der Push an ist.
async function hinterlegt() {
  try {
    const da = await (await caches.open('bitdm-melder')).match(APP + 'melder-text');
    return (da && (await da.json())) || {};
  } catch (_) {
    return {};
  }
}

// Minuten nach Mitternacht, wie AppPreferences.inRuhezeit.
function ruhe(von, bis) {
  if (!(von >= 0 && bis >= 0) || von === bis) return false;
  const jetzt = new Date();
  const m = jetzt.getHours() * 60 + jetzt.getMinutes();
  return von < bis ? m >= von && m < bis : m >= von || m < bis;
}

self.addEventListener('push', (e) => {
  // IMMER ZEIGEN: Safari entzieht die Anmeldung, wenn ein Anstoss unsichtbar
  // bleibt. In der Ruhezeit deshalb nicht gar nicht, sondern ohne Ton. Der Inhalt
  // des Anstosses wird nicht einmal angesehen.
  e.waitUntil(hinterlegt().then((h) => self.registration.showNotification('BitDM', {
    body: h.text || ERSATZ,
    silent: ruhe(h.von, h.bis),
    tag: 'bitdm-anstoss',
    icon: APP + 'icons/Icon-192.png',
    data: {},
  })));
});

// Sagt ALLEN offenen Tabs, was angetippt wurde. Es antwortet nur der, in dem
// BitDM laeuft: ein zweiter wartet mit "schon in einem anderen Tab offen".
function werHoert(offen, marke) {
  return new Promise((ja) => {
    setTimeout(() => ja(null), 500);
    for (const c of offen) {
      const kanal = new MessageChannel();
      kanal.port1.onmessage = () => ja(c);
      c.postMessage({ bitdm: 'angeklickt', marke }, [kanal.port2]);
    }
  });
}

self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  const daten = e.notification.data || {};
  e.waitUntil((async () => {
    const offen = (await self.clients.matchAll({ type: 'window', includeUncontrolled: true }))
      .filter((c) => c.url.startsWith(APP));
    if (offen.length === 0) return self.clients.openWindow(APP);
    const c = (await werHoert(offen, daten.marke || ''))
      || offen.find((x) => x.focused) || offen[0];
    try {
      await c.focus();
    } catch (_) {
      // Manche Browser lassen es nicht zu; die App weiss es trotzdem.
    }
  })());
});

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));
