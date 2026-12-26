// Repasa · recibe los recordatorios de estudio aunque la app esté cerrada.
// Solo atiende notificaciones: no guarda en caché ni intercepta la app.
'use strict';

const APP = new URL('./', self.location.href).href;

self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('push', (event) => {
  let a = {};
  try { a = event.data.json(); } catch (_) { /* aviso sin texto */ }
  event.waitUntil(self.registration.showNotification(a.titulo || 'Repasa', {
    body: a.cuerpo || 'La Academia te espera.',
    icon: APP + 'icons/Icon-192.png',
    badge: APP + 'icons/Icon-192.png',
    lang: 'es',
    // El aviso nuevo reemplaza al anterior: nunca se acumulan.
    tag: 'repasa-recordatorio',
    renotify: true,
  }));
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil((async () => {
    const abiertas = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    const app = abiertas.find((c) => c.url.startsWith(APP));
    return app ? app.focus() : self.clients.openWindow(APP);
  })());
});
