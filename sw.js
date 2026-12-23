// Carnivinion service worker: works offline after the first visit.
const CACHE = 'carnivinion-v50';
const CORE = ['./', './index.html', './privacy.html', './manifest.webmanifest', './icon.svg', './icon-192.png', './icon-512.png', './apple-touch-icon.png', './logo.png'];

self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => c.addAll(CORE)).then(() => self.skipWaiting()));
});
self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(keys => Promise.all(keys.filter(k => k.startsWith('carnivinion-') && k !== CACHE).map(k => caches.delete(k)))).then(() => self.clients.claim()));
});
self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET') return;
  // the page itself: try the network first so updates arrive, fall back to the cache offline
  if (req.mode === 'navigate') {
    e.respondWith(fetch(req).then(res => { const copy = res.clone(); caches.open(CACHE).then(c => c.put('./index.html', copy)); return res; })
      .catch(() => caches.match('./index.html')));
    return;
  }
  // everything else (icons, fonts, JSZip): cache first, refresh in the background
  e.respondWith(caches.match(req).then(hit => {
    const net = fetch(req).then(res => { if (res && (res.ok || res.type === 'opaque')) { const copy = res.clone(); caches.open(CACHE).then(c => c.put(req, copy)); } return res; }).catch(() => hit);
    return hit || net;
  }));
});
// picture packs loaded by Background Fetch (Chrome/Android) go on while the page is closed; the files wait in the
// cache "packs" (not "carnivinion-…", so a new version keeps them) until the page imports them
async function packsDone(e, ok){
  const c = await caches.open('packs');
  for (const r of await e.registration.matchAll()) { try { const res = await r.responseReady; if (res.ok) await c.put(r.request.url, res); } catch (err) {} }
  if (ok) await e.updateUI({title: '✓ Carnivinion'});
  for (const w of await self.clients.matchAll()) w.postMessage(ok ? 'packs' : 'packsfail');
}
self.addEventListener('backgroundfetchsuccess', e => e.waitUntil(packsDone(e, true)));
self.addEventListener('backgroundfetchfail', e => e.waitUntil(packsDone(e, false)));
self.addEventListener('backgroundfetchclick', e => e.waitUntil(self.clients.openWindow('./')));
