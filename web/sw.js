// Deja la app guardada en el equipo para que abra sin internet (iPhone, iPad y navegador).
// herramientas/preparar_web.py llena VERSION y ARCHIVOS después de "flutter build web".
const VERSION = '__VERSION__';
const ARCHIVOS = [/*__ARCHIVOS__*/];
const CACHE = 'precotizador-' + VERSION;

self.addEventListener('install', (e) => {
  e.waitUntil(
    caches.open(CACHE)
      .then((c) => c.addAll(ARCHIVOS.map((u) => new Request(u, { cache: 'reload' }))))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (e) => {
  e.waitUntil(
    caches.keys()
      .then((ks) => Promise.all(ks.filter((k) => k.startsWith('precotizador-') && k !== CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (e) => {
  const url = new URL(e.request.url);
  if (e.request.method !== 'GET' || url.origin !== location.origin) return;
  if (e.request.mode === 'navigate') {
    // La página siempre se pide primero a internet: así el sitio puede volver a pedir
    // el acceso cuando vence, y una versión nueva se nota de inmediato.
    e.respondWith(fetch(e.request).catch(() => caches.match('index.html', { cacheName: CACHE })));
    return;
  }
  e.respondWith(
    caches.match(e.request, { cacheName: CACHE, ignoreSearch: true }).then((r) => r || fetch(e.request))
  );
});
