/* Moneyday redesign: the one DOM patch the stylesheet cannot do, and the preview language harness.
   Idempotent: it re-applies after every re-render and never touches stored data.
   The hero's progress fill is NOT patched here: the app already renders .mlh-bw > i with a width
   it computes from his own cycle (66.7% on day 20 of 30), so there is nothing to add. */
(function () {
  'use strict';

  /* ---------- preview harness: pin the language from ?lang=, and go read-only ---------- */
  var P = new URLSearchParams(location.search);
  var pinLang = P.get('lang');
  var pinTheme = P.get('theme');
  var pin = null;
  if (pinLang === 'ar' || pinLang === 'en') pin = { lang: pinLang };
  if (pinTheme === 'light' || pinTheme === 'dark') { pin = pin || {}; pin.theme = pinTheme; }
  if (pin) {
    var SK = 'money-tracker.settings.v1';
    var origGet = Storage.prototype.getItem;
    var origSet = Storage.prototype.setItem;
    Storage.prototype.getItem = function (k) {
      var v = origGet.call(this, k);
      if (k === SK && v) {
        try {
          var o = JSON.parse(v);
          if (pin.lang) o.lang = pin.lang;
          if (pin.theme) o.theme = pin.theme;
          return JSON.stringify(o);
        } catch (e) {}
      }
      return v;
    };
    // a pinned preview never persists his settings back to the browser
    Storage.prototype.setItem = function (k, v) {
      if (k === SK) return;
      return origSet.call(this, k, v);
    };
    // a pinned preview is read-only: nothing may write to the account. The app's sync call is
    // answered with the revision it already holds so the preview does not sit on a sync error;
    // nothing is sent anywhere and nothing is stored.
    var origFetch = window.fetch;
    window.fetch = function (input, init) {
      var url = typeof input === 'string' ? input : (input && input.url) || '';
      var method = (init && init.method) || (input && input.method) || 'GET';
      if (url.indexOf('/api/') !== -1 && String(method).toUpperCase() !== 'GET') {
        var rev = 0;
        try { rev = Number(origGet.call(window.localStorage, 'ml:rev') || 0) || 0; } catch (e) {}
        return Promise.resolve(new Response(JSON.stringify({ rev: rev, ok: true }),
          { status: 200, headers: { 'content-type': 'application/json' } }));
      }
      return origFetch.apply(this, arguments);
    };
  }

  /* ---------- the four quick actions: the frame's glyphs ---------- */
  var GLYPH = {
    out: 'M12 5v14M5 12h14',
    in: 'M12 5v14M5 12h14',
    xfer: 'M4 8h13l-3-3M20 16H7l3 3',
    bud: 'M4 7h16M4 12h16M4 17h10'
  };
  function glyphKey(btn) {
    if (btn.classList.contains('is-in')) return 'in';
    if (btn.classList.contains('is-xfer')) return 'xfer';
    if (btn.classList.contains('is-bud')) return 'bud';
    return 'out';
  }
  function paintQuick() {
    var btns = document.querySelectorAll('.mt-quick-btn');
    for (var i = 0; i < btns.length; i++) {
      var btn = btns[i], box = btn.querySelector('.mt-quick-ic');
      if (!box) continue;
      var k = glyphKey(btn);
      var svg = box.querySelector('svg');
      if (svg && svg.getAttribute('data-md') === k) continue;
      if (!svg) { svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg'); box.appendChild(svg); }
      svg.setAttribute('viewBox', '0 0 24 24');
      svg.setAttribute('width', '19'); svg.setAttribute('height', '19');
      svg.setAttribute('fill', 'none');
      svg.setAttribute('stroke', 'currentColor');
      svg.setAttribute('stroke-width', '1.9');
      svg.setAttribute('stroke-linecap', 'round');
      svg.setAttribute('stroke-linejoin', 'round');
      svg.innerHTML = '<path d="' + GLYPH[k] + '"/>';
      svg.setAttribute('data-md', k);
    }
  }

  function pass() { try { paintQuick(); } catch (e) {} }
  var t = null;
  function soon() { clearTimeout(t); t = setTimeout(pass, 60); }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', soon);
  else soon();
  try {
    new MutationObserver(soon).observe(document.body, { childList: true, subtree: true });
  } catch (e) {}
  setInterval(pass, 1200);
})();
