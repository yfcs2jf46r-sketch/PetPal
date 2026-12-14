// PetPal Offline-First Service Worker (iPhone iOS & Android Standalone App)
const CACHE_NAME = "petpal-mobile-v0.2.1";
const ASSETS = [
  "./",
  "./index.html",
  "./app.html",
  "./website.css",
  "./website.js",
  "./manifest.webmanifest",
  "./mobile.css",
  "./mobile-bridge.js",
  "./i18n.js",
  "./store.js",
  "./cutout-studio.js",
  "./vfx-engine.js",
  "./mobile-app.js",
  "./mobile-extra.js",
  "./icons/apple-touch-icon.png",
  "./icons/icon-192.png",
  "./icons/icon-512.png",
  "./icons/icon-maskable-512.png"
];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(ASSETS)).then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k)))
    ).then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", (event) => {
  const req = event.request;
  if (req.method !== "GET" || !req.url.startsWith(self.location.origin)) return;
  event.respondWith(
    caches.match(req).then((cached) => {
      const fetchPromise = fetch(req)
        .then((networkRes) => {
          if (networkRes && networkRes.status === 200) {
            const copy = networkRes.clone();
            caches.open(CACHE_NAME).then((c) => c.put(req, copy));
          }
          return networkRes;
        })
        .catch(() => cached);
      return cached || fetchPromise;
    })
  );
});
