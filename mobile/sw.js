// Dozzle Watch service worker: lets the app open and work with no internet.
// It only saves the app's own files on this phone. It never sends anything anywhere.
var CACHE = 'dozzle-watch-v5';
var OCR = 'dozzle-watch-ocr';   // picture-reading files (big), kept between app updates
var FILES = ['./', './index.html', './scam-sniffer.html', './manifest.webmanifest', './icon.svg', './icon-192.png', './icon-512.png', './vendor/tesseract.min.js', './vendor/worker.min.js'];
// Nice to have offline, but the app still works if one is missing.
var EXTRA = ['./red-flags-en.html', './red-flags-es.html', './easy-cards-en.html', './easy-cards-es.html'];

self.addEventListener('install', function (e) {
  e.waitUntil(caches.open(CACHE).then(function (c) {
    return c.addAll(FILES).then(function () {
      return Promise.all(EXTRA.map(function (f) { return c.add(f).catch(function () {}); }));
    });
  }));
  self.skipWaiting();
});

self.addEventListener('activate', function (e) {
  e.waitUntil(caches.keys().then(function (keys) {
    return Promise.all(keys.filter(function (k) { return k !== CACHE && k !== OCR; }).map(function (k) { return caches.delete(k); }));
  }));
  self.clients.claim();
});

self.addEventListener('fetch', function (e) {
  var req = e.request;
  if (req.method !== 'GET') return;
  var url = new URL(req.url);
  if (url.origin !== location.origin) return;

  // Picture-reading files are big and never change: use the saved copy first.
  if (url.pathname.indexOf('/vendor/') >= 0) {
    e.respondWith(caches.match(req, { ignoreSearch: true }).then(function (hit) {
      return hit || fetch(req).then(function (res) {
        if (res.ok) { var copy = res.clone(); caches.open(OCR).then(function (c) { c.put(req, copy); }); }
        return res;
      });
    }));
    return;
  }

  // Everything else: try the internet for the newest version, but don't wait long.
  function saved() {
    return caches.match(req, { ignoreSearch: true }).then(function (r) {
      if (r) return r;
      if (req.mode === 'navigate') return caches.match('./index.html');
      return null;
    });
  }
  e.respondWith(new Promise(function (resolve) {
    var done = false;
    function finish(r) { if (!done && r) { done = true; resolve(r); } }
    var timer = setTimeout(function () { saved().then(finish); }, 4000);
    fetch(req).then(function (res) {
      clearTimeout(timer);
      if (res.ok && !url.search) { var copy = res.clone(); caches.open(CACHE).then(function (c) { c.put(req, copy); }); }
      if (!done) { done = true; resolve(res); }
    }).catch(function () {
      clearTimeout(timer);
      saved().then(function (r) { if (!done) { done = true; resolve(r || Response.error()); } });
    });
  }));
});
