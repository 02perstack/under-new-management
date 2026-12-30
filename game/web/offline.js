// Lets the page, the phone lesson and the game open again without a connection (#1685, #1689). The page registers this service
// worker; browsers allow one on https and on this computer only. It keeps a copy of what the page
// fetches and downloads nothing but the lesson by itself.
var STORE = 'unm-offline-1';
var KEPT = /\/(index\.[\w.]+|lesson\.html)?$/; // the realistic pictures are kept by the game itself

self.addEventListener('install', function (event) {
  event.waitUntil(caches.open(STORE).then(function (store) { return store.add('lesson.html'); })
    .then(function () { return self.skipWaiting(); }));
});
// The page that registered it has not downloaded the game yet, so this download is kept too.
self.addEventListener('activate', function (event) { event.waitUntil(self.clients.claim()); });

self.addEventListener('fetch', function (event) {
  var address = new URL(event.request.url);
  if (event.request.method !== 'GET' || address.origin !== self.location.origin || !KEPT.test(address.pathname)
    || address.pathname.indexOf(new URL('./', self.location).pathname) !== 0) return;
  var key = address.origin + address.pathname;
  function kept() { return caches.open(STORE).then(function (store) { return store.match(key); }); }
  var fresh = fetch(event.request).then(function (answer) {
    if (answer.status !== 200) return answer;
    var copy = answer.clone();
    // A copy that breaks off or finds no room is not stored; the one before it stays.
    event.waitUntil(caches.open(STORE).then(function (store) { return store.put(key, copy); }).catch(function () {}));
    return answer;
  });
  if (/lesson\.html$/.test(address.pathname)) { // at once, however slow the line; the new copy is for the next time
    event.waitUntil(fresh.catch(function () {}));
    event.respondWith(kept().then(function (copy) { return copy || fresh; }));
  } else event.respondWith(fresh.catch(function (error) { return kept().then(function (copy) { if (copy) return copy; throw error; }); }));
});
