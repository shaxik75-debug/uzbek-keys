// Service worker: keeps the app shell available offline.
// Bump VERSION after every update so phones pick up the new files.
const VERSION = 'bolajon-v1';
const SHELL = [
  './', './index.html', './css/app.css', './firebase-config.js', './manifest.webmanifest',
  './js/app.js', './js/state.js', './js/i18n.js', './js/store.js', './js/views.js',
  './js/util.js', './js/norms.js', './js/norms-data.js',
  './icons/icon-192.png', './icons/icon-512.png', './icons/apple-touch-icon.png',
];

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(VERSION).then((c) => c.addAll(SHELL)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (e) => {
  e.waitUntil(caches.keys().then((keys) => Promise.all(keys.filter((k) => k !== VERSION).map((k) => caches.delete(k))))
    .then(() => self.clients.claim()));
});

self.addEventListener('fetch', (e) => {
  const url = new URL(e.request.url);
  if (e.request.method !== 'GET') return;
  // Firebase / Google APIs: always network (Firestore keeps its own offline cache)
  if (url.hostname.endsWith('googleapis.com') && !url.hostname.startsWith('fonts.')) return;
  if (url.origin === location.origin) {
    // app files: network first, fall back to cache when offline
    e.respondWith(fetch(e.request).then((r) => {
      const copy = r.clone();
      caches.open(VERSION).then((c) => c.put(e.request, copy));
      return r;
    }).catch(() => caches.match(e.request).then((r) => r || caches.match('./index.html'))));
  } else if (url.hostname === 'www.gstatic.com' || url.hostname.startsWith('fonts.')) {
    // Firebase SDK and fonts: cache first
    e.respondWith(caches.match(e.request).then((hit) => hit || fetch(e.request).then((r) => {
      const copy = r.clone();
      caches.open(VERSION).then((c) => c.put(e.request, copy));
      return r;
    })));
  }
});
