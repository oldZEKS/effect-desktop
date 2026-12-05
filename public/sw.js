/* Self-destructing service worker.
   Earlier desktop builds cached a full site snapshot; this build is served
   from disk by the local server, so the cache is cleared and the worker
   unregisters itself on activation. */
self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const keys = await caches.keys();
      await Promise.all(keys.map((k) => caches.delete(k)));
      await self.registration.unregister();
      const clients = await self.clients.matchAll({ type: 'window' });
      clients.forEach((c) => c.navigate(c.url).catch(() => {}));
    })()
  );
});
