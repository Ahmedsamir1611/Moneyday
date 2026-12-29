/* Moneyday's own count of a page load.
 *
 * One row per load, in the owner's own database: which host, which route, and a
 * random id this browser keeps for itself. No cookie, no fingerprint, no third
 * party, no personal data. It runs after the page has painted, and anything
 * that fails here is silent: the app never waits for it, and the ledger is
 * never touched.
 *
 * The trial is counted too, without the app being rebuilt: the app records its
 * own mode in this browser's storage ('guest' when someone is trying it), and
 * the first time this browser shows that, one row says a trial started. A
 * browser that was already in trial before this script existed is not counted,
 * and the row says so by being absent rather than by guessing.
 */
(function () {
  'use strict';
  try {
    var SB = 'https://kgzwyfjllqduttngwheh.supabase.co/rest/v1/web_hits';
    var KEY = 'sb_publishable_CNYNgvKBWVD7KD1OBhY4Ug_f56l9tdm';
    var VID = 'md.visitor';
    var COUNTED = 'md.trial.counted';
    var SESSION = 'flutter.money-tracker.session.v1';
    var store = {
      get: function (k) { try { return window.localStorage.getItem(k) || ''; } catch (e) { return ''; } },
      set: function (k, v) { try { window.localStorage.setItem(k, v); } catch (e) {} }
    };
    var v = store.get(VID);
    if (!v) {
      var abc = 'abcdef0123456789';
      v = '';
      for (var i = 0; i < 16; i++) v += abc.charAt(Math.floor(Math.random() * 16));
      store.set(VID, v);
    }
    var route = location.pathname.replace(/\/+$/, '') || '/';
    var ref = '';
    try { if (document.referrer) ref = new URL(document.referrer).host; } catch (e) {}

    function send(kind) {
      try {
        var body = JSON.stringify({
          host: location.host, route: route, kind: kind, visitor: v, referrer: ref
        });
        fetch(SB, {
          method: 'POST', mode: 'cors', keepalive: true,
          headers: {
            'content-type': 'application/json',
            apikey: KEY, authorization: 'Bearer ' + KEY, prefer: 'return=minimal'
          },
          body: body
        }).catch(function () {});
      } catch (e) {}
    }

    function trial() {
      if (store.get(COUNTED)) return;
      var mode = store.get(SESSION).replace(/^"|"$/g, '');
      if (mode === 'guest') {
        store.set(COUNTED, '1');
        send('trial');
      }
    }

    function start() {
      var go = function () { send('load'); };
      if (window.requestIdleCallback) window.requestIdleCallback(go, { timeout: 3000 });
      else window.setTimeout(go, 1200);

      // The download link carries the visitor id, so a fetch of the APK is
      // counted once, on the host, without a cookie on the storage host.
      try {
        var links = document.querySelectorAll('a[href="/api/apk"], a[href^="/api/apk?"]');
        for (var i = 0; i < links.length; i++) links[i].setAttribute('href', '/api/apk?v=' + v);
      } catch (e) {}

      // The app writes its own mode a moment after the first frame; watch for
      // it for three minutes, then stop. Reading a storage key is not a cost.
      var tries = 0;
      var watch = window.setInterval(function () {
        tries++;
        trial();
        if (tries > 120) window.clearInterval(watch);
      }, 1500);
      window.setTimeout(trial, 2000);
    }

    if (document.readyState === 'complete') start();
    else window.addEventListener('load', start, { once: true });
  } catch (e) {}
})();
