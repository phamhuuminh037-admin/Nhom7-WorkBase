'use strict';

self.addEventListener('install', event => {
  self.skipWaiting();
});

self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    const registrations = await self.clients.matchAll({ type: 'window' });
    const cacheNames = await caches.keys();
    await Promise.all(cacheNames.map(name => caches.delete(name)));
    await self.registration.unregister();
    for (const client of registrations) {
      client.navigate(client.url);
    }
  })());
});
