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


  /* ---------- the ring block: one row, ring at the reading start, legend beside it ---------- */
  function paintRing() {
    var wrap = document.querySelector('.mt-ring-wrap');
    var leg = document.querySelector('.mt-legend');
    if (!wrap || !leg) return;
    var row = document.getElementById('md-ringrow');
    if (!row) {
      row = document.createElement('div');
      row.id = 'md-ringrow';
      wrap.parentNode.insertBefore(row, wrap);
      row.appendChild(wrap);
      row.appendChild(leg);
      return;
    }
    if (wrap.parentNode !== row) row.appendChild(wrap);
    if (leg.parentNode !== row) row.appendChild(leg);
  }

  /* ---------- the dock marks: the frame's six, drawn at 1.5 on a 20 box ---------- */
  var NAV = [
    '<path d="M3.2 9.6 10 4.2l6.8 5.4V16a1.4 1.4 0 0 1-1.4 1.4H4.6A1.4 1.4 0 0 1 3.2 16Z"/><path d="M8 17.4v-5.2h4v5.2"/>',
    '<path d="M3.4 6.5h13.2M3.4 10h13.2M3.4 13.5h8.4"/>',
    '<path d="M4 15.6V9.2M8 15.6V4.8M12 15.6v-4.2M16 15.6V7"/>',
    '<rect x="3.6" y="4.6" width="12.8" height="12" rx="2.4"/><path d="M3.6 8.4h12.8M7.2 12.4h3.4"/>',
    '<path d="M3.4 7.4h9.2a2.6 2.6 0 0 1 2.6 2.6v3.6a2.6 2.6 0 0 1-2.6 2.6H6a2.6 2.6 0 0 1-2.6-2.6Z"/><path d="M13.6 10.4h3M4.9 7.4V6.2A1.6 1.6 0 0 1 6.5 4.6h7"/>',
    '<rect x="2.9" y="5.4" width="14.2" height="9.4" rx="2.2"/><path d="M2.9 8.6h14.2"/>'
  ];
  function paintNav() {
    var tabs = document.querySelectorAll('.mt-tab');
    for (var i = 0; i < tabs.length && i < NAV.length; i++) {
      var svg = tabs[i].querySelector('svg');
      if (!svg || svg.getAttribute('data-mdnav') === String(i)) continue;
      svg.setAttribute('viewBox', '0 0 20 20');
      svg.setAttribute('fill', 'none');
      svg.setAttribute('stroke', 'currentColor');
      svg.setAttribute('stroke-width', '1.5');
      svg.setAttribute('stroke-linecap', 'round');
      svg.setAttribute('stroke-linejoin', 'round');
      svg.innerHTML = NAV[i];
      svg.setAttribute('data-mdnav', String(i));
    }
  }

  /* ---------- the frame's words on this screen ---------- */
  var COPY = [
    ['days left this month', 'days left this cycle'],
    ['Transfers', 'Transfer'],
    ['فلوسك راحت فين', 'راحت فين'],
    ['الحركات', 'الحركة']
  ];
  function paintCopy() {
    var hero = document.querySelector('.mlh-l');
    if (hero && hero.textContent.indexOf('في الشهر') !== -1) {
      hero.textContent = hero.textContent.split('في الشهر').join('في الفترة');
    }
    var scr = document.querySelector('.mt-root');
    if (!scr) return;
    var walker = document.createTreeWalker(scr, NodeFilter.SHOW_TEXT, null, false);
    var n;
    while ((n = walker.nextNode())) {
      var t = n.nodeValue;
      for (var i = 0; i < COPY.length; i++) {
        if (t.indexOf(COPY[i][0]) !== -1) t = t.split(COPY[i][0]).join(COPY[i][1]);
      }
      if (t !== n.nodeValue) n.nodeValue = t;
    }
  }

  /* ---------- the source line, only while pinned: the session's own read moment ---------- */
  var LOADED = new Date();
  function paintSource() {
    if (!pin) return;
    var scr = document.querySelector('.mt-screen');
    if (!scr || document.getElementById('md-src')) return;
    var ar = (pin.lang === 'ar') || (document.querySelector('.mt-root') && document.querySelector('.mt-root').getAttribute('dir') === 'rtl');
    var d = LOADED.getDate();
    var mon = LOADED.toLocaleDateString(ar ? 'ar-EG' : 'en-GB', { month: ar ? 'long' : 'short' });
    var el = document.createElement('div');
    el.id = 'md-src';
    el.textContent = ar ? ('من بياناتك، قُرئت ' + d + ' ' + mon) : ('From your data, read ' + d + ' ' + mon);
    scr.appendChild(el);
  }


  /* ---------- the scroll starts right under the header, not 40px below it ----------
     The app stamps the scroll's top padding once from the header's height at load; after the
     header got tighter that number was stale and left a hole. Re-stamp it from the live height. */
  var scObserved = null;
  function paintTop() {
    var tb = document.querySelector('.mt-topbar');
    var sc = document.querySelector('.mt-scroll');
    if (!tb || !sc) return;
    if (scObserved !== sc) {
      try { new MutationObserver(soon).observe(sc, { attributes: true, attributeFilter: ['style'] }); scObserved = sc; } catch (e) {}
    }
    var want = Math.round(tb.getBoundingClientRect().height) + 12;
    if (sc.style.getPropertyValue('padding-top') !== want + 'px') {
      sc.style.setProperty('padding-top', want + 'px', 'important');
      sc.setAttribute('data-mdpad', String(want));
    }
  }


  /* ---------- Arabic weekday labels and the month chevrons ----------
     The app prints the weekday as the first three letters of the Arabic name, which turns
     every day into a word starting with "ال" and leaves five identical labels in the strip.
     The strip is consecutive days, so one unambiguous label fixes the whole run. */
  var AR_WD = ['أحد', 'اتنين', 'تلات', 'أربع', 'خميس', 'جمعة', 'سبت']; /* 0 = Sunday */
  var AR_KEY = { 'الا': 1, 'الت': 2, 'الخ': 4, 'الج': 5, 'الس': 6 };
  function isArabic() {
    var root = document.querySelector('.mt-root');
    if (root && getComputedStyle(root).direction === 'rtl') return true;
    return document.documentElement.getAttribute('dir') === 'rtl' || /^ar/i.test(document.documentElement.lang || '');
  }
  function paintWeekdays() {
    if (!isArabic()) return;
    var strip = document.querySelector('.mt-daystrip');
    if (!strip) return;
    var cells = strip.children, n = cells.length, i, el;
    var anchor = -1, anchorDow = -1;
    for (i = 0; i < n; i++) {
      if (cells[i].getAttribute('data-mddow') !== null) continue;
      el = cells[i].querySelector('.mt-daycell-wd');
      var t = el ? (el.textContent || '').trim() : '';
      if (AR_KEY[t] !== undefined) { anchor = i; anchorDow = AR_KEY[t]; break; }
    }
    if (anchor >= 0) {
      for (i = 0; i < n; i++) {
        cells[i].setAttribute('data-mddow', String((((anchorDow + (i - anchor)) % 7) + 7) % 7));
      }
    }
    for (i = 0; i < n; i++) {
      var d = cells[i].getAttribute('data-mddow');
      if (d === null) continue;
      el = cells[i].querySelector('.mt-daycell-wd');
      if (!el) continue;
      var want = AR_WD[Number(d) % 7];
      if (el.textContent !== want) el.textContent = want;
    }
  }
  function pass() { try { paintTop(); paintQuick(); paintRing(); paintNav(); paintCopy(); paintSource(); paintWeekdays(); } catch (e) {} }
  var t = null;
  function soon() { clearTimeout(t); t = setTimeout(pass, 60); }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', soon);
  else soon();
  try {
    var mo = new MutationObserver(soon);
    mo.observe(document.body, { childList: true, subtree: true });
    var scObs = document.querySelector('.mt-scroll');
    if (scObs) mo.observe(scObs, { attributes: true, attributeFilter: ['style'] });
  } catch (e) {}
  setInterval(pass, 400);
})();
