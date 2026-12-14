/* Money tracker service worker: network first for the page, cache as the offline copy. */
const CACHE = 'money-tracker-v233';
const ASSETS = ['./', './index.html', './automation.js', './chat.js', './manifest.json', './icons/icon-192.png', './icons/icon-512.png', './icons/maskable-512.png', './icons/apple-touch-icon.png', './icons/favicon-32.png', './icons/icon-tile-512.png', './icons/m-white-512.png', './icons/m-outline-512.png'];

self.addEventListener('install', (event) => {
    event.waitUntil(caches.open(CACHE).then((cache) => cache.addAll(ASSETS)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (event) => {
    event.waitUntil(
        caches.keys()
            .then((keys) => Promise.all(keys.filter((key) => key !== CACHE).map((key) => caches.delete(key))))
            .then(() => self.clients.claim())
    );
});

self.addEventListener('fetch', (event) => {
    const request = event.request;
    if (request.method !== 'GET') return;
    const url = new URL(request.url);
    if (url.origin !== self.location.origin) return;
    if (url.pathname.startsWith('/api/') || url.pathname.startsWith('/admin')) return;
    // The page and the code it loads are fetched fresh when online, so a deploy is never pinned by an old
    // copy. Matching is exact: an old entry.js?v= is a different entry and can never answer for a new one.
    const fresh = request.mode === 'navigate' || /\.(js|mjs|css|json|webmanifest)$/.test(url.pathname);
    if (fresh) {
        event.respondWith(
            fetch(request).then((response) => {
                const copy = response.clone();
                caches.open(CACHE).then((cache) => cache.put(request, copy)).catch(() => {});
                return response;
            }).catch(() => caches.match(request)
                .then((hit) => hit || caches.match('./index.html'))
                .then((hit) => hit || caches.match('./')))
        );
        return;
    }
    event.respondWith(
        caches.match(request).then((hit) => {
            if (hit) return hit;
            return fetch(request).then((response) => {
                const copy = response.clone();
                caches.open(CACHE).then((cache) => cache.put(request, copy)).catch(() => {});
                return response;
            });
        })
    );
});

self.addEventListener('push', (event) => {
    let d = {};
    try { d = event.data ? event.data.json() : {}; } catch (e) { d = {}; }
    const title = d.title || 'Moneyday';
    event.waitUntil(self.registration.showNotification(title, {
        body: d.body || '',
        tag: d.tag || 'moneyday',
        icon: '/icons/icon-192.png',
        badge: '/icons/favicon-32.png',
        dir: 'auto',
        renotify: true,
        data: { url: d.url || '/' }
    }));
});

self.addEventListener('notificationclick', (event) => {
    event.notification.close();
    const url = (event.notification.data && event.notification.data.url) || '/';
    event.waitUntil(self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((list) => {
        for (const c of list) { if ('focus' in c) return c.focus(); }
        return self.clients.openWindow(url);
    }));
});
