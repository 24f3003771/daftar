// Daftar service worker: keeps the app's own files (and its fonts) on the device so it opens offline.
// Your entries are never cached here: the page keeps its own saved copy, and Neon requests always go to the network.
const VERSION = 'daftar-v1';
const SHELL = ['/', '/sdk.js', '/icon.svg', '/icon.png', '/manifest.webmanifest'];
const FONT_HOSTS = ['fonts.googleapis.com', 'fonts.gstatic.com'];

self.addEventListener('install', e => {
  e.waitUntil(caches.open(VERSION).then(c => c.addAll(SHELL)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', e => {
  e.waitUntil(
    caches.keys()
      .then(keys => Promise.all(keys.filter(k => k !== VERSION).map(k => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  const same = url.origin === self.location.origin;

  // The page itself: try the network first so updates arrive, fall back to the saved copy offline.
  if (req.mode === 'navigate' && same) {
    e.respondWith(
      fetch(req)
        .then(res => { if (res.ok && url.pathname === '/') caches.open(VERSION).then(c => c.put('/', res.clone())); return res; })
        .catch(() => caches.match('/'))
    );
    return;
  }

  // App files and fonts: answer from the device at once, refresh in the background.
  if (same || FONT_HOSTS.includes(url.hostname)) {
    e.respondWith(
      caches.open(VERSION).then(async c => {
        const hit = await c.match(req);
        const net = fetch(req)
          .then(res => { if (res.ok || res.type === 'opaque') c.put(req, res.clone()); return res; })
          .catch(() => hit);
        return hit || net;
      })
    );
  }
  // Everything else (Neon sign-in and data) is left alone.
});
