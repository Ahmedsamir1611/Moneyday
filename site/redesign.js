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


  /* ---------- the New entry page: one row per choice ----------
     The app draws the category and the account as chip rows inside the form, and the frame had
     only skinned them. The frame's entry page gives each one a single row that opens a sheet, so
     the form reads as a list of choices. The app's chips stay exactly where they are and only
     stop being painted; the sheet's buttons forward their click to the app's own chip, so the
     value written on save is the same one it writes today. */
  function mdListSheet(id, title) {
    var sh = document.getElementById(id);
    if (!sh) {
      sh = document.createElement('div');
      sh.id = id;
      sh.className = 'md-icsheet md-listsheet';
      sh.innerHTML = '<div class="md-icback"></div><div class="md-icpanel"><div class="md-ich"><b></b>' +
        '<button type="button" class="md-icx" aria-label="Close">\u00d7</button></div><div class="md-listbody"></div></div>';
      document.body.appendChild(sh);
    }
    sh.querySelector('.md-ich b').textContent = title;
    return sh;
  }
  /* his accounts carry a bank or wallet logo in the frame; the tile shows it when there is one */
  function logoFor(name) {
    var n = String(name || '').trim();
    if (!n) return '';
    var map = { 'HSBC': 'hsbc', 'Telda': 'telda', 'Vodafone Cash': 'vodafone', 'QNB': 'qnb', 'NBE': 'nbe',
      'CIB': 'cib', 'Banque Misr': 'banquemisr', 'Alex Bank': 'alexbank', 'ADCB': 'adcb', 'Al Baraka': 'albaraka',
      'Aman': 'aman', 'Attijari': 'attijari', 'BDC': 'bdc', 'Blom': 'blom', 'Contact': 'contact' };
    if (map[n]) return '/logos/' + map[n] + '.webp';
    var slug = n.toLowerCase().replace(/[^a-z]/g, '');
    return slug ? '/logos/' + slug + '.webp' : '';
  }
  var MD_TICK = '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 10.5l4 4 8-8"/></svg>';
  function openList(field, id, title, chipSel, rowEl) {
    var sh = mdListSheet(id, title), bodyEl = sh.querySelector('.md-listbody');
    bodyEl.innerHTML = '';
    var chips = [].slice.call(field.querySelectorAll(chipSel + ' button'));
    chips.forEach(function (c, i) {
      var b = document.createElement('button');
      b.type = 'button';
      var on = c.classList.contains('is-on');
      b.className = 'md-lrow' + (on ? ' is-on' : '');
      b.setAttribute('data-i', String(i));
      var name = (c.textContent || '').trim();
      var tile;
      if (id === 'md-accsheet') {
        var lg = logoFor(name), mono = (name.slice(0, 1).toUpperCase() || '?');
        /* a name with no logo file still gets its letter: the image sits on top of the monogram
           and takes itself out when it fails, so a missing webp never paints a broken box */
        tile = '<span class="md-erow-tile' + (lg ? ' logo' : '') + '"><span class="md-lrow-m">' + mono + '</span>' +
          (lg ? '<img src="' + lg + '" alt="" onerror="this.parentNode.classList.remove(\'logo\');this.remove()">' : '') +
          '</span>';
      } else {
        var gl = c.querySelector('.mt-catchip-icon');
        tile = '<span class="md-erow-tile">' + (gl ? gl.innerHTML : '') + '</span>';
      }
      b.innerHTML = tile + '<span class="md-lrow-n"></span><span class="md-lrow-k">' + MD_TICK + '</span>';
      b.querySelector('.md-lrow-n').textContent = name;
      bodyEl.appendChild(b);
    });
    sh.classList.add('is-open');
    var sel = bodyEl.querySelector('.md-lrow.is-on');
    if (sel && sel.scrollIntoView) { try { sel.scrollIntoView({ block: 'center' }); } catch (e) { } }
  }
  function entryPick(field, id, title, chipSel) {
    if (!field) return;
    var holder = field.querySelector(chipSel);
    if (!holder) return;
    var rowEl = field.querySelector('.md-erow');
    if (!rowEl) {
      rowEl = document.createElement('button');
      rowEl.type = 'button';
      rowEl.className = 'md-erow';
      rowEl.innerHTML = '<span class="md-erow-main"><span class="md-erow-n"></span><span class="md-erow-m"></span></span>' +
        '<span class="md-erow-c"><svg width="14" height="14" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M7 4l6 6-6 6"/></svg></span>';
      var lab = field.querySelector('.mt-field-label');
      if (lab && lab.nextSibling) field.insertBefore(rowEl, lab.nextSibling); else field.appendChild(rowEl);
      rowEl.addEventListener('click', function (ev) {
        ev.preventDefault(); ev.stopPropagation();
        openList(field, id, title, chipSel, rowEl);
      });
    }
    holder.style.display = 'none';
    var chips = [].slice.call(holder.querySelectorAll('button'));
    var on = null;
    for (var i = 0; i < chips.length; i++) if (chips[i].classList.contains('is-on')) { on = chips[i]; break; }
    if (!on && chips.length) on = chips[0];
    var name = on ? (on.textContent || '').trim() : '';
    var tile = rowEl.querySelector('.md-erow-tile');
    var glyph = on ? on.querySelector('.mt-catchip-icon') : null;
    if (id === 'md-accsheet') {
      var lg = logoFor(name);
      if (!tile) { tile = document.createElement('span'); tile.className = 'md-erow-tile logo'; rowEl.insertBefore(tile, rowEl.firstChild); }
      if (lg) {
        var mono0 = name.slice(0, 1).toUpperCase() || '?';
        if (tile.getAttribute('data-l') !== lg) {
          tile.className = 'md-erow-tile logo';
          tile.innerHTML = '<img src="' + lg + '" alt="" onerror="this.parentNode.className=\'md-erow-tile\';this.parentNode.textContent=\'' + mono0 + '\'">';
          tile.setAttribute('data-l', lg);
        }
      } else if (tile.getAttribute('data-l') !== 'x') {
        tile.textContent = name.slice(0, 1).toUpperCase(); tile.setAttribute('data-l', 'x');
      }
      var n0 = rowEl.querySelector('.md-erow-n'), m0 = rowEl.querySelector('.md-erow-m');
      if (n0 && name && n0.textContent !== name) n0.textContent = name;
      if (m0 && m0.textContent !== title) m0.textContent = title;
      return;
    }
    if (glyph) {
      if (!tile) { tile = document.createElement('span'); tile.className = 'md-erow-tile'; rowEl.insertBefore(tile, rowEl.firstChild); }
      var gi = glyph.innerHTML;
      if (tile.getAttribute('data-g') !== gi) { tile.innerHTML = gi; tile.setAttribute('data-g', gi); }
    } else if (tile) { tile.parentNode.removeChild(tile); }
    var n = rowEl.querySelector('.md-erow-n'), m = rowEl.querySelector('.md-erow-m');
    if (n && name && n.textContent !== name) n.textContent = name;
    if (m && m.textContent !== title) m.textContent = title;
  }
  /* what he already did with a merchant, from his own entries: the category he uses most for it */
  function catHistory() {
    var out = {};
    try {
      var raw = localStorage.getItem('money-tracker.entries.v1');
      if (!raw) return out;
      var arr = JSON.parse(raw);
      if (!arr || !arr.length) return out;
      var names = catNames();
      var tally = {};
      for (var i = 0; i < arr.length; i++) {
        var e = arr[i] || {}, m = '', c = '';
        if (Object.prototype.toString.call(e) === '[object Array]') {
          var cid = String(e[4] == null ? '' : e[4]);
          c = mdCatLabel(cid) || names[cid] || '';
          m = String(e[8] == null ? '' : e[8]);
        }
        else { m = String(e.merchant || ''); c = String(e.cat || e.category || ''); }
        m = m.trim().toLowerCase(); c = c.trim();
        if (!m || !c) continue;
        var k = m + '|' + c.toLowerCase();
        tally[k] = (tally[k] || 0) + 1;
      }
      var best = {};
      for (var k2 in tally) {
        var p2 = k2.split('|');
        if (!best[p2[0]] || tally[k2] > best[p2[0]][1]) best[p2[0]] = [p2[1], tally[k2]];
      }
      for (var k3 in best) out[k3] = best[k3][0];
    } catch (err) { }
    return out;
  }
  /* the app's own merchant keywords, one alias string per category, taken from the bundle:
     every built-in category carries the words its shops are written with, in both languages.
     That table is the merchant-to-category mapping the app already has; typing a merchant
     reads it, so the suggestion does not depend on his history being filed. */
  var MD_CAT_AL = [["groceries","\\u0633\\u0648\\u0628\\u0631 \\u0645\\u0627\\u0631\\u0643\\u062A \\u0633\\u0648\\u0642 \\u062E\\u0636\\u0627\\u0631 \\u0641\\u0627\\u0643\\u0647\\u0629 \\u0628\\u0642\\u0627\\u0644\\u0629 grocery supermarket market"],["restaurants","\\u0645\\u0637\\u0639\\u0645 \\u0627\\u0643\\u0644 \\u0628\\u0631\\u0647 restaurant eating out"],["coffee","\\u0643\\u0627\\u0641\\u064A\\u0647 \\u0642\\u0647\\u0648\\u0629 \\u0643\\u0627\\u0641\\u064A\\u0647\\u0627\\u062A cafe"],["delivery","\\u062A\\u0648\\u0635\\u064A\\u0644 \\u0627\\u0648\\u0631\\u062F\\u0631 \\u062F\\u0644\\u064A\\u0641\\u0631\\u064A delivery takeaway"],["bakery","\\u0639\\u064A\\u0634 \\u0641\\u0631\\u0646 \\u0641\\u0637\\u064A\\u0631 \\u062E\\u0628\\u0632 bakery bread"],["butcher","\\u0644\\u062D\\u0645\\u0629 \\u0641\\u0631\\u0627\\u062E \\u062C\\u0632\\u0627\\u0631 \\u0633\\u0645\\u0643 butcher meat chicken"],["produce","\\u062E\\u0636\\u0627\\u0631 \\u0641\\u0627\\u0643\\u0647\\u0629 \\u0633\\u0648\\u0642 fruit veg vegetables"],["snacks","\\u0633\\u0646\\u0627\\u0643\\u0633 \\u0634\\u064A\\u0628\\u0633\\u064A \\u062D\\u0644\\u0648\\u064A\\u0627\\u062A \\u062D\\u0644\\u0648\\u0627\\u0646\\u064A snacks sweets"],["rent","\\u0627\\u064A\\u062C\\u0627\\u0631 \\u0634\\u0642\\u0629 \\u0633\\u0643\\u0646 rent"],["electricity","\\u0643\\u0647\\u0631\\u0628\\u0627 \\u0646\\u0648\\u0631 \\u0641\\u0627\\u062A\\u0648\\u0631\\u0629 \\u0643\\u0647\\u0631\\u0628\\u0627\\u0621 electricity"],["water","\\u0645\\u064A\\u0627\\u0647 \\u0645\\u064A\\u0629 \\u0641\\u0627\\u062A\\u0648\\u0631\\u0629 \\u0645\\u064A\\u0627\\u0647 water"],["gas","\\u063A\\u0627\\u0632 \\u0627\\u0646\\u0628\\u0648\\u0628\\u0629 \\u0628\\u0648\\u062A\\u0627\\u062C\\u0627\\u0632 gas"],["internet","\\u0646\\u062A \\u0627\\u0646\\u062A\\u0631\\u0646\\u062A \\u0631\\u0627\\u0648\\u062A\\u0631 \\u0648\\u064A \\u0641\\u0627\\u064A\\u0628\\u0631 internet wifi"],["mobile","\\u0645\\u0648\\u0628\\u0627\\u064A\\u0644 \\u062E\\u0637 \\u0634\\u062D\\u0646 \\u0631\\u0635\\u064A\\u062F \\u0641\\u0648\\u062F\\u0627\\u0641\\u0648\\u0646 \\u0627\\u062A\\u0635\\u0627\\u0644\\u0627\\u062A \\u0627\\u0648\\u0631\\u0646\\u062C \\u0648\\u064A mobile phone"],["supplies","\\u0645\\u0646\\u0638\\u0641\\u0627\\u062A \\u0645\\u0633\\u062A\\u0644\\u0632\\u0645\\u0627\\u062A \\u0627\\u062F\\u0648\\u0627\\u062A \\u0627\\u0644\\u0628\\u064A\\u062A cleaning supplies"],["repairs","\\u0635\\u064A\\u0627\\u0646\\u0629 \\u062A\\u0635\\u0644\\u064A\\u062D \\u0633\\u0628\\u0627\\u0643 \\u0643\\u0647\\u0631\\u0628\\u0627\\u0626\\u064A \\u0646\\u062C\\u0627\\u0631 repairs"],["furniture","\\u0627\\u062B\\u0627\\u062B \\u0643\\u0646\\u0628\\u0629 \\u0633\\u0631\\u064A\\u0631 \\u062A\\u0631\\u0627\\u0628\\u064A\\u0632\\u0629 furniture"],["home-cleaning","\\u062A\\u0646\\u0638\\u064A\\u0641 \\u0634\\u063A\\u0627\\u0644\\u0629 \\u062E\\u062F\\u0627\\u0645\\u0629 cleaning maid"],["building","\\u0627\\u062A\\u062D\\u0627\\u062F \\u0634\\u0627\\u063A\\u0644\\u064A\\u0646 \\u0645\\u0635\\u0627\\u0631\\u064A\\u0641 \\u0639\\u0645\\u0627\\u0631\\u0629 building fees"],["fuel","\\u0628\\u0646\\u0632\\u064A\\u0646 \\u0633\\u0648\\u0644\\u0627\\u0631 \\u062A\\u0639\\u0628\\u0626\\u0629 \\u0645\\u062D\\u0637\\u0629 fuel petrol"],["taxi","\\u0627\\u0648\\u0628\\u0631 \\u0643\\u0631\\u064A\\u0645 \\u062A\\u0627\\u0643\\u0633\\u064A \\u0633\\u0648\\u0627\\u0642 \\u0645\\u0634\\u0648\\u0627\\u0631 uber careem taxi"],["transit","\\u0645\\u062A\\u0631\\u0648 \\u0627\\u062A\\u0648\\u0628\\u064A\\u0633 \\u0645\\u064A\\u0643\\u0631\\u0648\\u0628\\u0627\\u0635 \\u062A\\u0630\\u0643\\u0631\\u0629 metro bus"],["car","\\u0635\\u064A\\u0627\\u0646\\u0629 \\u0639\\u0631\\u0628\\u064A\\u0629 \\u0645\\u064A\\u0643\\u0627\\u0646\\u064A\\u0643\\u064A \\u0632\\u064A\\u062A \\u0643\\u0627\\u0648\\u062A\\u0634 car service"],["parking","\\u0627\\u0646\\u062A\\u0638\\u0627\\u0631 \\u0628\\u0627\\u0631\\u0643\\u064A\\u0646\\u062C \\u062C\\u0631\\u0627\\u062C parking"],["car-insurance","\\u062A\\u0627\\u0645\\u064A\\u0646 \\u0639\\u0631\\u0628\\u064A\\u0629 car insurance"],["car-license","\\u0631\\u062E\\u0635\\u0629 \\u062A\\u0631\\u062E\\u064A\\u0635 \\u0641\\u062D\\u0635 \\u0639\\u0631\\u0628\\u064A\\u0629 licence"],["tolls","\\u0643\\u0648\\u0628\\u0631\\u064A \\u0645\\u062D\\u0648\\u0631 \\u0637\\u0631\\u064A\\u0642 \\u0631\\u0633\\u0648\\u0645 toll"],["pharmacy","\\u0635\\u064A\\u062F\\u0644\\u064A\\u0629 \\u062F\\u0648\\u0627 \\u0639\\u0644\\u0627\\u062C pharmacy medicine"],["doctor","\\u062F\\u0643\\u062A\\u0648\\u0631 \\u0639\\u064A\\u0627\\u062F\\u0629 \\u0643\\u0634\\u0641 doctor clinic"],["dentist","\\u0633\\u0646\\u0627\\u0646 \\u0627\\u0633\\u0646\\u0627\\u0646 \\u062F\\u0643\\u062A\\u0648\\u0631 \\u0627\\u0633\\u0646\\u0627\\u0646 dentist"],["gym","\\u062C\\u064A\\u0645 \\u0631\\u064A\\u0627\\u0636\\u0629 \\u062A\\u0645\\u0631\\u064A\\u0646 gym fitness"],["insurance","\\u062A\\u0627\\u0645\\u064A\\u0646 \\u0635\\u062D\\u064A health insurance"],["lab","\\u062A\\u062D\\u0627\\u0644\\u064A\\u0644 \\u0627\\u0634\\u0639\\u0629 \\u0645\\u0639\\u0645\\u0644 lab scan"],["hospital","\\u0645\\u0633\\u062A\\u0634\\u0641\\u0649 \\u0639\\u0645\\u0644\\u064A\\u0627\\u062A hospital"],["therapy","\\u0639\\u0644\\u0627\\u062C \\u0646\\u0641\\u0633\\u064A \\u062F\\u0643\\u062A\\u0648\\u0631 \\u0646\\u0641\\u0633\\u064A therapy"],["glasses","\\u0646\\u0636\\u0627\\u0631\\u0629 \\u0646\\u0638\\u0627\\u0631\\u0629 \\u0639\\u062F\\u0633\\u0627\\u062A glasses"],["clothing","\\u0647\\u062F\\u0648\\u0645 \\u0644\\u0628\\u0633 \\u062A\\u064A\\u0634\\u0631\\u062A \\u0628\\u0646\\u0637\\u0644\\u0648\\u0646 clothing clothes"],["shoes","\\u062C\\u0632\\u0645\\u0629 \\u062C\\u0632\\u0645 \\u0643\\u0648\\u062A\\u0634\\u064A shoes"],["care","\\u062D\\u0644\\u0627\\u0642\\u0629 \\u0639\\u0646\\u0627\\u064A\\u0629 \\u0643\\u0648\\u0627\\u0641\\u064A\\u0631 \\u0645\\u0643\\u064A\\u0627\\u062C care salon"],["laundry","\\u063A\\u0633\\u064A\\u0644 \\u062F\\u0631\\u0627\\u064A \\u0643\\u0644\\u064A\\u0646 \\u0645\\u0643\\u0648\\u0649 laundry"],["perfume","\\u0628\\u0631\\u0641\\u0627\\u0646 \\u0639\\u0637\\u0631 perfume"],["cosmetics","\\u0645\\u0643\\u064A\\u0627\\u062C \\u0645\\u0633\\u062A\\u062D\\u0636\\u0631\\u0627\\u062A \\u0643\\u0631\\u064A\\u0645 cosmetics makeup"],["spa","\\u0645\\u0633\\u0627\\u062C \\u0633\\u0628\\u0627 spa massage"],["family-support","\\u0645\\u0635\\u0627\\u0631\\u064A\\u0641 \\u0627\\u0644\\u0639\\u064A\\u0644\\u0629 \\u0627\\u0647\\u0644\\u064A \\u0648\\u0627\\u0644\\u062F\\u062A\\u064A family support"],["gifts","\\u0647\\u062F\\u064A\\u0629 \\u0647\\u062F\\u0627\\u064A\\u0627 gifts"],["weddings","\\u0641\\u0631\\u062D \\u0627\\u0641\\u0631\\u0627\\u062D \\u0634\\u0628\\u0643\\u0629 weddings"],["charity","\\u0635\\u062F\\u0642\\u0629 \\u0632\\u0643\\u0627\\u0629 \\u062A\\u0628\\u0631\\u0639 charity zakat"],["kids","\\u0639\\u064A\\u0627\\u0644 \\u0648\\u0644\\u0627\\u062F \\u0628\\u0646\\u0627\\u062A kids children"],["kids-school","\\u0645\\u062F\\u0631\\u0633\\u0629 \\u0645\\u0635\\u0627\\u0631\\u064A\\u0641 \\u0645\\u062F\\u0631\\u0633\\u0629 school fees"],["babysitter","\\u062C\\u0644\\u064A\\u0633 \\u0628\\u064A\\u0628\\u064A \\u0633\\u064A\\u062A\\u0631 babysitter"],["electronics","\\u0627\\u0644\\u0643\\u062A\\u0631\\u0648\\u0646\\u064A\\u0627\\u062A \\u0644\\u0627\\u0628\\u062A\\u0648\\u0628 \\u0634\\u0627\\u0634\\u0629 electronics"],["appliances","\\u062A\\u0644\\u0627\\u062C\\u0629 \\u063A\\u0633\\u0627\\u0644\\u0629 \\u0628\\u0648\\u062A\\u0627\\u062C\\u0627\\u0632 \\u062A\\u0643\\u064A\\u064A\\u0641 appliances"],["phones","\\u0645\\u0648\\u0628\\u0627\\u064A\\u0644 \\u062C\\u062F\\u064A\\u062F \\u062A\\u0644\\u064A\\u0641\\u0648\\u0646 \\u0634\\u0627\\u062D\\u0646 phone"],["games","\\u0627\\u0644\\u0639\\u0627\\u0628 \\u0628\\u0644\\u0627\\u064A\\u0633\\u062A\\u064A\\u0634\\u0646 games"],["jewelry","\\u062F\\u0647\\u0628 \\u0645\\u062C\\u0648\\u0647\\u0631\\u0627\\u062A \\u0633\\u0644\\u0633\\u0644\\u0629 \\u062E\\u0627\\u062A\\u0645 jewellery gold"],["online","\\u0627\\u0648\\u0646\\u0644\\u0627\\u064A\\u0646 \\u0627\\u0645\\u0627\\u0632\\u0648\\u0646 \\u0646\\u0648\\u0646 \\u0637\\u0644\\u0628 \\u0627\\u0648\\u0646\\u0644\\u0627\\u064A\\u0646 online amazon noon"],["tuition","\\u0645\\u0635\\u0627\\u0631\\u064A\\u0641 \\u062F\\u0631\\u0627\\u0633\\u0629 \\u062C\\u0627\\u0645\\u0639\\u0629 \\u062A\\u0639\\u0644\\u064A\\u0645 tuition"],["courses","\\u0643\\u0648\\u0631\\u0633 \\u0643\\u0648\\u0631\\u0633\\u0627\\u062A \\u062A\\u062F\\u0631\\u064A\\u0628 courses"],["books","\\u0643\\u062A\\u0627\\u0628 \\u0643\\u062A\\u0628 books"],["school-supplies","\\u0627\\u062F\\u0648\\u0627\\u062A \\u0645\\u062F\\u0631\\u0633\\u064A\\u0629 \\u0643\\u0634\\u0643\\u0648\\u0644 \\u0627\\u0642\\u0644\\u0627\\u0645 stationery"],["exams","\\u0627\\u0645\\u062A\\u062D\\u0627\\u0646 \\u0634\\u0647\\u0627\\u062F\\u0629 \\u0643\\u0648\\u0631\\u0633 \\u0627\\u0645\\u062A\\u062D\\u0627\\u0646\\u0627\\u062A exams"],["education","\\u062A\\u0639\\u0644\\u064A\\u0645 \\u062F\\u0631\\u0627\\u0633\\u0629 education"],["flights","\\u0637\\u064A\\u0631\\u0627\\u0646 \\u062A\\u0630\\u0643\\u0631\\u0629 \\u0637\\u064A\\u0627\\u0631\\u0629 flights"],["hotels","\\u0641\\u0646\\u062F\\u0642 \\u0627\\u0642\\u0627\\u0645\\u0629 hotels"],["visa","\\u0641\\u064A\\u0632\\u0627 \\u0628\\u0627\\u0633\\u0628\\u0648\\u0631 \\u062A\\u0627\\u0634\\u064A\\u0631\\u0629 visa passport"],["travel","\\u0633\\u0641\\u0631 \\u0631\\u062D\\u0644\\u0629 travel trip"],["trip-food","\\u0627\\u0643\\u0644 \\u0633\\u0641\\u0631 \\u0645\\u0637\\u0627\\u0639\\u0645 \\u0641\\u064A \\u0627\\u0644\\u0633\\u0641\\u0631 travel food"],["tools","\\u0627\\u062F\\u0648\\u0627\\u062A \\u0634\\u063A\\u0644 \\u0645\\u0639\\u062F\\u0627\\u062A tools"],["office","\\u0645\\u0643\\u062A\\u0628 \\u0645\\u0633\\u062A\\u0644\\u0632\\u0645\\u0627\\u062A \\u0634\\u063A\\u0644 office"],["coworking","\\u0645\\u0633\\u0627\\u062D\\u0629 \\u0639\\u0645\\u0644 \\u0643\\u0648\\u0648\\u0631\\u0643\\u064A\\u0646\\u062C coworking"],["marketing","\\u062A\\u0633\\u0648\\u064A\\u0642 \\u0627\\u0639\\u0644\\u0627\\u0646\\u0627\\u062A marketing ads"],["work-license","\\u062A\\u0631\\u062E\\u064A\\u0635 \\u0633\\u062C\\u0644 \\u062A\\u062C\\u0627\\u0631\\u064A licence"],["fees","\\u0645\\u0635\\u0627\\u0631\\u064A\\u0641 \\u0628\\u0646\\u0643 \\u0639\\u0645\\u0648\\u0644\\u0629 bank fees"],["taxes","\\u0636\\u0631\\u0627\\u064A\\u0628 \\u0636\\u0631\\u064A\\u0628\\u0629 taxes"],["savings","\\u062A\\u0648\\u0641\\u064A\\u0631 \\u062D\\u0648\\u0634 savings"],["debt","\\u062F\\u064A\\u0646 \\u0642\\u0631\\u0636 \\u0633\\u062F\\u0627\\u062F loan debt"],["cash-withdrawal","\\u0633\\u062D\\u0628 \\u0643\\u0627\\u0634 atm \\u0645\\u0627\\u0643\\u064A\\u0646\\u0629 cash withdrawal"],["transfer-out","\\u062A\\u062D\\u0648\\u064A\\u0644 \\u062D\\u0648\\u0627\\u0644\\u0629 transfer"],["insurance-general","\\u062A\\u0627\\u0645\\u064A\\u0646 insurance"],["gold","\\u0630\\u0647\\u0628 \\u062F\\u0647\\u0628 gold"],["inst-car","\\u0642\\u0633\\u0637 \\u0639\\u0631\\u0628\\u064A\\u0629 \\u062A\\u0642\\u0633\\u064A\\u0637 \\u0639\\u0631\\u0628\\u064A\\u0629 car installment"],["inst-mobile","\\u0642\\u0633\\u0637 \\u0645\\u0648\\u0628\\u0627\\u064A\\u0644 \\u062A\\u0642\\u0633\\u064A\\u0637 \\u0645\\u0648\\u0628\\u0627\\u064A\\u0644 phone installment"],["inst-phone","\\u0642\\u0633\\u0637 \\u062A\\u0644\\u064A\\u0641\\u0648\\u0646 \\u062A\\u0642\\u0633\\u064A\\u0637 \\u062A\\u0644\\u064A\\u0641\\u0648\\u0646 phone installment"],["inst-furniture","\\u0642\\u0633\\u0637 \\u0627\\u062B\\u0627\\u062B \\u062A\\u0642\\u0633\\u064A\\u0637 \\u0627\\u062B\\u0627\\u062B furniture installment"],["inst-appliance","\\u0642\\u0633\\u0637 \\u0627\\u062C\\u0647\\u0632\\u0629 \\u062A\\u0644\\u0627\\u062C\\u0629 \\u063A\\u0633\\u0627\\u0644\\u0629 \\u062A\\u0642\\u0633\\u064A\\u0637 appliances installment"],["inst-tv","\\u0642\\u0633\\u0637 \\u0634\\u0627\\u0634\\u0629 \\u0627\\u0644\\u0643\\u062A\\u0631\\u0648\\u0646\\u064A\\u0627\\u062A \\u062A\\u0642\\u0633\\u064A\\u0637 tv installment"],["inst-education","\\u0642\\u0633\\u0637 \\u062A\\u0639\\u0644\\u064A\\u0645 \\u0645\\u062F\\u0631\\u0633\\u0629 \\u062C\\u0627\\u0645\\u0639\\u0629 \\u062A\\u0642\\u0633\\u064A\\u0637 education installment"],["inst-other","\\u0642\\u0633\\u0637 \\u062A\\u0642\\u0633\\u064A\\u0637 \\u0627\\u0642\\u0633\\u0627\\u0637 installment"],["pet-food","\\u0627\\u0643\\u0644 \\u0642\\u0637\\u0637 \\u0643\\u0644\\u0627\\u0628 pet food"],["vet","\\u0628\\u064A\\u0637\\u0631\\u064A \\u062F\\u0643\\u062A\\u0648\\u0631 \\u062D\\u064A\\u0648\\u0627\\u0646\\u0627\\u062A vet"],["pet-supplies","\\u0645\\u0633\\u062A\\u0644\\u0632\\u0645\\u0627\\u062A \\u0642\\u0637\\u0637 \\u0643\\u0644\\u0627\\u0628 pet supplies"],["subscriptions","\\u0627\\u0634\\u062A\\u0631\\u0627\\u0643 \\u0646\\u062Aflix \\u0634\\u0627\\u0647\\u062F \\u0633\\u0628\\u0648\\u062A\\u064A\\u0641\\u0627\\u064A \\u064A\\u0648\\u062A\\u064A\\u0648\\u0628 subscription"],["entertainment","\\u062A\\u0631\\u0641\\u064A\\u0647 \\u0633\\u064A\\u0646\\u0645\\u0627 \\u062E\\u0631\\u0648\\u062C\\u0629 entertainment cinema"],["hobbies","\\u0647\\u0648\\u0627\\u064A\\u0629 \\u0647\\u0648\\u0627\\u064A\\u0627\\u062A hobbies"],["other","\\u0627\\u062E\\u0631\\u0649 \\u0645\\u062A\\u0641\\u0631\\u0642\\u0627\\u062A other misc"],["salary","\\u0645\\u0631\\u062A\\u0628 \\u0631\\u0627\\u062A\\u0628 salary"],["freelance","\\u0634\\u063A\\u0644 \\u062D\\u0631 \\u0641\\u0631\\u064A\\u0644\\u0627\\u0646\\u0633 freelance"],["bonus","\\u0628\\u0648\\u0646\\u0635 \\u0645\\u0643\\u0627\\u0641\\u0623\\u0629 bonus"],["investment","\\u0627\\u0633\\u062A\\u062B\\u0645\\u0627\\u0631 \\u0627\\u0631\\u0628\\u0627\\u062D investment"],["gift-in","\\u0647\\u062F\\u064A\\u0629 \\u062C\\u0627\\u062A\\u0644\\u064A gift"],["refund","\\u0645\\u0628\\u0644\\u063A \\u0631\\u062C\\u0639 \\u0627\\u0633\\u062A\\u0631\\u062F\\u0627\\u062F refund"],["other-income","\\u062F\\u062E\\u0644 \\u062A\\u0627\\u0646\\u064A other income"],["transfer-in","\\u062A\\u062D\\u0648\\u064A\\u0644 \\u062D\\u0648\\u0627\\u0644\\u0629 transfer"],["rent-in","\\u0627\\u064A\\u062C\\u0627\\u0631 \\u0639\\u0642\\u0627\\u0631 \\u062F\\u062E\\u0644 \\u0627\\u064A\\u062C\\u0627\\u0631 rent"],["dividends","\\u0627\\u0631\\u0628\\u0627\\u062D \\u0627\\u0633\\u0647\\u0645 \\u062A\\u0648\\u0632\\u064A\\u0639\\u0627\\u062A dividends"],["side-hustle","\\u0645\\u0634\\u0631\\u0648\\u0639 \\u0635\\u063A\\u064A\\u0631 \\u0628\\u0632\\u0646\\u0633 side business"]];
  function mdNorm(t) { return String(t == null ? '' : t).toLowerCase().replace(/[\u064b-\u0652]/g, '').replace(/[^\p{L}\p{N}]+/gu, ' ').trim(); }
  function catByMerchant(text) {
    var q = mdNorm(text);
    if (q.length < 3) return '';
    var best = '', bestLen = 0, i, w;
    for (i = 0; i < MD_CAT_AL.length; i++) {
      var words = mdNorm(MD_CAT_AL[i][1]).split(' ');
      for (w = 0; w < words.length; w++) {
        var wd = words[w];
        if (wd.length < 3) continue;
        if (wd === q || q.indexOf(wd) === 0 || wd.indexOf(q) === 0) {
          if (wd.length > bestLen) { bestLen = wd.length; best = MD_CAT_AL[i][0]; }
        }
      }
    }
    return best;
  }

  /* one category id, read back as the label the app itself would print for it */
  function mdCatLabel(id) {
    var sid = String(id == null ? '' : id);
    if (!sid) return '';
    var ar = document.documentElement.classList.contains('md-ar');
    try {
      if (typeof window.__mlCat === 'function') {
        var c = window.__mlCat(sid);
        if (c && String(c.id) === sid) {
          var n = String(c[ar ? 'ar' : 'en'] || c.en || c.ar || '').trim();
          if (n) return n;
        }
      }
    } catch (e) { }
    try {
      if (typeof window.__mlGrp === 'function') {
        var g = window.__mlGrp(sid);
        if (g) { var gn = String(g[ar ? 'ar' : 'en'] || g.en || g.ar || '').trim(); if (gn) return gn; }
      }
    } catch (e) { }
    return '';
  }
  /* the category id his entries store, read back as the label the chip carries */
  function catNames() {
    var out = {};
    /* the app's own resolvers are the single source of truth: they cover the built-in table and
       his custom categories alike */
    try {
      if (typeof window.__mlCat === 'function' || typeof window.__mlGrp === 'function') {
        out.__app = 1;
      }
    } catch (e0) { }
    try {
      var raw = localStorage.getItem('money-tracker.categories.v1');
      if (!raw) return out;
      var j = JSON.parse(raw);
      var put = function (o) {
        if (!o) return;
        var id = o.id != null ? String(o.id) : (o.key != null ? String(o.key) : '');
        var nm = o.name || o.en || o.label || '';
        if (id && nm) out[id] = String(nm);
      };
      if (Object.prototype.toString.call(j) === '[object Array]') { for (var i = 0; i < j.length; i++) put(j[i]); }
      else if (j && typeof j === 'object') { for (var k in j) { var v = j[k]; if (v && typeof v === 'object') { if (v.id == null) v.id = k; put(v); } } }
    } catch (e) { }
    return out;
  }
  /* The manual-pick latch lives in the module, not on a node: the app replaces nodes on most
     taps, so an attribute written on one pass can be read on a different node by the next.
     MD_TOUCH is "he picked the category himself in this form"; MD_FRESH is "the sheet just
     opened", the only point at which the form is genuinely new. */
  var MD_TOUCH = false, MD_FRESH = true, MD_MERCH_PREV = '', MD_BODY = null;

  /* ---------- date and time: the frame's own pickers ----------
     The app renders <input type=date> and <input type=time>, so the form showed the browser's
     own control and its own format: 12/15/2026 and 10:53 AM, in Arabic too. The inputs stay in
     the form, untouched and still the thing that gets saved; the frame hides them and paints a
     row that opens a sheet. The sheet writes the value back into the app's own input with the
     native setter plus input and change, so what the form saves is exactly what it saved before. */
  var MD_MON_EN = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  var MD_MON_AR = ['\u064a\u0646\u0627\u064a\u0631','\u0641\u0628\u0631\u0627\u064a\u0631','\u0645\u0627\u0631\u0633','\u0623\u0628\u0631\u064a\u0644','\u0645\u0627\u064a\u0648','\u064a\u0648\u0646\u064a\u0648','\u064a\u0648\u0644\u064a\u0648','\u0623\u063a\u0633\u0637\u0633','\u0633\u0628\u062a\u0645\u0628\u0631','\u0623\u0643\u062a\u0648\u0628\u0631','\u0646\u0648\u0641\u0645\u0628\u0631','\u062f\u064a\u0633\u0645\u0628\u0631'];
  var MD_WD_EN = ['Mo','Tu','We','Th','Fr','Sa','Su'];
  var MD_WD_AR = ['\u0633\u0628','\u0623\u062d','\u0625\u062b','\u062b\u0644','\u0623\u0631','\u062e\u0645','\u062c\u0645'];
  var MD_CHEV = '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="M8 5l5 5-5 5"/></svg>';
  function mdIsAr() { return document.documentElement.classList.contains('md-ar'); }
  function mdP2(n) { return (n < 10 ? '0' : '') + n; }
  function mdISO(d) { return d.getFullYear() + '-' + mdP2(d.getMonth() + 1) + '-' + mdP2(d.getDate()); }
  function mdDateText(v) {
    var p = String(v || '').split('-');
    if (p.length !== 3) return '';
    var m = Number(p[1]) - 1;
    if (m < 0 || m > 11) return '';
    return Number(p[2]) + ' ' + (mdIsAr() ? MD_MON_AR[m] : MD_MON_EN[m]);
  }
  function mdTimeText(v) {
    var p = String(v || '').split(':');
    if (p.length < 2) return '';
    var h = Number(p[0]), mi = Number(p[1]);
    if (isNaN(h) || isNaN(mi)) return '';
    var pm = h >= 12, h12 = h % 12; if (!h12) h12 = 12;
    return h12 + ':' + mdP2(mi) + (mdIsAr() ? (pm ? ' \u0645' : ' \u0635') : (pm ? ' PM' : ' AM'));
  }
  function mdWriteInput(inp, val) {
    try {
      var set = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
      set.call(inp, val);
    } catch (e) { inp.value = val; }
    inp.dispatchEvent(new Event('input', { bubbles: true }));
    inp.dispatchEvent(new Event('change', { bubbles: true }));
  }
  function mdPickerShell(id) {
    var sh = document.getElementById(id);
    if (!sh) {
      sh = document.createElement('div');
      sh.id = id;
      sh.className = 'md-icsheet ' + (id === 'md-datesheet' ? 'md-datesheet' : 'md-timesheet');
      sh.innerHTML = '<div class="md-icback"></div><div class="md-icpanel">' +
        '<div class="md-ich"><b></b><button type="button" class="md-icx" aria-label="Close">\u00d7</button></div>' +
        '<div class="md-pickbody"></div></div>';
      document.body.appendChild(sh);
    }
    return sh;
  }
  /* the calendar: one month, a weekday header, the selected day and today both marked */
  var MD_CAL_Y = 0, MD_CAL_M = 0, MD_CAL_TARGET = null;
  function mdCalPaint(sh) {
    var ar = mdIsAr();
    var lab = sh.querySelector('.md-callab');
    lab.textContent = (ar ? MD_MON_AR[MD_CAL_M] : MD_MON_EN[MD_CAL_M]) + ' ' + MD_CAL_Y;
    var wd = sh.querySelector('.md-cal-w');
    var names = ar ? MD_WD_AR : MD_WD_EN;
    wd.innerHTML = names.map(function (n) { return '<span>' + n + '</span>'; }).join('');
    var sel = MD_CAL_TARGET ? MD_CAL_TARGET.value : '';
    var today = mdISO(new Date());
    var first = new Date(MD_CAL_Y, MD_CAL_M, 1);
    var startIdx = ar ? 6 : 1; /* Saturday in Arabic, Monday in English */
    var off = (first.getDay() - startIdx + 7) % 7;
    var days = new Date(MD_CAL_Y, MD_CAL_M + 1, 0).getDate();
    var cells = [];
    for (var i = 0; i < off; i++) {
      var pd = new Date(MD_CAL_Y, MD_CAL_M, i - off + 1);
      cells.push('<button type="button" class="is-out" data-v="' + mdISO(pd) + '">' + pd.getDate() + '</button>');
    }
    for (var d = 1; d <= days; d++) {
      var iso = MD_CAL_Y + '-' + mdP2(MD_CAL_M + 1) + '-' + mdP2(d);
      var cls = (iso === sel ? ' is-on' : '') + (iso === today ? ' is-today' : '');
      cells.push('<button type="button" class="' + cls.trim() + '" data-v="' + iso + '">' + d + '</button>');
    }
    var tail = (7 - (cells.length % 7)) % 7;
    for (var t = 1; t <= tail; t++) {
      var nd = new Date(MD_CAL_Y, MD_CAL_M + 1, t);
      cells.push('<button type="button" class="is-out" data-v="' + mdISO(nd) + '">' + nd.getDate() + '</button>');
    }
    sh.querySelector('.md-cal').innerHTML = cells.join('');
  }
  function mdOpenDate(inp) {
    MD_CAL_TARGET = inp;
    var sh = mdPickerShell('md-datesheet');
    sh.querySelector('.md-ich b').textContent = mdIsAr() ? '\u0627\u0644\u062a\u0627\u0631\u064a\u062e' : 'Date';
    var body = sh.querySelector('.md-pickbody');
    if (!body.querySelector('.md-calbar')) {
      body.innerHTML = '<div class="md-calbar"><button type="button" class="md-calnav" data-d="-1" aria-label="Previous">' +
        MD_CHEV + '</button><b class="md-callab"></b><button type="button" class="md-calnav" data-d="1" aria-label="Next">' +
        MD_CHEV + '</button></div><div class="md-cal-w"></div><div class="md-cal"></div>';
      body.addEventListener('click', function (ev) {
        var t = ev.target;
        if (!t || !t.closest) return;
        var nav = t.closest('.md-calnav');
        if (nav) {
          var step = Number(nav.getAttribute('data-d')) || 1;
          MD_CAL_M += step;
          if (MD_CAL_M > 11) { MD_CAL_M = 0; MD_CAL_Y++; }
          if (MD_CAL_M < 0) { MD_CAL_M = 11; MD_CAL_Y--; }
          mdCalPaint(sh);
          return;
        }
        var day = t.closest('.md-cal button');
        if (!day || !MD_CAL_TARGET) return;
        mdWriteInput(MD_CAL_TARGET, day.getAttribute('data-v'));
        MD_CAL_TARGET = null;
        sh.classList.remove('is-open');
        try { pass(); } catch (e) { }
      });
      sh.addEventListener('click', function (ev) {
        var t = ev.target;
        if (t && t.closest && t.closest('.md-icback, .md-icx')) { sh.classList.remove('is-open'); MD_CAL_TARGET = null; }
      });
    }
    var base = inp.value ? new Date(inp.value + 'T12:00:00') : new Date();
    if (isNaN(base.getTime())) base = new Date();
    MD_CAL_Y = base.getFullYear(); MD_CAL_M = base.getMonth();
    mdCalPaint(sh);
    sh.classList.add('is-open');
  }
  /* the clock: hours, minutes in fives, and the half of the day, all tappable */
  var MD_TIME_TARGET = null;
  function mdTimePaint(sh) {
    var v = String((MD_TIME_TARGET && MD_TIME_TARGET.value) || '00:00').split(':');
    var h = Number(v[0]) || 0, mi = Number(v[1]) || 0;
    var pm = h >= 12, h12 = h % 12; if (!h12) h12 = 12;
    var ar = mdIsAr();
    var hs = '', ms = '', mlist = [];
    for (var i = 1; i <= 12; i++) hs += '<button type="button" data-h="' + i + '" class="' + (i === h12 ? 'is-on' : '') + '">' + i + '</button>';
    /* fives, plus the exact minute he already has, in order */
    for (var m0 = 0; m0 < 60; m0 += 5) mlist.push(m0);
    if (mlist.indexOf(mi) < 0) mlist.push(mi);
    mlist.sort(function (a, b) { return a - b; });
    for (var mi2 = 0; mi2 < mlist.length; mi2++) {
      var mv = mlist[mi2];
      ms += '<button type="button" data-m="' + mv + '" class="' + (mv === mi ? 'is-on' : '') + '">' + mdP2(mv) + '</button>';
    }
    sh.querySelector('[data-k="h"]').innerHTML = hs;
    sh.querySelector('[data-k="m"]').innerHTML = ms;
    var mer = sh.querySelector('.md-tp-mer');
    mer.innerHTML = '<button type="button" data-p="0" class="' + (!pm ? 'is-on' : '') + '">' + (ar ? '\u0635' : 'AM') +
      '</button><button type="button" data-p="1" class="' + (pm ? 'is-on' : '') + '">' + (ar ? '\u0645' : 'PM') + '</button>';
    mdCenterCols(sh);
  }
  /* the panel is display:none until it opens, so the columns are centred after it is on screen */
  function mdCenterCols(sh) {
    if (!sh) return;
    ['h', 'm'].forEach(function (k) {
      var col = sh.querySelector('.md-tp-col[data-k="' + k + '"]');
      if (!col) return;
      var on = col.querySelector('.is-on');
      if (!on) return;
      var ct = col.getBoundingClientRect().top, ot = on.getBoundingClientRect().top;
      var target = col.scrollTop + (ot - ct) - (col.clientHeight - on.offsetHeight) / 2;
      col.scrollTop = Math.max(0, target);
    });
  }
  function mdSetTime(h, m) {
    mdWriteInput(MD_TIME_TARGET, mdP2(h % 24) + ':' + mdP2(m));
    mdTimePaint(document.getElementById('md-timesheet'));
    try { pass(); } catch (e) { }
  }
  function mdOpenTime(inp) {
    MD_TIME_TARGET = inp;
    var sh = mdPickerShell('md-timesheet');
    sh.querySelector('.md-ich b').textContent = mdIsAr() ? '\u0627\u0644\u0648\u0642\u062a' : 'Time';
    var body = sh.querySelector('.md-pickbody');
    if (!body.querySelector('.md-tp')) {
      body.innerHTML = '<div class="md-tp"><div class="md-tp-col" data-k="h"></div>' +
        '<div class="md-tp-col" data-k="m"></div><div class="md-tp-mer"></div></div>' +
        '<button type="button" class="md-tp-done"></button>';
      body.addEventListener('click', function (ev) {
        var t = ev.target;
        if (!t || !t.closest || !MD_TIME_TARGET) return;
        var v = String(MD_TIME_TARGET.value || '00:00').split(':');
        var h = Number(v[0]) || 0, m = Number(v[1]) || 0;
        var hb = t.closest('[data-h]'), mb = t.closest('[data-m]'), pb = t.closest('[data-p]');
        var pm = h >= 12;
        if (hb) {
          var nh = Number(hb.getAttribute('data-h')) % 12;
          mdSetTime(pm ? nh + 12 : nh, m); return;
        }
        if (mb) { mdSetTime(h, Number(mb.getAttribute('data-m'))); return; }
        if (pb) {
          var wantPm = pb.getAttribute('data-p') === '1';
          var base = h % 12;
          mdSetTime(wantPm ? base + 12 : base, m); return;
        }
        if (t.closest('.md-tp-done')) { sh.classList.remove('is-open'); MD_TIME_TARGET = null; }
      });
      sh.addEventListener('click', function (ev) {
        var t = ev.target;
        if (t && t.closest && t.closest('.md-icback, .md-icx')) { sh.classList.remove('is-open'); MD_TIME_TARGET = null; }
      });
    }
    body.querySelector('.md-tp-done').textContent = mdIsAr() ? '\u062a\u0645' : 'Done';
    mdTimePaint(sh);
    sh.classList.add('is-open');
    requestAnimationFrame(function () { mdCenterCols(sh); });
  }
  /* the pair card: each field gets a row that shows the value the app holds and opens its sheet */
  function entryPickers(body) {
    var pair = body.querySelector('.mt-pair');
    if (!pair) return;
    var fields = [].slice.call(pair.querySelectorAll('.mt-field'));
    for (var i = 0; i < fields.length; i++) {
      var f = fields[i];
      var din = f.querySelector('input[type=date]'), tin = f.querySelector('input[type=time]');
      var inp = din || tin;
      if (!inp) continue;
      var kind = din ? 'date' : 'time';
      var row = f.querySelector('.md-daterow');
      if (!row) {
        row = document.createElement('button');
        row.type = 'button';
        row.className = 'md-daterow';
        row.innerHTML = '<b></b><span class="md-chev">' + MD_CHEV + '</span>';
        f.appendChild(row);
        (function (inp2, kind2) {
          row.addEventListener('click', function (ev) {
            ev.preventDefault(); ev.stopPropagation();
            if (kind2 === 'date') mdOpenDate(inp2); else mdOpenTime(inp2);
          });
        })(inp, kind);
      }
      var txt = kind === 'date' ? mdDateText(inp.value) : mdTimeText(inp.value);
      var b = row.querySelector('b');
      if (b && b.textContent !== txt) b.textContent = txt;
    }
  }
  function entrySheet() {
    /* Find the sheet by its own amount, not by which page happens to be .is-on: opened from
       Activity the app does not leave .is-on on the sheet's page, and looking for it that way
       meant every pass bailed out and the sheet's rows stopped tracking the app's real state
       (the category row kept showing the last label it had painted while the app wrote
       something else). The amount is the sheet's own anchor and exists wherever it opens. */
    var big = document.querySelector('.mt-bigamt');
    if (!big) { MD_BODY = null; return; }
    var body = big.closest ? big.closest('.mt-page-body') : null;
    if (!body) { MD_BODY = null; return; }
    /* the app builds the entry sheet as a new node each time it opens, so a different body
       node is a new form, however it was opened */
    if (MD_BODY !== body) { MD_BODY = body; MD_FRESH = true; }
    var fields = [].slice.call(body.querySelectorAll('.mt-field'));
    var catField = null, accField = null, merchField = null;
    for (var i = 0; i < fields.length; i++) {
      var f = fields[i], lab = ((f.querySelector('.mt-field-label') || {}).textContent || '').trim();
      if (!catField && f.querySelector('.mt-chipsrow .mt-catchip')) catField = f;
      else if (!accField && f.querySelector('.mt-scrollrow .mt-chip')) accField = f;
      else if (!merchField && /merchant|\u0645\u062d\u0644/i.test(lab)) merchField = f;
    }
    /* the three inline actions: 24 under the amount card, 12 between themselves, 24 to the
       category block. The app sets its own margins on those rows, so the numbers go on as inline
       properties with important, which the app's rules cannot outrank. */
    var rows3 = [body.querySelector('.mlv-inline'), body.querySelector('.mlv-inline-2'), body.querySelector('.mlv-inline-3')];
    var gaps3 = ['24px', '12px', '12px'];
    for (var r3 = 0; r3 < rows3.length; r3++) {
      if (!rows3[r3]) continue;
      if (rows3[r3].style.getPropertyValue('margin-top') !== gaps3[r3]) {
        rows3[r3].style.setProperty('margin-top', gaps3[r3], 'important');
        rows3[r3].style.setProperty('margin-bottom', '0px', 'important');
      }
    }
    body.classList.add('md-entry');
    /* the fields read as one card: a hairline between them, rounded at the two ends, and the
       frame's source line under it */
    var group = [], gi;
    for (gi = 0; gi < body.children.length; gi++) {
      var ch = body.children[gi];
      if (ch.classList && (ch.classList.contains('mt-field') || ch.classList.contains('mt-pair'))) group.push(ch);
      else if (group.length) break;
    }
    if (group.length) {
      group[0].setAttribute('data-mdfirst', '1');
      var lastF = group[group.length - 1];
      lastF.setAttribute('data-mdlast', '1');
      var srcEl = body.querySelector('.md-entsrc');
      if (!srcEl) {
        srcEl = document.createElement('div');
        srcEl.className = 'md-entsrc';
        lastF.parentNode.insertBefore(srcEl, lastF.nextSibling);
      }
      var arS = document.documentElement.classList.contains('md-ar');
      var dS = LOADED.getDate();
      var monS = LOADED.toLocaleDateString(arS ? 'ar-EG' : 'en-GB', { month: arS ? 'long' : 'short' });
      var txtS = arS ? ('\u0645\u0646 \u0628\u064a\u0627\u0646\u0627\u062a\u0643\u060c \u0642\u064f\u0631\u0626\u062a ' + dS + ' ' + monS)
                     : ('From your data, read ' + dS + ' ' + monS);
      if (srcEl.textContent !== txtS) srcEl.textContent = txtS;
    }
    /* The latch clears at two edges only: when the sheet opens (a fresh form), and when the
       merchant text goes from something to nothing (he deleted it, so a typo does not leave
       the category stuck). It is NOT cleared just because the merchant field is empty: right
       after a pick it always is, and clearing on that state is what wiped the latch on the
       very next pass and let the suggestion overwrite his choice. */
    var mInp = merchField ? merchField.querySelector('input') : null;
    var mNow = mInp ? (mInp.value || '').trim() : '';
    if (MD_FRESH) { MD_TOUCH = false; MD_FRESH = false; }
    else if (MD_MERCH_PREV && !mNow) { MD_TOUCH = false; }
    MD_MERCH_PREV = mNow;
    var ar = document.documentElement.classList.contains('md-ar');
    entryPick(catField, 'md-catsheet', ar ? '\u0627\u0644\u062a\u0635\u0646\u064a\u0641' : 'Category', '.mt-chipsrow');
    entryPick(accField, 'md-accsheet', ar ? '\u0627\u0644\u062d\u0633\u0627\u0628' : 'Account', '.mt-scrollrow');
    entryPickers(body);
    if (catField && merchField) {
      var inp = merchField.querySelector('input');
      if (inp && inp.getAttribute('data-mdsug') !== '1') {
        inp.setAttribute('data-mdsug', '1');
        inp.addEventListener('input', function () {
          if (MD_TOUCH) return;
          var raw = (inp.value || '').trim();
          if (raw.length < 3) return;
          var id = catByMerchant(raw);
          var label = id ? mdCatLabel(id) : '';
          if (!label) {
            var h = catHistory()[mdNorm(raw)];
            if (h && h !== mdNorm('غير مصنف') && h !== 'uncategorized') label = h;
          }
          if (!label) return;
          var chips = [].slice.call(catField.querySelectorAll('.mt-catchip'));
          for (var j = 0; j < chips.length; j++) {
            var t = mdNorm(chips[j].textContent);
            if (t && (t === mdNorm(label) || t.indexOf(mdNorm(label)) === 0)) {
              if (!chips[j].classList.contains('is-on')) chips[j].click();
              return;
            }
          }
        });
      }
    }
    /* a manual pick is his: from then on the merchant does not overwrite it */
    if (catField && catField.getAttribute('data-mdtouch') !== '1') {
      catField.setAttribute('data-mdtouch', '1');
      catField.addEventListener('click', function (ev) {
        var t = ev.target;
        if (t && t.closest && t.closest('.mt-catchip, .md-lrow, .md-erow')) MD_TOUCH = true;
      }, true);
    }
    /* the sheets forward a pick to the app's own chip */
    ['md-catsheet', 'md-accsheet'].forEach(function (id) {
      var sh = document.getElementById(id);
      if (!sh || sh.getAttribute('data-mdwire') === '1') return;
      sh.setAttribute('data-mdwire', '1');
      sh.addEventListener('click', function (ev) {
        var t = ev.target;
        if (t && t.closest && t.closest('.md-icback, .md-icx')) { sh.classList.remove('is-open'); return; }
        var row = t && t.closest ? t.closest('.md-lrow') : null;
        if (!row) return;
        var field = id === 'md-catsheet' ? catField : accField;
        if (!field) return;
        var sel = id === 'md-catsheet' ? '.mt-chipsrow' : '.mt-scrollrow';
        var chips = [].slice.call(field.querySelectorAll(sel + ' button'));
        var pick = chips[Number(row.getAttribute('data-i'))];
        if (pick) {
          if (id === 'md-catsheet') MD_TOUCH = true;
          pick.click();
        }
        sh.classList.remove('is-open');
        try { pass(); } catch (e) { }
      });
    });
  }

  function pass() { try { markLang(); paintTop(); activityHead(); paintQuick(); paintRing(); paintNav(); paintCopy(); paintSource(); paintWeekdays(); paintAnalysis(); filterDropdowns(); billsFacts(); budgetNote(); iconPick(); dailyBars(); anaWatch(); entrySheet(); } catch (e) {} }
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
  /* the plus opens the New entry sheet: the one moment the form starts clean */
  document.addEventListener('click', function (ev) {
    var q = ev.target;
    if (q && q.closest && q.closest('.mt-quick-btn')) MD_FRESH = true;
  }, true);
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', soon);
  else soon();
  try {
    var mo = new MutationObserver(soon);
    mo.observe(document.body, { childList: true, subtree: true });
  } catch (e) {}
  setInterval(pass, 400);
})();
