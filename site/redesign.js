/* Moneyday redesign: the one DOM patch the stylesheet cannot do, and the preview language harness.
   Idempotent: it re-applies after every re-render and never touches stored data.
   The hero's progress fill is NOT patched here: the app already renders .mlh-bw > i with a width
   it computes from his own cycle (66.7% on day 20 of 30), so there is nothing to add. */
(function () {
  'use strict';

  /* ---------- motion runs whatever the device's reduced-motion setting says ----------
     He asked for the design's motion to play regardless. This answers the JS side; the
     stylesheet re-declares the app's own timings for the CSS side. */
  try {
    var mqOrig = window.matchMedia;
    if (mqOrig) {
      window.matchMedia = function (q) {
        var m = mqOrig.apply(window, arguments);
        try {
          if (typeof q === 'string' && q.indexOf('prefers-reduced-motion') !== -1) {
            Object.defineProperty(m, 'matches', { configurable: true, get: function () { return false; } });
          }
        } catch (e) {}
        return m;
      };
    }
  } catch (e) {}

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
    ['الحركات', 'الحركة'],
    ['صافي الكاش', 'الصافي']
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
  var topWant = null;
  function paintTop() {
    var tb = document.querySelector('.mt-topbar');
    var sc = document.querySelector('.mt-scroll');
    if (!tb || !sc) return;
    var want = Math.round(tb.getBoundingClientRect().height);
    /* The value travels in a custom property, so nothing here ever writes padding-top: the app's
       own fit() owns that inline property and compares it to what it last wrote. Two writers of
       the same inline property alternated 88 and 70 every cycle, which is the jump. One reader,
       one writer, and the rule in the stylesheet carries the value with !important. */
    if (topWant === want && sc.getAttribute('data-mdpad') === String(want) && sc.style.getPropertyValue('--md-pad') === want + 'px') return;
    sc.style.setProperty('--md-pad', want + 'px');
    sc.setAttribute('data-mdpad', String(want));
    topWant = want;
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
  /* ---------- Analysis: the frame's order ----------
     filter row, then the Expenses|Income toggle, then Spent beside Income, then Net cashflow
     full width, then the chart. The app draws Spent alone, Income and Net cashflow side by side,
     and the toggle inside the chart card. Move the nodes once; each guard makes the move a no-op
     afterwards so the 400ms pass cannot loop. */
  function paintAnalysis() {
    var root = document.querySelector('.mlan-root');
    if (!root) return;
    var chips = root.querySelector('.mlan-chips');
    var sp = root.querySelector('.mlan-sp');
    var pair = root.querySelector('.mlan-pair');
    var card = root.querySelector('.mlan-card');
    if (!chips || !sp || !pair || !card) return;
    var i, seg = null, net = null;
    for (i = 0; i < card.children.length; i++) {
      if (card.children[i].classList.contains('mt-seg')) { seg = card.children[i]; break; }
    }
    if (sp.parentElement !== pair) pair.insertBefore(sp, pair.firstChild);
    /* the summary cards, never the toggle once it lives inside the pair */
    var cards = [];
    for (i = 0; i < pair.children.length; i++) {
      if (pair.children[i].classList.contains('mt-seg')) continue;
      cards.push(pair.children[i]);
    }
    for (i = 0; i < cards.length; i++) {
      var nt = (cards[i].textContent || '').replace(/\s+/g, '');
      if (/netcashflow|الصافي|صافيالتدفق|صافىالتدفق|صافيالكاش|صافىالكاش/i.test(nt)) { net = cards[i]; break; }
    }
    if (net && net.parentElement === pair) { net.classList.add('md-ana-net'); pair.insertAdjacentElement('afterend', net); }
    /* the toggle goes back inside the card, above the two columns */
    if (seg && seg.parentElement !== pair) pair.insertBefore(seg, pair.firstChild);
    if (seg) seg.classList.add('md-ana-seg');
    pair.classList.add('md-ana-one');
  }
  /* The app re-renders its own cards on every range and tab change, and it draws them in its own
     order: Spent alone, Income and Net side by side, the toggle inside the chart card. The pass
     below re-applies the frame's order, but a pass runs up to 400ms later, so between the app's
     render and that pass the raw order is what sits in the flow: for a frame or two the screen
     shows the app's layout where the frame's layout was, which reads as a second page under it.
     Re-apply the order from a MutationObserver instead. Its callback runs as a microtask right
     after the app's render and before the browser paints, so the raw order is never painted. */
  var anaHost = null, anaMo = null;
  function anaWatch() {
    var host = document.querySelector('.mt-analysis');
    if (!host || (host === anaHost && anaMo)) return;
    if (anaMo) { anaMo.disconnect(); anaMo = null; }
    anaHost = host;
    anaMo = new MutationObserver(function () { try { paintAnalysis(); } catch (e) { } });
    anaMo.observe(host, { childList: true, subtree: true });
  }

  /* ---------- the category form's icon picker: a row on the form that opens a sheet ----------
     The app draws a grid of icon buttons inline on the form. The rule is a row that opens a
     sheet, so the row goes above the grid, the grid stays exactly where it is and only moves
     into a sheet visually, and the sheet's buttons forward their click to the app's own button.
     That keeps the value written on save identical to today's. */
  function iconPick() {
    var grid = document.querySelector('.mt-iconpick');
    if (!grid || !grid.parentNode) return;
    var host = grid.parentNode;
    var rowEl = host.querySelector('.md-icrow');
    if (grid.getAttribute('data-mdic') !== '1' || !rowEl) {
      grid.setAttribute('data-mdic', '1');
      if (!rowEl) {
        rowEl = document.createElement('button');
        rowEl.type = 'button';
        rowEl.className = 'md-icrow';
        host.insertBefore(rowEl, grid);
      }
      var label = isArabic() ? '\u0627\u0644\u0623\u064A\u0642\u0648\u0646\u0629' : 'Icon';
      rowEl.innerHTML = '<span class="md-ictile"></span><span class="md-icname">' + label +
        '</span><span class="md-icchev"><svg width="14" height="14" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M7 4l6 6-6 6"/></svg></span>';
      var sh = document.getElementById('md-icsheet');
      if (!sh) {
        sh = document.createElement('div');
        sh.id = 'md-icsheet';
        sh.className = 'md-icsheet';
        sh.innerHTML = '<div class="md-icback"></div><div class="md-icpanel"><div class="md-ich"><b>' + label +
          '</b><button type="button" class="md-icx" aria-label="Close">\u00d7</button></div><div class="md-icgrid"></div></div>';
        document.body.appendChild(sh);
      }
      rowEl.addEventListener('click', function (ev) {
        ev.preventDefault();
        var g2 = sh.querySelector('.md-icgrid');
        g2.innerHTML = '';
        var btns = grid.querySelectorAll('.mt-iconpick-btn');
        for (var i = 0; i < btns.length; i++) {
          var b = document.createElement('button');
          b.type = 'button';
          b.className = 'mt-iconpick-btn' + (btns[i].classList.contains('is-on') ? ' is-on' : '');
          b.innerHTML = btns[i].innerHTML;
          b.setAttribute('data-mdfor', String(i));
          g2.appendChild(b);
        }
        sh.classList.add('is-open');
      });
      sh.addEventListener('click', function (ev) {
        var t = ev.target.closest ? ev.target.closest('[data-mdfor]') : null;
        if (t) {
          var real = grid.querySelectorAll('.mt-iconpick-btn')[Number(t.getAttribute('data-mdfor'))];
          if (real) real.click();
          sh.classList.remove('is-open');
          return;
        }
        if (ev.target.closest('.md-icback') || ev.target.closest('.md-icx')) sh.classList.remove('is-open');
      });
    }
    var tile = rowEl.querySelector('.md-ictile');
    var onNow = grid.querySelector('.mt-iconpick-btn.is-on');
    if (tile && onNow && tile.innerHTML !== onNow.innerHTML) tile.innerHTML = onNow.innerHTML;
  }
  /* ---------- Bills: the frame draws one hero card ----------
     label, total, three facts, a hairline, then the cycle's last two weeks as a date strip, and
     "Add a bill" as a link in the section head rather than a full-width button under it.
     The app draws two stacked cards and a button. Merge the facts into the hero, build the strip
     from the cycle's own dates, and hide the second card. Runs once. */
  function billsFacts() {
    var hero = document.querySelector('.mt-hero.is-tight');
    var mbu = document.querySelector('.mbu');
    if (!hero || !mbu) return;
    var second = mbu.querySelector('.mbu-hero');
    if (!second || hero.getAttribute('data-mdbills') === '1') return;
    var ar = isArabic();
    var nf = new Intl.NumberFormat(ar ? 'ar-EG' : 'en-GB');
    var paidN = '', openN = '';
    var foot = hero.querySelector('.mt-hero-foot');
    if (foot) {
      var t = (foot.textContent || '');
      var m = t.match(/(\d+)\s*paid/i) || t.match(/([\u0660-\u0669\d]+)\s*مدفوع/);
      if (m) paidN = m[1];
      foot.style.display = 'none';
    }
    var pace = second.querySelector('.mbu-pace');
    if (pace) {
      var cells = pace.children;
      for (var i = 0; i < cells.length; i++) {
        var txt = (cells[i].textContent || '').trim();
        var num = (txt.match(/[\u0660-\u0669\d]+/) || [''])[0];
        if (/open|متبق|مفتوح/i.test(txt)) openN = num;
        else if (/paid|مدفوع/i.test(txt) && !paidN) paidN = num;
      }
    }
    /* the next bill due, from the first row in the list */
    var row = mbu.querySelector('.mbu-row');
    var nextName = '', nextDate = '';
    if (row) {
      var nameEl = row.querySelector('.mbu-t > span') || row.querySelector('.mbu-t');
      if (nameEl) nextName = (nameEl.textContent || '').trim();
      var dateEl = row.querySelector('.mbu-t2 > span');
      if (dateEl) nextDate = (dateEl.textContent || '').trim();
    }
    /* counts straight from the list, so they never depend on the wording */
    var allRows = mbu.querySelectorAll('.mbu-row');
    var paidRows = 0;
    for (var r2 = 0; r2 < allRows.length; r2++) { if (allRows[r2].querySelector('s')) paidRows++; }
    paidN = String(paidRows);
    openN = String(allRows.length - paidRows);
    var facts = document.createElement('div');
    facts.className = 'md-bfacts';
    facts.innerHTML =
      '<div class="md-bf"><b>' + (paidN ? nf.format(Number(paidN.replace(/[\u0660-\u0669]/g, function (d) { return String(d.charCodeAt(0) - 0x0660); }))) : '0') + '</b><span>' + (ar ? 'مدفوع' : 'paid') + '</span></div>' +
      '<div class="md-bf"><b>' + (openN ? nf.format(Number(openN.replace(/[\u0660-\u0669]/g, function (d) { return String(d.charCodeAt(0) - 0x0660); }))) : '0') + '</b><span>' + (ar ? 'لسه مفتوح' : 'still open') + '</span></div>' +
      '<div class="md-bf md-bf-wide"><b>' + (nextName || (ar ? 'مفيش فواتير' : 'No bills')) + '</b><span>' + (nextDate ? (ar ? 'مستحق ' + nextDate : 'next due ' + nextDate) : '') + '</span></div>';
    hero.appendChild(facts);

    /* the cycle's last two weeks, ending today */
    var strip = document.createElement('div');
    strip.className = 'md-bstrip';
    var today = new Date();
    var AR_WD2 = ['أحد', 'اتنين', 'تلات', 'أربع', 'خميس', 'جمعة', 'سبت'];
    var EN_WD = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    var dueDays = {};
    var rows = mbu.querySelectorAll('.mbu-row');
    for (var r = 0; r < rows.length; r++) {
      var rt = rows[r].textContent || '';
      var dm = rt.match(/(\d{1,2})\s+[A-Za-z\u0600-\u06FF]{3,}/);
      if (dm) dueDays[Number(dm[1])] = 1;
    }
    for (var d = 13; d >= 0; d--) {
      var dt = new Date(today.getFullYear(), today.getMonth(), today.getDate() - d);
      var cell = document.createElement('div');
      cell.className = 'md-bcell' + (d === 0 ? ' is-today' : '');
      var wd = document.createElement('i');
      wd.textContent = ar ? AR_WD2[dt.getDay()] : EN_WD[dt.getDay()];
      var num = document.createElement('b');
      num.textContent = nf.format(dt.getDate());
      cell.appendChild(wd); cell.appendChild(num);
      if (dueDays[dt.getDate()]) { var dot = document.createElement('u'); cell.appendChild(dot); }
      strip.appendChild(cell);
    }
    hero.appendChild(strip);
    second.style.display = 'none';
    hero.setAttribute('data-mdbills', '1');
  }

  /* ---------- Budgets: the frame closes the empty-state card with the standing note ---------- */
  function budgetNote() {
    var card = document.querySelector('.mbu-empty');
    if (!card || card.getAttribute('data-mdnote') === '1') return;
    var ar = isArabic();
    var p = document.createElement('p');
    p.className = 'md-bnote';
    p.textContent = ar
      ? 'ميزانية لكل تصنيف بتفضل شغالة في كل الشهور لحد ما تغيرها.'
      : 'A budget per category carries to every month until you change it.';
    card.appendChild(p);
    card.setAttribute('data-mdnote', '1');
  }

  /* ---------- Activity: the frame opens straight into the month bar ----------
     The title and subtitle live in the shared topbar, so they are hidden only while that
     tab is the active one, and the padding under the header re-stamps from the new height. */
  function activityHead() {
    var tabs = document.querySelectorAll('.mt-tab'), idx = -1, i;
    for (i = 0; i < tabs.length; i++) { if (tabs[i].classList.contains('is-on')) { idx = i; break; } }
    var tb = document.querySelector('.mt-topbar');
    if (!tb) return;
    var title = null;
    for (i = 0; i < tb.children.length; i++) {
      if (tb.children[i].classList.contains('mt-top-actions')) continue;
      if ((tb.children[i].textContent || '').trim().length) { title = tb.children[i]; break; }
    }
    if (!title) return;
    if (idx === 1) title.setAttribute('data-mdhide', '1');
    else if (title.getAttribute('data-mdhide')) title.removeAttribute('data-mdhide');
    /* the frame has no avatar or header on Activity either: the whole bar goes */
    tb.setAttribute('data-mdact', idx === 1 ? '1' : '0');
    /* Activity carries the frame's own header. The app's topbar is hidden on that screen, so the
       frame draws the title and the subtitle itself, as a clone of the app's own brand block: the
       type, the line heights, the rhythm and the RTL mirroring are then the same as Home and
       Analysis by construction rather than by copying numbers. It sits above the date bar, so the
       bar lands where it lands on Home. */
    var host = null, mbs = document.querySelectorAll('.mt-monthbar'), j;
    for (j = 0; j < mbs.length; j++) {
      if (mbs[j].getBoundingClientRect().height > 1 && shownIn(mbs[j])) { host = mbs[j].parentElement; break; }
    }
    if (!host) return;
    var hd = host.querySelector('.md-acthead');
    if (idx === 1) {
      if (!hd) {
        hd = document.createElement('div');
        hd.className = 'md-acthead';
        host.insertBefore(hd, host.firstChild);
      }
      var bn = title.querySelector('.mt-brand-name'), bs = title.querySelector('.mt-brand-sub');
      var sig = (bn ? bn.textContent : '') + '|' + (bs ? bs.textContent : '');
      if (hd.getAttribute('data-t') !== sig) {
        var cp = title.cloneNode(true);
        cp.removeAttribute('data-mdhide');
        hd.innerHTML = '';
        hd.appendChild(cp);
        hd.setAttribute('data-t', sig);
      }
    } else if (hd) {
      hd.parentNode.removeChild(hd);
    }
  }
  /* an element that is actually painted: its own box and every ancestor's visibility */
  function shownIn(n) {
    for (var e = n; e && e.nodeType === 1; e = e.parentElement) {
      var c = getComputedStyle(e);
      if (c.display === 'none' || c.visibility === 'hidden' || parseFloat(c.opacity) === 0) return false;
    }
    return true;
  }

  function markLang() {
    try {
      var root = document.querySelector('.mt-root');
      var ar = (pin && pin.lang === 'ar') || (root && getComputedStyle(root).direction === 'rtl') || /^ar/i.test(document.documentElement.lang || '') || (root && root.getAttribute('dir') === 'rtl');
      document.documentElement.classList.toggle('md-ar', !!ar);
    } catch (e) {}
  }
  /* ---------- Analysis: the frame draws the daily spend as bars, not a line ----------
     Same series the app already computes: the polyline it draws carries one point per day.
     The bars are built from those points, so nothing about the data or its maths changes;
     the line, its area and its dots are hidden and the bars take their place. */
  function dailyBars() {
    var svgs = document.querySelectorAll('.mlan-card svg'), svg = null, line = null;
    for (var k = 0; k < svgs.length; k++) {
      var pl = svgs[k].querySelector('polyline');
      if (pl) { svg = svgs[k]; line = pl; break; }
    }
    if (!svg || !line || svg.getAttribute('data-mdbars') === '1') return;
    var pts = (line.getAttribute('points') || '').trim().split(/\s+/).map(function (p) {
      var a = p.split(',');
      return [parseFloat(a[0]), parseFloat(a[1])];
    }).filter(function (p) { return isFinite(p[0]) && isFinite(p[1]); });
    if (!pts.length) return;
    var grid = svg.querySelector('line');
    var base = grid ? parseFloat(grid.getAttribute('y1')) : 188;
    var area = svg.querySelector('path');
    if (area) area.style.display = 'none';
    line.style.display = 'none';
    var dots = svg.querySelectorAll('circle');
    for (var d = 0; d < dots.length; d++) dots[d].style.display = 'none';
    /* the app shades the days that have not happened yet; the frame has no such panel */
    var rects = svg.querySelectorAll('rect');
    for (var q = 0; q < rects.length; q++) {
      var f = rects[q].getAttribute('fill') || '';
      if (f.indexOf('fut') > -1) rects[q].style.display = 'none';
    }
    var gap = pts.length > 1 ? Math.abs(pts[1][0] - pts[0][0]) : 14.6;
    var w = Math.max(3, Math.min(11.8, gap * 0.8));
    var g = document.createElementNS('http://www.w3.org/2000/svg', 'g');
    g.setAttribute('class', 'md-bars');
    for (var i = 0; i < pts.length; i++) {
      /* one slot per day, including the days with nothing spent: the frame draws a thin mark */
      var h = base - pts[i][1];
      if (!(h > 1.5)) h = 1.5;
      var r = document.createElementNS('http://www.w3.org/2000/svg', 'rect');
      r.setAttribute('x', (pts[i][0] - w / 2).toFixed(1));
      r.setAttribute('y', (base - h).toFixed(1));
      r.setAttribute('width', w.toFixed(1));
      r.setAttribute('height', h.toFixed(1));
      r.setAttribute('rx', '2.5');
      r.setAttribute('fill', 'var(--accent)');
      r.setAttribute('opacity', '.82');
      g.appendChild(r);
    }
    svg.appendChild(g);
    svg.setAttribute('data-mdbars', '1');
  }

  /* ---------- Activity filters: two dropdowns on one line ----------
     The app's own controls stay in the DOM and keep every handler: the chips and the segment
     are only hidden, and choosing a row in a menu clicks the matching original button. */
  function mdMenuClose() {
    var m = document.querySelector('.md-menu');
    if (m && m.parentNode) m.parentNode.removeChild(m);
  }
  function mdMenuOpen(anchor, nodes) {
    mdMenuClose();
    var r = anchor.getBoundingClientRect();
    var m = document.createElement('div');
    m.className = 'md-menu';
    m.style.top = Math.round(r.bottom + 6) + 'px';
    m.style.left = Math.round(r.left) + 'px';
    m.style.width = Math.round(r.width) + 'px';
    for (var i = 0; i < nodes.length; i++) {
      var b = document.createElement('button');
      b.type = 'button';
      b.textContent = nodes[i].textContent.trim();
      if (nodes[i].classList.contains('is-on') || nodes[i].getAttribute('aria-pressed') === 'true') b.className = 'is-on';
      b.setAttribute('data-md-i', String(i));
      m.appendChild(b);
    }
    m.addEventListener('click', function (ev) {
      var t = ev.target;
      while (t && t !== m && t.tagName !== 'BUTTON') t = t.parentNode;
      if (!t || t === m) return;
      var idx = parseInt(t.getAttribute('data-md-i'), 10);
      mdMenuClose();
      if (nodes[idx] && nodes[idx].click) nodes[idx].click();
      setTimeout(filterDropdowns, 60);
    });
    (document.querySelector('.mt-root') || document.body).appendChild(m);
  }
  function filterDropdowns() {
    var seg = null, i;
    var segs = document.querySelectorAll('.mt-seg');
    for (i = 0; i < segs.length; i++) {
      if (segs[i].querySelectorAll('.mt-seg-btn').length >= 3 && segs[i].parentElement && segs[i].parentElement.classList.contains('mt-screen')) { seg = segs[i]; break; }
    }
    if (!seg) return;
    var host = seg.parentElement, row = null;
    for (i = 0; i < host.children.length; i++) {
      if (host.children[i].classList.contains('mt-scrollrow')) { row = host.children[i]; break; }
    }
    if (!row) return;
    seg.style.display = 'none';
    row.style.display = 'none';
    var bar = host.querySelector('.md-filters');
    if (!bar) {
      bar = document.createElement('div');
      bar.className = 'md-filters';
      var mk = function (k) {
        var b = document.createElement('button');
        b.type = 'button'; b.className = 'md-dd'; b.setAttribute('data-k', k);
        var v = document.createElement('span'); v.className = 'md-dd-v';
        b.appendChild(v);
        var svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
        svg.setAttribute('class', 'md-dd-c'); svg.setAttribute('width', '12'); svg.setAttribute('height', '12');
        svg.setAttribute('viewBox', '0 0 20 20'); svg.setAttribute('fill', 'none');
        svg.setAttribute('stroke', 'currentColor'); svg.setAttribute('stroke-width', '2');
        svg.setAttribute('stroke-linecap', 'round'); svg.setAttribute('stroke-linejoin', 'round');
        var pa = document.createElementNS('http://www.w3.org/2000/svg', 'path');
        pa.setAttribute('d', 'M5 8l5 5 5-5');
        svg.appendChild(pa); b.appendChild(svg);
        return b;
      };
      bar.appendChild(mk('type'));
      bar.appendChild(mk('acct'));
      host.insertBefore(bar, seg);
    }
    var tNodes = seg.querySelectorAll('.mt-seg-btn'), aNodes = row.querySelectorAll('.mt-chip');
    var pick = function (nodes) {
      for (var k = 0; k < nodes.length; k++) { if (nodes[k].classList.contains('is-on') || nodes[k].getAttribute('aria-pressed') === 'true') return nodes[k]; }
      return nodes[0];
    };
    var tSel = pick(tNodes), aSel = pick(aNodes);
    var tBtn = bar.querySelector('[data-k="type"]'), aBtn = bar.querySelector('[data-k="acct"]');
    var tVal = tSel ? tSel.textContent.trim() : '', aVal = aSel ? aSel.textContent.trim() : '';
    var tv = tBtn.querySelector('.md-dd-v'), av = aBtn.querySelector('.md-dd-v');
    if (tv.textContent !== tVal) tv.textContent = tVal;
    if (av.textContent !== aVal) av.textContent = aVal;
    tBtn.onclick = function (ev) { ev.preventDefault(); ev.stopPropagation(); mdMenuOpen(tBtn, tNodes); };
    aBtn.onclick = function (ev) { ev.preventDefault(); ev.stopPropagation(); mdMenuOpen(aBtn, aNodes); };
  }

  function pass() { try { markLang(); paintTop(); activityHead(); paintQuick(); paintRing(); paintNav(); paintCopy(); paintSource(); paintWeekdays(); paintAnalysis(); filterDropdowns(); billsFacts(); budgetNote(); iconPick(); dailyBars(); anaWatch(); } catch (e) {} }
  /* The app re-renders the whole screen on a route change, on a sheet, and on most taps, and the
     frame is applied by pass(). That ran from a 60ms timer, so the app's own chrome was painted
     for the first frame or two of a screen before the frame's arrived: on Activity that is the
     legacy chip rows and the Automation card showing under the search field before the frame's
     header landed. Apply the pass in the next animation frame instead. rAF callbacks run before
     the browser paints, so the frame is in place for the first paint of every screen. The 60ms
     timer stays as a backstop for when no frame runs (background tab). */
  var t = null, raf = 0;
  function soon() {
    clearTimeout(t); t = setTimeout(pass, 60);
    if (raf) return;
    raf = requestAnimationFrame(function () { raf = 0; clearTimeout(t); try { pass(); } catch (e) { } });
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', soon);
  else soon();
  try {
    var mo = new MutationObserver(soon);
    mo.observe(document.body, { childList: true, subtree: true });
  } catch (e) {}
  setInterval(pass, 400);
})();
