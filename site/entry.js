/* Moneyday: say it, check it, save it. One sheet: the microphone, what it heard, what it understood,
   and every field editable before anything is written. Nothing is saved without the save button. */
(function () {
  'use strict';
  var K = 'money-tracker.entries.v1', SET = 'money-tracker.settings.v1', ACC = 'money-tracker.accounts.v1', CAT = 'money-tracker.categories.v1';
  function lang() { try { return (JSON.parse(localStorage.getItem(SET) || '{}').lang === 'ar') ? 'ar' : 'en'; } catch (e) { return 'en'; } }
  function t(en, ar) { return lang() === 'ar' ? ar : en; }
  function esc(s) { return String(s == null ? '' : s).replace(/[&<>"]/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]; }); }
  function money(m) { return ((+m || 0) / 100).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 }); }
  function accounts() { try { return (JSON.parse(localStorage.getItem(ACC) || '[]') || []).map(function (r) { return { id: r[0], name: r[1] }; }); } catch (e) { return []; } }
  function customCats() { try { return JSON.parse(localStorage.getItem(CAT) || '[]') || []; } catch (e) { return []; } }
  function native() { return window.MoneydayNative || null; }
  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function todayISO() { var d = new Date(); return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()); }
  function nowHM() { var d = new Date(); return pad(d.getHours()) + ':' + pad(d.getMinutes()); }

  /* the palette follows the mode he picked on this device, even if a sync or the app's own state says otherwise */
  var MPICK = 'ml:theme:pick';
  function mlPick() { try { var v = localStorage.getItem(MPICK); return (v === 'light' || v === 'dark' || v === 'system') ? v : null; } catch (e) { return null; } }
  function mlStored() { try { return JSON.parse(localStorage.getItem('money-tracker.settings.v1') || '{}').theme || null; } catch (e) { return null; } }
  function mlSetPick(v) {
    try {
      if (v === 'system') {
        localStorage.removeItem(MPICK);
        var s = JSON.parse(localStorage.getItem('money-tracker.settings.v1') || '{}') || {};
        if ('theme' in s) { delete s.theme; localStorage.setItem('money-tracker.settings.v1', JSON.stringify(s)); }
      } else localStorage.setItem(MPICK, v);
    } catch (e) { }
  }
  function mlWantMode() {
    var p = mlPick(), th = mlStored();
    if (p === 'light' || p === 'dark') return p;
    if (th === 'light' || th === 'dark') return th;
    try { return (window.matchMedia && matchMedia('(prefers-color-scheme: dark)').matches) ? 'dark' : 'light'; } catch (e2) { return 'light'; }
  }
  function mlThemeEnforce() {
    try {
      var want = mlWantMode(), h = document.documentElement, root = document.querySelector('.mt-root');
      if (h.getAttribute('data-eff') !== want) h.setAttribute('data-eff', want);
      if (h.style.colorScheme !== want) h.style.colorScheme = want;
      var meta = document.querySelector('meta[name="color-scheme"]');
      if (!meta) { meta = document.createElement('meta'); meta.setAttribute('name', 'color-scheme'); (document.head || h).appendChild(meta); }
      if (meta.getAttribute('content') !== want) meta.setAttribute('content', want);
      if (root && root.classList) {
        var dark = root.classList.contains('is-dark');
        if ((want === 'dark') !== dark) root.classList.toggle('is-dark', want === 'dark');
      }
    } catch (e) { }
  }
  /* his tap is the truth, recorded the moment it happens rather than on the next tick */
  function mlPickFromTap(t) {
    try {
      if (!t || !t.closest) return;
      var g = t.closest('[role="group"]'), b = t.closest('button');
      if (!g || !b) return;
      var lab = g.getAttribute('aria-label') || '';
      if (lab !== '\u0627\u0644\u0645\u0638\u0647\u0631' && lab !== 'Appearance') return;
      var x = (b.innerText || '').trim(), v = null;
      if (x === '\u0641\u0627\u062a\u062d' || x === 'Light') v = 'light';
      else if (x === '\u062f\u0627\u0643\u0646' || x === '\u063a\u0627\u0645\u0642' || x === 'Dark') v = 'dark';
      else if (x === '\u0627\u0644\u0646\u0638\u0627\u0645' || x === 'System') v = 'system';
      if (!v) return;
      mlSetPick(v);
      setTimeout(mlThemeEnforce, 0); setTimeout(mlThemeEnforce, 120); setTimeout(mlThemeEnforce, 600);
    } catch (e) { }
  }
  /* the side (expense/income) is carried by the group field, so a group, colour or icon tap must not flip it back */
  function mlSideGuard(e) {
    try {
      var t = e.target;
      if (!t || !t.closest) return;
      var b = t.closest('button');
      if (!b) return;
      var dlg = b.closest('dialog[open]');
      if (!dlg) return;
      var bs = dlg.querySelectorAll('button'), i, inc = null, exp = null, save = null;
      for (i = 0; i < bs.length; i++) {
        var x = String(bs[i].innerText || '').trim();
        if (x === '\u062f\u062e\u0644' || /^income$/i.test(x)) inc = bs[i];
        else if (x === '\u0645\u0635\u0631\u0648\u0641' || /^expense$/i.test(x)) exp = bs[i];
        else if (/\u062d\u0641\u0638 \u0627\u0644\u062a\u0635\u0646\u064a\u0641|save category/i.test(x)) save = bs[i];
      }
      if (!inc || !exp || !save) return;
      if (b === inc || b === exp) return;
      var on = function (n) { return n.classList.contains('is-on') || n.getAttribute('aria-pressed') === 'true'; };
      if (!on(inc)) return;
      var again = function () { try { if (inc.isConnected && !on(inc)) inc.click(); } catch (x2) { } };
      setTimeout(again, 0); setTimeout(again, 80); setTimeout(again, 250);
    } catch (e9) { }
  }
  try { document.addEventListener('click', mlSideGuard, true); } catch (e8) { }
  try { document.addEventListener('click', function (e) { mlPickFromTap(e.target); }, true); } catch (e0) { }
  try { setInterval(mlThemeEnforce, 400); window.addEventListener('ml:applied', mlThemeEnforce); } catch (e3) { }
  var CSS = ''
    + '.mlv-note{display:flex;align-items:center;justify-content:space-between;gap:10px;margin:2px 0 10px;padding:10px 12px;border-radius:14px;border:1px dashed var(--mt-line);color:var(--mt-ink2);font-size:12.5px}'
    + '.mlv-note span{flex:1;min-width:0}'
    + '.mlv-inline{display:flex;align-items:center;justify-content:center;gap:9px;width:100%;margin:-4px 0 14px;padding:11px 14px;border-radius:14px;'
    + 'background:color-mix(in srgb,var(--mt-accent) 14%,transparent);border:1px solid color-mix(in srgb,var(--mt-accent) 38%,transparent);color:inherit;font:inherit;font-size:15px;font-weight:600;cursor:pointer;'
    + '-webkit-tap-highlight-color:transparent}'
    + '.mlv-inline:active{transform:scale(.99)}'
    + '.mlv-inline svg{width:20px;height:20px;fill:none;stroke:currentColor;stroke-width:1.9;stroke-linecap:round;stroke-linejoin:round;opacity:.95}'
    + '.mlv-inline span{white-space:nowrap}'
    + '.mlv-inline-2{margin-top:-8px}'
    + '.mlv-inline-3{margin-top:-8px;background:transparent;border-style:dashed;opacity:.82;font-weight:500;font-size:14px;padding:9px 12px}'
    + '.mt-hero.mlh-on>*:not(.mlh){display:none!important}'
    + '.mlh{display:flex;flex-direction:column;color:inherit}'
    + '.mlh-k{font-size:12px;letter-spacing:.14em;font-weight:700;opacity:.78;text-transform:uppercase}'
    + '.mlh-v{display:flex;align-items:baseline;gap:8px;margin-top:6px}'
    + '.mlh-v b{font-size:52px;line-height:1.05;font-weight:800;letter-spacing:-.02em;font-variant-numeric:tabular-nums;direction:ltr;unicode-bidi:isolate}'
    + '.mlh-v i{font-style:normal;font-size:18px;font-weight:700;opacity:.85}'
    + '.mlh-l{font-size:15px;opacity:.9;margin-top:4px}'
    + '.mlh-bar{height:7px;border-radius:4px;background:currentColor;opacity:.2;margin-top:14px}'
    + '.mlh-bw{height:7px;border-radius:4px;margin-top:-7px;overflow:hidden}'
    + '.mlh-bw i{display:block;height:100%;background:currentColor;border-radius:4px}'
    + '.mt-hero.mlh-on{position:relative}'
    + '.mlh-eye{z-index:3;position:absolute;top:-2px;inset-inline-end:0;width:38px;height:38px;border-radius:50%;display:grid;place-items:center;padding:0;appearance:none;color:inherit;background:color-mix(in srgb,var(--mt-text) 10%,transparent);border:1px solid var(--mt-line);cursor:pointer;-webkit-tap-highlight-color:transparent}'
    + '.mlh-eye:active{opacity:.7}'
    + '.mlh-eye svg{width:20px;height:20px;fill:none;stroke:currentColor;stroke-width:1.9;stroke-linecap:round;stroke-linejoin:round}'
    + '.mlh-k{padding-inline-end:48px}'
    + '.mlh-s{display:flex;justify-content:space-between;font-size:12px;opacity:.75;margin-top:6px}'
    + '.mlv-toast{position:fixed;left:50%;transform:translateX(-50%) translateY(14px);bottom:calc(96px + env(safe-area-inset-bottom,0px));z-index:2147483000;max-width:86vw;padding:11px 15px;border-radius:14px;'
    + 'background-color:var(--a2);background-image:var(--mt-sheet);color:var(--mt-text);font:600 14px/1.35 var(--mt-font);border:1px solid var(--mt-line);'
    + 'box-shadow:var(--mt-shadow);opacity:0;pointer-events:none;transition:opacity .18s ease,transform .18s ease;text-align:center}'
    + '.mlv-toast.on{opacity:1;transform:translateX(-50%) translateY(0)}'
    + '.mlv-toast.acts{pointer-events:auto;padding:12px 13px 10px;min-width:min(268px,80vw)}'
    + '.mlv-toast .mlv-trow{display:flex;gap:8px;margin-top:10px}'
    + '.mlv-toast .mlv-tb{flex:1;appearance:none;border:1px solid var(--mt-line);background:var(--mt-fill);color:var(--mt-text);font:600 13px/1 inherit;padding:10px 8px;border-radius:11px;cursor:pointer;white-space:nowrap}'
    + '.mlv-toast .mlv-tb:active{background:var(--mt-fill-strong)}'
    + '.mlv-saved{position:fixed;inset:0;z-index:2147483100;display:flex;align-items:flex-end;justify-content:center;background:color-mix(in srgb,var(--a3) 72%,transparent);padding:0 14px calc(18px + env(safe-area-inset-bottom,0px));opacity:0;transition:opacity .18s ease}'
    + '.mlv-saved.on{opacity:1}'
    + '.mlv-saved .mlv-svc{width:100%;max-width:380px;box-sizing:border-box;padding:22px 18px 16px;border-radius:26px;background-color:var(--a2);background-image:var(--mt-sheet);color:var(--mt-text);border:1px solid var(--mt-line);box-shadow:var(--mt-shadow);text-align:center;font-family:var(--mt-font);transform:translateY(18px);transition:transform .2s ease}'
    + '.mlv-saved.on .mlv-svc{transform:none}'
    + '.mlv-saved .mlv-svk{width:52px;height:52px;margin:0 auto 12px;border-radius:50%;display:grid;place-items:center;background:color-mix(in srgb,var(--mt-in) 16%,transparent);border:1px solid color-mix(in srgb,var(--mt-in) 42%,transparent)}'
    + '.mlv-saved .mlv-svk svg{width:26px;height:26px;fill:none;stroke:var(--mt-in);stroke-width:2.4;stroke-linecap:round;stroke-linejoin:round}'
    + '.mlv-saved .mlv-svt{font-size:20px;font-weight:750;margin:0 0 4px}'
    + '.mlv-saved .mlv-svn{font-size:13px;color:var(--mt-ink2);margin:0 0 16px;direction:ltr;word-break:break-all}'
    + '.mlv-saved .mlv-svr{display:flex;gap:10px}'
    + '.mlv-saved .mlv-svb{flex:1;appearance:none;height:48px;border-radius:15px;border:1px solid var(--mt-line);background:var(--mt-fill);color:var(--mt-text);font:700 15px/1 inherit;cursor:pointer;white-space:nowrap}'
    + '.mlv-saved .mlv-svb.first{background:var(--mt-fill-strong);color:var(--mt-text);border-color:var(--mt-line)}'
    + '.mlv-saved .mlv-svb:active{opacity:.8}'
    + '.mlr-badge{display:inline-flex;align-items:center;justify-content:center;width:16px;height:16px;margin-inline-start:7px;vertical-align:-2px;opacity:.72}'
    + '.mlr-badge svg{width:15px;height:15px}'
    + '.mlr-view{position:fixed;inset:0;z-index:120;background:color-mix(in srgb,var(--a3) 82%,transparent);backdrop-filter:blur(8px);-webkit-backdrop-filter:blur(8px);display:flex;align-items:center;justify-content:center;padding:18px}'
    + '.mlr-view-in{position:relative;max-width:100%;max-height:100%;display:flex;align-items:center;justify-content:center}'
    + '.mlr-view img{max-width:100%;max-height:82vh;border-radius:14px;box-shadow:var(--mt-shadow);background:var(--a3)}'
    + '.mlr-x{position:absolute;top:-14px;inset-inline-end:-6px;width:38px;height:38px;border-radius:50%;border:1px solid var(--mt-line);background:var(--mt-dock);color:var(--mt-text);font-size:22px;line-height:1;cursor:pointer;box-shadow:var(--mt-shadow)}'
    + '.mlr-err{color:var(--mt-out);font:600 14px/1.4 var(--mt-font);margin-top:10px}'
    + '.mlv-conf{font-size:12.5px;opacity:.62;margin-inline-start:8px;white-space:nowrap}'
    + '.mlv-sc{position:fixed;inset:0;z-index:70;background:color-mix(in srgb,var(--a3) 74%,transparent);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);display:flex;align-items:flex-end;justify-content:center;opacity:0;pointer-events:none;transition:opacity .18s ease}'
    + '.mlv-sc.on{opacity:1;pointer-events:auto}'
    + '.mlv-sh{width:100%;max-width:560px;max-height:88vh;overflow-y:auto;-webkit-overflow-scrolling:touch;font-family:var(--mt-font);'
    + 'background-color:var(--a2);background-image:var(--mt-sheet);color:var(--mt-text);border-top:1px solid var(--mt-line);border-radius:22px 22px 0 0;padding:14px 16px calc(18px + env(safe-area-inset-bottom,0px));'
    + 'box-shadow:0 -20px 50px -30px color-mix(in srgb,var(--mt-text) 55%,transparent);transform:translateY(14px);transition:transform .2s ease}'
    + '.mlv-sc.on .mlv-sh{transform:translateY(0)}'
    + '.mlv-grip{width:44px;height:4px;border-radius:3px;background:var(--mt-track);margin:0 auto 12px}'
    + '.mlv-h{font:600 16px/1.3 inherit;margin:0 0 4px}.mlv-sub{font:13px/1.45 inherit;color:var(--mt-ink2);margin:0 0 14px}'
    + '.mlv-mic{width:96px;height:96px;border-radius:50%;margin:6px auto 14px;display:flex;align-items:center;justify-content:center;border:1px solid color-mix(in srgb,var(--mt-text) 18%,transparent);background:linear-gradient(160deg,color-mix(in srgb,var(--ap) 86%,#fff),var(--ap) 52%,color-mix(in srgb,var(--ap) 72%,#000));box-shadow:0 16px 30px -16px color-mix(in srgb,var(--a3) 70%,transparent)}'
    + '.mlv-mic.live{animation:mlvpulse 1.5s ease-out infinite}@keyframes mlvpulse{0%{box-shadow:0 0 0 0 color-mix(in srgb,var(--ap) 45%,transparent)}70%{box-shadow:0 0 0 26px transparent}100%{box-shadow:0 0 0 0 transparent}}'
    + '.mlv-mic svg{width:38px;height:38px;fill:none;stroke:#fff;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round}'
    + '.mlv-heard{background:var(--mt-fill);border:1px solid var(--mt-line-soft);border-radius:14px;padding:10px 12px;font:14px/1.5 inherit;margin:0 0 12px;min-height:44px}'
    + '.mlv-heard b{font-weight:600}.mlv-heard i{color:var(--mt-ink2);font-style:normal;font-size:12.5px}'
    + '.mlv-amt{display:flex;align-items:center;gap:8px;margin:0 0 12px}'
    + '.mlv-amt input{flex:1;min-width:0;background:var(--mt-input);border:1px solid var(--mt-line);border-radius:12px;color:var(--mt-text);font:600 24px/1 inherit;padding:12px 14px;text-align:center}'
    + '.mlv-amt input::placeholder{color:var(--mt-ink3)}'
    + '.mlv-cur{font:600 13px/1 inherit;color:var(--mt-ink2)}'
    + '.mlv-chips{display:flex;flex-wrap:wrap;gap:8px;margin:0 0 12px}'
    + '.mlv-chip{border:1px solid var(--mt-line);background:var(--mt-fill);color:var(--mt-text);border-radius:999px;padding:8px 12px;font:13px/1 inherit;cursor:pointer}'
    + '.mlv-chip.on{background:color-mix(in srgb,var(--mt-accent) 24%,transparent);border-color:color-mix(in srgb,var(--mt-accent) 55%,transparent);color:var(--mt-text)}'
    + '.mlv-lab{font:12px/1 inherit;color:var(--mt-ink3);margin:0 0 6px;letter-spacing:.04em;text-transform:uppercase}'
    + '.mlv-in{width:100%;box-sizing:border-box;background:var(--mt-input);border:1px solid var(--mt-line);border-radius:12px;color:var(--mt-text);font:14px/1.4 inherit;padding:11px 12px;margin:0 0 12px}'
    + '.mlv-in::placeholder{color:var(--mt-ink3)}'
    + '.mlv-row{display:flex;gap:10px}.mlv-row>*{flex:1}'
    + '.mlv-acts{display:flex;gap:10px;margin-top:4px}'
    + '.mlv-b{border:0;border-radius:14px;padding:14px 16px;font:600 15px/1 inherit;cursor:pointer;flex:1}'
    + '.mlv-b.pri{background:linear-gradient(160deg,color-mix(in srgb,var(--ap) 66%,#fff),var(--ap) 56%,color-mix(in srgb,var(--ap) 76%,#000));color:#fff;border:1px solid color-mix(in srgb,var(--mt-line) 70%,transparent)}'
    + '.mlv-b.sec{background:var(--mt-fill);color:var(--mt-text);border:1px solid var(--mt-line)}'
    + '.mlv-warn{color:var(--mt-out);font:13px/1.45 inherit;margin:0 0 10px}';

  function ensureCss() {
    if (document.getElementById('mlv-css')) return;
    var s = document.createElement('style'); s.id = 'mlv-css'; s.textContent = CSS; document.head.appendChild(s);
  }

  /* Overlays live on <body>, outside .mt-root, so the theme tokens do not reach them.
     Copy the app's own resolved tokens onto each overlay: the sheet, the toasts, the
     saved-file card, the image viewer and the account list then follow the app's theme
     and accent exactly, with no colour of their own. */
  var MTOK = ['--mt-text', '--mt-ink2', '--mt-ink3', '--mt-line', '--mt-line-soft', '--mt-hair', '--mt-accent', '--mt-in', '--mt-out', '--mt-near', '--mt-track', '--mt-fill', '--mt-fill-strong', '--mt-panel', '--mt-panel-soft', '--mt-hero', '--mt-dock', '--mt-sheet', '--mt-sheet-foot', '--mt-input', '--mt-highlight', '--mt-shadow', '--mt-shadow-soft', '--mt-font'];
  function mlvTok(n) {
    if (!n || !n.style) return n;
    var k = (document.documentElement.getAttribute('data-accent') || '') + '/' + (document.documentElement.getAttribute('data-eff') || '');
    if (n.__mltok === k) return n;
    var src = document.querySelector('.mt-root');
    if (!src) return n;
    var cs = getComputedStyle(src), i, v;
    for (i = 0; i < MTOK.length; i++) { v = cs.getPropertyValue(MTOK[i]); if (v) n.style.setProperty(MTOK[i], v.trim()); }
    n.__mltok = k;
    return n;
  }
  function mlvTokAll() {
    var ids = ['mlv-sc', 'mlv-saved', 'mlr-view', 'mlv-toast', 'mlan-pop'], i, e;
    for (i = 0; i < ids.length; i++) { e = document.getElementById(ids[i]); if (e) mlvTok(e); }
  }
  function el(tag, cls, html) { var e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; return e; }

  /* the app's own names for the categories a spoken sentence can land in */
  var NAMES = {
    groceries: ['Groceries', 'بقالة'], restaurants: ['Restaurants', 'مطاعم'], coffee: ['Coffee', 'قهوة'],
    delivery: ['Delivery', 'دليفري'], fuel: ['Fuel', 'بنزين'], taxi: ['Taxi and ride-hailing', 'تاكسي'],
    pharmacy: ['Pharmacy', 'صيدلية'], doctor: ['Doctor', 'دكتور'], electricity: ['Electricity', 'كهرباء'],
    water: ['Water', 'مياه'], internet: ['Internet', 'إنترنت'], mobile: ['Mobile', 'موبايل'],
    rent: ['Rent', 'إيجار'], clothing: ['Clothing', 'ملابس'], gifts: ['Gifts', 'هدايا'],
    entertainment: ['Entertainment', 'ترفيه'], travel: ['Travel', 'سفر'], education: ['Education', 'تعليم'],
    other: ['Other', 'أخرى'], cashwd: ['Cash withdrawal', 'سحب كاش'], transfer: ['Transfer', 'تحويل'], '@transfer': ['Transfer', 'تحويل'], fees: ['Bank fees', 'رسوم بنك']
  };
  var MLBUILT = {
    "groceries": ["Groceries", "\u0628\u0642\u0627\u0644\u0629"],
    "restaurants": ["Restaurants", "\u0645\u0637\u0627\u0639\u0645"],
    "coffee": ["Coffee", "\u0642\u0647\u0648\u0629"],
    "delivery": ["Delivery", "\u062F\u0644\u064A\u0641\u0631\u064A"],
    "rent": ["Rent", "\u0625\u064A\u062C\u0627\u0631"],
    "electricity": ["Electricity", "\u0643\u0647\u0631\u0628\u0627"],
    "water": ["Water", "\u0645\u064A\u0627\u0647"],
    "gas": ["Gas", "\u063A\u0627\u0632"],
    "internet": ["Internet", "\u0625\u0646\u062A\u0631\u0646\u062A"],
    "mobile": ["Mobile", "\u0645\u0648\u0628\u0627\u064A\u0644"],
    "supplies": ["Home supplies", "\u0645\u0633\u062A\u0644\u0632\u0645\u0627\u062A \u0627\u0644\u0628\u064A\u062A"],
    "repairs": ["Repairs", "\u0635\u064A\u0627\u0646\u0629"],
    "furniture": ["Furniture", "\u0623\u062B\u0627\u062B"],
    "fuel": ["Fuel", "\u0628\u0646\u0632\u064A\u0646"],
    "taxi": ["Taxi and ride-hailing", "\u062A\u0627\u0643\u0633\u064A \u0648\u0623\u0648\u0628\u0631"],
    "transit": ["Metro and bus", "\u0645\u062A\u0631\u0648 \u0648\u0623\u062A\u0648\u0628\u064A\u0633"],
    "car": ["Car maintenance", "\u0635\u064A\u0627\u0646\u0629 \u0627\u0644\u0639\u0631\u0628\u064A\u0629"],
    "parking": ["Parking", "\u0627\u0646\u062A\u0638\u0627\u0631"],
    "flights": ["Flights", "\u0637\u064A\u0631\u0627\u0646"],
    "pharmacy": ["Pharmacy", "\u0635\u064A\u062F\u0644\u064A\u0629"],
    "doctor": ["Doctor", "\u062F\u0643\u062A\u0648\u0631"],
    "dentist": ["Dentist", "\u0623\u0633\u0646\u0627\u0646"],
    "gym": ["Gym", "\u062C\u064A\u0645"],
    "insurance": ["Health insurance", "\u062A\u0623\u0645\u064A\u0646 \u0635\u062D\u064A"],
    "clothing": ["Clothing", "\u0647\u062F\u0648\u0645"],
    "shoes": ["Shoes", "\u062C\u0632\u0645"],
    "care": ["Personal care", "\u062D\u0644\u0627\u0642\u0629 \u0648\u0639\u0646\u0627\u064A\u0629"],
    "laundry": ["Laundry", "\u063A\u0633\u064A\u0644"],
    "family-support": ["Family support", "\u0645\u0635\u0627\u0631\u064A\u0641 \u0627\u0644\u0639\u064A\u0644\u0629"],
    "gifts": ["Gifts", "\u0647\u062F\u0627\u064A\u0627"],
    "weddings": ["Weddings", "\u0623\u0641\u0631\u0627\u062D"],
    "charity": ["Charity and zakat", "\u0635\u062F\u0642\u0629 \u0648\u0632\u0643\u0627\u0629"],
    "kids": ["Kids", "\u0627\u0644\u0639\u064A\u0627\u0644"],
    "subscriptions": ["Subscriptions", "\u0627\u0634\u062A\u0631\u0627\u0643\u0627\u062A"],
    "entertainment": ["Entertainment", "\u062A\u0631\u0641\u064A\u0647"],
    "travel": ["Travel", "\u0633\u0641\u0631"],
    "education": ["Education", "\u062A\u0639\u0644\u064A\u0645"],
    "courses": ["Courses", "\u0643\u0648\u0631\u0633\u0627\u062A"],
    "books": ["Books", "\u0643\u062A\u0628"],
    "electronics": ["Electronics", "\u0625\u0644\u0643\u062A\u0631\u0648\u0646\u064A\u0627\u062A"],
    "savings": ["Savings", "\u062A\u0648\u0641\u064A\u0631"],
    "debt": ["Debt payment", "\u0633\u062F\u0627\u062F \u062F\u064A\u0646"],
    "fees": ["Bank fees", "\u0645\u0635\u0627\u0631\u064A\u0641 \u0628\u0646\u0643"],
    "taxes": ["Taxes", "\u0636\u0631\u0627\u064A\u0628"],
    "other": ["Other", "\u0623\u062E\u0631\u0649"],
    "salary": ["Salary", "\u0627\u0644\u0645\u0631\u062A\u0628"],
    "freelance": ["Freelance", "\u0634\u063A\u0644 \u062D\u0631"],
    "bonus": ["Bonus", "\u0628\u0648\u0646\u0635"],
    "investment": ["Investment", "\u0627\u0633\u062A\u062B\u0645\u0627\u0631"],
    "gift-in": ["Gift received", "\u0647\u062F\u064A\u0629 \u062C\u0627\u062A\u0644\u064A"],
    "refund": ["Refund", "\u0645\u0628\u0644\u063A \u0631\u062C\u0639"],
    "other-income": ["Other income", "\u062F\u062E\u0644 \u062A\u0627\u0646\u064A"]
  };
  for (var mbk in MLBUILT) if (!NAMES[mbk]) NAMES[mbk] = MLBUILT[mbk];
  var S = { open: false, listening: false, heard: '', res: null, amount: '', cat: '', acct: '', note: '', type: 'out', err: '', rec: null };

  function sheet() {
    ensureCss();
    var sc = document.getElementById('mlv-sc');
    if (!sc) {
      sc = el('div', 'mlv-sc'); sc.id = 'mlv-sc';
      sc.addEventListener('click', function (e) { if (e.target === sc) close(); });
      mlvTok(sc);
      document.body.appendChild(sc);
    }
    return sc;
  }

  function micSvg() { return '<svg viewBox="0 0 24 24"><path d="M12 3.5a3 3 0 0 0-3 3v5a3 3 0 0 0 6 0v-5a3 3 0 0 0-3-3z"/><path d="M5.5 11a6.5 6.5 0 0 0 13 0"/><path d="M12 17.5V21"/></svg>'; }

  function camSvg() { return '<svg viewBox="0 0 24 24"><path d="M4 8.5h3l1.5-2h7L17 8.5h3a1.5 1.5 0 0 1 1.5 1.5v8A1.5 1.5 0 0 1 20 19.5H4A1.5 1.5 0 0 1 2.5 18v-8A1.5 1.5 0 0 1 4 8.5z"/><circle cx="12" cy="13.5" r="3.4"/></svg>'; }
  function confName(c) { return c === 'high' ? t('high', 'عالية') : c === 'medium' ? t('medium', 'متوسطة') : t('low', 'ضعيفة'); }

  function paint() {
    var sc = sheet(), h = '';
    h += '<div class="mlv-sh" role="dialog" aria-modal="true">';
    if (S.busy) {
      h += '<div class="mlv-grip"></div><h2 class="mlv-h">' + t('Reading the photo', 'بقرا الصورة') + '</h2>' +
        '<p class="mlv-sub">' + t('One moment. Nothing is saved until you check it.', 'لحظة. مش هيتسجل حاجة غير لما تراجعها.') + '</p>' +
        '<div class="mlv-mic live">' + camSvg() + '</div>' +
        '<div class="mlv-acts"><button type="button" class="mlv-b sec" data-v="cancel">' + t('Cancel', 'إلغاء') + '</button></div>';
    } else if (S.listening) {
      h += '<div class="mlv-grip"></div><h2 class="mlv-h">' + t('Say it', 'اتكلم') + '</h2>' +
        '<p class="mlv-sub">' + t('Amount and what it was for. You check it before it is saved.', 'المبلغ وطلع فين. انت بتراجع قبل ما يتسجل.') + '</p>' +
        '<div class="mlv-mic live">' + micSvg() + '</div>' +
        '<div class="mlv-heard"><i>' + t('Listening', 'بسمع') + '</i></div>' +
        '<div class="mlv-acts"><button type="button" class="mlv-b sec" data-v="cancel">' + t('Cancel', 'إلغاء') + '</button></div>';
    } else if (S.res || S.photo) {
      var r = S.res || {}, cs = customCats();
      var catName = function (id) {
        if (!id) return t('No category', 'من غير تصنيف');
        for (var i = 0; i < cs.length; i++) if (cs[i].id === id) return cs[i][lang()] || cs[i].en;
        return buName(id);
      };
      h += '<div class="mlv-grip"></div><h2 class="mlv-h">' + t('Check it, then save', 'راجعها وبعدين سجل') + '</h2>' +
        '<p class="mlv-sub">' + t('Every field here is yours to change.', 'كل حاجة هنا تقدر تغيرها.') + '</p>' +
        '<div class="mlv-heard">' + (S.heard ? '<b>' + esc(S.heard) + '</b>' : '<i>' + t('Typed, not spoken', 'مكتوبة مش مقولة') + '</i>') +
        (S.photo && S.photo.confidence && S.photo.confidence !== 'none' ? ' <span class="mlv-conf">' + esc(t('confidence', 'الثقة') + ': ' + confName(S.photo.confidence)) + '</span>' : '') + '</div>';
      if (S.err) h += '<p class="mlv-warn">' + esc(S.err) + '</p>';
      h += '<div class="mlv-lab">' + t('Amount', 'المبلغ') + '</div>' +
        '<div class="mlv-amt"><input id="mlv-amt" inputmode="decimal" value="' + esc(S.amount) + '" placeholder="0.00"><span class="mlv-cur">' + t('EGP', 'ج.م') + '</span></div>';
      if (r.ambiguous && r.candidates && r.candidates.length) {
        h += '<div class="mlv-lab">' + t('More than one amount, pick one', 'فيه أكتر من مبلغ، اختار') + '</div><div class="mlv-chips">';
        r.candidates.forEach(function (c) { h += '<button type="button" class="mlv-chip" data-v="amt:' + c + '">' + money(Math.round(c * 100)) + '</button>'; });
        h += '</div>';
      }
      h += '<div class="mlv-lab">' + t('Merchant', 'المحل') + '</div><input class="mlv-in" id="mlv-merch" value="' + esc(S.merchant) + '" placeholder="' + t('Store or place on the receipt', 'اسم المحل اللي في الفاتورة') + '">';
      h += '<div class="mlv-lab">' + t('Type', 'النوع') + '</div><div class="mlv-chips">' +
        ['out', 'in'].map(function (x) { return '<button type="button" class="mlv-chip' + (S.type === x ? ' on' : '') + '" data-v="type:' + x + '">' + (x === 'out' ? t('Money out', 'مصروف') : t('Money in', 'داخل')) + '</button>'; }).join('') +
        '</div>';
      h += '<div class="mlv-lab">' + t('Category', 'التصنيف') + '</div><div class="mlv-chips">';
      var top = [];
      if (r.cat) top.push(r.cat);
      try {
        var ccRaw = customCats(), ccArr = [];
        if (Array.isArray(ccRaw)) ccArr = ccRaw;
        else if (ccRaw && typeof ccRaw === 'object') { for (var ck in ccRaw) { var co = ccRaw[ck]; if (co && typeof co === 'object') { if (co.id == null) co.id = ck; ccArr.push(co); } } }
        ccArr.forEach(function (c) { if (c && c.id != null && top.indexOf(String(c.id)) < 0) top.push(String(c.id)); });
      } catch (e) { }
      ['groceries', 'restaurants', 'coffee', 'taxi', 'other'].forEach(function (id) { if (top.indexOf(id) < 0) top.push(id); });
      top.slice(0, 24).forEach(function (id) { h += '<button type="button" class="mlv-chip' + (S.cat === id ? ' on' : '') + '" data-v="cat:' + esc(id) + '">' + esc(catName(id)) + '</button>'; });
      h += '</div>';
      var ac = accounts();
      if (ac.length) {
        h += '<div class="mlv-lab">' + t('Account', 'الحساب') + '</div><div class="mlv-chips">';
        ac.forEach(function (a) { h += '<button type="button" class="mlv-chip' + (String(S.acct) === String(a.id) ? ' on' : '') + '" data-v="acct:' + esc(a.id) + '">' + esc(a.name) + '</button>'; });
        h += '</div>';
      }
      var bn = bankFromText(S.heard);
      if (bn && !S.acct) {
        h += '<div class="mlv-note"><span>' + esc(t(bn + ' is not in your accounts.', bn + ' مش في حساباتك.')) + '</span>'
          + '<button type="button" class="mlv-chip on" data-v="addbank">' + esc(t('Add ' + bn, 'ضيف ' + bn)) + '</button></div>';
      }
      h += '<div class="mlv-lab">' + t('Description', 'الوصف') + '</div><input class="mlv-in" id="mlv-note" value="' + esc(S.note) + '">';
      h += '<div class="mlv-acts"><button type="button" class="mlv-b sec" data-v="again">' + t('Again', 'تاني') + '</button>' +
        '<button type="button" class="mlv-b pri" data-v="save">' + t('Save', 'سجل') + '</button></div>';
    } else {
      h += '<div class="mlv-grip"></div><h2 class="mlv-h">' + t('Say it', 'اتكلم') + '</h2>' +
        '<p class="mlv-sub">' + t('Tap the microphone and say what you spent, for example: 250 pounds dinner.', 'دوس على الميكروفون وقول صرفت كام وفين، مثلا: دفعت 250 جنيه عشاء.') + '</p>';
      if (S.err) h += '<p class="mlv-warn">' + esc(S.err) + '</p>';
      h += '<div class="mlv-mic">' + micSvg() + '</div>' +
        '<div class="mlv-acts"><button type="button" class="mlv-b sec" data-v="close">' + t('Close', 'قفل') + '</button>' +
        '<button type="button" class="mlv-b pri" data-v="listen">' + t('Start', 'ابدأ') + '</button></div>';
    }
    h += '</div>';
    sc.innerHTML = h;
    sc.classList.add('on');
    var b = sc.querySelector('.mlv-mic');
    if (b && !S.listening) b.style.cursor = 'pointer', b.addEventListener('click', function () { start(); });
    sc.querySelectorAll('[data-v]').forEach(function (n) { n.addEventListener('click', function () { act(n.getAttribute('data-v')); }); });
    var amt = document.getElementById('mlv-amt'); if (amt) amt.addEventListener('input', function () { S.amount = amt.value; });
    var note = document.getElementById('mlv-note'); if (note) note.addEventListener('input', function () { S.note = note.value; });
    var merch = document.getElementById('mlv-merch'); if (merch) merch.addEventListener('input', function () { S.merchant = merch.value; });
  }

  function act(v) {
    if (v === 'close' || v === 'cancel') return close();
    if (v === 'listen' || v === 'again') return start();
    if (v === 'save') return save();
    if (v.indexOf('amt:') === 0) { S.amount = v.slice(4); S.res.ambiguous = false; return paint(); }
    if (v.indexOf('type:') === 0) { S.type = v.slice(5); return paint(); }
    if (v.indexOf('cat:') === 0) { S.cat = v.slice(4); return paint(); }
    if (v.indexOf('acct:') === 0) { S.acct = v.slice(5); return paint(); }
    if (v === 'addbank') return addBankFlow();
  }

  /* the bank a message names, so a bank he does not have can be added instead of guessed */
  function bankFromText(text) {
    var n = String(text || '');
    var m = n.match(/^\s*from\s+([A-Za-z][A-Za-z .&'-]{1,24})\s*:/i) || n.match(/\b([A-Z][A-Za-z .&'-]{1,24})\s*:/);
    if (!m) return '';
    return String(m[1] || '').replace(/\s+/g, ' ').trim();
  }
  /* a name we know is a bank: the sheet should not open on cash for it */
  var BANKNAMES = /^(hsbc|cib|nbe|qnb|bm|banque misr|alex ?bank|aaib|mashreq|adcb|adib|faisal|emirates nbd|saib|al ?ahli|misr|credit agricole|nbk|nbd|bank)\b|\u0628\u0646\u0643|\u0627\u062a\u0634 \u0627\u0633 \u0628\u064a \u0633\u064a|\u0633\u064a \u0627\u064a \u0628\u064a|\u0627\u0644\u0627\u0647\u0644\u064a|\u0627\u0644\u0623\u0647\u0644\u064a|\u0627\u0644\u0628\u0646\u0643 \u0627\u0644\u062a\u062c\u0627\u0631\u064a|\u0642\u0637\u0631 \u0627\u0644\u0648\u0637\u0646\u064a|\u0645\u0635\u0631|\u0627\u0644\u0627\u0633\u0643\u0646\u062f\u0631\u064a\u0629|\u0627\u0644\u0625\u0633\u0643\u0646\u062f\u0631\u064a\u0629|\u0641\u064a\u0635\u0644|\u0627\u0644\u0627\u0645\u0627\u0631\u0627\u062a|\u062f\u0628\u064a \u0627\u0644\u0648\u0637\u0646\u064a|\u0643\u0631\u064a\u062f\u064a \u0627\u062c\u0631\u064a\u0643\u0648\u0644|\u0627\u0644\u0639\u0631\u0628\u064a \u0627\u0644\u0627\u0641\u0631\u064a\u0642\u064a/i;
  function mlLooksBank(nm) { var x = String(nm || '').trim(); return !!x && BANKNAMES.test(x); }
  /* what he actually says for his own accounts, so "من تيلدا" finds Telda */
  var AALIAS = { telda: ['تيلدا', 'telda'], hsbc: ['اتش اس بي سي', 'إتش إس بي سي', 'hsbc'],
    cib: ['سي اي بي', 'البنك التجاري الدولي', 'cib'], nbe: ['الاهلي', 'الأهلي', 'nbe'],
    vodafone: ['فودافون كاش', 'فودافون', 'vodafone'], cash: ['كاش', 'نقدي', 'cash'] };
  /* open the app's own add-account sheet, with the bank name filled in, instead of guessing an account */
  function addBankFlow() {
    var nm = bankFromText(S.heard);
    close();
    try {
      var tabs = document.querySelectorAll('.mt-tabs button'), i, tb = null;
      for (i = 0; i < tabs.length; i++) if (/\u0627\u0644\u062d\u0633\u0627\u0628\u0627\u062a|Accounts/.test(tabs[i].innerText || '')) tb = tabs[i];
      if (tb) tb.click();
      setTimeout(function () {
        var links = document.querySelectorAll('.mt-link'), j, l = null;
        for (j = 0; j < links.length; j++) if (/\u0623\u0636\u0641 \u062d\u0633\u0627\u0628|Add account/.test(links[j].innerText || '')) l = links[j];
        if (l) l.click();
        if (nm) mlPrefillName(nm, mlLooksBank(nm));
      }, 800);
    } catch (e2) { }
  }
  /* the name field is a controlled input inside a modal dialog, so the plain value set never reaches React's state */
  function mlVis(el) { try { var r = el.getBoundingClientRect(); if (!r.width && !r.height) return false; var cs = getComputedStyle(el); return cs.visibility !== 'hidden' && cs.display !== 'none'; } catch (e) { return false; } }
  function mlPrefillName(nm, wantBank) {
    var n = 0, stable = 0;
    var iv = setInterval(function () {
      n++;
      try {
        var scope = null, dl = document.querySelectorAll('dialog[open]'), d;
        if (dl.length) scope = dl[dl.length - 1];
        if (!scope) {
          var ds = document.querySelectorAll('.mt-dialog[open],[role="dialog"]');
          for (d = ds.length - 1; d >= 0; d--) { if (mlVis(ds[d])) { scope = ds[d]; break; } }
        }
        if (scope) {
          var ins = scope.querySelectorAll('input'), k, inp = null, first = null;
          for (k = 0; k < ins.length; k++) {
            var el = ins[k], it = String(el.getAttribute('type') || 'text').toLowerCase();
            if (it !== 'text' && it !== 'search') continue;
            if (el.disabled || el.readOnly || !mlVis(el)) continue;
            if (!first) first = el;
            var ph = String(el.placeholder || '') + ' ' + String(el.getAttribute('aria-label') || '');
            if (/\u0627\u0644\u0627\u0633\u0645|name/i.test(ph)) { inp = el; break; }
          }
          if (!inp) inp = first;
          /* a bank message should not create a cash account: pick the bank type first, then write the name */
          if (wantBank) {
            var bs = scope.querySelectorAll('button'), tb = null, bi;
            for (bi = 0; bi < bs.length; bi++) {
              var tx = String(bs[bi].innerText || '').trim();
              if (tx === '\u062d\u0633\u0627\u0628 \u0628\u0646\u0643' || /^bank account$/i.test(tx)) { tb = bs[bi]; break; }
            }
            if (tb && !tb.classList.contains('is-on')) { try { tb.click(); stable = 0; } catch (e5) { } }
          }
          if (inp) {
            if (inp.value !== nm) {
              var setv = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set;
              setv.call(inp, nm);
              inp.dispatchEvent(new Event('input', { bubbles: true }));
              inp.dispatchEvent(new Event('change', { bubbles: true }));
              stable = 0;
            } else stable++;
            if (stable >= 2 && n > 4) {
              clearInterval(iv);
              try { inp.focus(); inp.setSelectionRange(nm.length, nm.length); } catch (e4) { }
            }
          }
        }
      } catch (e) { }
      if (n > 24) clearInterval(iv);
    }, 150);
  }
  function acctFromText(text, list) {
    var n = String(text || '').toLowerCase(), best = '', bestLen = 0;
    list.forEach(function (a) {
      var keys = [String(a.name || '').toLowerCase()];
      var head = keys[0].split(' ')[0];
      (AALIAS[head] || []).forEach(function (x) { keys.push(String(x).toLowerCase()); });
      keys.forEach(function (key) { if (key && key.length > bestLen && n.indexOf(key) >= 0) { best = a.id; bestLen = key.length; } });
    });
    return best;
  }
  function understood(text) {
    var p = window.mlParse;
    if (!p) { S.res = null; S.err = t('The reader did not load. Close this and try again.', 'القارئ مش محمل. اقفل وجرب تاني.'); return paint(); }
    var r = p.parse(text, { accounts: accounts(), customCats: customCats(), today: new Date() });
    S.res = r; S.heard = text; S.err = '';
    S.amount = r.amount == null ? '' : (Math.round(r.amount * 100) / 100).toFixed(2);
    S.type = r.type || 'out';
    S.cat = r.cat || '';
    S.note = r.note || '';
    var ac = accounts(), found = '';
    for (var i = 0; i < ac.length; i++) if (String(ac[i].name) === String(r.acct)) found = ac[i].id;
    if (!found) found = acctFromText(text, ac);
    /* never fall back to the only account: a message that names no account he has must be chosen by him */
    S.acct = found;
    paint();
  }

  function start() {
    S.listening = true; S.err = ''; paint();
    var n = native();
    if (n && n.listen) {
      try {
        if (n.speechReady && n.speechReady() === 'no') {
          S.listening = false;
          S.err = t('This phone has no speech service. Typing still works.', 'الموبايل ده مفيهوش خدمة كلام. الكتابة شغالة عادي.');
          return paint();
        }
        n.listen(lang() === 'ar' ? 'ar-EG' : 'en-US');
        return;
      } catch (e) { }
    }
    var SR = window.SpeechRecognition || window.webkitSpeechRecognition;
    if (!SR) {
      S.listening = false;
      S.err = t('This browser cannot listen. Type it instead, or use the Android app.', 'المتصفح ده مش بيسمع. اكتبها، أو استخدم تطبيق الأندرويد.');
      return paint();
    }
    var rec = new SR();
    rec.lang = lang() === 'ar' ? 'ar-EG' : 'en-US';
    rec.interimResults = false;
    rec.maxAlternatives = 1;
    rec.onresult = function (e) {
      var txt = (e.results && e.results[0] && e.results[0][0] && e.results[0][0].transcript) || '';
      S.listening = false; S.rec = null;
      if (!txt.trim()) { S.err = t('Nothing was heard. Try again.', 'مفيش صوت وصل. جرب تاني.'); return paint(); }
      understood(txt.trim());
    };
    rec.onerror = function (e) {
      S.listening = false; S.rec = null;
      var code = e && e.error || '';
      S.err = code === 'not-allowed' ? t('Microphone is not allowed. Allow it in the browser, then try again.', 'الميكروفون مش مسموح. اسمح به في المتصفح وجرب تاني.')
        : code === 'no-speech' ? t('Nothing was heard. Try again.', 'مفيش صوت وصل. جرب تاني.')
          : t('The microphone stopped. Try again.', 'الميكروفون وقف. جرب تاني.');
      paint();
    };
    rec.onend = function () { if (S.listening) { S.listening = false; if (!S.res) S.err = t('Nothing was heard. Try again.', 'مفيش صوت وصل. جرب تاني.'); paint(); } };
    S.rec = rec;
    try { rec.start(); } catch (e) { S.listening = false; S.err = t('The microphone did not start. Try again.', 'الميكروفون مفتحش. جرب تاني.'); paint(); }
  }

  function save() {
    var amt = parseFloat(String(S.amount).replace(/,/g, ''));
    if (!(amt > 0)) { S.err = t('Put an amount first.', 'حط المبلغ الأول.'); return paint(); }
    if (!S.acct) { S.err = t('Pick an account first.', 'اختار حساب الأول.'); return paint(); }
    var arr = [];
    try { arr = JSON.parse(localStorage.getItem(K) || '[]'); } catch (e) { arr = []; }
    if (!Array.isArray(arr)) arr = [];
    var mx = 0;
    arr.forEach(function (e) { if (Array.isArray(e) && (+e[0] || 0) > mx) mx = +e[0]; });
    var d = (S.res && S.res.date ? S.res.date : (S.photo && S.photo.date ? S.photo.date : todayISO())).replace(/-/g, '');
    var row = [mx + 1, d, S.type === 'in' ? 1 : 0, Math.round(amt * 100), S.cat || 'other', +S.acct || 0, String(S.note || '').slice(0, 140), 0, String(S.merchant || '').slice(0, 60), nowHM(), ''];
    arr.push(row);
    localStorage.setItem(K, JSON.stringify(arr));
    if (S.photo && S.photo.data) attachTo(row[0], S.photo.data);
    else if (pendingImg) { var pi = pendingImg; pendingImg = null; attachTo(row[0], pi); }
    localStorage.setItem('ml:dirty', '1');
    close();
    /* apply the saved entry in place: the app re-reads its stored lists on this event, no page reload */
    try { window.dispatchEvent(new Event('ml:applied')); } catch (e) { location.reload(); return; }
    /* the old reload landed on Home: leave the add page the same way, with its own back button */
    var back = document.querySelector('.mt-page.is-on .mt-page-btn:not(.is-confirm)');
    if (!back) { location.reload(); return; }
    try { back.click(); } catch (e) { location.reload(); return; }
    toast(t('Saved', 'اتسجل'));
  }

  function open() { S = { open: true, listening: false, heard: '', res: null, amount: '', cat: '', acct: '', note: '', merchant: '', type: 'out', err: '', photo: null, busy: false }; paint(); }
  function close() {
    try { if (S.rec) S.rec.stop(); } catch (e) { }
    S.open = false; S.listening = false;
    var sc = document.getElementById('mlv-sc'); if (sc) sc.classList.remove('on');
  }

  /* In the app the button is always there: if the phone cannot hear, the sheet says why, which is better
     than a button that silently never appears. On the web it only appears where the browser can listen. */
  function canListen() {
    var n = native();
    if (n && n.listen) return true;
    return !!(window.SpeechRecognition || window.webkitSpeechRecognition);
  }
  /* the mic lives inside the add-transaction screen, right under the amount:
     another way to enter the transaction, never a thing floating over Home */
  function addPage() {
    var pages = document.querySelectorAll('.mt-page.is-on'), i;
    for (i = 0; i < pages.length; i++) if (pages[i].querySelector('.mt-bigamt')) return pages[i];
    return null;
  }
  function attachInline() {
    var page = addPage();
    var loose = document.querySelectorAll('.mlv-inline'), i;
    for (i = 0; i < loose.length; i++) if (!page || !page.contains(loose[i])) { if (loose[i].parentNode) loose[i].parentNode.removeChild(loose[i]); }
    if (!page) return;
    if (page.querySelector('.mlv-inline')) return;
    if (!canListen()) return;
    var body = page.querySelector('.mt-page-body');
    if (!body) return;
    var b = el('button', 'mlv-inline'); b.type = 'button';
    b.innerHTML = micSvg() + '<span>' + t('Say it out loud', 'قولها بالكلام') + '</span>';
    b.addEventListener('click', function (e) { e.preventDefault(); e.stopPropagation(); open(); });
    var ph = el('button', 'mlv-inline mlv-inline-2'); ph.type = 'button';
    ph.innerHTML = camSvg() + '<span>' + t('Photo of the receipt', 'صورة الفاتورة') + '</span>';
    ph.addEventListener('click', function (e) { e.preventDefault(); e.stopPropagation(); pickPhoto(); });
    var at = el('button', 'mlv-inline mlv-inline-3'); at.type = 'button';
    at.innerHTML = '<span>' + t('Attach a photo without reading it', 'إرفاق صورة من غير قراءة') + '</span>';
    at.addEventListener('click', function (e) { e.preventDefault(); e.stopPropagation(); pickAttach(); });
    var hint = page.querySelector('.mt-bigamt-hint');
    if (hint && hint.parentNode === body) { body.insertBefore(b, hint.nextSibling); body.insertBefore(ph, b.nextSibling); body.insertBefore(at, ph.nextSibling); }
    else { var amt = page.querySelector('.mt-bigamt'); if (amt && amt.parentNode === body) body.insertBefore(b, amt.nextSibling); else body.insertBefore(b, body.firstChild); }
  }

  /* a photo of a receipt: upscale anything small, read it on the server, land in the same check sheet */
  var PHOTO_MIN = 900;
  function fileInput() {
    var inp = document.getElementById('mlv-file');
    if (!inp) {
      inp = el('input'); inp.type = 'file'; inp.accept = 'image/*'; inp.id = 'mlv-file';
      inp.setAttribute('capture', 'environment');
      inp.style.cssText = 'position:fixed;left:-9999px;top:0;width:1px;height:1px;opacity:0';
      inp.addEventListener('change', function () {
        var f = inp.files && inp.files[0]; try { inp.value = ''; } catch (e) { }
        if (!f) return;
        if (inp.__attach) { inp.__attach = 0; attachOnly(f); return; }
        readPhoto(f);
      });
      document.body.appendChild(inp);
    }
    return inp;
  }
  function pickPhoto() { fileInput().click(); }
  function readPhoto(file) {
    S = { open: true, listening: false, heard: '', res: null, amount: '', cat: '', acct: '', note: '', merchant: '', type: 'out', err: '', photo: null, busy: true };
    paint();
    var fr = new FileReader();
    fr.onload = function () { upscale(String(fr.result), sendPhoto); };
    fr.onerror = function () { S.busy = false; S.photo = { confidence: 'none' }; S.err = t('That photo could not be opened. Type it in.', 'مش قادر أفتح الصورة دي. اكتبها انت.'); paint(); };
    fr.readAsDataURL(file);
  }
  function attachOnly(file) {
    var fr = new FileReader();
    fr.onload = function () {
      pendingImg = String(fr.result);
      toast(t('The photo will be attached to the entry you save', 'الصورة هتترفق بالحركة اللي هتسجلها'));
    };
    fr.onerror = function () { toast(t('That photo could not be opened.', 'مش قادر أفتح الصورة دي.')); };
    fr.readAsDataURL(file);
  }
  /* a receipt shot under 900px on the long side is too small to read: scale it up before it goes */
  function upscale(dataUrl, cb) {
    var img = new Image();
    img.onload = function () {
      var w = img.naturalWidth || img.width, h = img.naturalHeight || img.height, long = Math.max(w, h), sc = 1;
      if (long > 0 && long < PHOTO_MIN) sc = Math.min(3, 1350 / long);
      if (sc <= 1.02) return cb(dataUrl);
      try {
        var c = document.createElement('canvas'); c.width = Math.round(w * sc); c.height = Math.round(h * sc);
        var x = c.getContext('2d'); x.imageSmoothingEnabled = true; if ('imageSmoothingQuality' in x) x.imageSmoothingQuality = 'high';
        x.drawImage(img, 0, 0, c.width, c.height);
        cb(c.toDataURL('image/jpeg', 0.92));
      } catch (e) { cb(dataUrl); }
    };
    img.onerror = function () { cb(dataUrl); };
    img.src = dataUrl;
  }
  function sendPhoto(url) {
    var tk = null; try { tk = localStorage.getItem('ml:token'); } catch (e) { }
    fetch('/api/receipt', { method: 'POST', headers: { 'content-type': 'application/json', Authorization: 'Bearer ' + tk }, body: JSON.stringify({ image: url }) })
      .then(function (r) { return r.json().catch(function () { return {}; }).then(function (j) { return { s: r.status, j: j || {} }; }); })
      .then(function (o) {
        S.busy = false; var j = o.j || {};
        if (o.s === 200 && j.ok) {
          S.amount = (Math.round(j.total * 100) / 100).toFixed(2);
          S.merchant = j.merchant || '';
          S.note = j.merchant || '';
          S.photo = { confidence: j.confidence || 'low', date: j.date || null, data: url };
          S.heard = t('Read from the photo', 'مقروءة من الصورة');
          S.err = '';
        } else {
          S.photo = { confidence: 'none' };
          S.heard = t('From the photo', 'من الصورة');
          S.err = j.error === 'limit' ? t('The photo reader reached today\'s limit. Type it in.', 'قارئ الصور وصل لحد النهارده. اكتبها انت.')
            : j.error === 'ai_quota' ? t('The photo reader is out of quota today. Type it in.', 'قارئ الصور خلص رصيده النهارده. اكتبها انت.')
              : j.error === 'ai_unavailable' ? t('Photo reading is off right now. Type it in.', 'قراءة الصور مقفولة دلوقتي. اكتبها انت.')
                : j.reason === 'no_total' ? t('I could not read the total. Type it in.', 'مش قادر أقرا الإجمالي. اكتبه انت.')
                  : j.reason === 'unreadable' ? t('I could not read this photo. Type it in.', 'مش قادر أقرا الصورة دي. اكتبها انت.')
                    : t('The photo did not go through. Type it in.', 'الصورة مبعتتش. اكتبها انت.');
        }
        paint();
      })
      .catch(function () { S.busy = false; S.photo = { confidence: 'none' }; S.err = t('No connection. Type it in.', 'مفيش نت. اكتبها انت.'); paint(); });
  }

  /* receipts stay with the entry: the image goes to KV under a short key, the entry id points at it */
  function rk() { var c = 'abcdefghijkmnpqrstuvwxyz23456789', o = ''; for (var i = 0; i < 12; i++) o += c[Math.floor(Math.random() * c.length)]; return o; }
  function tk() { try { return localStorage.getItem('ml:token') || ''; } catch (e) { return ''; } }
  function rcptMap() { try { var m = JSON.parse(localStorage.getItem('ml:rcptmap') || '{}'); return m && typeof m === 'object' ? m : {}; } catch (e) { return {}; } }
  function saveRcptMap(m) {
    try { localStorage.setItem('ml:rcptmap', JSON.stringify(m)); } catch (e) { }
    try { fetch('/api/rcpt', { method: 'PUT', keepalive: true, headers: { 'content-type': 'application/json', Authorization: 'Bearer ' + tk() }, body: JSON.stringify({ map: m }) }); } catch (e) { }
  }
  function shrink(dataUrl, max, cb) {
    var img = new Image();
    img.onload = function () {
      var w = img.naturalWidth || img.width, h = img.naturalHeight || img.height, long = Math.max(w, h);
      if (!long || long <= max) return cb(dataUrl);
      var sc = max / long;
      try {
        var c = document.createElement('canvas'); c.width = Math.round(w * sc); c.height = Math.round(h * sc);
        var x = c.getContext('2d'); x.imageSmoothingEnabled = true; if ('imageSmoothingQuality' in x) x.imageSmoothingQuality = 'high';
        x.drawImage(img, 0, 0, c.width, c.height); cb(c.toDataURL('image/jpeg', 0.86));
      } catch (e) { cb(dataUrl); }
    };
    img.onerror = function () { cb(dataUrl); };
    img.src = dataUrl;
  }
  function attachTo(id, dataUrl) {
    if (!id || !dataUrl) return;
    shrink(dataUrl, 1200, function (small) {
      var k = rk(), m = rcptMap();
      m[String(id)] = { k: k, w: Date.now() };
      saveRcptMap(m);
      try {
        fetch('/api/rcpt', { method: 'PUT', keepalive: true, headers: { 'content-type': 'application/json', Authorization: 'Bearer ' + tk() }, body: JSON.stringify({ k: k, data: small }) })
          .then(function () { toast(t('Receipt saved with the entry', 'الفاتورة اتحفظت مع الحركة')); })
          .catch(function () { toast(t('Receipt kept on this phone', 'الفاتورة محفوظة على الموبايل')); });
      } catch (e) { }
    });
  }
  var toastEl = null, toastT = 0;
  function toast(msg) {
    if (!msg) return;
    if (!toastEl) { toastEl = el('div', 'mlv-toast'); document.body.appendChild(toastEl); }
    mlvTok(toastEl);
    toastEl.classList.remove('acts');
    toastEl.textContent = msg; toastEl.classList.add('on');
    clearTimeout(toastT); toastT = setTimeout(function () { toastEl.classList.remove('on'); }, 2600);
  }
  /* a toast that also carries actions, e.g. the saved export */
  function toastActions(msg, actions) {
    if (!msg) return;
    if (!toastEl) { toastEl = el('div', 'mlv-toast'); document.body.appendChild(toastEl); }
    mlvTok(toastEl);
    toastEl.textContent = '';
    toastEl.classList.add('acts');
    var line = el('div', 'mlv-tline'); line.textContent = msg; toastEl.appendChild(line);
    var row = el('div', 'mlv-trow');
    actions.forEach(function (a) {
      var b = el('button', 'mlv-tb'); b.type = 'button'; b.textContent = a.label;
      b.addEventListener('click', function () { toastEl.classList.remove('on', 'acts'); try { a.fn(); } catch (e) { } });
      row.appendChild(b);
    });
    toastEl.appendChild(row);
    toastEl.classList.add('on');
    clearTimeout(toastT); toastT = setTimeout(function () { toastEl.classList.remove('on'); }, 7000);
  }
  /* the saved-file screen: one title and exactly two actions */
  function savedSheet(title, fileName, acts) {
    var old = document.getElementById('mlv-saved'); if (old && old.parentNode) old.parentNode.removeChild(old);
    var ov = el('div', 'mlv-saved'); ov.id = 'mlv-saved'; ov.setAttribute('role', 'dialog'); ov.setAttribute('aria-label', title);
    var card = el('div', 'mlv-svc');
    var ck = el('div', 'mlv-svk'); ck.innerHTML = '<svg viewBox="0 0 24 24"><path d="M5 12.5l4.2 4.2L19 7"/></svg>'; card.appendChild(ck);
    var h = el('div', 'mlv-svt'); h.textContent = title; card.appendChild(h);
    var n = el('div', 'mlv-svn'); n.textContent = fileName; card.appendChild(n);
    var row = el('div', 'mlv-svr');
    function close() { ov.classList.remove('on'); setTimeout(function () { if (ov.parentNode) ov.parentNode.removeChild(ov); }, 220); }
    acts.forEach(function (a, i) {
      var b = el('button', 'mlv-svb' + (i === 0 ? ' first' : '')); b.type = 'button'; b.textContent = a.label;
      b.addEventListener('click', function () { try { a.fn(); } catch (e) { } });
      row.appendChild(b);
    });
    card.appendChild(row); ov.appendChild(card);
    ov.addEventListener('click', function (e) { if (e.target === ov) close(); });
    mlvTok(ov);
    document.body.appendChild(ov);
    requestAnimationFrame(function () { ov.classList.add('on'); });
  }
  /* attach a photo without reading it: it rides along with the next entry saved from this screen */
  var pendingImg = null, pendingBase = 0;
  function pickAttach() {
    try { pendingBase = maxEntryId(); } catch (e) { pendingBase = 0; }
    var inp = fileInput();
    inp.__attach = 1;
    inp.click();
  }
  function maxEntryId() {
    var a = []; try { a = JSON.parse(localStorage.getItem(K) || '[]'); } catch (e) { }
    var mx = 0; (Array.isArray(a) ? a : []).forEach(function (e) { if (Array.isArray(e) && (+e[0] || 0) > mx) mx = +e[0]; });
    return mx;
  }
  setInterval(function () {
    if (!pendingImg) return;
    var mx = maxEntryId();
    if (mx > pendingBase) { var img = pendingImg; pendingImg = null; attachTo(mx, img); }
  }, 1200);

  /* a receipt that is attached has to be visible on the row, and tapping the row has to open it */
  function entriesArr() { try { var a = JSON.parse(localStorage.getItem(K) || '[]'); return Array.isArray(a) ? a : []; } catch (e) { return []; } }
  function rowEntry(row) {
    var nameEl = row.querySelector('.mt-row-name');
    var name = nameEl ? String(nameEl.textContent || '').trim() : '';
    var txt = String(row.textContent || '');
    var nums = (txt.match(/[\d][\d,]*(?:\.\d+)?/g) || []).map(function (x) { return x.replace(/,/g, ''); });
    var hit = null, n = 0;
    entriesArr().forEach(function (e) {
      if (!Array.isArray(e)) return;
      var nm = String(e[8] || e[6] || '').trim();
      if (nm && name && nm !== name) return;
      var v = Math.abs(+e[3] || 0) / 100, a = v.toFixed(0), b = v.toFixed(2);
      if (nums.indexOf(a) < 0 && nums.indexOf(b) < 0) return;
      hit = e; n++;
    });
    return n === 1 ? hit : null;
  }
  function showImage(id) {
    var m = rcptMap(), rec = m[String(id)];
    if (!rec) return;
    var old = document.getElementById('mlr-view'); if (old) old.parentNode.removeChild(old);
    var box = el('div', 'mlr-view'); box.id = 'mlr-view';
    box.innerHTML = '<div class="mlr-view-in"><img alt="" src=""><button type="button" class="mlr-x" aria-label="' + t('Close', 'قفل') + '">&times;</button></div>';
    mlvTok(box);
    document.body.appendChild(box);
    var img = box.querySelector('img');
    box.querySelector('.mlr-x').addEventListener('click', function () { if (box.parentNode) box.parentNode.removeChild(box); });
    box.addEventListener('click', function (e) { if (e.target === box) { if (box.parentNode) box.parentNode.removeChild(box); } });
    var tkv = tk();
    fetch('/api/rcpt?k=' + encodeURIComponent(rec.k), { headers: { Authorization: 'Bearer ' + tkv } })
      .then(function (r) { return r.json(); })
      .then(function (j) { if (j && j.data) img.src = j.data; else box.querySelector('.mlr-view-in').appendChild(el('p', 'mlr-err', t('The image did not load.', 'الصورة ماجاتش.'))); })
      .catch(function () { box.querySelector('.mlr-view-in').appendChild(el('p', 'mlr-err', t('No connection.', 'مفيش نت.'))); });
  }
  function decorateRows() {
    var m = rcptMap();
    var rows = document.querySelectorAll('.mt-rows .mt-row');
    for (var i = 0; i < rows.length; i++) {
      var row = rows[i];
      if (row.getAttribute('data-mlr') === '1') continue;
      var e = rowEntry(row);
      if (!e || !m[String(e[0])]) continue;
      row.setAttribute('data-mlr', '1');
      var main = row.querySelector('.mt-row-main');
      if (main) {
        var badge = el('span', 'mlr-badge');
        badge.innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M4 8.5h3l1.5-2h7L17 8.5h3a1.5 1.5 0 0 1 1.5 1.5v8A1.5 1.5 0 0 1 20 19.5H4A1.5 1.5 0 0 1 2.5 18v-8A1.5 1.5 0 0 1 4 8.5z"/><circle cx="12" cy="13.5" r="3.4"/></svg>';
        var nameEl = main.querySelector('.mt-row-name');
        if (nameEl) nameEl.appendChild(badge);
        else main.insertBefore(badge, main.firstChild);
      }
      (function (id) {
        row.addEventListener('click', function (ev) { ev.preventDefault(); ev.stopPropagation(); showImage(id); }, true);
      })(e[0]);
    }
  }

  /* the phone hands the words back here */
  window.mlVoiceResult = function (text) { S.listening = false; if (!String(text || '').trim()) { S.err = t('Nothing was heard. Try again.', 'مفيش صوت وصل. جرب تاني.'); return paint(); } understood(String(text).trim()); };
  window.mlVoiceError = function (code) {
    S.listening = false;
    var c = String(code || '');
    S.err = c === 'permission' ? t('Microphone is not allowed. Allow it in the app settings, then try again.', 'الميكروفون مش مسموح. اسمح به في إعدادات التطبيق وجرب تاني.')
      : c === 'empty' ? t('Nothing was heard. Try again.', 'مفيش صوت وصل. جرب تاني.')
        : c === 'busy' ? t('The microphone is busy. Try again in a moment.', 'الميكروفون مشغول. جرب بعد لحظة.')
          : c === 'noengine' ? t('This phone has no speech service. Typing still works.', 'الموبايل ده مفيهوش خدمة كلام. الكتابة شغالة عادي.')
            : t('The microphone stopped. Try again.', 'الميكروفون وقف. جرب تاني.');
    paint();
  };
  window.mlVoice = { open: open, close: close, demo: function (text) { open(); understood(text); } };
  window.mlPhoto = { pick: pickPhoto, feed: function (j) { S = { open: true, listening: false, heard: '', res: null, amount: '', cat: '', acct: '', note: '', merchant: '', type: 'out', err: '', photo: null, busy: false }; S.busy = false; S.photo = { confidence: j.confidence, date: j.date || null }; S.amount = (Math.round(j.total * 100) / 100).toFixed(2); S.merchant = j.merchant || ''; S.note = j.merchant || ''; S.heard = t('Read from the photo', 'مقروءة من الصورة'); paint(); } };

  ensureCss();
  setInterval(attachInline, 600);
  setInterval(decorateRows, 700)
/* Biggest entries follows the chart toggle: only the selected side's rows, in the app's own order and
   with the app's own icons. Nothing is rebuilt, rows are only shown or hidden. */
function anBigFilter(){
  try{
    var cards=document.querySelectorAll('.mt-analysis .mlan-oldbig'), i, j;
    var seg=document.querySelector('.mt-analysis .mlan-card .mt-seg .mt-seg-btn.is-on');
    var on=seg?String(seg.textContent||'').trim():'';
    var inc=/^(الدخل|Income)$/.test(on);
    for(i=0;i<cards.length;i++){
      var rows=cards[i].querySelectorAll('.mt-row');
      for(j=0;j<rows.length;j++){
        var amt=rows[j].querySelector('.mt-row-amt');
        var isIn=!!(amt&&amt.classList.contains('is-in'));
        rows[j].style.display=(isIn===inc)?'':'none';
      }
    }
  }catch(e){}
}
setInterval(anBigFilter, 700); anBigFilter();;
/* Dates in rows and captions follow the page language. The app formats a date string once, when the
   screen mounts, so switching language while a screen is open leaves that screen's dates in the old
   language until it is reopened. This pass keeps the rendered text in the page's language, using the
   app's own weekday and month words and leaving the numerals alone. Display only: no entry, setting
   or stored value is read differently or written. */
var AND_WD = {en:["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"], ar:["الأحد", "الاتنين", "التلات", "الأربع", "الخميس", "الجمعة", "السبت"]};
var AND_MO = {en:["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"], ar:["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]};
var AND_MS = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
function andDateish(t, to){
  var s = String(t || '').trim(), i;
  if (!s) return false;
  if (/[0-9]/.test(s)) return true;
  if (s.length > 12) return false;
  if (to === 'ar') {
    for (i = 0; i < 12; i++) if (s === AND_MO.en[i] || s === AND_MS[i]) return true;
    for (i = 0; i < 7; i++) if (s === AND_WD.en[i]) return true;
  } else {
    for (i = 0; i < 12; i++) if (s === AND_MO.ar[i]) return true;
    for (i = 0; i < 7; i++) if (s === AND_WD.ar[i]) return true;
  }
  return false;
}
function andFix(t, to){
  var s = String(t || ''), i;
  if (to === 'ar') {
    for (i = 0; i < 7; i++) s = s.replace(new RegExp('\\b' + AND_WD.en[i] + '(?:day)?\\b', 'g'), AND_WD.ar[i]);
    for (i = 0; i < 12; i++) s = s.replace(new RegExp('\\b(?:' + AND_MO.en[i] + '|' + AND_MS[i] + ')\\b', 'g'), AND_MO.ar[i]);
  } else {
    for (i = 0; i < 7; i++) s = s.split(AND_WD.ar[i]).join(AND_WD.en[i]);
    for (i = 0; i < 12; i++) s = s.split(AND_MO.ar[i]).join(AND_MO.en[i]);
  }
  return s;
}
function anDatePass(){
  try{
    var root = document.querySelector('.mt-root');
    if (!root) return;
    var to = lang() === 'ar' ? 'ar' : 'en';
    var w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT, null, false), n, p, tag, tx, list = [], i;
    while ((n = w.nextNode())) {
      p = n.parentElement;
      if (!p) continue;
      tag = p.tagName;
      if (tag === 'SCRIPT' || tag === 'STYLE' || tag === 'TEXTAREA' || tag === 'INPUT') continue;
      if (p.classList && p.classList.contains('mt-row-meta')) continue;
      tx = n.nodeValue;
      if (!tx || tx.length > 80) continue;
      if (to === 'ar' ? !/[A-Za-z]{3}/.test(tx) : !/[\u0600-\u06FF]{2}/.test(tx)) continue;
      if (!andDateish(tx, to)) continue;
      list.push(n);
    }
    for (i = 0; i < list.length; i++) {
      tx = list[i].nodeValue;
      var nx = andFix(tx, to);
      if (nx !== tx) list[i].nodeValue = nx;
    }
  }catch(e){}
}
setInterval(anDatePass, 900); anDatePass();

  /* profile tiles: no App icon button, and Sync does the real sync and says what happened */
  function doSync(tile) {
    var lab = tile.querySelector('span:last-child') || tile;
    var orig = lab.textContent;
    if (window.__mlSyncBusy) { toast(t('A sync is already running.', 'في مزامنة شغالة بالفعل.')); return; }
    var tkv = tk();
    if (!tkv) { toast(t('Sign in first, then sync.', 'سجل دخول الأول وبعدين زامن.')); return; }
    window.__mlSyncBusy = true;
    var dirty0 = !!localStorage.getItem('ml:dirty');
    lab.textContent = dirty0 ? t('Saving…', 'بحفظ…') : t('Checking…', 'بشيك…');
    var done = false, t0 = Date.now();
    function finish(msg, short) {
      if (done) return; done = true; clearInterval(iv);
      window.__mlSyncBusy = false;
      lab.textContent = short || orig;
      toast(msg);
      setTimeout(function () { if (lab.textContent === (short || orig)) lab.textContent = orig; }, 2400);
    }
    try { window.dispatchEvent(new Event('online')); } catch (e) { }
    var iv = setInterval(function () {
      var dirty = !!localStorage.getItem('ml:dirty'), dt = Date.now() - t0;
      if (dirty0 && !dirty) return finish(t('Changes saved to the cloud.', 'التغييرات اتحفظت في السحابة.'), t('Saved', 'اتحفظ'));
      if (!dirty0 && dt > 3200) return finish(t('Everything is up to date.', 'كل حاجة متزامنة، مفيش جديد.'), t('Up to date', 'متزامن'));
      if (dt > 14000) return finish(dirty ? t('Still uploading. It finishes on its own.', 'لسه بيرفع. هيكمل لوحده.') : t('The check took long. It finishes on its own.', 'الشيك خد وقت. هيكمل لوحده.'), t('Still working', 'لسه شغال'));
    }, 350);
  }
  /* Export writes a real .csv file: the native share sheet where the platform has one,
     a normal download otherwise. No wall of text on screen. */
  function csvCell(v) { var s2 = String(v == null ? '' : v); return /[",\n]/.test(s2) ? '"' + s2.replace(/"/g, '""') + '"' : s2; }
  function catNameOf(id) { return buName(id); }
  function csvBuild() {
    var accts = accounts(), amap = {};
    accts.forEach(function (a) { amap[a.id] = a.name; });
    var typeName = { 0: 'expense', 1: 'income', 2: 'transfer' };
    var rows = entriesArr().slice().sort(function (a, b) {
      return String(a[1] || '').localeCompare(String(b[1] || '')) || String(a[9] || '').localeCompare(String(b[9] || ''));
    });
    var out = ['date,type,category,account,to_account,amount_egp,note,merchant,time,tags'];
    rows.forEach(function (e) {
      if (!Array.isArray(e)) return;
      var d = String(e[1] || '');
      var date = d.length === 8 ? d.slice(0, 4) + '-' + d.slice(4, 6) + '-' + d.slice(6, 8) : d;
      out.push([date, typeName[+e[2] || 0] || 'expense', catNameOf(String(e[4] || 'other')), amap[+e[5]] || '', amap[+e[7]] || '',
        ((+e[3] || 0) / 100).toFixed(2), String(e[6] || ''), String(e[8] || ''), String(e[9] || ''), String(e[10] || '')].map(csvCell).join(','));
    });
    return { text: out.join('\n') + '\n', rows: rows.length };
  }
  function doExport() {
    var c = csvBuild();
    if (!c.rows) { toast(t('There is nothing to export yet.', 'مفيش بيانات تتصدّر لسه.')); return; }
    var name = 'moneyday-' + todayISO() + '.csv';
    var text = '\ufeff' + c.text;
    var saved = t('Saved', 'تم الحفظ');
    /* In the app: hand the finished CSV to the phone so it lands in Downloads. */
    try {
      if (window.MoneydayNative && typeof MoneydayNative.saveCsv === 'function') {
        var r = String(MoneydayNative.saveCsv(name, text) || '');
        if (r.indexOf('ok:') === 0) {
          var uri = r.slice(3);
          var acts = [];
          if (/^content:/i.test(uri)) {
            if (typeof MoneydayNative.shareCsv === 'function') acts.push({ label: t('Share', 'مشاركة'), fn: function () { MoneydayNative.shareCsv(uri); } });
            if (typeof MoneydayNative.openCsv === 'function') acts.push({ label: t('View file', 'عرض الملف'), fn: function () { MoneydayNative.openCsv(uri); } });
          }
          if (acts.length) { savedSheet(saved, name, acts); return; }
          toast(saved); return;
        }
      }
    } catch (e) { }
    /* In the browser: a normal download. */
    var blob = new Blob([text], { type: 'text/csv;charset=utf-8' });
    var url = URL.createObjectURL(blob);
    var a = document.createElement('a');
    a.href = url; a.download = name; a.rel = 'noopener';
    document.body.appendChild(a);
    try { a.click(); } catch (e) { }
    setTimeout(function () { if (a.parentNode) a.parentNode.removeChild(a); URL.revokeObjectURL(url); }, 4000);
    toast(saved);
  }
  /* the app's own Settings row ("عرض CSV") now does the same file export, in both languages */
  document.addEventListener('click', function (ev) {
    var b = ev.target && ev.target.closest ? ev.target.closest('.mlsl') : null;
    if (!b) return;
    if (!/^(عرض CSV|Show CSV)$/.test(String(b.textContent || '').trim())) return;
    ev.preventDefault(); ev.stopPropagation();
    doExport();
  }, true);
  function exportTile(tl) {
    var nb = tl.cloneNode(true);
    nb.setAttribute('data-mlexport', '1');
    var ic = nb.querySelector('.mlgic');
    if (ic) ic.innerHTML = '<svg viewBox="0 0 24 24"><path d="M12 15.4V4.8"/><path d="M8.4 8.2L12 4.6l3.6 3.6"/><path d="M5 19h14"/></svg>';
    var lab = nb.querySelector('span:last-child');
    if (lab) lab.textContent = t('Export', 'تصدير');
    nb.addEventListener('click', function (ev) { ev.preventDefault(); ev.stopPropagation(); doExport(); }, true);
    return nb;
  }
  function decorateTiles() {
    var tiles = document.querySelectorAll('.mlgtile');
    for (var i = 0; i < tiles.length; i++) {
      var tl = tiles[i], txt = String(tl.textContent || '').trim();
      if (/^(App icon|الأيقونة)$/.test(txt)) {
        if (tl.parentNode) tl.parentNode.replaceChild(exportTile(tl), tl);
        continue;
      }
      if (/^(Sync|مزامنة)$/.test(txt) && tl.getAttribute('data-mlsync') !== '1') {
        tl.setAttribute('data-mlsync', '1');
        tl.addEventListener('click', function (ev) { ev.preventDefault(); ev.stopPropagation(); doSync(this); }, true);
      }
    }
  }
  setInterval(decorateTiles, 500);
  /* The app's own settings and export path looks the Options button up by its English
     label, so in Arabic it found nothing and Export did nothing at all. Keep the English
     label on the button so the app's own rows (Export, storage, language) work in Arabic. */
  function fixOptionsLabel() {
    var b = document.querySelector('.mt-iconbtn[aria-label="\u062e\u064a\u0627\u0631\u0627\u062a"]');
    if (b) b.setAttribute('aria-label', 'Options');
  }
  setInterval(fixOptionsLabel, 400);
  /* the tile pass runs the moment the profile re-renders, so no frame shows the old tile */
  var profObs = null, profNode = null;
  setInterval(function () {
    var p = document.getElementById('mlprof');
    if (!p) { profNode = null; return; }
    if (p === profNode) return;
    profNode = p;
    if (profObs) profObs.disconnect();
    profObs = new MutationObserver(function () { decorateTiles(); });
    profObs.observe(p, { childList: true, subtree: true });
    decorateTiles();
  }, 400);

  /* Home card: balance first, then days left and what that allows per day. The numbers are read from the app's own card. */
  var MON_EN = ['january', 'february', 'march', 'april', 'may', 'june', 'july', 'august', 'september', 'october', 'november', 'december'];
  var MON_AR = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
  function viewedMonth() {
    var mb = document.querySelector('.mt-monthbar'); if (!mb) return null;
    var tx = String(mb.textContent || '').toLowerCase(), y = (tx.match(/(20\d\d)/) || [])[1], m = -1, i;
    for (i = 0; i < 12; i++) if (tx.indexOf(MON_EN[i]) >= 0 || tx.indexOf(MON_AR[i]) >= 0) { m = i; break; }
    return (y && m >= 0) ? { y: +y, m: m } : null;
  }
  function heroCard() {
    var h = document.querySelector('.mt-hero'); if (!h) return;
    var bal = h.querySelector('.mt-hero-balance'); if (!bal) return;
    var sp = bal.querySelector('span[dir]'), txt = sp ? String(sp.textContent || '').trim() : '';
    var cur = h.querySelector('.mt-hero-cur'), curTx = cur ? String(cur.textContent || '').trim() : t('EGP', 'ج.م');
    var num = parseFloat(txt.replace(/,/g, '').replace(/[−–]/g, '-'));
    if (!txt || isNaN(num)) { h.classList.remove('mlh-on'); var o = h.querySelector('.mlh'); if (o) o.parentNode.removeChild(o); return; }
    var now = new Date(), S = mls(), vm = viewedMonth(), cm = vm && vm.y === now.getFullYear() && vm.m === now.getMonth();
    var dim = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate(), day = now.getDate(), left = dim - day, rng = '';
    if (S > 1) {
      var sy = now.getFullYear(), sm = now.getMonth(); if (day < S) { sm -= 1; if (sm < 0) { sm = 11; sy -= 1; } }
      var st = Date.UTC(sy, sm, S), en = Date.UTC(sy, sm + 1, S), td = Date.UTC(now.getFullYear(), now.getMonth(), day);
      dim = Math.round((en - st) / 864e5); day = Math.round((td - st) / 864e5) + 1; left = dim - day;
      var ck = sy + '-' + (sm + 1 < 10 ? '0' : '') + (sm + 1);
      rng = window.__mlus ? window.__mlus(ck, lang()) : '';
      var mb = document.querySelector('.mt-monthbar');
      cm = !!(mb && rng && String(mb.textContent || '').indexOf(rng) >= 0);
    }
    var line = '', bar = '';
    if (cm) {
      var per = left > 0 && num > 0 ? Math.round(num / left) : 0, pct = Math.round(day / dim * 1000) / 10;
      var mName = lang() === 'ar' ? MON_AR[now.getMonth()] : ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][now.getMonth()];
      if (left <= 0) line = t('Last day of the month', 'آخر يوم في الشهر');
      else if (num <= 0) line = t(left + ' days left this month, nothing left to spend', 'فاضل ' + left + ' يوم في الشهر، مفيش رصيد تصرفه');
      else line = t(left + ' days left this month, ' + per + ' ' + curTx + ' a day', 'فاضل ' + left + ' يوم في الشهر، ' + per + ' ' + curTx + ' في اليوم');
      bar = '<div class="mlh-bar"></div><div class="mlh-bw"><i style="width:' + pct + '%"></i></div><div class="mlh-s"><span>' + t('Day ' + day + ' of ' + dim, 'اليوم ' + day + ' من ' + dim) + '</span><span>' + (S > 1 ? esc(rng) : t(mName + ' ' + dim, dim + ' ' + mName)) + '</span></div>';
    }
    var pv = priv();
    if (pv) { txt = '\u2022\u2022\u2022\u2022'; line = line.replace(/\d+(?= (?:EGP|\u062c\.\u0645|[^\s]+) (?:a day|\u0641\u064a \u0627\u0644\u064a\u0648\u0645))/, '\u2022\u2022\u2022\u2022'); }
    var eye = '<button type="button" class="mlh-eye" data-mlpriv="1" aria-pressed="' + (pv ? 'true' : 'false') + '" aria-label="' + esc(pv ? t('Show amounts', 'إظهار المبالغ') : t('Hide amounts', 'إخفاء المبالغ')) + '">' + (pv
      ? '<svg viewBox="0 0 24 24"><path d="M3 3l18 18"/><path d="M10.6 6.2A9.8 9.8 0 0 1 12 6c5 0 8.4 4.2 9.4 6-.4.8-1.3 2.1-2.7 3.3"/><path d="M6.5 7.6C4.4 9 3.2 10.9 2.6 12c1 1.8 4.4 6 9.4 6 1.4 0 2.7-.3 3.8-.8"/><path d="M9.9 10a3 3 0 0 0 4.1 4.1"/></svg>'
      : '<svg viewBox="0 0 24 24"><path d="M2.6 12C3.6 10.2 7 6 12 6s8.4 4.2 9.4 6c-1 1.8-4.4 6-9.4 6S3.6 13.8 2.6 12z"/><circle cx="12" cy="12" r="3"/></svg>') + '</button>';
    var html = eye + '<div class="mlh-k">' + t('Balance', 'الرصيد') + '</div><div class="mlh-v"><b>' + esc(txt) + '</b><i>' + esc(curTx) + '</i></div>' + (line ? '<div class="mlh-l">' + esc(line) + '</div>' : '') + bar;
    var me = h.querySelector('.mlh');
    if (!me) { me = el('div', 'mlh'); h.appendChild(me); }
    if (me.getAttribute('data-k') !== html) { me.setAttribute('data-k', html); me.innerHTML = html; }
    h.classList.add('mlh-on');
  }
  function mls() { try { return window.MLS ? window.MLS() : 25; } catch (e) { return 25; } }
  var cyT = 0;
  function cyCss() {
    if (document.getElementById('mlcy-css')) return;
    var c = document.createElement('style'); c.id = 'mlcy-css';
    c.textContent = '.mlcy{display:flex;align-items:center;justify-content:space-between;gap:12px;padding:2px 0}.mlcy-s{display:flex;align-items:center;gap:6px;direction:ltr}'
      + '.mlcy-s button{width:38px;height:38px;border-radius:12px;border:1px solid var(--mt-line);background:var(--mt-input);color:var(--mt-text);font:inherit;font-size:20px;line-height:1}'
      + '.mlcy-s b{min-width:44px;text-align:center;font-size:18px;font-weight:760}.mlcy-h{font-size:12px;opacity:.7;margin-top:6px}';
    document.head.appendChild(c);
  }
  function cyMount() {
    var sw = document.querySelector('.mt-sheet-body .mlsw'); if (!sw) return;
    var bd = sw.closest('.mt-sheet-body'); if (!bd || bd.querySelector('.mlcy-f')) return;
    cyCss();
    var f = el('div', 'mt-field mlcy-f'), v = mls();
    f.innerHTML = '<span class="mt-field-label">' + t('Month starts on day', 'الشهر يبدأ يوم') + '</span><div class="mlcy"><span class="mlcy-h2"></span><div class="mlcy-s"><button type="button" data-d="-1">\u2212</button><b>' + v + '</b><button type="button" data-d="1">+</button></div></div><div class="mlcy-h">' + t('1 = the normal calendar month', '1 = الشهر العادي') + '</div>';
    f.addEventListener('click', function (ev) {
      var b = ev.target.closest ? ev.target.closest('button[data-d]') : null; if (!b) return;
      cySet(mls() + Number(b.getAttribute('data-d')));
    });
    var anchor = sw.closest('.mt-field') || sw; anchor.parentNode.insertBefore(f, anchor.nextSibling);
  }
  function cySet(n) {
    n = Math.min(28, Math.max(1, n));
    try { localStorage.setItem('mstart', String(n)); } catch (e) { }
    var bs = document.querySelectorAll('.mlcy-s b'), i; for (i = 0; i < bs.length; i++) bs[i].textContent = n;
    clearTimeout(cyT); cyT = setTimeout(function () { location.reload(); }, 900);
  }
  function cyProf() {
    var p = document.getElementById('mlprof'); if (!p) return;
    var sg = p.querySelector('.mlg .mlseg'); if (!sg) return;
    var card = sg.closest('.mlg'); if (!card || card.querySelector('.mlcy-p')) return;
    var host = sg.parentNode; if (!host || !host.parentNode) return;
    cyCss();
    if (!document.getElementById('mlcy-css2')) {
      var c = document.createElement('style'); c.id = 'mlcy-css2';
      c.textContent = '.mlcy-p{flex-wrap:wrap}.mlcy-p .mlcy-s button{background:rgba(255,255,255,.14);border:1px solid rgba(255,255,255,.26);color:#fff}.mlcy-p .mlcy-s b{color:#fff}.mlcy-ph{flex-basis:100%;font-size:12px;color:rgba(255,255,255,.62);margin-top:2px}'
        + '.mllight .mlcy-p .mlcy-s button{background:#eef1f8;border-color:#141a2b26;color:#141a2b}.mllight .mlcy-p .mlcy-s b{color:#141a2b}.mllight .mlcy-ph{color:#141a2b99}';
      document.head.appendChild(c);
    }
    var r = el('div', 'mlgrow mlcy-p'), v = mls();
    r.innerHTML = '<span>' + t('Month starts on day', 'الشهر يبدأ يوم') + '</span><div class="mlcy-s"><button type="button" data-d="-1" aria-label="' + t('Earlier day', 'يوم أقل') + '">\u2212</button><b>' + v + '</b><button type="button" data-d="1" aria-label="' + t('Later day', 'يوم أكثر') + '">+</button></div><div class="mlcy-ph">' + t('1 = the normal calendar month', '1 = الشهر العادي') + '</div>';
    r.addEventListener('click', function (ev) {
      var b = ev.target.closest ? ev.target.closest('button[data-d]') : null; if (!b) return;
      cySet(mls() + Number(b.getAttribute('data-d')));
    });
    host.parentNode.insertBefore(r, host.nextSibling);
  }
  setInterval(function () {
    try {
      cyMount(); cyProf();
      var m = mls(), bs = document.querySelectorAll('.mlcy-s b'), i;
      for (i = 0; i < bs.length; i++) if (bs[i].textContent !== String(m) && !cyT) bs[i].textContent = m;
    } catch (e) { }
  }, 500);
  function priv() { try { return localStorage.getItem('mpriv') === '1'; } catch (e) { return false; } }
  var PRIV_SEL = '.mt-ring-value,.mt-legend-value,.mt-insight-value,.mt-insight-sub,.mt-bud-figure,.mt-bud-foot,.mt-row-amt';
  function privPass() {
    var h = document.querySelector('.mt-hero'); if (!h || !h.parentElement) return;
    var scope = h.parentElement, on = priv(), els = scope.querySelectorAll(PRIV_SEL), i;
    for (i = 0; i < els.length; i++) {
      var w = document.createTreeWalker(els[i], NodeFilter.SHOW_TEXT), n;
      while ((n = w.nextNode())) {
        var v = n.nodeValue;
        if (on) {
          if (v.indexOf('\u2022') >= 0) continue;
          if (!/\d/.test(v)) continue;
          n.__mlo = v; n.nodeValue = v.replace(/\d[\d,]*(\.\d+)?/g, '\u2022\u2022\u2022\u2022');
        } else if (n.__mlo != null) {
          if (v.indexOf('\u2022') >= 0) n.nodeValue = n.__mlo;
          n.__mlo = null;
        }
      }
    }
  }
  function privApply() { try { privPass(); heroCard(); } catch (e) { } }
  document.addEventListener('click', function (ev) {
    var b = ev.target && ev.target.closest ? ev.target.closest('[data-mlpriv]') : null; if (!b) return;
    ev.preventDefault(); ev.stopPropagation();
    try { if (priv()) localStorage.removeItem('mpriv'); else localStorage.setItem('mpriv', '1'); } catch (e) { }
    privApply();
  }, true);
  setInterval(function () { try { ensureCss(); privApply(); mlvTokAll(); } catch (e) { } }, 400);
  window.addEventListener('ml:applied', function () { try { mlvTokAll(); } catch (e) { } });
  try {
    var pvT = 0;
    new MutationObserver(function () { if (pvT) return; pvT = requestAnimationFrame(function () { pvT = 0; privApply(); }); })
      .observe(document.body, { childList: true, subtree: true, characterData: true });
  } catch (e) { }


  /* ===== Analysis: the statement =====
     Header (account + period), the range chips, Spent / Income / Net, the daily chart and
     the biggest change. It replaces the app's compact month bar, its range seg, its flow
     chart and its four-tile grid; the app's own cards below stay as they are.
     Every colour here is a theme token, so it follows light/dark and every accent. */
  var ANK = 'mlan';
  var AN_MON = { en: ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'], ar: ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'] };
  function anMon(tm) { var d = new Date(tm); return (AN_MON[lang()] || AN_MON.en)[d.getUTCMonth()]; }
  function anIso(tm) { var d = new Date(tm); return '' + d.getUTCFullYear() + pad(d.getUTCMonth() + 1) + pad(d.getUTCDate()); }
  function anDay(tm) { var d = new Date(tm); return d.getUTCDate() + ' ' + anMon(tm); }
  function anFmt(n) { return Math.round(+n || 0).toLocaleString('en-US'); }
  function anSt() {
    var o = { m: 'out', r: 'month', a: 0 };
    try { var j = JSON.parse(localStorage.getItem(ANK) || '{}') || {}; if (j.m === 'in') o.m = 'in'; if (/^(week|month|m3|year)$/.test(j.r)) o.r = j.r; o.a = +j.a || 0; } catch (e) { }
    return o;
  }
  function anSave(o) { try { localStorage.setItem(ANK, JSON.stringify(o)); } catch (e) { } }
  function anKeyOf(y, m) { return '' + y + '-' + pad(m + 1); }
  function anShift(key, d) { var p = String(key).split('-'), tm = new Date(Date.UTC(+p[0], (+p[1] - 1) + d, 1)); return anKeyOf(tm.getUTCFullYear(), tm.getUTCMonth()); }
  function anCycle(key, S) {
    var p = String(key).split('-'), y = +p[0], m = +p[1] - 1;
    return [Date.UTC(y, m, S), Date.UTC(y, m + 1, S) - 864e5];
  }
  function anTodayT() { var n = new Date(); return Date.UTC(n.getFullYear(), n.getMonth(), n.getDate()); }
  function anTodayKey(S) {
    var n = new Date(), y = n.getFullYear(), m = n.getMonth();
    if (S > 1 && n.getDate() < S) { m -= 1; if (m < 0) { m = 11; y -= 1; } }
    return anKeyOf(y, m);
  }
  /* which cycle the app is showing: its own compact bar is still in the DOM, just hidden */
  function anViewed(S) {
    var cur = anTodayKey(S);
    var mb = document.querySelector('.mt-analysis .mt-monthbar') || document.querySelector('.mt-monthbar');
    if (!mb || !window.__mlus) return cur;
    var tx = String(mb.textContent || '').replace(/[\u2039\u203A<>\u00ab\u00bb]/g, ' ').replace(/\s+/g, ' ').trim().toLowerCase();
    if (!tx) return cur;
    var best = cur, bd = 99, k, key, lab;
    for (k = -36; k <= 12; k++) {
      key = anShift(cur, k);
      lab = String(window.__mlus(key, lang()) || '').replace(/\s+/g, ' ').trim().toLowerCase();
      if (lab && lab === tx && Math.abs(k) < bd) { bd = Math.abs(k); best = key; }
    }
    return best;
  }
  function anWin(s, e) {
    var n = Math.round((e - s) / 864e5) + 1, days = [], map = {}, i, tm, o;
    for (i = 0; i < n; i++) { tm = s + i * 864e5; o = { t: tm, iso: anIso(tm), sp: 0, inc: 0, co: {}, ci: {} }; days.push(o); map[o.iso] = o; }
    return { s: s, e: e, n: n, days: days, map: map };
  }
  function anRange(r, key, S) {
    var cr = anCycle(key, S), t0 = anTodayT(), s = cr[0], e = cr[1];
    if (r === 'week') { e = (t0 >= cr[0] && t0 <= cr[1]) ? t0 : cr[1]; s = e - 6 * 864e5; }
    else if (r === 'm3') { s = anCycle(anShift(key, -2), S)[0]; }
    else if (r === 'year') { s = anCycle(anShift(key, -11), S)[0]; }
    return [s, e];
  }
  function anCss() {
    if (!document.getElementById('mlmh-css')) { var ms = document.createElement('style'); ms.id = 'mlmh-css'; ms.textContent = '.mlan-mh .mlmh-list{list-style:none;margin:10px 0 0;padding:0;display:flex;flex-direction:column;gap:9px}.mlan-mh .mlmh-list li{display:flex;flex-direction:column;gap:5px}.mlan-mh .mlmh-n{display:flex;justify-content:space-between;align-items:baseline;gap:10px;font-size:13px;color:var(--mt-text)}.mlan-mh .mlmh-n b{font-weight:650;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.mlan-mh .mlmh-n s{text-decoration:none;font-size:12px;font-weight:600;color:var(--mt-ink2);font-variant-numeric:tabular-nums;direction:ltr;unicode-bidi:isolate}.mlan-mh .mlmh-b{height:6px;border-radius:99px;background:var(--mt-track);overflow:hidden}.mlan-mh .mlmh-b u{display:block;height:100%;border-radius:99px;background:var(--accent)}'; document.head.appendChild(ms); }
    if (document.getElementById('mlan-css')) return;
    var c = document.createElement('style'); c.id = 'mlan-css';
    c.textContent = '.mt-analysis.mlan-on>.mt-monthbar,.mt-analysis.mlan-on>.mt-seg.is-scroll,.mt-analysis.mlan-on>.mt-card-chart,.mt-analysis.mlan-on>.mt-statgrid{display:none!important}'
      + '.mlan-root{display:flex;flex-direction:column;gap:14px;--mlan-avg:color-mix(in srgb,var(--ap) 52%,var(--mt-text) 48%);--mlan-fut:color-mix(in srgb,var(--mt-text) 5%,transparent)}'
      + '.mlan-top{display:flex;align-items:center;justify-content:space-between;gap:10px;margin:0 2px}'
      + '.mlan-acc{display:flex;align-items:center;gap:6px;height:40px;padding:0 11px 0 13px;border-radius:14px;border:1px solid var(--mt-line);background:var(--mt-input);color:var(--mt-text);font:inherit;font-size:15px;font-weight:700;max-width:56%;min-width:0;appearance:none;cursor:pointer;-webkit-tap-highlight-color:transparent}'
      + '.mlan-acc span{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}'
      + '.mlan-acc svg{flex:none;opacity:.7}'
      + '.mlan-dt{display:flex;align-items:center;gap:1px;font-size:14px;font-weight:700;white-space:nowrap;color:var(--mt-text);min-width:0}'
      + '.mlan-dt u{text-decoration:none;overflow:hidden;text-overflow:ellipsis}'
      + '.mlan-nav{width:26px;height:34px;display:grid;place-items:center;border:0;border-radius:10px;background:transparent;color:var(--mt-ink2);font:inherit;font-size:19px;line-height:1;cursor:pointer;padding:0}'
      + '.mlan-nav:active{background:var(--mt-track)}'
      + '.mlan-sp{padding:16px 18px!important}'
      + '.mlan-lb{font-size:10.5px;font-weight:700;color:var(--mt-ink2);letter-spacing:.07em;text-transform:uppercase}'
      + '.mlan-sp b{display:block;font-size:34px;font-weight:790;letter-spacing:-.035em;margin:4px 0 2px;font-variant-numeric:tabular-nums}'
      + '.mlan-sp b em{font-style:normal;font-size:15px;font-weight:600;color:var(--mt-ink2);margin-inline-start:6px;letter-spacing:0}'
      + '.mlan-sub{font-size:12.5px;color:var(--mt-ink2)}'
      + '.mlan-pair{display:grid;grid-template-columns:1fr 1fr;gap:12px}'
      + '.mlan-pair .mt-card{padding:14px 16px!important}'
      + '.mlan-pair b{display:block;font-size:22px;font-weight:780;letter-spacing:-.03em;margin:4px 0 6px;font-variant-numeric:tabular-nums}'
      + '.mlan-ch{display:inline-block;font-size:11.5px;font-weight:700;padding:3px 9px;border-radius:99px}'
      + '.mlan-chips .mt-seg{width:100%;display:flex;gap:6px}'+ '.mlan-chips .mt-seg-btn{flex:1 1 0;min-width:0}'+ '.mlan-card{padding:14px 14px 12px!important}'+ '.mlan-card>.mt-seg .mt-seg-btn.is-on{background:color-mix(in srgb,var(--mt-in) 16%,var(--mt-fill-strong))!important;border:1px solid color-mix(in srgb,var(--mt-in) 50%,transparent)!important;box-shadow:inset 0 1px #ffffff24!important}'
      + '.mlan-hd{display:flex;justify-content:space-between;align-items:flex-end;gap:10px;margin-bottom:6px}'
      + '.mlan-av{text-align:end;line-height:1.15}'
      + '.mlan-av b{display:block;font-size:22px;font-weight:780;letter-spacing:-.03em;font-variant-numeric:tabular-nums;color:var(--mlan-avg)}'
      + '.mlan-av small{font-size:11px;color:var(--mt-ink2)}'
      + '.mlan-k{display:flex;gap:14px;font-size:11.5px;color:var(--mt-ink2);align-items:center;margin-top:8px;flex-wrap:wrap}'
      + '.mlan-k i{display:inline-block;width:14px;height:3px;border-radius:2px;margin-inline-end:6px;vertical-align:middle}'
      + '.mlan-k i.da{background:none;border-top:2px dashed var(--mlan-avg);height:0}'
      + '.mlan-bigwrap{display:flex;flex-direction:column;gap:14px}'
      + '.mlan-bc{padding:14px 16px!important}'
      + '.mlan-bh{display:flex;justify-content:space-between;align-items:baseline;gap:8px}'
      + '.mlan-bh h2{flex:0 0 auto;white-space:nowrap}'
      + '.mlan-bh>span{max-width:58%;text-wrap:balance}'
      + '.mlan-bh span{font-size:12px;color:var(--mt-ink2);text-align:end}'
      + '.mlan-big{display:flex;align-items:baseline;gap:10px;margin:8px 0 10px;flex-wrap:nowrap}'
      + '.mlan-big b{font-size:26px;font-weight:780;letter-spacing:-.03em;font-variant-numeric:tabular-nums}'
      + '.mlan-big em{font-style:normal;font-size:15px;font-weight:660;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}'
      + '.mlan-big b,.mlan-big s{flex:0 0 auto;white-space:nowrap;direction:ltr;unicode-bidi:isolate}'
      + '.mlan-big s{text-decoration:none;font-size:12.5px;color:var(--mt-ink2);margin-inline-start:auto}'
      + '.mlan-r{display:grid;grid-template-columns:104px 1fr 52px;gap:10px;align-items:center;font-size:12px;color:var(--mt-ink2);height:22px}'
      + '.mlan-r div{height:8px;border-radius:99px;background:var(--mt-track);overflow:hidden}'
      + '.mlan-r u{display:block;height:100%;border-radius:99px}'
      + '.mlan-r span:last-child{text-align:end;color:var(--mt-text);font-weight:650;font-variant-numeric:tabular-nums}'
      + '.mlan-t{margin-top:8px;padding-top:9px;border-top:1px solid var(--mt-hair);font-size:12.5px;color:var(--mt-ink2);display:flex;justify-content:space-between;gap:8px}'
      + '.mlan-t b{color:var(--mt-text);direction:ltr;unicode-bidi:isolate}'
      + '.mlan-t i{font-style:normal;direction:ltr;unicode-bidi:isolate}'
      + '.mlan-pop{position:fixed;z-index:2147482000;padding:6px;border-radius:16px;border:1px solid var(--mt-line);background-color:var(--a2);background-image:var(--mt-sheet);box-shadow:var(--mt-shadow),var(--mt-highlight);max-height:60vh;overflow:auto}'
      + '.mlan-opt{display:flex;align-items:center;gap:8px;width:100%;padding:11px 12px;border:0;border-radius:11px;background:transparent;color:var(--mt-text);font:inherit;font-size:14.5px;font-weight:600;text-align:start;cursor:pointer;-webkit-tap-highlight-color:transparent}'
      + '.mlan-opt.on{background:var(--mt-fill-strong)}'
      + '.mlan-opt i{width:16px;height:16px;flex:none;display:grid;place-items:center;color:var(--mt-in)}'
      + '.mlan-opt i svg{width:15px;height:15px;fill:none;stroke:currentColor;stroke-width:2.6;stroke-linecap:round;stroke-linejoin:round}'
      + '.mlan-opt span{flex:1;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}'
      + '.mlan-empty{font-size:12.5px;color:var(--mt-ink2);padding:6px 2px 2px}'
      /* the app's two Analysis cards that were still drawn the old way: rows lose the tinted tile,
         the dividers run the full card width, and the bills tiles become two plain rows */
      + '.mt-card.mlan-oldbig{padding-bottom:6px!important}'
      + '.mt-card.mlan-oldbig .mt-rows{display:flex;flex-direction:column}'
      + '.mt-card.mlan-oldbig .mt-row{box-sizing:border-box;min-height:58px!important;padding:9px 16px!important;margin:0 -16px!important;gap:10px!important;border-top:1px solid var(--mt-hair)!important;animation:none}'
      + '.mt-card.mlan-oldbig .mt-row:first-child{border-top:0!important}'
      + '.mt-card.mlan-oldbig .mt-row-icon{width:26px!important;height:26px!important;border-radius:8px!important;background:transparent!important;border:0!important;box-shadow:none!important;color:var(--ml-ink-2)!important}'
      + '.mt-card.mlan-oldbig .mt-row-icon svg{width:18px!important;height:18px!important}'
      + '.mt-card.mlan-oldbig .mt-row-icon.is-in{color:color-mix(in srgb,var(--mt-in) 82%,var(--mt-text))!important}'
      + '.mt-card.mlan-oldbig .mt-row-name{font-size:13.5px!important;font-weight:500!important;letter-spacing:-.005em!important}'
      + '.mt-card.mlan-oldbig .mt-row-meta{font-size:11.5px!important;color:var(--ml-ink-3)!important}'
      + '.mt-card.mlan-oldbig .mt-row-amt{font-size:13.5px!important;font-weight:500!important;letter-spacing:-.01em!important}'
      + '.mt-card.mlan-oldbills .mt-card-head{display:none!important}'
      + '.mt-card.mlan-oldbills .mt-statgrid{display:block!important}'
      + '.mt-card.mlan-oldbills .mt-stat{display:grid!important;grid-template-columns:minmax(0,1fr) auto;column-gap:10px;row-gap:1px;padding:9px 0!important;border:0!important;border-top:1px solid var(--mt-hair)!important;border-radius:0!important;background:transparent!important;box-shadow:none!important}'
      + '.mt-card.mlan-oldbills .mt-stat:first-child{border-top:0!important;padding-top:2px!important}'
      + '.mt-card.mlan-oldbills .mt-stat-k{grid-area:1/1;display:block;min-width:0;font-size:13.5px!important;font-weight:500!important;letter-spacing:-.005em!important;text-transform:none!important;color:var(--mt-text)!important;white-space:normal!important}'
      + '.mt-card.mlan-oldbills .mt-stat-v{grid-area:1/2;text-align:end;font-size:13.5px!important;font-weight:500!important;letter-spacing:-.01em!important;color:var(--mt-text)!important}'
      + '.mt-card.mlan-oldbills .mt-stat-sub{grid-area:2/1;font-size:11.5px!important;color:var(--ml-ink-3)!important}'
      + '.mt-card.mlan-oldbills .mt-hint{margin:10px 0 0!important}';
    document.head.appendChild(c);
  }
  var AN_TICK = '<svg viewBox="0 0 24 24"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>';
  var AN_CHEV = '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M6 9l6 6 6-6"/></svg>';
  /* income-mode cards: the toggle drives the whole screen, so these need their own skin */
  (function () {
    if (document.getElementById('mlan-inc-css')) return;
    var ic = document.createElement('style'); ic.id = 'mlan-inc-css';
    ic.textContent = '.mlan-incards{display:flex;flex-direction:column;gap:14px}'
      + '.mlan-don{display:flex;align-items:center;gap:14px}'
      + '.mlan-ring{position:relative;width:110px;height:110px;flex:none}'
      + '.mlan-ring svg{width:110px;height:110px;display:block}'
      + '.mlan-ringc{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:2px;text-align:center;padding:0 18px}'
      + '.mlan-ringc b{font-size:15px;font-weight:780;letter-spacing:-.02em;font-variant-numeric:tabular-nums;color:var(--mt-text)}'
      + '.mlan-ringc small{font-size:8.5px;font-weight:700;letter-spacing:.09em;color:var(--mt-ink2);text-transform:uppercase}'
      + '.mlan-leg{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:7px;flex:1 1 auto;min-width:0}'
      + '.mlan-leg li{display:grid;grid-template-columns:8px minmax(0,1fr);column-gap:7px;row-gap:2px;align-items:center;font-size:12px;color:var(--mt-text);min-width:0}'
      + '.mlan-leg li i{grid-area:1/1;width:8px;height:8px;border-radius:3px;align-self:center}'
      + '.mlan-leg .n{grid-area:1/2;min-width:0;white-space:normal;overflow-wrap:break-word;line-height:1.2}'
      + '.mlan-leg .v{grid-area:2/2;display:flex;align-items:baseline;gap:8px;min-width:0}'
      + '.mlan-leg b{font-weight:700;color:var(--mt-ink2);font-size:11px}'
      + '.mlan-leg s{text-decoration:none;font-weight:700;font-size:12px;font-variant-numeric:tabular-nums;direction:ltr;unicode-bidi:isolate}'
      + '.mlan-imr{display:flex;gap:28px}'
      + '.mlan-imr b{display:block;font-size:22px;font-weight:780;letter-spacing:-.03em;font-variant-numeric:tabular-nums;color:var(--mt-text)}'
      + '.mlan-imr span{font-size:11.5px;color:var(--mt-ink2)}'
      + '.mlan-it ul,.mlan-ia ul{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:10px}'
      + '.mlan-it li,.mlan-ia li{display:flex;flex-direction:column;gap:5px}'
      + '.mlan-tn{display:flex;justify-content:space-between;align-items:baseline;gap:10px;font-size:13px;color:var(--mt-text)}'
      + '.mlan-tn span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}'
      + '.mlan-tn b{font-weight:700;font-variant-numeric:tabular-nums;direction:ltr;unicode-bidi:isolate;flex:none}'
      + '.mlan-tb{height:6px;border-radius:99px;background:var(--mt-track);overflow:hidden}'
      + '.mlan-tb u{display:block;height:100%;border-radius:99px}'
      + '.mlan-ia small{font-size:11px;color:var(--mt-ink2)}'
      + '[dir="rtl"] .mlan-leg .v{justify-content:flex-start}';
    document.head.appendChild(ic);
  })();
  function anChart(vals, n, el2, mode) {
    var W = 330, H = 214, pl = 34, pr = 6, pt = 30, pb = 26, cw = W - pl - pr, ch = H - pt - pb;
    var lc = mode === 'in' ? 'var(--mt-in)' : 'var(--mt-out)';
    var i;
    function X(i2) { return pl + (n > 1 ? cw * (i2 / (n - 1)) : cw / 2); }
    var nums = [];
    for (i = 0; i < n; i++) if (vals[i] != null) nums.push(vals[i]);
    var sorted = nums.slice().sort(function (a, b) { return b - a; });
    var v1 = sorted[0] || 0;
    /* the axis is scaled to the tallest plotted day, never to the second tallest: the top tick has to sit
       at or above the highest point, or the line reads against an axis that contradicts its own label */
    var steps = [100, 200, 250, 500, 1000, 2000, 2500, 5000, 10000, 20000, 25000, 50000, 100000, 200000, 250000, 500000, 1000000, 2000000, 5000000];
    var YM = 0, step = 0;
    for (i = 0; i < steps.length; i++) {
      var sT = steps[i], top = Math.ceil(v1 * 1.02 / sT) * sT;
      if (top > 0 && top / sT <= 4) { step = sT; YM = top; break; }
    }
    if (!YM) { step = steps[steps.length - 1]; YM = Math.ceil(v1 * 1.02 / step) * step; }
    if (!(YM > 0)) { YM = 500; step = 100; }
    function Y(v) { return pt + ch * (1 - Math.min(v, YM) / YM); }
    var g = '<defs><linearGradient id="mlan-g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="' + lc + '" stop-opacity=".28"/><stop offset="1" stop-color="' + lc + '" stop-opacity="0"/></linearGradient></defs>';
    for (var gv = 0; gv <= YM + 0.5; gv += step) {
      g += '<line x1="' + pl + '" x2="' + (W - pr) + '" y1="' + Y(gv).toFixed(1) + '" y2="' + Y(gv).toFixed(1) + '" stroke="var(--mt-hair)"' + (gv ? ' stroke-dasharray="2 4"' : '') + '/>'
        + '<text x="' + (pl - 6) + '" y="' + (Y(gv) + 3.5).toFixed(1) + '" text-anchor="end" font-size="10" fill="var(--mt-ink2)">' + (gv ? (gv >= 1000 ? (gv / 1000) + 'k' : gv) : '0') + '</text>';
    }
    if (el2 < n) g += '<rect x="' + X(Math.max(0, el2 - 1)).toFixed(1) + '" y="' + pt + '" width="' + Math.max(0, X(n - 1) - X(Math.max(0, el2 - 1))).toFixed(1) + '" height="' + ch + '" fill="var(--mlan-fut)"/>';
    var pts = [];
    for (i = 0; i < n; i++) if (vals[i] != null) pts.push([X(i), Y(vals[i]), vals[i], i]);
    if (pts.length > 1) g += '<path d="M' + pts[0][0].toFixed(1) + ' ' + (pt + ch) + ' ' + pts.map(function (p) { return 'L' + p[0].toFixed(1) + ' ' + p[1].toFixed(1); }).join(' ') + ' L' + pts[pts.length - 1][0].toFixed(1) + ' ' + (pt + ch) + ' Z" fill="url(#mlan-g)"/>';
    g += '<polyline fill="none" stroke="' + lc + '" stroke-width="' + (n > 60 ? 1.2 : 1.7) + '" stroke-linejoin="round" stroke-linecap="round" opacity="' + (n > 60 ? '.85' : '.95') + '" points="' + pts.map(function (p) { return p[0].toFixed(1) + ',' + p[1].toFixed(1); }).join(' ') + '"/>';
    if (n <= 31) pts.forEach(function (p) { g += '<circle cx="' + p[0].toFixed(1) + '" cy="' + p[1].toFixed(1) + '" r="2" fill="' + lc + '"/>'; });
    return { g: g, X: X, Y: Y, W: W, H: H, pl: pl, pr: pr, pt: pt, ch: ch, YM: YM, lc: lc, pts: pts };
  }
  function anPeriodNote(r, el2) {
    if (r === 'week') return t('vs the 7 days before', 'مقارنة بـ 7 أيام قبل كده');
    if (r === 'm3') return t('vs the 3 months before, same ' + el2 + ' days', 'مقارنة بـ 3 شهور قبل كده، نفس ' + el2 + ' يوم');
    if (r === 'year') return t('vs the year before, same ' + el2 + ' days', 'مقارنة بالسنة اللي فاتت، نفس ' + el2 + ' يوم');
    return t('vs previous month, same ' + el2 + ' days', 'مقارنة بالشهر اللي فات، نفس ' + el2 + ' يوم');
  }
  function anCmpNote(r, el2) {
    if (r === 'week') return t('vs the 7 days before', 'مقارنة بـ 7 أيام قبل كده');
    if (r === 'm3') return t('vs the same ' + el2 + ' days of the 3 months before', 'مقارنة بنفس ' + el2 + ' يوم من الـ3 شهور اللي فاتوا');
    if (r === 'year') return t('vs the same ' + el2 + ' days last year', 'مقارنة بنفس ' + el2 + ' يوم السنة اللي فاتت');
    return t('vs the same ' + el2 + ' days last month', 'مقارنة بنفس ' + el2 + ' يوم الشهر اللي فات');
  }
  function anHtml() {
    var S = mls(), st = anSt(), key = anViewed(S), t0 = anTodayT();
    var rg = anRange(st.r, key, S), s = rg[0], e = rg[1];
    var win = anWin(s, e), len = win.n;
    var cmp = anWin(s - len * 864e5, s - 864e5);
    var el2 = 0, i;
    for (i = 0; i < len; i++) if (win.days[i].t <= t0) el2 = i + 1;
    var accs = accounts(), accId = +st.a || 0;
    var E = [];
    try { E = JSON.parse(localStorage.getItem(K) || '[]') || []; } catch (er) { }
    var fp = E.length + ':' + ((E[E.length - 1] || [])[0] || '');
    var cmap = {}, cE = {}, xferCat = {};
    for (i = 0; i < el2; i++) cmap[cmp.days[i].iso] = 1;
    for (i = 0; i < E.length; i++) {
      var r2 = E[i];
      if (!Array.isArray(r2)) continue;
      var ty = +r2[2]; if (ty !== 0 && ty !== 1) continue;
      if (accId && +r2[5] !== accId) continue;
      var d8 = String(r2[1] || '').slice(0, 8);
      if (!/^\d{8}$/.test(d8)) continue;
      var amt = (+r2[3] || 0) / 100, cat = String(r2[4] || 'other');
      if (ty === 1 && /(transfer|instapay|\bipn\b|\u062a\u062d\u0648\u064a\u0644|\u062d\u0648\u0627\u0644\u0629|\u062d\u0648\u0651\u0644)/i.test(String(r2[6] || '') + ' ' + String(r2[8] || ''))) xferCat[cat] = 1;
      var o = win.map[d8];
      if (o) { if (ty === 1) { o.inc += amt; o.ci[cat] = (o.ci[cat] || 0) + amt; } else { o.sp += amt; o.co[cat] = (o.co[cat] || 0) + amt; } }
      var o2 = cmp.map[d8];
      if (o2) { if (ty === 1) o2.inc += amt; else o2.sp += amt; }
      if (cmap[d8]) cE[cat + '|' + ty] = (cE[cat + '|' + ty] || 0) + amt;
    }
    function sum(w, k, upto, cats) {
      var o = 0, cc = {};
      for (var j = 0; j < upto; j++) {
        var d = w.days[j];
        o += d[k];
        if (cats) { var src = d[k === 'sp' ? 'co' : 'ci']; for (var q in src) cc[q] = (cc[q] || 0) + src[q]; }
      }
      return { v: o, c: cc };
    }
    var sp = sum(win, 'sp', el2, true), inc = sum(win, 'inc', el2, true);
    var psp = sum(cmp, 'sp', el2), pinc = sum(cmp, 'inc', el2);
    var mode = st.m;
    var total = mode === 'in' ? inc.v : sp.v, ptotal = mode === 'in' ? pinc.v : psp.v;
    var avg = el2 > 0 ? total / el2 : 0;
    var left = len - el2;
    var vals = [];
    for (i = 0; i < len; i++) vals.push(i < el2 ? (mode === 'in' ? win.days[i].inc : win.days[i].sp) : null);
    var c = anChart(vals, len, el2, mode), g = c.g;
    /* the spike, when one day towers over the rest */
    var mx = null;
    c.pts.forEach(function (p) { if (!mx || p[2] > mx[2]) mx = p; });
    if (mx && mx[2] > 0) {
      var bigc = '', bc = 0, dd = win.days[mx[3]];
      for (i = 0; i < E.length; i++) {
        var r3 = E[i];
        if (!Array.isArray(r3)) continue;
        var ty3 = +r3[2]; if (ty3 !== (mode === 'in' ? 1 : 0)) continue;
        if (accId && +r3[5] !== accId) continue;
        if (String(r3[1] || '').slice(0, 8) !== dd.iso) continue;
        if ((+r3[3] || 0) / 100 > bc) { bc = (+r3[3] || 0) / 100; bigc = String(r3[4] || ''); }
      }
      var al = mx[0] > c.W * 0.58 ? 'end' : 'start', lx = al === 'end' ? mx[0] - 6 : mx[0] + 6;
      g += '<text x="' + lx.toFixed(1) + '" y="' + (c.pt - 10) + '" text-anchor="' + al + '" font-size="10.5" font-weight="700" fill="var(--mt-text)">' + anFmt(mx[2]) + '<tspan font-weight="500" fill="var(--mt-ink2)"> \u00b7 ' + esc(anCatName(bigc)) + ', ' + esc(anDay(dd.t)) + '</tspan></text>'
        + '<path d="M' + mx[0].toFixed(1) + ' ' + (c.pt - 3) + ' l0 -9" stroke="' + c.lc + '" stroke-width="1.6" opacity=".7"/>';
    }
    /* the period average, from the theme rather than pinned to amber */
    g += '<line x1="' + c.pl + '" x2="' + (c.W - c.pr) + '" y1="' + c.Y(avg).toFixed(1) + '" y2="' + c.Y(avg).toFixed(1) + '" stroke="var(--mlan-avg)" stroke-width="1.3" stroke-dasharray="5 4" opacity=".95"/>'
      ;
    var lab = [];
    if (len <= 7) { for (i = 0; i < len; i++) lab.push(i); }
    else if (len <= 31) { [0, 6, 13, 20, len - 1].forEach(function (k) { if (k < len && lab.indexOf(k) < 0) lab.push(k); }); }
    else {
      var starts = [];
      for (i = 0; i < len; i++) if (new Date(win.days[i].t).getUTCDate() === S) starts.push(i);
      var every = Math.max(1, Math.ceil(starts.length / 6));
      starts.forEach(function (k, j) { if (j % every === 0 && lab.indexOf(k) < 0) lab.push(k); });
    }
    lab.forEach(function (k) {
      var d = new Date(win.days[k].t), txt;
      if (len > 31) txt = anMon(win.days[k].t);
      else if (len <= 7) txt = d.getUTCDate() + ' ' + anMon(win.days[k].t);
      else txt = (k === 0 || k === len - 1 || d.getUTCDate() === S) ? anDay(win.days[k].t) : '' + d.getUTCDate();
      var an2 = k === 0 ? 'start' : k === len - 1 ? 'end' : 'middle';
      g += '<text x="' + c.X(k).toFixed(1) + '" y="' + (c.H - 6) + '" text-anchor="' + an2 + '" font-size="10" fill="var(--mt-ink2)">' + esc(txt) + '</text>';
    });
    var svg = '<svg viewBox="0 0 ' + c.W + ' ' + c.H + '" width="100%" style="display:block;overflow:visible;direction:ltr">' + g + '</svg>';
    /* biggest change against the same days one period back */
    var curC = mode === 'in' ? inc.c : sp.c, prevC = {};
    /* subcategories roll up into their parent: compare parent totals, never a move */
    if (mode !== 'in') {
      var roll = function (m) { var o = {}; for (var k in m) { if (buIsMove(k)) continue; var p = (typeof window.__mlParentOf === 'function') ? window.__mlParentOf(k) : k; o[p] = (o[p] || 0) + m[k]; } return o; };
      curC = roll(curC);
    }
    var mty = mode === 'in' ? 1 : 0;
    for (var ck in cE) { var pp = ck.split('|'); if (+pp[1] === mty) prevC[pp[0]] = cE[ck]; }
    if (mode !== 'in') {
      var roll2 = function (m) { var o = {}; for (var k in m) { if (buIsMove(k)) continue; var p = (typeof window.__mlParentOf === 'function') ? window.__mlParentOf(k) : k; o[p] = (o[p] || 0) + m[k]; } return o; };
      prevC = roll2(prevC);
    }
    var best = null, keys = [];
    for (var k1 in curC) if (keys.indexOf(k1) < 0) keys.push(k1);
    for (var k2 in prevC) if (keys.indexOf(k2) < 0) keys.push(k2);
    keys.forEach(function (k) {
      var dv = (curC[k] || 0) - (prevC[k] || 0);
      if (!best || Math.abs(dv) > Math.abs(best.d)) best = { c: k, d: dv, now: curC[k] || 0, was: prevC[k] || 0 };
    });
    /* A name for a category key. A transfer whose record went missing still reads Transfer;
       nothing here invents a name. */
    function anCatName(id) {
      var n = '';
      try { n = String(buName(id) == null ? '' : buName(id)).trim(); } catch (e0) { }
      if (n && !/^(uncategorized|unnamed|\u063a\u064a\u0631 \u0645\u0635\u0646\u0641|\u063a\u064a\u0631 \u0645\u0633\u0645\u0649)$/i.test(n)) return n;
      var x = false;
      try { x = !!xferCat[String(id)] || buIsMove(id); } catch (e1) { }
      return x ? t('Transfer', '\u062a\u062d\u0648\u064a\u0644') : n;
    }
    /* never headline a category that has no real name: take the largest one that has one, and
       read a transfer with no record as Transfer rather than dropping it or calling it uncategorized */
    var bestName = '';
    try {
      var ord2 = keys.slice().sort(function (x1, y1) { return Math.abs((curC[y1] || 0) - (prevC[y1] || 0)) - Math.abs((curC[x1] || 0) - (prevC[x1] || 0)); });
      for (var q2 = 0; q2 < ord2.length; q2++) {
        var kq = ord2[q2], nq = (curC[kq] || 0), wq = (prevC[kq] || 0);
        if (!nq && !wq) continue;
        if (mode !== 'in' && buIsMove(kq)) continue;
        var nmq = anCatName(kq);
        if (!nmq || /^(uncategorized|unnamed|\u063a\u064a\u0631 \u0645\u0635\u0646\u0641|\u063a\u064a\u0631 \u0645\u0633\u0645\u0649)$/i.test(nmq)) continue;
        best = { c: kq, d: nq - wq, now: nq, was: wq }; bestName = nmq;
        try { window.__mlBcDbg = { keys: keys, chosen: kq, name: nmq, moves: keys.map(function (z) { return z + ':' + (buIsMove(z) ? 'move' : 'spend'); }) }; } catch (e8) { }
        break;
      }
      if (!bestName) best = null;
    } catch (e7) { best = null; }
    var bcol = mode === 'in' ? 'var(--mt-in)' : 'var(--mt-out)', bcHtml;
    if (best && (best.now || best.was)) {
      var pct = best.was ? Math.round(best.d / best.was * 100) : null;
      var mxv = Math.max(best.now, best.was) || 1;
      var cStart = win.days[0], cEnd = win.days[Math.max(0, el2 - 1)], pStart = cmp.days[0], pEnd = cmp.days[Math.max(0, el2 - 1)];
      var tot = total - ptotal, totPct = ptotal ? Math.round(tot / ptotal * 100) : 0;
      bcHtml = '<section class="mt-card mlan-bc"><div class="mlan-bh"><h2 class="mt-h" style="margin:0">' + t('Biggest change', 'أكبر تغيير') + '</h2><span>' + esc(anPeriodNote(st.r, el2)) + '</span></div>'
        + '<div class="mlan-big"><em>' + esc(bestName || buName(best.c)) + '</em><b style="color:' + bcol + '">' + (best.d > 0 ? '+' : '\u2212') + anFmt(Math.abs(best.d)) + '</b><s>' + (pct === null ? t('new this period', 'جديد الفترة دي') : (best.d > 0 ? t('up ', 'زيادة ') : t('down ', 'نقص ')) + Math.abs(pct) + '%') + '</s></div>'
        + '<div class="mlan-r"><span>' + esc(anDay(cStart.t)) + ' - ' + esc(anDay(cEnd.t)) + '</span><div><u style="width:' + (best.now / mxv * 100) + '%;background:' + bcol + '"></u></div><span>' + anFmt(best.now) + '</span></div>'
        + '<div class="mlan-r"><span>' + esc(anDay(pStart.t)) + ' - ' + esc(anDay(pEnd.t)) + '</span><div><u style="width:' + (best.was / mxv * 100) + '%;background:var(--mt-ink2);opacity:.55"></u></div><span>' + anFmt(best.was) + '</span></div>'
        + '<div class="mlan-t"><span>' + (mode === 'in' ? t('All income', 'إجمالي الدخل') : t('All spending', 'إجمالي المصروف')) + '</span><span><b>' + anFmt(total) + '</b> ' + anTail(tot, ptotal, totPct) + '</span></div></section>';
    } else {
      bcHtml = '<section class="mt-card mlan-bc"><div class="mlan-bh"><h2 class="mt-h" style="margin:0">' + t('Biggest change', 'أكبر تغيير') + '</h2></div><div class="mlan-empty">' + (keys.length ? t('No category with a name changed in this period.', 'مفيش تغيير في تصنيف ليه اسم في الفترة دي.') : t('Nothing to compare yet for this period.', 'مفيش حاجة تتقارن في الفترة دي لسه.')) + '</div></section>';
    }
    /* the three numbers */
    var net = inc.v - sp.v, nstate = net > 0 ? t('Positive', 'موجب') : net < 0 ? t('Negative', 'سالب') : t('Even', 'متعادل');
    var ncol = net > 0 ? 'var(--mt-in)' : net < 0 ? 'var(--mt-out)' : 'var(--mt-ink2)';
    var spPct = psp.v ? Math.round((sp.v - psp.v) / psp.v * 100) : null;
    var spLine = spPct === null
      ? t('No spending in the previous ' + el2 + ' days to compare', 'مفيش صرف في الـ' + el2 + ' يوم اللي فاتوا للمقارنة')
      : (spPct > 0 ? '+' : '') + spPct + '% ' + anCmpNote(st.r, el2) + ' \u00b7 ' + anFmt(psp.v);
    var curTx = t('EGP', 'ج.م');
    var aName = t('All accounts', 'كل الحسابات');
    if (accId) { for (i = 0; i < accs.length; i++) if (+accs[i].id === accId) aName = accs[i].name; }
    var label = anDay(s) + ' - ' + anDay(e);
    var body = '<div class="mlan-top"><button type="button" class="mlan-acc" id="mlan-accbtn" aria-haspopup="listbox" aria-expanded="false"><span>' + esc(aName) + '</span>' + AN_CHEV + '</button>'
      + '<div class="mlan-dt"><button type="button" class="mlan-nav" data-an="prev" aria-label="' + esc(t('Previous period', 'الفترة اللي فاتت')) + '">\u2039</button><u>' + esc(label) + '</u><button type="button" class="mlan-nav" data-an="next" aria-label="' + esc(t('Next period', 'الفترة الجاية')) + '">\u203a</button></div></div>'
      + '<div class="mlan-chips"><div class="mt-seg is-scroll" role="group" aria-label="' + esc(t('Range', 'المدة')) + '">'
      + [['week', t('Week', 'أسبوع')], ['month', t('Month', 'شهر')], ['m3', t('3 months', '3 شهور')], ['year', t('Year', 'سنة')]].map(function (o) {
        return '<button type="button" class="mt-seg-btn' + (st.r === o[0] ? ' is-on' : '') + '" data-an="r" data-v="' + o[0] + '">' + o[1] + '</button>';
      }).join('') + '</div></div>'
      + '<section class="mt-card mlan-sp"><span class="mlan-lb">' + t('Spent', 'المصروف') + '</span><b>' + anFmt(sp.v) + '<em>' + curTx + '</em></b><span class="mlan-sub">' + esc(spLine) + '</span></section>'
      + '<div class="mlan-pair"><section class="mt-card"><span class="mlan-lb">' + t('Income', 'الدخل') + '</span><b style="color:var(--mt-in)">' + anFmt(inc.v) + '</b><span class="mlan-sub">' + curTx + '</span></section>'
      + '<section class="mt-card"><span class="mlan-lb">' + t('Net cashflow', 'صافي الكاش') + '</span><b style="color:' + ncol + '">' + (net > 0 ? '+' : net < 0 ? '\u2212' : '') + anFmt(Math.abs(net)) + '</b><span class="mlan-ch" style="background:color-mix(in srgb,' + ncol + ' 20%,transparent);color:' + ncol + '">' + nstate + '</span></section></div>'
      + '<section class="mt-card mlan-card"><div class="mt-seg" role="group" style="margin:0 0 12px">'
      + '<button type="button" class="mt-seg-btn' + (mode === 'out' ? ' is-on' : '') + '" data-an="m" data-v="out" style="flex:1">' + t('Expenses', 'المصروف') + '</button>'
      + '<button type="button" class="mt-seg-btn' + (mode === 'in' ? ' is-on' : '') + '" data-an="m" data-v="in" style="flex:1">' + t('Income', 'الدخل') + '</button></div>'
      + '<div class="mlan-hd"><div><h2 class="mt-h" style="margin:0">' + (mode === 'in' ? t('Daily income', 'الدخل اليومي') : t('Daily spending', 'الصرف اليومي')) + '</h2><span style="font-size:12px;color:var(--mt-ink2)">' + esc(label) + '</span></div>'
      + '<div class="mlan-av"><b>' + anFmt(avg) + '</b><small>' + t('avg per day', 'متوسط اليوم') + '</small></div></div>' + svg
      + '<div class="mlan-k"><span><i style="background:' + c.lc + ';opacity:.65"></i>' + t('Per day', 'كل يوم') + '</span><span><i class="da"></i>' + t('Period average', 'متوسط الفترة') + ' \u00b7 ' + anFmt(avg) + '</span>' + (left > 0 ? '<span style="margin-inline-start:auto">' + t(left + (left === 1 ? ' day left' : ' days left'), 'فاضل ' + left + (left === 1 ? ' يوم' : ' أيام')) + '</span>' : '') + '</div></section>';
    /* per merchant: where the money actually went, on the same window */
    var mhHtml = '';
    try {
      var mhMap = {}, mhName = {}, mhKeys = [], mty9 = mode === 'in' ? 1 : 0, k9, r9, mer9, am9, mhTot = 0;
      for (k9 = 0; k9 < E.length; k9++) {
        r9 = E[k9];
        if (!Array.isArray(r9)) continue;
        if (+r9[2] !== mty9) continue;
        if (accId && +r9[5] !== accId) continue;
        var d9 = String(r9[1] || '').slice(0, 8);
        if (!/^\d{8}$/.test(d9)) continue;
        var tm9 = Date.UTC(+d9.slice(0, 4), +d9.slice(4, 6) - 1, +d9.slice(6, 8));
        if (!(tm9 >= win.s && tm9 <= win.e)) continue;
        if (buIsMove(String(r9[4] == null ? 'other' : r9[4]))) continue;
        if (mlNotMerchant(r9[8])) continue;
        mer9 = String(r9[8] == null ? '' : r9[8]).replace(/\s+/g, ' ').trim();
        if (!mer9) continue;
        am9 = Math.abs(+r9[3] || 0) / 100;
        var mk9 = mer9.toLowerCase();
        if (!mhMap[mk9]) { mhMap[mk9] = 0; mhName[mk9] = mer9; mhKeys.push(mk9); }
        mhMap[mk9] += am9; mhTot += am9;
      }
      mhKeys.sort(function (x, y) { return mhMap[y] - mhMap[x]; });
      if (mhKeys.length) {
        var top9 = mhKeys.slice(0, 6), mx9 = mhMap[top9[0]] || 1, li9 = '';
        for (k9 = 0; k9 < top9.length; k9++) {
          li9 += '<li><div class="mlmh-n"><b>' + esc(mhName[top9[k9]] || top9[k9]) + '</b><s>' + anFmt(mhMap[top9[k9]]) + '</s></div>'
            + '<div class="mlmh-b"><u style="width:' + Math.max(3, Math.round(mhMap[top9[k9]] / mx9 * 100)) + '%"></u></div></li>';
        }
        mhHtml = '<section class="mt-card mlan-mh"><div class="mlan-bh"><h2 class="mt-h" style="margin:0">' + t('Per merchant', 'حسب المحل') + '</h2><span>'
          + esc(t(mhKeys.length === 1 ? '1 merchant' : mhKeys.length + ' merchants', anArCount(mhKeys.length, 'محل واحد', 'محلين', 'محلات', 'محل'))) + '</span></div><ul class="mlmh-list">' + li9 + '</ul></section>';
      }
    } catch (e9) { }

    /* ===== the Expenses/Income toggle drives the whole screen =====
       The app's own four cards under the chart (where it goes, month by month, trends, by
       account) have no income state at all, so in income mode they step aside and these
       stand in their place. Every figure comes from the same window and account filter as
       the chart above, so the two can never tell different stories. */
    var incCards = '';
    if (mode === 'in') {
      var gi = {}, gkeys = [], gname = {}, kx;
      /* an entry stores its category as a position in the app's list, not as an id: resolve the
         position first, or every old row collapses into one unnamed group */
      var normId = function (c) {
        var sid = String(c == null ? '' : c).trim();
        if (/^\d+$/.test(sid) && typeof window.__mlIdx === 'function') {
          try { var ix0 = window.__mlIdx(+sid); if (ix0 && ix0.id) return String(ix0.id); } catch (eN) { }
        }
        return sid;
      };
      for (kx in inc.c) {
        var nid = normId(kx), par = nid;
        try { if (typeof window.__mlParentOf === 'function') par = window.__mlParentOf(nid) || nid; } catch (ep) { }
        gi[par] = (gi[par] || 0) + inc.c[kx];
      }
      for (kx in gi) gkeys.push(kx);
      gkeys.sort(function (p1, q1) { return gi[q1] - gi[p1]; });
      var incTot = inc.v || 0;
      var ramp = ['var(--accent)', 'color-mix(in srgb,var(--accent) 58%,#2fb8a0)', 'color-mix(in srgb,var(--accent) 48%,#8b5cf6)', 'color-mix(in srgb,var(--accent) 42%,#e0a33a)', 'color-mix(in srgb,var(--accent) 34%,#d2743c)', 'var(--mt-ink2)'];
      var top = gkeys.slice(0, 6), restSum = 0;
      for (kx = 6; kx < gkeys.length; kx++) restSum += gi[gkeys[kx]];
      var segs = [], legRows = '';
      top.forEach(function (g, ix) {
        var nm = anCatName(g) || g;
        var col = ramp[ix % ramp.length];
        segs.push({ v: gi[g], c: col });
        legRows += '<li><i style="background:' + col + '"></i><span class="mt-donut-name">' + esc(nm) + '</span><span class="mt-donut-share" dir="ltr">' + Math.round(gi[g] / (incTot || 1) * 100) + '%</span><span class="mt-donut-amt" dir="ltr">' + anFmt(gi[g]) + '</span></li>';
      });
      if (restSum > 0) {
        segs.push({ v: restSum, c: ramp[5] });
        legRows += '<li><i style="background:' + ramp[5] + '"></i><span class="mt-donut-name">' + t('Other categories', '\u062a\u0635\u0646\u064a\u0641\u0627\u062a \u062a\u0627\u0646\u064a\u0629') + '</span><span class="mt-donut-share" dir="ltr">' + Math.round(restSum / (incTot || 1) * 100) + '%</span><span class="mt-donut-amt" dir="ltr">' + anFmt(restSum) + '</span></li>';
      }
      /* the ring, drawn the same way round as the app's */
      var RC = 2 * Math.PI * 42, offc = 0, ring = '';
      segs.forEach(function (sg) {
        var len = incTot ? (sg.v / incTot) * RC : 0;
        ring += '<circle cx="50" cy="50" r="42" fill="none" stroke="' + sg.c + '" stroke-width="13" stroke-dasharray="' + len.toFixed(2) + ' ' + (RC - len).toFixed(2) + '" stroke-dashoffset="' + (-offc).toFixed(2) + '"/>';
        offc += len;
      });
      var donut = '<div class="mlan-don"><div class="mlan-ring"><svg viewBox="0 0 100 100" aria-hidden="true" style="transform:rotate(-90deg)">' + ring + '</svg>'
        + '<div class="mlan-ringc"><b>' + anFmt(incTot) + '</b><small>' + t('INCOME', '\u0627\u0644\u062f\u062e\u0644') + '</small></div></div>'
        + '<ul class="mt-donut-legend">' + legRows + '</ul></div>';
      /* a day and a month, over income */
      var iDay = el2 > 0 ? incTot / el2 : 0;
      var dayCard = '<section class="mt-card mlan-im"><h2 class="mt-h" style="margin:0 0 10px">' + t('Month by month', '\u0634\u0647\u0631 \u0628\u0634\u0647\u0631') + '</h2>'
        + '<div class="mlan-imr"><div><b>' + anFmt(iDay) + '</b><span>' + t('A day', '\u0641\u064a \u0627\u0644\u064a\u0648\u0645') + '</span></div>'
        + '<div><b>' + anFmt(incTot) + '</b><span>' + t('A month', '\u0641\u064a \u0627\u0644\u0634\u0647\u0631') + '</span></div></div></section>';
      /* category trends, over income */
      var tRows = '';
      top.forEach(function (g, ix) {
        var nm = anCatName(g) || g, mx0 = gi[top[0]] || 1;
        var col = ramp[ix % ramp.length];
        tRows += '<li><div class="mlan-tn"><span>' + esc(nm) + '</span><b>' + anFmt(gi[g]) + '</b></div><div class="mlan-tb"><u style="width:' + Math.max(4, Math.round(gi[g] / mx0 * 100)) + '%;background:' + col + '"></u></div></li>';
      });
      var trendCard = '<section class="mt-card mlan-it"><h2 class="mt-h" style="margin:0 0 10px">' + t('Category trends', '\u0627\u062a\u062c\u0627\u0647\u0627\u062a \u0627\u0644\u062a\u0635\u0646\u064a\u0641\u0627\u062a') + '</h2><ul>' + tRows + '</ul></section>';
      /* by account, as a share of income */
      var byAcc = {}, accName = {}, accOrder = [], r9b;
      for (kx = 0; kx < E.length; kx++) {
        r9b = E[kx];
        if (!Array.isArray(r9b) || +r9b[2] !== 1) continue;
        if (accId && +r9b[5] !== accId) continue;
        var d9b = String(r9b[1] || '').slice(0, 8);
        if (!/^\d{8}$/.test(d9b)) continue;
        var tm9b = Date.UTC(+d9b.slice(0, 4), +d9b.slice(4, 6) - 1, +d9b.slice(6, 8));
        if (!(tm9b >= win.s && tm9b <= win.e) || tm9b > t0) continue;
        var aid = String(r9b[5] == null ? '0' : r9b[5]);
        if (!byAcc[aid]) { byAcc[aid] = 0; accName[aid] = ''; accOrder.push(aid); }
        byAcc[aid] += (+r9b[3] || 0) / 100;
      }
      for (kx = 0; kx < accs.length; kx++) if (byAcc[String(accs[kx].id)]) accName[String(accs[kx].id)] = accs[kx].name;
      accOrder.sort(function (p2, q2) { return byAcc[q2] - byAcc[p2]; });
      var aRows = '';
      accOrder.forEach(function (id0) {
        if (!byAcc[id0]) return;
        aRows += '<li><div class="mlan-tn"><span>' + esc(accName[id0] || t('Unknown account', '\u062d\u0633\u0627\u0628 \u063a\u064a\u0631 \u0645\u0639\u0631\u0648\u0641')) + '</span><b>' + anFmt(byAcc[id0]) + '</b></div>'
          + '<div class="mlan-tb"><u style="width:' + Math.max(4, Math.round(byAcc[id0] / (incTot || 1) * 100)) + '%;background:var(--mt-in)"></u></div>'
          + '<small>' + Math.round(byAcc[id0] / (incTot || 1) * 100) + '% ' + t('of income', '\u0645\u0646 \u0627\u0644\u062f\u062e\u0644') + '</small></li>';
      });
      var accCard = aRows ? '<section class="mt-card mlan-ia"><h2 class="mt-h" style="margin:0 0 10px">' + t('By account', '\u062d\u0633\u0628 \u0627\u0644\u062d\u0633\u0627\u0628') + '</h2><ul>' + aRows + '</ul></section>' : '';
      incCards = '<div class="mlan-incards">'
        + '<section class="mt-card mlan-iw"><div class="mlan-bh"><h2 class="mt-h" style="margin:0">' + t('Where it goes', '\u0631\u0627\u062d\u062a \u0641\u064a\u0646') + '</h2><span>' + esc(t('1 month', '\u0634\u0647\u0631')) + '</span></div>' + donut + '</section>'
        + dayCard + trendCard + accCard + '</div>';
    }
    body += incCards;

    return { sig: [mode, st.r, accId, key, lang(), el2, len, fp, S, t0, Math.round(sp.v), Math.round(inc.v)].join('|'), body: body, big: mhHtml + bcHtml };
  }
  function anClosePop() { var p = document.getElementById('mlan-pop'); if (p && p.parentNode) p.parentNode.removeChild(p); }
  function anOpenPop(btn) {
    anClosePop();
    var st = anSt(), accs = accounts(), r = btn.getBoundingClientRect();
    var p = el('div', 'mlan-pop'); p.id = 'mlan-pop'; p.setAttribute('role', 'listbox');
    var html = '<button type="button" class="mlan-opt' + (st.a ? '' : ' on') + '" data-a="0"><i>' + (st.a ? '' : AN_TICK) + '</i><span>' + esc(t('All accounts', 'كل الحسابات')) + '</span></button>';
    accs.forEach(function (a) {
      var on = +st.a === +a.id;
      html += '<button type="button" class="mlan-opt' + (on ? ' on' : '') + '" data-a="' + esc(a.id) + '"><i>' + (on ? AN_TICK : '') + '</i><span>' + esc(a.name) + '</span></button>';
    });
    p.innerHTML = html;
    mlvTok(p);
    document.body.appendChild(p);
    var pr = p.getBoundingClientRect(), top = r.bottom + 6, left = r.left;
    if (top + pr.height > window.innerHeight - 10) top = Math.max(10, r.top - pr.height - 6);
    if (left + pr.width > window.innerWidth - 8) left = Math.max(8, window.innerWidth - pr.width - 8);
    p.style.top = top + 'px'; p.style.left = left + 'px'; p.style.minWidth = Math.max(190, r.width) + 'px';
    btn.setAttribute('aria-expanded', 'true');
  }
  function anPlural() {
    var a = document.querySelector('.mt-analysis');
    if (!a) return;
    var ar = lang() === 'ar';
    var d = a.querySelectorAll('.mt-card .mt-dim'), i, x, mm, n;
    for (i = 0; i < d.length; i++) {
      x = String(d[i].textContent || '').trim();
      mm = /^(\d+)\s*months?$/.exec(x);
      if (mm) {
        n = parseInt(mm[1], 10);
        /* the app leaves this period label in English in both languages, and in Arabic it read "month 1" */
        d[i].textContent = ar ? (n === 1 ? 'شهر واحد' : n + ' شهور') : (n === 1 ? '1 month' : n + ' months');
      } else if (x === '1 شهور') d[i].textContent = ar ? 'شهر واحد' : '1 month';
      else if (x === '1 month' && ar) d[i].textContent = 'شهر واحد';
      else if (x === 'شهر واحد' && !ar) d[i].textContent = '1 month';
    }
  }
  /* the app's own category labels on this screen: a name that is only a shop name reads Uncategorized.
     Only category label nodes are rewritten (legend name, trend name, ring label). Account rows in
     "By account" and entry rows in "Biggest entries" share .mt-row-name and keep their own names. */
  function mlLabelPass(root) {
    try {
      if (!root) return;
      var raw = catRawNow(), ids = [], i, k, rec, der, alt;
      if (!raw || typeof raw !== 'object') return;
      if (Array.isArray(raw)) { for (i = 0; i < raw.length; i++) { rec = raw[i]; if (rec && typeof rec === 'object') ids.push(String(rec.id != null ? rec.id : '')); } }
      else { for (k in raw) ids.push(String(k)); }
      var words = [];
      for (i = 0; i < ids.length; i++) {
        if (!ids[i]) continue;
        der = String(mlDerivedName(ids[i]) || '').trim();
        if (der && der.length > 1) words.push(der);
      }
      if (!words.length) return;
      alt = t('Uncategorized', '\u063a\u064a\u0631 \u0645\u0635\u0646\u0641');
      var skip = function (n) {
        for (var p = n; p && p !== root.parentNode; p = p.parentNode) {
          if (p.classList && (p.classList.contains('mlan-mh') || p.classList.contains('mlan-big') || p.classList.contains('mlan-root'))) {
            if (p.classList.contains('mlan-mh') || p.classList.contains('mlan-big')) return true;
          }
        }
        return false;
      };
      var tw = document.createTreeWalker(root, NodeFilter.SHOW_TEXT, null), hits = [];
      while (tw.nextNode()) hits.push(tw.currentNode);
      for (i = 0; i < hits.length; i++) {
        var tn = hits[i], tx = String(tn.nodeValue || '').trim();
        if (!tx || words.indexOf(tx) < 0) continue;
        var pe = tn.parentNode;
        var inScope = !!(pe && pe.classList && (pe.classList.contains('mt-legend-name') || pe.classList.contains('mt-trend-name') || pe.classList.contains('mt-ring-label')));
        if (!inScope || skip(pe)) continue;
        tn.nodeValue = tn.nodeValue.replace(tx, alt);
      }
    } catch (e) { }
  }
  /* the app's four spending-only cards, English and Arabic headings */
  var AN_SPEND = /^(Where it goes|Month by month|Category trends|By account|فلوسك رايحة فين|راحت فين|شهر بشهر|ترند التصنيفات|اتجاهات التصنيفات|حسب الحساب)$/;
  var anHid = [];
  /* the app's headings for the two cards this pass restyles, in both languages */
  var AN_BIG = /^(Biggest entries|\u0623\u0643\u0628\u0631 \u0627\u0644\u062d\u0631\u0643\u0627\u062a)$/;
  var AN_BILLS = /^(Bills and subscriptions|\u0627\u0644\u0641\u0648\u0627\u062a\u064a\u0631 \u0648\u0627\u0644\u0627\u0634\u062a\u0631\u0627\u0643\u0627\u062a)$/;
  function anTag() {
    try {
      var a = document.querySelector('.mt-analysis');
      if (!a) return;
      var cards = a.querySelectorAll('.mt-card'), i, c, h, tx;
      for (i = 0; i < cards.length; i++) {
        c = cards[i];
        if (c.classList.contains('mlan-oldbig') || c.classList.contains('mlan-oldbills')) continue;
        h = c.querySelector(':scope > .mt-card-head > h2');
        tx = h ? String(h.textContent || '').trim() : '';
        if (!tx) continue;
        if (AN_BIG.test(tx)) c.classList.add('mlan-oldbig');
        else if (AN_BILLS.test(tx)) c.classList.add('mlan-oldbills');
      }
    } catch (e) { }
  }
  /* a comparison against a zero base is "new", not 0%. Each number is isolated so the
     sign and the percent stay on the correct side in Arabic. */
  function anTail(tot, ptotal, pct) {
    var iso = function (v) { return '<i>' + v + '</i>'; };
    if (!ptotal) return '\u00b7 ' + (tot > 0 ? t('new', 'جديد') : '\u2014');
    return t('vs', 'مقابل') + ' ' + iso(anFmt(ptotal)) + ' \u00b7 '
      + iso((tot > 0 ? '+' : (tot < 0 ? '\u2212' : '')) + Math.abs(pct) + '%');
  }
  /* Arabic counts: one, dual, 3-10 plural, 11+ singular. A bare numeral in front of a
     singular noun is wrong in Arabic. */
  function anArCount(n, one, dual, few, many) {
    if (n === 1) return one;
    if (n === 2) return dual;
    if (n >= 3 && n <= 10) return n + ' ' + few;
    return n + ' ' + many;
  }
  /* the app's Arabic hint under the bills card is machine Arabic; use his wording */
  function anHint() {
    try {
      if (lang() !== 'ar') return;
      var hs = document.querySelectorAll('.mt-root .mt-hint'), i, e, s, n;
      for (i = 0; i < hs.length; i++) {
        e = hs[i]; s = String(e.textContent || '');
        if (s.indexOf('بتضيفها بنفسك') < 0) continue;
        n = s.replace(/إنّ?\s*اللي/, 'إنت اللي').replace(/من بنك/g, 'من البنك');
        if (n !== s) e.textContent = n;
      }
    } catch (e2) { }
  }
  /* a row subtitle must never end in an ellipsis mid-value. The app joins the parts of a subtitle
     with a middot (type, account, time, then the note, which can be a 150-character bank line), so
     the tail segments are dropped until the line fits whole. The note stays on the entry itself. */
  function anSub() {
    try {
      var metas = document.querySelectorAll('.mt-root .mt-row-meta, .mt-root .mt-account-meta'), i, m, cur, full, seg, guard;
      for (i = 0; i < metas.length; i++) {
        m = metas[i];
        cur = String(m.textContent || '');
        full = m.__mlfull;
        if (full === undefined || (cur !== full && cur.indexOf(' \u00b7 ') >= 0)) { full = m.__mlfull = cur; }
        /* the subtitle keeps the page's language even when the app formatted it before a language switch */
        var lf = andFix(full, lang() === 'ar' ? 'ar' : 'en');
        if (lf !== full) { full = lf; m.__mlfull = lf; }
        if (cur !== full) { m.textContent = full; }
        if (!m.clientWidth) continue;
        if (m.scrollWidth <= m.clientWidth + 1) continue;
        seg = full.split(' \u00b7 ');
        guard = 0;
        while (seg.length > 1 && guard++ < 12) {
          seg.pop();
          m.textContent = seg.join(' \u00b7 ');
          if (m.scrollWidth <= m.clientWidth + 1) break;
        }
      }
    } catch (e) { }
  }
  function anPass() {
    var a = document.querySelector('.mt-analysis');
    if (!a) return;
    anCss();
    if (!a.classList.contains('mlan-on')) a.classList.add('mlan-on');
    var o = anHtml();
    var root = document.getElementById('mlan-root');
    if (!root) root = el('div', 'mlan-root');
    root.id = 'mlan-root';
    if (root.getAttribute('data-sig') !== o.sig) { root.innerHTML = o.body; root.setAttribute('data-sig', o.sig); }
    if (a.firstElementChild !== root) a.insertBefore(root, a.firstElementChild);
    var foot = null, kids = a.children, i;
    for (i = 0; i < kids.length; i++) if (kids[i].classList && kids[i].classList.contains('mt-foot-note')) { foot = kids[i]; break; }
    var node = document.getElementById('mlan-big');
    if (!node) node = el('div', 'mlan-bigwrap');
    node.id = 'mlan-big';
    if (node.getAttribute('data-sig') !== o.sig) { node.innerHTML = o.big; node.setAttribute('data-sig', o.sig); }
    if (foot ? node.nextElementSibling !== foot : a.lastElementChild !== node) a.insertBefore(node, foot || null);
    anPlural();
    mlLabelPass(a);
    anTag();
    anSub();
    /* in income mode the app's spending-only cards step aside for the income versions above.
       Track the nodes we hid: the app renames the same cards in Arabic, so a heading match
       alone left them hidden for good after a language switch. */
    try {
      var inm = anSt().m === 'in', secs = a.children, si, ch2, h2, ht;
      for (si = 0; si < secs.length; si++) {
        ch2 = secs[si];
        if (!ch2.classList || !ch2.classList.contains('mt-card')) continue;
        if (ch2.classList.contains('mlan-iw') || ch2.classList.contains('mlan-it') || ch2.classList.contains('mlan-ia') || ch2.classList.contains('mlan-im')) continue;
        h2 = ch2.querySelector('h2'); ht = h2 ? String(h2.textContent || '').trim() : '';
        if (!AN_SPEND.test(ht)) continue;
        if (inm) { ch2.style.display = 'none'; if (anHid.indexOf(ch2) < 0) anHid.push(ch2); }
      }
      if (!inm) {
        for (si = 0; si < anHid.length; si++) { try { anHid[si].style.display = ''; } catch (e0) { } }
        anHid.length = 0;
        /* belt and braces: nothing of ours may leave one of those cards hidden in Expenses */
        var allc = a.querySelectorAll('.mt-card');
        for (si = 0; si < allc.length; si++) {
          if (allc[si].style.display === 'none') {
            var ah = allc[si].querySelector('h2');
            if (ah && AN_SPEND.test(String(ah.textContent || '').trim())) allc[si].style.display = '';
          }
        }
      }
    } catch (ein) { }
  }
  document.addEventListener('click', function (ev) {
    var tg = ev.target;
    if (!tg || !tg.closest) return;
    var ab = tg.closest('#mlan-accbtn');
    if (ab) { ev.preventDefault(); ev.stopPropagation(); anOpenPop(ab); return; }
    var op = tg.closest('.mlan-opt');
    if (op) {
      ev.preventDefault(); ev.stopPropagation();
      var s1 = anSt(); s1.a = +op.getAttribute('data-a') || 0; anSave(s1); anClosePop(); anPass();
      return;
    }
    if (document.getElementById('mlan-pop')) { anClosePop(); var eb = document.getElementById('mlan-accbtn'); if (eb) eb.setAttribute('aria-expanded', 'false'); }
    var b = tg.closest('[data-an]');
    if (!b) return;
    ev.preventDefault(); ev.stopPropagation();
    var what = b.getAttribute('data-an'), s2 = anSt();
    if (what === 'r') { s2.r = b.getAttribute('data-v'); anSave(s2); anPass(); return; }
    if (what === 'm') { s2.m = b.getAttribute('data-v'); anSave(s2); anPass(); return; }
    var an = document.querySelector('.mt-analysis'), navs = an ? an.querySelectorAll('.mt-monthbar .mt-nav') : [];
    if (what === 'prev' && navs[0]) navs[0].click();
    else if (what === 'next' && navs[1]) navs[1].click();
    anPass(); setTimeout(anPass, 50); setTimeout(anPass, 220); setTimeout(anPass, 520);
  }, true);
  setInterval(function () { try { anPass(); } catch (e) { } }, 400);
  /* row subtitles are trimmed on every screen, not only while Analysis is mounted */
  setInterval(function () { try { anSub(); anHint(); } catch (e) { } }, 700);
  /* ===== Budgets: the cycle pulse, then the categories closest to their limit =====
     Replaces the app's hero and its long category list. Everything here is a theme token,
     so it follows light/dark and every accent. The app's own edit flow is left alone:
     while its inline inputs are on screen this block steps aside. */
  var BUK = 'money-tracker.budgets.v1';
  function buLimits() {
    var o, r = {}, k;
    try { o = JSON.parse(localStorage.getItem(BUK) || '{}') || {}; } catch (e) { return r; }
    for (k in o) if (+o[k] > 0) r[k] = (+o[k] || 0) / 100;
    return r;
  }
    /* a bank, a wallet or a cash withdrawal is not a merchant */
  function mlNotMerchant(m) {
    var x = String(m == null ? '' : m).replace(/\s+/g, ' ').trim().toLowerCase();
    if (!x) return true;
    if (/^(atm|cash withdrawal|cash|withdrawal|transfer|bank transfer)\b/.test(x)) return true;
    if (/^(qnb|nbe|cib|hsbc|banque misr|bm|alex ?bank|aaib|mashreq|adcb|faisal|emirates nbd|saib|credit agricole|nbg|attijari|hdb|edb|t[bp]e|telda|vodafone cash|orange cash|etisalat cash|instapay|valU|migo|axis|egy bank)\b/.test(x)) return true;
    if (x.indexOf('\u0633\u062d\u0628') === 0 || x.indexOf('\u062a\u062d\u0648\u064a\u0644') === 0) return true;
    try {
      var ac = accounts();
      for (var i = 0; i < ac.length; i++) {
        var nm = String(ac[i].name == null ? '' : ac[i].name).trim().toLowerCase();
        if (nm && (x === nm || x.indexOf(nm) === 0)) return true;
      }
    } catch (e) { }
    return false;
  }
  function buIsMove(c) {
    var id = String(c == null ? '' : c).toLowerCase();
    if (!id) return false;
    if (id === 'cashwd' || id === '@transfer' || id === 'transfer') return true;
    var nm = '';
    try { nm = String(buNameRaw(c) || '').trim().toLowerCase(); } catch (e) { }
    return nm === 'transfer' || nm === 'cash withdrawal' || nm === '\u0633\u062d\u0628 \u0643\u0627\u0634' || nm === '\u062a\u062d\u0648\u064a\u0644';
  }
  function buKey(id) {
    /* the key has to be the category id, never its label: a label changes with the language, so
       name-keyed limits and id-keyed spending stop meeting the moment the app switches to Arabic */
    try {
      var s = String(id == null ? '' : id).trim();
      /* older entries stored the category as its position in the app's category list */
      if (/^\d+$/.test(s) && typeof window.__mlIdx === 'function') {
        var ix = window.__mlIdx(+s);
        if (ix && ix.id) return String(ix.id).toLowerCase();
      }
      if (s && typeof window.__mlCat === 'function') {
        var cc = window.__mlCat(s);
        if (cc && cc.id) return String(cc.id).toLowerCase();
      }
    } catch (e) { }
    try { var n = buNameRaw(id); if (n) return String(n).trim().toLowerCase(); } catch (e) { }
    return String(id == null ? '' : id).trim().toLowerCase();
  }
function buData() {
    var S = window.MLS ? window.MLS() : 25;
    var key = anViewed(S), cr = anCycle(key, S), t0 = anTodayT();
    var s = cr[0], e = cr[1], n = Math.round((e - s) / 864e5) + 1;
    var live = t0 >= s && t0 <= e;
    var el = live ? Math.round((t0 - s) / 864e5) + 1 : (t0 > e ? n : 0);
    var left = Math.max(0, n - el);
    var lim = buLimits(), spend = {}, tot = 0, c, i, x, d, a, end = anIso(live ? t0 : e), start = anIso(s);
    var all = entriesArr();
    for (i = 0; i < all.length; i++) {
      x = all[i];
      if (!Array.isArray(x) || +x[2] !== 0) continue;
      d = String(x[1] || '').slice(0, 8);
      if (!d || d < start || d > end) continue;
      c = (x[4] === 0 || x[4]) ? String(x[4]) : 'other'; a = (+x[3] || 0) / 100;
      /* money moving between his own accounts is not spending: no transfer leg, no cash withdrawal */
      if (buIsMove(c)) continue;
      spend[c] = (spend[c] || 0) + a;
    }
    /* entries carry whatever category id the app wrote; the limits are keyed by the tree id.
       Resolve both through the app's own name resolver so the two views count the same money. */
    var limTot = 0, sk = {}, lk = {}, lkOrig = {}, kk;
    for (c in lim) { kk = buKey(c); lk[kk] = (lk[kk] || 0) + lim[c]; if (!lkOrig[kk]) lkOrig[kk] = c; }
    for (c in spend) { kk = buKey(c); sk[kk] = (sk[kk] || 0) + spend[c]; }
    /* the budget lists only what he put in it himself, never every category that has spending */
    var list = [];
    for (kk in lk) { limTot += lk[kk]; tot += (sk[kk] || 0); list.push({ c: lkOrig[kk], v: sk[kk] || 0, l: lk[kk] }); }
    list.sort(function (p, q) {
      var pp = p.l ? p.v / p.l : -1, qq = q.l ? q.v / q.l : -1;
      if (pp < 0 && qq >= 0) return 1;
      if (qq < 0 && pp >= 0) return -1;
      if (pp < 0) return q.v - p.v;
      return qq - pp;
    });
    return { s: s, e: e, n: n, el: el, left: left, live: live, lim: lim, limTot: limTot, tot: tot, list: list, key: key };
  }
  function buCol(p) { return p >= 100 ? 'var(--mt-out)' : p >= 80 ? 'var(--mt-near)' : 'var(--mt-in)'; }
  /* a category name, never the stored id: his ledger has categories whose record
     is an object, and ids that look like "44" or "cmx40kt83". */
  /* one category-name resolver: every stored shape this app has ever written.
     array of [id, name], array of objects, object map keyed by id, and a translated
     name held either as a string or as {ar, en}. The fallback is Arabic, never an id. */
  function buCatList() {
    var raw = null, out = [], i, k, o, arr = null;
    try { raw = JSON.parse(localStorage.getItem(CAT) || '[]'); } catch (e) { return out; }
    if (!raw || typeof raw !== 'object') return out;
    if (Array.isArray(raw)) arr = raw;
    else if (Array.isArray(raw.cats)) arr = raw.cats;
    else if (Array.isArray(raw.items)) arr = raw.items;
    else if (Array.isArray(raw.list)) arr = raw.list;
    else { arr = []; for (k in raw) { o = raw[k]; if (o && typeof o === 'object' && !Array.isArray(o)) { if (o.id == null) o.id = k; arr.push(o); } } }
    for (i = 0; i < arr.length; i++) {
      o = arr[i];
      if (!o) continue;
      if (Array.isArray(o)) out.push({ id: o[0], en: o[1], ar: o[2] });
      else if (typeof o === 'object') out.push(o);
    }
    return out;
  }
  /* a category label is never a shop name: if the stored name is only the top merchant word, read Uncategorized */
  function buName(id) {
    var n = buNameRaw(id);
    try {
      var nm = String(n == null ? '' : n).trim().toLowerCase();
      var der = String(mlDerivedName(id) || '').trim().toLowerCase();
      if (nm && (nm === der || mlMerWords(id).indexOf(nm) > -1)) return t('Uncategorized', '\u063a\u064a\u0631 \u0645\u0635\u0646\u0641');
    } catch (e) { }
    return n;
  }
  function mlMerWords(id) {
    var sid = String(id == null ? '' : id), out = [], i, r, arr, c, m, k;
    try {
      var ents = entriesArr();
      for (i = 0; i < ents.length && i < 4000; i++) {
        r = ents[i]; if (!r || typeof r !== 'object') continue;
        arr = Array.isArray(r);
        c = String((arr ? r[4] : r.c) == null ? '' : (arr ? r[4] : r.c)).trim();
        if (c !== sid) continue;
        m = String((arr ? r[8] : r.m) == null ? '' : (arr ? r[8] : r.m)).trim().toLowerCase();
        if (m && out.indexOf(m) < 0) out.push(m);
      }
    } catch (e) { }
    return out;
  }
  function buNameRaw(id) {
    var sid = String(id == null ? '' : id), list, i, j, o, oid, n;
    /* the app's own resolver, once it has loaded, is the single source of truth */
    try {
      if (typeof window.__mlGrp === 'function') {
        var pg = window.__mlGrp(sid);
        if (pg) { var pn = String(pg[lang()] || '').trim(); if (pn) return pn; }
      }
    } catch (eg) { }
    try {
      if (typeof window.__mlCat === 'function') {
        var c0 = window.__mlCat(sid);
        if (c0 && String(c0.id) === sid) {
          var nm0 = String(c0[lang()] || '').trim();
          if (nm0 && nm0 !== sid && !/^[0-9]+$/.test(nm0) && !/^c(?=[a-z0-9]*[0-9])[a-z0-9]{7,}$/i.test(nm0)) return nm0;
        }
      }
    } catch (e0) { }
    list = buCatList();
    var keys = [lang(), lang() === 'ar' ? 'en' : 'ar', 'name', 'label', 'title', 'text', 'value', 'display'];
    for (i = 0; i < list.length; i++) {
      o = list[i];
      oid = o.id != null ? o.id : (o.key != null ? o.key : (o.slug != null ? o.slug : (o.code != null ? o.code : '')));
      if (String(oid) !== sid) continue;
      for (j = 0; j < keys.length; j++) {
        n = o[keys[j]];
        if (n && typeof n === 'object') n = n[lang()] || n.ar || n.en || n.name || '';
        if (typeof n === 'string') {
          n = n.trim();
          if (n && n !== sid && !/^[0-9]+$/.test(n) && !/^c(?=[a-z0-9]*[0-9])[a-z0-9]{7,}$/i.test(n)) return n;
        }
      }
      break;
    }
    var b = NAMES[sid];
    if (b) return b[lang() === 'ar' ? 1 : 0];
    /* a category is never named after a shop: an id with no record reads Uncategorized */
    return t('Unnamed', '\u063a\u064a\u0631 \u0645\u0633\u0645\u0649');
  }
  /* the donut legend must show the whole category name, not an ellipsis: two lines, never clipped */
  (function () {
    try {
      var st = document.createElement('style');
      st.id = 'ml-legfix';
      st.textContent = '.mt-donut-name{white-space:normal!important;overflow:visible!important;text-overflow:clip!important;line-height:1.18!important;font-size:11.5px!important;word-break:break-word}'
        + '.mt-donut-legend li{align-items:flex-start!important}'
        + '.mt-donut-legend li>i{margin-top:4px!important}';
      if (!document.getElementById('ml-legfix')) document.head.appendChild(st);
    } catch (e) { }
  })();
  /* ---------- label for an id with no record, taken from its own transactions (no write) ---------- */
  var MLD_SIG = null, MLD_MAP = {};
  function mlDerivedName(id) {
    var sid = String(id == null ? '' : id), i, r, arr, c, mer, note, sig;
    if (!sid) return '';
    try {
      var raw = localStorage.getItem(K) || '[]';
      sig = raw.length + '|' + raw.slice(-40);
      if (sig !== MLD_SIG) {
        var ent = [], j, obj;
        try { obj = JSON.parse(raw); } catch (x0) { obj = []; }
        if (Array.isArray(obj)) ent = obj;
        else if (obj && typeof obj === 'object') { for (j in obj) ent.push(obj[j]); }
        var best = {}, cnt = {}, tot = {};
        for (i = 0; i < ent.length; i++) {
          r = ent[i];
          if (!r || typeof r !== 'object') continue;
          arr = Array.isArray(r);
          c = String((arr ? r[4] : r.c) == null ? '' : (arr ? r[4] : r.c)).trim();
          if (!c) continue;
          mer = String((arr ? r[8] : r.m) == null ? '' : (arr ? r[8] : r.m)).trim();
          note = String((arr ? r[6] : r.n) == null ? '' : (arr ? r[6] : r.n)).trim();
          var word = mer || note;
          if (!word) continue;
          cnt[c] = cnt[c] || {};
          cnt[c][word] = (cnt[c][word] || 0) + 1;
          tot[c] = tot[c] || {};
          tot[c][word] = (tot[c][word] || 0) + Math.abs(+((arr ? r[3] : r.a)) || 0);
          if (!best[c] || cnt[c][word] > cnt[c][best[c]] || (cnt[c][word] === cnt[c][best[c]] && tot[c][word] > tot[c][best[c]])) best[c] = word;
        }
        MLD_MAP = best; MLD_SIG = sig;
      }
      return MLD_MAP[sid] || '';
    } catch (x1) { return ''; }
  }
  /* ---------- category repair: ids a transaction uses that have no record ---------- */
  var CATFIX_FLAG = 'ml:catfix:v1', CATFIX_BAK = 'ml:catfix:backup', CATFIX_REP = 'ml:catfix:report';
  function catRawNow() { try { return JSON.parse(localStorage.getItem(CAT) || 'null'); } catch (x) { return null; } }
  function catHaveMap(raw) {
    var m = {}, i, k, o;
    if (Array.isArray(raw)) { for (i = 0; i < raw.length; i++) { o = raw[i]; if (Array.isArray(o)) m[String(o[0])] = 1; else if (o && o.id != null) m[String(o.id)] = 1; } }
    else if (raw && typeof raw === 'object') { for (k in raw) m[String(k)] = 1; }
    return m;
  }
  function adoptOrphans(force) {
    var out = { found: 0, named: [], unnamed: [], wrote: 0 };
    try {
      if (!force && localStorage.getItem(CATFIX_FLAG)) return out;
      var raw = catRawNow(), have = catHaveMap(raw), ent = entriesArr(), want = {}, order = [], i, c, e, w, nm;
      if (!ent.length) { try { var em = JSON.parse(localStorage.getItem(K) || 'null'); if (em && typeof em === 'object' && !Array.isArray(em)) { ent = []; for (var ek in em) ent.push(em[ek]); } } catch (x7) { } }
      var known = [], tomb = [], kk;
      try { known = JSON.parse(localStorage.getItem('ml:catfix:known') || '[]') || []; } catch (x3) { known = []; }
      try { tomb = JSON.parse(localStorage.getItem('ml:catfix:tomb') || '[]') || []; } catch (x4) { tomb = []; }
      if (!Array.isArray(known)) known = [];
      if (!Array.isArray(tomb)) tomb = [];
      var readN = 0;
      for (i = 0; i < ent.length; i++) {
        e = ent[i];
        if (!e || typeof e !== 'object') continue;
        var arr = Array.isArray(e), cId = arr ? e[4] : e.c, cAmt = arr ? e[3] : e.a, cMer = arr ? e[8] : e.m, cNote = arr ? e[6] : e.n;
        readN += 1;
        c = String(cId == null ? '' : cId).trim();
        if (!c || have[c] || NAMES[c]) continue;
        if (!want[c]) { want[c] = { best: '', bestN: 0, names: {}, sum: 0, n: 0 }; order.push(c); }
        w = want[c]; w.n += 1; w.sum += Math.abs(+cAmt || 0);
        nm = String(cMer == null ? '' : cMer).trim() || String(cNote == null ? '' : cNote).trim();
        if (nm) { w.names[nm] = (w.names[nm] || 0) + 1; if (w.names[nm] > w.bestN) { w.bestN = w.names[nm]; w.best = nm; } }
        try { if (!w.xf && /(transfer|instapay|\bipn\b|\u062a\u062d\u0648\u064a\u0644|\u062d\u0648\u0627\u0644\u0629|\u062d\u0648\u0651\u0644)/i.test(String(cNote || '') + ' ' + String(cMer || ''))) w.xf = 1; } catch (exf) { }
      }
      out.read = readN;
      for (i = 0; i < known.length; i++) {
        kk = String(known[i]);
        if (have[kk] || want[kk] || tomb.indexOf(kk) >= 0) continue;
        tomb.push(kk);
      }
      if (tomb.length) {
        var keep = [], t2;
        for (i = 0; i < order.length; i++) {
          t2 = order[i];
          if (tomb.indexOf(String(t2)) >= 0) { delete want[t2]; continue; }
          keep.push(t2);
        }
        order = keep;
      }
      try { localStorage.setItem('ml:catfix:tomb', JSON.stringify(tomb)); } catch (x5) { }
      out.found = order.length;
      /* ---- match an orphan id to a record that already exists, before ever creating one ---- */
      function mlNorm(v) {
        var s3 = String(v == null ? '' : v).toLowerCase();
        s3 = s3.replace(/[\u064b-\u0652\u0640]/g, '');
        s3 = s3.replace(/^builtin[._\-\s]*/, '');
        s3 = s3.replace(/^cat[._\-\s]*/, '');
        s3 = s3.replace(/[^a-z0-9\u0600-\u06ff]+/g, '');
        return s3;
      }
      var mIndex = {}, mIds = {};
      function mAdd(key, id) {
        var k = mlNorm(key);
        if (!k || id == null || id === '') return;
        mIndex[k] = mIndex[k] || {};
        mIndex[k][String(id)] = 1;
        mIds[String(id)] = 1;
      }
      (function () {
        var list = buCatList(), ii, oo, oid;
        for (ii = 0; ii < list.length; ii++) {
          oo = list[ii]; if (!oo || typeof oo !== 'object') continue;
          oid = oo.id != null ? oo.id : (oo.key != null ? oo.key : (oo.slug != null ? oo.slug : ''));
          if (oid === '' || oid == null) continue;
          mAdd(oid, oid);
          mAdd(oo.en || oo.name || '', oid);
          mAdd(oo.ar || '', oid);
        }
        for (var nb in NAMES) { mAdd(nb, nb); mAdd(NAMES[nb][0], nb); mAdd(NAMES[nb][1], nb); }
      })();
      var rew = {}, mMatched = [], mAmbig = [], keepIds = [];
      for (i = 0; i < order.length; i++) {
        c = order[i]; w = want[c];
        var probes = [c], seenC = {}, cands = [];
        if (w.best) probes.push(w.best);
        for (var pi = 0; pi < probes.length; pi++) {
          var hit = mIndex[mlNorm(probes[pi])] || {}, hk;
          for (hk in hit) {
            if (String(hk) === String(c) || seenC[hk]) continue;
            seenC[hk] = 1; cands.push({ id: String(hk), why: pi === 0 ? 'id' : 'label' });
          }
        }
        if (cands.length === 1) {
          rew[c] = cands[0].id;
          mMatched.push({ from: c, to: cands[0].id, why: cands[0].why, count: w.n, amount: Math.round(w.sum / 100), name: buName(cands[0].id) });
        } else if (cands.length > 1) {
          mAmbig.push({ id: c, count: w.n, amount: Math.round(w.sum / 100), cands: cands.map(function (x) { return x.id; }) });
        } else {
          keepIds.push(c);
        }
      }
      order = keepIds;
      out.found = order.length;
      out.matched = mMatched;
      out.ambiguous = mAmbig;
      out.rewrote = 0;
      /* rewrite the transactions themselves onto the record that already exists */
      if (Object.keys(rew).length) {
        try {
          var eRaw = localStorage.getItem(K), eObj = JSON.parse(eRaw == null ? '[]' : eRaw), snap = [], changed = 0, ek3, r3, a3, c3, t3;
          if (Array.isArray(eObj)) {
            for (i = 0; i < eObj.length; i++) {
              r3 = eObj[i]; if (!r3 || typeof r3 !== 'object') continue;
              a3 = Array.isArray(r3); c3 = String((a3 ? r3[4] : r3.c) == null ? '' : (a3 ? r3[4] : r3.c)).trim();
              t3 = rew[c3]; if (!t3) continue;
              snap.push([a3 ? r3[0] : (r3.id != null ? r3.id : ''), c3, t3]);
              if (a3) r3[4] = t3; else r3.c = t3;
              changed += 1;
            }
          } else if (eObj && typeof eObj === 'object') {
            for (ek3 in eObj) {
              r3 = eObj[ek3]; if (!r3 || typeof r3 !== 'object') continue;
              a3 = Array.isArray(r3); c3 = String((a3 ? r3[4] : r3.c) == null ? '' : (a3 ? r3[4] : r3.c)).trim();
              t3 = rew[c3]; if (!t3) continue;
              snap.push([a3 ? r3[0] : (r3.id != null ? r3.id : ek3), c3, t3]);
              if (a3) r3[4] = t3; else r3.c = t3;
              changed += 1;
            }
          }
          if (changed) {
            localStorage.setItem('ml:catfix:bakent', JSON.stringify(snap));
            localStorage.setItem(K, JSON.stringify(eObj));
            out.rewrote = changed;
            try { if (window.__mlCatRebuild) window.__mlCatRebuild(); } catch (x9) { }
          }
        } catch (x8) { }
      }
      function catRepWrite() {
        try {
          localStorage.setItem(CATFIX_REP, JSON.stringify({ at: Date.now(), read: out.read, found: out.found, wrote: out.wrote, rewrote: out.rewrote, matched: out.matched, ambiguous: out.ambiguous, named: out.named, unnamed: out.unnamed, tomb: tomb }));
        } catch (x1) { }
      }
      if (!order.length) { catRepWrite(); localStorage.setItem(CATFIX_FLAG, String(Date.now())); return out; }
      var bak = localStorage.getItem(CAT);
      localStorage.setItem(CATFIX_BAK, bak == null ? '' : bak);
      if (String(localStorage.getItem(CATFIX_BAK)) !== String(bak == null ? '' : bak)) return out;
      var isArr = Array.isArray(raw), next = raw;
      if (!next || typeof next !== 'object') next = isArr ? [] : {};
      for (i = 0; i < order.length; i++) {
        c = order[i]; w = want[c];
        if (!w.best) { out.unnamed.push({ id: c, amount: Math.round(w.sum / 100), count: w.n }); continue; }
        /* a record is never invented under the name Uncategorized. A transfer that lost its record
           becomes Transfer; anything else stays unnamed and is reported, never named. */
        var isX = false;
        try { isX = !!w.xf || /(transfer|instapay|\bipn\b|\u062a\u062d\u0648\u064a\u0644|\u062d\u0648\u0627\u0644\u0629|\u062d\u0648\u0651\u0644)/i.test(String(w.best)); } catch (e9) { }
        if (!isX) { out.unnamed.push({ id: c, amount: Math.round(w.sum / 100), count: w.n }); continue; }
        var rec = { id: isArr ? c : undefined, en: 'Transfer', ar: '\u062a\u062d\u0648\u064a\u0644', ic: 'swap', g: 'life', custom: true };
        if (isArr) next.push(rec);
        else next[c] = { en: 'Transfer', ar: '\u062a\u062d\u0648\u064a\u0644', ic: 'swap', g: 'life', custom: true };
        out.named.push({ id: c, name: w.best, count: w.n, amount: Math.round(w.sum / 100) });
        out.wrote += 1;
      }
      if (out.wrote) {
        localStorage.setItem(CAT, JSON.stringify(next));
        if (window.__mlCatRebuild && typeof window.__mlCatRebuild === 'function') { try { window.__mlCatRebuild(); } catch (x0) { } }
      }
      try {
        var nowIds = [], nk, all = catHaveMap(catRawNow());
        for (nk in all) nowIds.push(nk);
        localStorage.setItem('ml:catfix:known', JSON.stringify(nowIds));
      } catch (x6) { }
      catRepWrite();
      localStorage.setItem(CATFIX_FLAG, String(Date.now()));
      return out;
    } catch (err) { return out; }
  }
  window.__mlAdoptOrphans = adoptOrphans;
  window.__mlDerivedRec = function (id) {
    try {
      var n = mlDerivedName(id);
      if (!n) return null;
      return { id: String(id), en: 'Uncategorized', ar: '\u063a\u064a\u0631 \u0645\u0635\u0646\u0641', ic: 'box', g: 'life' };
    } catch (x) { return null; }
  };
  window.__mlCatUndo = function () {
    try {
      var snap = JSON.parse(localStorage.getItem('ml:catfix:bakent') || '[]'), raw = localStorage.getItem(K), obj = JSON.parse(raw == null ? '[]' : raw), i, r, a, byId = {}, byOld = {};
      if (!Array.isArray(snap)) return 0;
      for (i = 0; i < snap.length; i++) byId[String(snap[i][0])] = snap[i][1];
      var n = 0, put = function (r) {
        if (!r || typeof r !== 'object') return;
        var a2 = Array.isArray(r), id2 = String((a2 ? r[0] : r.id) == null ? '' : (a2 ? r[0] : r.id));
        if (byId[id2] == null) return;
        if (a2) r[4] = byId[id2]; else r.c = byId[id2];
        n += 1;
      };
      if (Array.isArray(obj)) obj.forEach(put);
      else if (obj && typeof obj === 'object') { for (var k in obj) put(obj[k]); }
      if (n) localStorage.setItem(K, JSON.stringify(obj));
      return n;
    } catch (e) { return -1; }
  };
  /* ---------- one-tap category check, inside the account sheet ---------- */
  function catCheckCounts() {
    var rep = null, n = 0, recs = 0, have = {}, ent = entriesArr(), i, miss = 0, ids = {}, c;
    try { rep = JSON.parse(localStorage.getItem(CATFIX_REP) || 'null'); } catch (x) { }
    try {
      var rawE = JSON.parse(localStorage.getItem(K) || '[]');
      if (Array.isArray(rawE)) n = rawE.length;
      else if (rawE && typeof rawE === 'object') n = Object.keys(rawE).length;
    } catch (x2) { }
    have = catHaveMap(catRawNow()); recs = Object.keys(have).length;
    if (!ent.length) { try { var em2 = JSON.parse(localStorage.getItem(K) || 'null'); if (em2 && typeof em2 === 'object' && !Array.isArray(em2)) { ent = []; for (var k2 in em2) ent.push(em2[k2]); } } catch (x3) { } }
    for (i = 0; i < ent.length; i++) {
      var r = ent[i]; if (!r || typeof r !== 'object') continue;
      var arr = Array.isArray(r); c = String((arr ? r[4] : r.c) == null ? '' : (arr ? r[4] : r.c)).trim();
      if (c) ids[c] = 1;
    }
    for (var k3 in ids) if (!have[k3] && !NAMES[k3]) miss += 1;
    return { entries: n, records: recs, missing: miss, read: rep && rep.read, wrote: rep && rep.wrote, rewrote: rep && rep.rewrote, matched: rep && rep.matched ? rep.matched.length : 0, ambiguous: rep && rep.ambiguous ? rep.ambiguous.length : 0, unnamed: rep && rep.unnamed ? rep.unnamed.length : 0 };
  }
  function catCheckPaint() {
    var sheet = document.getElementById('mlsheet');
    if (!sheet || document.getElementById('ml-catcheck')) return;
    var card = sheet.querySelector('.mlcard') || sheet.lastElementChild || sheet;
    var d = catCheckCounts();
    var wrap = document.createElement('div');
    wrap.id = 'ml-catcheck';
    wrap.style.cssText = 'margin:12px 0 2px;padding:12px 13px;border-radius:14px;border:1px solid rgba(255,255,255,.16);background:rgba(255,255,255,.06);font:inherit;color:inherit;box-sizing:border-box;width:100%';
    var rows = [
      [t('Transactions', 'معاملات'), d.entries],
      [t('Categories', 'تصنيفات'), d.records],
      [t('No category name', 'من غير اسم'), d.missing],
      [t('Matched to a category he has', 'اتطابقت'), d.matched == null ? '-' : d.matched],
      [t('Transactions moved', 'معاملات اتنقلت'), d.rewrote == null ? '-' : d.rewrote],
      [t('Ambiguous, left alone', 'ملخبطة'), d.ambiguous == null ? '-' : d.ambiguous],
      [t('Named by repair', 'اتسمّت'), d.wrote == null ? '-' : d.wrote]
    ];
    var h = '<div style="font-size:12.5px;font-weight:700;letter-spacing:.06em;text-transform:uppercase;color:var(--mt-ink2,#9aa4b2);margin-bottom:10px">' + t('Category check', 'فحص التصنيفات') + '</div>';
    rows.forEach(function (r) {
      h += '<div style="display:flex;justify-content:space-between;align-items:baseline;gap:10px;padding:4px 0;font-size:13px;line-height:1.25"><span style="opacity:.75;min-width:0;flex:1 1 auto">' + esc(r[0]) + '</span><b style="flex:0 0 auto;font-variant-numeric:tabular-nums">' + esc(String(r[1])) + '</b></div>';
    });
    h += '<button type="button" id="ml-catcheck-copy" style="margin-top:10px;width:100%;padding:10px;border-radius:12px;border:1px solid var(--mt-line,rgba(255,255,255,.18));background:transparent;color:inherit;font:inherit;font-weight:650">' + t('Copy the details', 'انسخ التفاصيل') + '</button>';
    wrap.innerHTML = h;
    card.appendChild(wrap);
    var b = document.getElementById('ml-catcheck-copy');
    if (b) b.addEventListener('click', function () {
      var d0 = catCheckCounts(), rep0 = null;
      try { rep0 = JSON.parse(localStorage.getItem(CATFIX_REP) || 'null'); } catch (xr) { rep0 = null; }
      var txt = 'Transactions: ' + (d0.entries == null ? '-' : d0.entries)
        + '\nCategories: ' + (d0.records == null ? '-' : d0.records)
        + '\nNo name: ' + (d0.missing == null ? '-' : d0.missing)
        + '\nMatched: ' + (d0.matched == null ? '-' : d0.matched) + ' / moved ' + (d0.rewrote == null ? '-' : d0.rewrote) + ' / ambiguous ' + (d0.ambiguous == null ? '-' : d0.ambiguous) + ' / named ' + (d0.wrote == null ? '-' : d0.wrote);
      if (rep0 && rep0.matched && rep0.matched.length) txt += '\n' + rep0.matched.map(function (m) { return m.from + ' > ' + m.to; }).join(', ');
      if (rep0 && rep0.ambiguous && rep0.ambiguous.length) txt += '\nambiguous: ' + rep0.ambiguous.map(function (m) { return m.id; }).join(', ');
      try { navigator.clipboard.writeText(txt); } catch (x) { }
      b.textContent = t('Copied', 'اتنسخ');
    });
  }
  try {
    var _obs = new MutationObserver(function () { if (document.getElementById('mlsheet')) catCheckPaint(); });
    _obs.observe(document.body, { childList: true, subtree: false });
    setInterval(function () { if (document.getElementById('mlsheet')) catCheckPaint(); }, 1500);
  } catch (x8) { }
  var ADOPT_T = null;
  function adoptSoon(ms) {
    if (ADOPT_T) clearTimeout(ADOPT_T);
    ADOPT_T = setTimeout(function () { ADOPT_T = null; try { adoptOrphans(false); } catch (e1) { } }, ms == null ? 900 : ms);
  }
  try { adoptOrphans(false); } catch (e0) { }
  /* the server pull writes the categories store after the page loads, so land after it and again later */
  adoptSoon(1500); setTimeout(function () { adoptOrphans(false); }, 5000); setTimeout(function () { adoptOrphans(false); }, 12000);
  try { document.addEventListener('visibilitychange', function () { if (!document.hidden) adoptSoon(600); }); } catch (e2) { }
  setInterval(function () { adoptOrphans(false); }, 120000);
  try {
    /* route through the live prototype wrapper, never a captured one: an own setItem on
       localStorage shadows Storage.prototype.setItem, and the app's change-tracking
       (markDirty -> scheduled push) lives on that prototype. Capturing it here made every
       later write skip the wrapper, so nothing was queued at save time. */
    localStorage.setItem = function (k, v) { var r = Storage.prototype.setItem.call(localStorage, k, v); if (k === K || k === CAT) adoptSoon(700); return r; };
  } catch (x2) { }

  function buCss() {
    if (document.getElementById('mbu-css')) return;
    var c = document.createElement('style'); c.id = 'mbu-css';
    c.textContent = ''
      + '.mbu-empty{display:flex;flex-direction:column;align-items:center;text-align:center;gap:10px;padding:34px 22px 30px}'
      + '.mbu-empty-i{width:56px;height:56px;border-radius:20px;display:grid;place-items:center;background:var(--mt-fill);border:1px solid var(--mt-line);color:var(--mt-accent)}'
      + '.mbu-empty-t{margin:2px 0 0;font-size:16px;font-weight:750;color:var(--mt-text)}'
      + '.mbu-empty-p{margin:0;font-size:13px;line-height:1.5;color:var(--mt-ink2);max-width:29ch}'
      + '.mbu-empty-b{margin-top:8px;appearance:none;border:0;padding:13px 22px;border-radius:16px;background:var(--mt-accent);color:#fff;font:750 14px/1 var(--mt-font);cursor:pointer}'
      + '.mbu-empty-b:active{opacity:.85}'
      + '.mbu{display:flex;flex-direction:column;gap:13px;padding-bottom:calc(150px + env(safe-area-inset-bottom,0px))}'
      + '.mbu-top{display:flex;align-items:center;gap:6px;padding:0}'
      + '.mbu-nav{width:40px;height:40px;flex:none;display:grid;place-items:center;border-radius:15px;border:1px solid var(--mt-line);background:var(--mt-fill);color:var(--mt-text);font-size:19px;line-height:1;box-shadow:var(--mt-highlight);padding:0;appearance:none;cursor:pointer;-webkit-tap-highlight-color:transparent}'
      + '.mbu-nav:active{transform:scale(.94)}'
      + '.mbu-dt{flex:1 1 auto;min-width:0;text-align:center;font-size:13px;font-weight:680;letter-spacing:-.012em;color:var(--mt-text);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-variant-numeric:tabular-nums}'
      + '.mbu-hero{padding:16px 16px 14px!important}'
      + '.mbu-k{font-size:10.5px;font-weight:750;letter-spacing:.09em;text-transform:uppercase;color:var(--mt-ink2)}'
      + '.mbu-band{position:relative;height:44px;margin-top:20px}'
      + '.mbu-track{position:absolute;left:0;right:0;top:15px;height:10px;border-radius:99px;background:var(--mt-track);overflow:hidden}'
      + '.mbu-track u{display:block;height:100%;border-radius:99px;background:linear-gradient(90deg,var(--mt-in),var(--mt-near))}'
      + '.mbu-proj{position:absolute;top:15px;height:10px;background:repeating-linear-gradient(90deg,var(--mt-out) 0 5px,transparent 5px 9px);opacity:.85}'
      + '.mbu-mark{position:absolute;top:3px;width:2px;height:34px;background:var(--mt-text);border-radius:2px;margin-left:-1px}'
      + '.mbu-mark b{position:absolute;top:-14px;left:50%;transform:translateX(-50%);font-size:10px;font-weight:750;white-space:nowrap;color:var(--mt-text)}'
      + '.mbu-big em,.mbu-uamt em{margin-inline-start:6px}'+ '.mbu-ends{display:flex;justify-content:space-between;font-size:10.5px;color:var(--mt-ink3);margin-top:3px}'
      + '.mbu-say{font-size:13.5px;line-height:1.55;color:var(--mt-ink2);margin:13px 0 0}'
      + '.mbu-say b{color:var(--mt-text);font-weight:750}'
      + '.mbu-say i{font-style:normal;direction:ltr;unicode-bidi:isolate}'
      + '.mbu-pace{display:flex;gap:14px;margin-top:15px}'
      + '.mbu-pace div{display:flex;flex-direction:column;gap:2px;min-width:0;flex:1}'
      + '.mbu-pace b{font-size:15px;font-weight:750;font-variant-numeric:tabular-nums;color:var(--mt-text);direction:ltr;unicode-bidi:isolate}'
      + '.mbu-pace span{font-size:10.5px;color:var(--mt-ink2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}'
      + '.mbu-sec{display:flex;align-items:baseline;gap:9px;margin-top:4px;padding:0 2px}'
      + '.mbu-edit{margin-inline-start:auto;appearance:none;border:0;background:none;padding:2px 0;color:var(--mt-accent);font:750 12.5px/1 var(--mt-font);cursor:pointer;-webkit-tap-highlight-color:transparent}'
      + '.mbu-edit:active{opacity:.6}'
      + '.mbu-sec h2{font-size:15px;font-weight:750;margin:0;color:var(--mt-text)}'
      + '.mbu-sec span{font-size:11.5px;color:var(--mt-ink2)}'
      + '.mbu-rows{display:flex;flex-direction:column;gap:9px}'
      + '.mbu-row{display:flex;align-items:center;gap:11px;padding:11px 13px;border-radius:16px;background:var(--mt-fill);border:1px solid var(--mt-line-soft)}'
      + '.mbu-dot{width:9px;height:9px;border-radius:50%;flex:none}'
      + '.mbu-n{flex:1;min-width:0;display:flex;flex-direction:column;gap:6px}'
      + '.mbu-t{display:flex;justify-content:space-between;align-items:baseline;gap:8px;font-size:13.5px;font-weight:650;color:var(--mt-text)}'
      + '.mbu-t s{text-decoration:none;font-size:11.5px;font-weight:600;color:var(--mt-ink2);font-variant-numeric:tabular-nums;white-space:nowrap}'
      + '.mbu-t s i{font-style:normal;direction:ltr;unicode-bidi:isolate}'
      + '.mbu-bar{height:6px;border-radius:99px;background:var(--mt-track);overflow:hidden}'
      + '.mbu-bar u{display:block;height:100%;border-radius:99px}'
      + '.mbu-p{font-size:12.5px;font-weight:750;min-width:36px;text-align:end;font-variant-numeric:tabular-nums;direction:ltr;unicode-bidi:isolate}'
      + '.mbu-unset{display:flex;align-items:center;justify-content:space-between;gap:10px;padding:11px 13px;border-radius:16px;border:1px dashed var(--mt-line);color:var(--mt-ink2);font-size:12.5px}'
      + '.mbu-unset b{color:var(--mt-text);font-weight:650}'
      + '.mbu-unset i{font-style:normal;direction:ltr;unicode-bidi:isolate;font-variant-numeric:tabular-nums}'
      + '.mbu-btn{appearance:none;font:inherit;font-size:12px;font-weight:700;padding:7px 11px;border-radius:11px;border:1px solid var(--mt-line);background:var(--mt-fill-strong);color:var(--mt-text);cursor:pointer;white-space:nowrap;-webkit-tap-highlight-color:transparent}'
      + '.mbu-btn:active{opacity:.75}';
    document.head.appendChild(c);
  }
  /* only the Budgets route: the Bills screen has a month bar and a card head of its own,
     so matching on structure alone put this block on Bills. The active tab is the truth. */
  function buOnBudgets() {
    var on = document.querySelector('.mt-tabs .mt-tab.is-on');
    if (on) {
      var lab = String(on.getAttribute('aria-label') || '') + ' ' + String(on.textContent || '');
      if (/\S/.test(lab)) return /ميزاني|budget/i.test(lab);
    }
    try { return sessionStorage.getItem('ml:tab') === 'budgets'; } catch (e) { return false; }
  }
  function buScreen() {
    if (!buOnBudgets()) return null;
    var scs = document.querySelectorAll('.mt-view > .mt-screen'), i, j, sc, heads, btn;
    for (i = 0; i < scs.length; i++) {
      sc = scs[i];
      if (!sc.querySelector(':scope > .mt-monthbar')) continue;
      heads = sc.querySelectorAll(':scope > .mt-card-head');
      for (j = 0; j < heads.length; j++) {
        btn = heads[j].querySelector('.mt-link');
        if (btn && !btn.querySelector('svg')) return sc;
      }
    }
    return null;
  }
  function buHtml(d) {
    var h = '', i, r, p, c, set = 0, k;
    for (k in d.lim) set++;
    var dt = anDay(d.s) + ' - ' + anDay(d.e) + ' \u00b7 ' + t('day ' + d.el + ' of ' + d.n, 'يوم ' + d.el + ' من ' + d.n);
    var bandPct = d.n ? Math.round(d.el / d.n * 100) : 0;
    var proj = d.el > 0 ? d.tot / d.el * d.n : 0, over = proj - d.limTot;
    var pcol = buCol(d.limTot ? Math.round(proj / d.limTot * 100) : 0);
    h += '<div class="mbu-top"><button type="button" class="mbu-nav" data-bu="prev" aria-label="' + esc(t('Previous month', 'الشهر اللي فات')) + '">\u203a</button>'
      + '<span class="mbu-dt">' + esc(dt) + '</span>'
      + '<button type="button" class="mbu-nav" data-bu="next" aria-label="' + esc(t('Next month', 'الشهر الجاي')) + '">\u2039</button></div>';
    var buEmpty = true; for (k in d.lim) { buEmpty = false; break; }
    if (buEmpty) {
      h += '<section class="mt-card mbu-empty"><div class="mbu-empty-i">' + (function () { try { return '<svg viewBox="0 0 24 24" width="26" height="26" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"><path d="M4 7h16M4 12h16M4 17h10"/></svg>'; } catch (e) { return ''; } })() + '</div>'
        + '<h2 class="mbu-empty-t">' + t('No categories in your budget yet', 'لسه مفيش تصنيفات في الميزانية') + '</h2>'
        + '<p class="mbu-empty-p">' + t('Add the categories you want to hold yourself to. Only those appear here.', 'اختار التصنيفات اللي عايز تحدد لها حد، وهي بس اللي هتظهر هنا.') + '</p>'
        + '<button type="button" class="mbu-empty-b" data-bu="edit">' + t('Add a category', 'ضيف تصنيف') + '</button></section>';
      return h;
    }
    h += '<section class="mt-card mbu-hero"><span class="mbu-k">' + t('Cycle pulse', 'نبض الشهر') + '</span>'
      + '<div class="mbu-band" dir="ltr"><div class="mbu-track"><u style="width:' + bandPct + '%"></u></div>'
      + (d.live && d.left > 0 ? '<div class="mbu-proj" style="left:' + bandPct + '%;width:' + (100 - bandPct) + '%;background:repeating-linear-gradient(90deg,' + pcol + ' 0 5px,transparent 5px 9px)"></div><div class="mbu-mark" style="left:' + bandPct + '%"><b>' + t('today', 'النهاردة') + '</b></div>' : '')
      + '</div><div class="mbu-ends"><span>' + esc(anDay(d.s)) + '</span><span>' + esc(anDay(d.e)) + '</span></div>';
    var say, nLim = 0, nl2;
    for (nl2 = 0; nl2 < d.list.length; nl2++) if (d.list[nl2].l) nLim += 1;
    var fmt = function (v) { return '<i>' + anFmt(v) + '</i>'; };
    var cur = t('EGP', 'ج.م');
    if (!d.limTot) {
      say = t('Nothing is capped this cycle. ', 'مفيش حد متحدد الفترة دي. ')
        + '<b>' + anFmt(d.tot) + ' ' + cur + '</b> '
        + t('spent so far', 'اتصرف لحد دلوقتي')
        + (d.el > 0 ? ', ' + t('about ', 'حوالي ') + '<b>' + anFmt(d.tot / d.el) + '</b> ' + t('a day', 'في اليوم') : '')
        + '. ' + t('Set a limit on the ones you want to hold.', 'حدد حد للتصنيفات اللي عايز تمسكها.');
    } else if (!d.live) {
      say = d.el > 0
        ? esc(t('This cycle is closed: ' + anFmt(d.tot) + ' spent of ' + anFmt(d.limTot) + '.', 'الفترة دي خلصت: اتصرف ' + anFmt(d.tot) + ' من ' + anFmt(d.limTot) + '.'))
        : esc(t('This cycle has not started yet.', 'الفترة دي لسه ما بدأتش.'));
    } else {
      var tail = over > 0
        ? t('<b>' + anFmt(over) + ' over</b> your ' + anFmt(d.limTot) + ' budget', '<b>زيادة ' + anFmt(over) + '</b> عن ميزانية ' + anFmt(d.limTot))
        : t('<b>' + anFmt(-over) + ' under</b> your ' + anFmt(d.limTot) + ' budget', '<b>أقل بـ ' + anFmt(-over) + '</b> من ميزانية ' + anFmt(d.limTot));
      say = t('At this pace you land at ', 'بالسرعة دي هتوصل لـ ') + '<b>' + anFmt(proj) + ' ' + cur + '</b> '
        + t('by ', 'يوم ') + esc(anDay(d.e)) + ', ' + tail + '. '
        + (d.left >= 3 && d.left <= 10 ? t(d.left + ' days left.', 'فاضل ' + d.left + ' أيام.') : t(d.left + ' days left.', 'فاضل ' + d.left + ' يوم.'));
    }
    h += '<p class="mbu-say">' + say + '</p>';
    var perDay = d.el > 0 ? d.tot / d.el : 0, roomDay = d.left > 0 ? (d.limTot - d.tot) / d.left : 0;
    h += '<div class="mbu-pace"><div><b>' + anFmt(d.tot) + '</b><span>' + t('spent so far', 'اتصرف لحد دلوقتي') + '</span></div>'
      + '<div><b>' + anFmt(perDay) + '</b><span>' + t('a day so far', 'المعدل اليومي') + '</span></div>'
      + (d.limTot && d.left > 0 ? '<div><b>' + anFmt(Math.max(0, roomDay)) + '</b><span>' + t('a day to stay in', 'عشان تفضل جوه') + '</span></div>' : '')
      + '</div>'
      + (d.limTot && nLim < d.list.length ? '<p style="margin:10px 0 0;font-size:12px;line-height:1.35;color:var(--mt-ink2,#9aa4b2)">' + esc(t('Covers ' + nLim + ' of ' + d.list.length + ' categories. The rest are not capped.', 'بيغطي ' + nLim + ' من ' + d.list.length + ' تصنيف. الباقي من غير حد.')) + '</p>' : '')
      + '</section>';
    var limRows = [], unRows = [], rr;
    for (i = 0; i < d.list.length; i++) { rr = d.list[i]; if (rr.l) limRows.push(rr); else unRows.push(rr); }
    limRows.sort(function (a, b) { return (b.v / b.l) - (a.v / a.l); });
    unRows.sort(function (a, b) { return b.v - a.v; });
    if (limRows.length) {
      h += '<div class="mbu-sec"><h2>' + t('Closest to the limit', 'الأقرب للحد') + '</h2><span>' + esc(t(limRows.length + ' with a limit', limRows.length + ' بحد')) + '</span>'
        + '<button type="button" class="mbu-edit" data-bu="edit">' + t('Edit', 'عدّل') + '</button></div>';
    }
    h += '<div class="mbu-rows">';
    for (i = 0; i < limRows.length; i++) {
      r = limRows[i];
      p = r.l ? Math.round(r.v / r.l * 100) : 0; c = buCol(p);
      if (r.l) {
        h += '<div class="mbu-row"><span class="mbu-dot" style="background:' + c + '"></span><div class="mbu-n">'
          + '<div class="mbu-t"><span>' + esc(buName(r.c)) + '</span><s style="color:' + c + '"><i>' + anFmt(r.v) + '</i> ' + t('of', 'من') + ' <i>' + anFmt(r.l) + '</i></s></div>'
          + '<div class="mbu-bar"><u style="width:' + Math.min(100, p) + '%;background:' + c + '"></u></div></div>'
          + '<b class="mbu-p" style="color:' + c + '">' + p + '%</b></div>';
      }
    }
    h += '</div>';
    return h;
  }
  function buPass() {
    var sc = buScreen(), node = document.getElementById('mbu-root');
    if (!sc) { if (node && node.parentNode) node.parentNode.removeChild(node); return; }
    buCss();
    var editing = !!(sc.querySelector('.mt-inline-input') || sc.querySelector('.mt-bud-row'));
    var mb = sc.querySelector(':scope > .mt-monthbar'), hero = sc.querySelector(':scope > .mt-hero'),
      buds = sc.querySelector(':scope > .mt-buds'), empty = sc.querySelector(':scope > .mt-empty'),
      head = sc.querySelector(':scope > .mt-card-head');
    if (editing) {
      if (node) node.style.display = 'none';
      if (mb) mb.style.display = '';
      if (hero) hero.style.display = '';
      if (head) head.style.display = '';
      if (buds) buds.style.display = '';
      if (empty) empty.style.display = '';
      return;
    }
    var d = buData(), sig = [d.key, d.el, d.n, d.limTot, Math.round(d.tot), d.list.length, lang()].join('|');
    if (!node) { node = el('div', 'mbu'); node.id = 'mbu-root'; }
    node.style.display = '';
    if (node.getAttribute('data-sig') !== sig) { node.innerHTML = buHtml(d); node.setAttribute('data-sig', sig); }
    if (mb) mb.style.display = 'none';
    if (hero) hero.style.display = 'none';
    if (head) head.style.display = 'none';
    if (buds) buds.style.display = 'none';
    if (empty) empty.style.display = 'none';
    if (head ? head.nextElementSibling !== node : sc.lastElementChild !== node) sc.insertBefore(node, head ? head.nextSibling : null);
  }
  document.addEventListener('click', function (ev) {
    var tg = ev.target;
    if (!tg || !tg.closest) return;
    var b = tg.closest('[data-bu]');
    if (!b) return;
    var sc = buScreen();
    if (!sc) return;
    var what = b.getAttribute('data-bu');
    ev.preventDefault(); ev.stopPropagation();
    if (what === 'edit') { var lb = sc.querySelector(':scope > .mt-card-head .mt-link'); if (lb) lb.click(); }
    else {
      var navs = sc.querySelectorAll(':scope > .mt-monthbar .mt-nav');
      if (what === 'prev' && navs[0]) navs[0].click();
      else if (what === 'next' && navs[1]) navs[1].click();
    }
    buPass(); setTimeout(buPass, 60); setTimeout(buPass, 260); setTimeout(buPass, 620);
  }, true);
  setInterval(function () { try { buPass(); } catch (e) { } }, 400);

  /* Bills: with nothing stored the hero says "0 / 0" like a fraction and the empty card
     offers a second add link. One hero, one add. */
  function biTidy() {
    var on = document.querySelector('.mt-tabs .mt-tab.is-on');
    if (!on) return;
    var lab = String(on.getAttribute('aria-label') || '') + ' ' + String(on.textContent || '');
    if (!/\S/.test(lab) || !/فواتير|bill/i.test(lab)) return;
    var sc = document.querySelector('.mt-view > .mt-screen');
    if (!sc) return;
    var has = !!sc.querySelector(':scope > .mt-bills'), hero = sc.querySelector(':scope > .mt-hero'), i;
    if (hero) hero.style.display = has ? '' : 'none';
    var em = sc.querySelector(':scope > .mt-empty');
    if (em) {
      var links = em.querySelectorAll('.mt-link');
      for (i = 0; i < links.length; i++) links[i].style.display = has ? '' : 'none';
    }
  }
  setInterval(function () { try { biTidy(); } catch (e) { } }, 500);
  /* ===== Bills: what is owed next, and what leaves this cycle =====
     Sibling of the Budgets hero. Reads the app's own bills store, keeps the app's
     paid toggle and add button working, and never prints an id. */
  var BIK = 'money-tracker.bills.v1';
  function biRaw() {
    var r = [], i, o;
    try { r = JSON.parse(localStorage.getItem(BIK) || '[]') || []; } catch (e) { return []; }
    if (!Array.isArray(r)) return [];
    var out = [];
    for (i = 0; i < r.length; i++) {
      o = r[i];
      if (!o) continue;
      if (Array.isArray(o)) out.push({ id: o[0], name: String(o[1] || ''), a: (+o[2] || 0) / 100, day: +o[3] || 1, ac: o[4], sub: !!o[5], paid: Array.isArray(o[6]) ? o[6] : String(o[6] == null ? '' : o[6]).split('|').filter(Boolean), pz: !!o[7], sk: String(o[8] == null ? '' : o[8]) });
      else if (typeof o === 'object') out.push({ id: o.id, name: String(o.name || ''), a: (+(o.a != null ? o.a : o.amount) || 0) / 100, day: +(o.day != null ? o.day : 1) || 1, ac: o.ac != null ? o.ac : o.account, sub: !!(o.sub || o.subscription), paid: Array.isArray(o.paid) ? o.paid : [], pz: !!o.pz, sk: String(o.sk == null ? '' : o.sk) });
    }
    return out;
  }
  function biData() {
    var S = window.MLS ? window.MLS() : 25, key = anViewed(S), cr = anCycle(key, S), t0 = anTodayT();
    var pkey = new Date(cr[0]).toISOString().slice(0, 7);
    var list = biRaw(), i, b, due, out = { key: key, s: cr[0], e: cr[1], t0: t0, rows: [], open: 0, left: 0, next: null, subs: [], paidN: 0, offN: 0 };
    for (i = 0; i < list.length; i++) {
      b = list[i];
      var y = new Date(cr[0]).getUTCFullYear(), m = new Date(cr[0]).getUTCMonth();
      due = Date.UTC(y, m, Math.min(28, Math.max(1, b.day)));
      if (due < cr[0]) due = Date.UTC(y, m + 1, Math.min(28, Math.max(1, b.day)));
      if (due > cr[1]) due = cr[1];
      b.due = due;
      b.isPaid = b.paid.indexOf(pkey) !== -1;
      b.days = Math.round((due - t0) / 864e5);
      b.off = !!(b.pz || b.sk === pkey);
      if (b.off) out.offN++;
      else if (b.isPaid) out.paidN++; else { out.open++; out.left += b.a; }
      if (b.sub) out.subs.push(b);
      out.rows.push(b);
    }
    out.rows.sort(function (p, q) { return (p.off ? 2 : p.isPaid ? 1 : 0) - (q.off ? 2 : q.isPaid ? 1 : 0) || p.due - q.due; });
    for (i = 0; i < out.rows.length; i++) if (!out.rows[i].isPaid && !out.rows[i].off) { out.next = out.rows[i]; break; }
    out.subs.sort(function (p, q) { return p.due - q.due; });
    return out;
  }
  function biDays(n) { n = Math.abs(n); return (n >= 2 && n <= 10) ? 'أيام' : 'يوم'; }
  function biOff(b) { return { c: 'var(--mt-ink2)', k: b.pz ? t('Paused', 'موقوفة') : t('Skipped this cycle', 'متخطية الفترة دي') }; }
  function biState(b) {
    if (b.off) return biOff(b);
    if (b.isPaid) return { c: 'var(--mt-in)', k: t('Paid', 'اتدفعت') };
    if (b.days < 0) return { c: 'var(--mt-out)', k: t(b.days === -1 ? '1 day late' : Math.abs(b.days) + ' days late', b.days === -1 ? 'متأخرة يوم' : Math.abs(b.days) === 2 ? 'متأخرة يومين' : 'متأخرة ' + Math.abs(b.days) + ' ' + biDays(Math.abs(b.days))) };
    if (b.days === 0) return { c: 'var(--mt-near)', k: t('Due today', 'مستحقة النهاردة') };
    if (b.days <= 3) return { c: 'var(--mt-near)', k: t(b.days === 1 ? '1 day left' : b.days + ' days left', b.days === 1 ? 'فاضل يوم' : b.days === 2 ? 'فاضل يومين' : 'فاضل ' + b.days + ' ' + biDays(b.days)) };
    return { c: 'var(--mt-ink2)', k: t(b.days === 1 ? '1 day left' : b.days + ' days left', b.days === 1 ? 'فاضل يوم' : b.days === 2 ? 'فاضل يومين' : 'فاضل ' + b.days + ' ' + biDays(b.days)) };
  }
  function biHtml(d) {
    var h = '', i, b, st, cur = t('EGP', 'ج.م');
    h += '<section class="mt-card mbu-hero"><span class="mbu-k">' + t('Left to pay this cycle', 'المتبقي في الفترة') + '</span>'
      + '<b class="mbu-big">' + anFmt(d.left) + '<em>' + cur + '</em></b>'
      + '<div class="mbu-pace"><div><b>' + d.open + '</b><span>' + t('still open', 'لسه مفتوحة') + '</span></div>'
      + (d.paidN ? '<div><b>' + d.paidN + '</b><span>' + t('paid', 'اتدفعت') + '</span></div>' : '')
      + (d.next ? '<div><b>' + esc(d.next.name) + '</b><span>' + t('due ', 'مستحقة ') + esc(anDay(d.next.due)) + '</span></div>' : '')
      + '</div></section>';
    if (!d.rows.length) {
      h = '';
      h += '<div class="mbu-sec"><h2>' + t('Bills and subscriptions', 'الفواتير والاشتراكات') + '</h2></div>'
        + '<div class="mbu-empty">' + t('No bills stored yet. Add the rent or the internet and they show here with what is due next.', 'مفيش فواتير متسجلة. ضيف الإيجار أو الإنترنت وهيظهر هنا المستحق الجاي.') + '</div>'
        + '<button type="button" class="mbu-add" data-bi="add" style="align-self:flex-start">' + t('Add a bill', 'ضيف فاتورة') + '</button>';
      return h;
    }
    if (d.next) {
      st = biState(d.next);
      h += '<section class="mt-card mbu-urgent" style="border-color:color-mix(in srgb,' + st.c + ' 42%,var(--mt-line))">'
        + '<div class="mbu-ut"><span class="mbu-k">' + t('Most urgent', 'الأقرب') + '</span><b style="color:' + st.c + '">' + st.k + '</b></div>'
        + '<div class="mbu-uname">' + esc(d.next.name) + '</div>'
        + '<div class="mbu-uamt" style="color:' + st.c + '">' + anFmt(d.next.a) + '<em>' + cur + '</em></div>'
        + '<div class="mbu-udue">' + t('due ', 'مستحقة ') + esc(anDay(d.next.due)) + '</div></section>';
    }
    h += '<div class="mbu-sec"><h2>' + t('All bills', 'كل الفواتير') + '</h2><span>' + esc(t(d.rows.length + ' this cycle', d.rows.length + ' في الفترة')) + '</span>'
      + '<button type="button" class="mbu-add" data-bi="add"><svg viewBox="0 0 24 24" width="15" height="15" aria-hidden="true"><path d="M12 5v14M5 12h14" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"/></svg>' + t('Add a bill', 'ضيف فاتورة') + '</button></div><div class="mbu-rows">';
    for (i = 0; i < d.rows.length; i++) {
      b = d.rows[i]; st = biState(b);
      h += '<div class="mbu-row' + (b.isPaid ? ' is-paid' : '') + (b.off ? ' is-off' : '') + '"><span class="mbu-dot" style="background:' + st.c + '"></span>'
        + '<button type="button" class="mbu-open" data-bi="edit" data-id="' + esc(b.id) + '" data-name="' + esc(b.name) + '">'
        + '<div class="mbu-n"><div class="mbu-t"><span>' + esc(b.name) + '</span><s style="color:' + st.c + '">' + st.k + '</s></div>'
        + '<div class="mbu-t2"><span>' + esc(anDay(b.due)) + '</span><b>' + anFmt(b.a) + '</b></div></div>'
        + '<svg class="mbu-chev" viewBox="0 0 24 24" width="16" height="16" aria-hidden="true"><path d="M9 6l6 6-6 6" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>'
        + '</button>'
        + (b.off ? '<button type="button" class="mbu-btn is-back" data-bi="resume" data-id="' + esc(b.id) + '" data-name="' + esc(b.name) + '">' + t('Bring back', 'رجّعها') + '</button>'
          : '<button type="button" class="mbu-btn" data-bi="pay" data-id="' + esc(b.id) + '" data-name="' + esc(b.name) + '">' + (b.isPaid ? t('Undo', 'رجّع') : t('Mark paid', 'علّم مدفوع')) + '</button>')
        + '</div>';
    }
    h += '</div>';
    if (d.subs.length) {
      h += '<div class="mbu-sec"><h2>' + t('Subscriptions', 'الاشتراكات') + '</h2><span>' + esc(t(d.subs.length + ' monthly', d.subs.length + ' شهريًا')) + '</span></div><div class="mbu-rows">';
      for (i = 0; i < d.subs.length; i++) {
        b = d.subs[i]; st = biState(b);
        h += '<div class="mbu-unset"><span><b>' + esc(b.name) + '</b> \u00b7 ' + anFmt(b.a) + ' ' + cur + ' \u00b7 ' + esc(anDay(b.due)) + '</span><i style="color:' + st.c + ';font-style:normal;font-size:11.5px;font-weight:700">' + st.k + '</i></div>';
      }
      h += '</div>';
    }
    return h;
  }
  function biScreen() {
    var on = document.querySelector('.mt-tabs .mt-tab.is-on');
    if (on) {
      var lab = String(on.getAttribute('aria-label') || '') + ' ' + String(on.textContent || '');
      if (/\S/.test(lab) && !/فواتير|bill/i.test(lab)) return null;
    } else { try { if (sessionStorage.getItem('ml:tab') !== 'bills') return null; } catch (e) { return null; } }
    var scs = document.querySelectorAll('.mt-view > .mt-screen'), i, sc;
    for (i = 0; i < scs.length; i++) {
      sc = scs[i];
      if (sc.querySelector(':scope > .mt-bills') || sc.querySelector(':scope > .mt-hero') && sc.querySelector(':scope > .mt-hint')) return sc;
    }
    return null;
  }
  function biCss() {
    if (document.getElementById('mbi-css')) return;
    var st = document.createElement('style');
    st.id = 'mbi-css';
    st.textContent = '.mbu-ut{display:flex;align-items:baseline;justify-content:space-between;gap:10px}'
      + '.mbu-urgent{padding:16px 16px 15px!important}'
      + '.mbu-uname{font-size:19px;font-weight:780;letter-spacing:-.02em;margin-top:7px;color:var(--mt-text)}'
      + '.mbu-uamt{font-size:27px;font-weight:790;letter-spacing:-.035em;margin-top:3px;font-variant-numeric:tabular-nums}'
      + '.mbu-uamt em{font-style:normal;font-size:13px;font-weight:650;color:var(--mt-ink2)}'
      + '.mbu-udue{font-size:12px;color:var(--mt-ink2);margin-top:5px}'
      + '.mbu-t2{display:flex;align-items:baseline;justify-content:space-between;gap:10px}'
      + '.mbu-t2 span{white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-size:11.5px;color:var(--mt-ink2)}'
      + '.mbu-t2 b{white-space:nowrap;font-variant-numeric:tabular-nums;font-size:14px;font-weight:750;color:var(--mt-text)}'
      + '.mbu-row.is-paid .mbu-n{opacity:.66}'
      + '#mbi-root{padding-bottom:104px}'
      + '#mbi-root .mbu-k{display:block;margin:0 0 6px}'
      + '#mbi-root .mbu-big{display:block;font-size:30px;font-weight:790;letter-spacing:-.03em;margin:0 0 14px;font-variant-numeric:tabular-nums;color:var(--mt-text)}'
      + '#mbi-root .mbu-big em{font-style:normal;font-size:13px;font-weight:650;color:var(--mt-ink2);margin-inline-start:7px}'
      + '#mbi-root .mbu-ut{flex-wrap:wrap;gap:6px 12px}'
      + '#mbi-root .mbu-ut b{white-space:nowrap}'
      + '#mbi-root .mbu-t{gap:10px}'
      + '#mbi-root .mbu-t>span{min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}'
      + '#mbi-root .mbu-t s{flex:none;white-space:nowrap}'
      + '#mbi-root .mbu-unset{flex-wrap:wrap;gap:4px 10px}'
      + '.mbu-empty{padding:18px 16px;border-radius:18px;border:1px dashed var(--mt-line);color:var(--mt-ink2);font-size:13px;line-height:1.6;margin-bottom:10px}'
      + '.mbu-add{display:inline-flex;align-items:center;gap:6px;flex:none;min-height:34px;padding:0 13px 0 11px;border:0;border-radius:999px;color:#fff;font:inherit;font-size:12.5px;font-weight:750;letter-spacing:-.01em;white-space:nowrap;background:linear-gradient(170deg,color-mix(in srgb,var(--mt-in) 88%,white),color-mix(in srgb,var(--mt-in) 66%,#0d3d35));box-shadow:0 10px 20px -14px color-mix(in srgb,#0d3d35 70%,transparent),inset 0 1px #ffffff59}'
      + '.mbu-add:active{transform:scale(.96)}'
      + '.mbu-add svg{flex:none}'
      + '#mbi-root .mbu-sec{align-items:center}'
      + '.mbu-open{flex:1 1 auto;display:flex;align-items:center;gap:8px;min-width:0;padding:0;border:0;background:none;font:inherit;color:inherit;text-align:start;cursor:pointer}'
      + '.mbu-open .mbu-n{flex:1 1 auto;min-width:0}'
      + '.mbu-chev{flex:none;color:var(--mt-ink3,#9aa4b2);opacity:.9}'
      + '.mbu-open:active .mbu-chev{opacity:1}'
      + '.mbu-row.is-off{background:color-mix(in srgb,var(--mt-ink2) 7%,var(--mt-panel-soft,transparent))}'
      + '.mbu-row.is-off .mbu-t2 b{text-decoration:line-through;opacity:.5}'
      + '.mbu-row.is-off .mbu-t>span{opacity:.75}'
      + '.mbu-btn.is-back{background:color-mix(in srgb,var(--mt-in) 15%,transparent);color:color-mix(in srgb,var(--mt-in) 80%,#0b3b33)}'
      + 'html[data-eff="dark"] .mbu-btn.is-back{color:#cfe9e2}';
    document.head.appendChild(st);
  }
  function biPass() {
    var sc = biScreen(), node = document.getElementById('mbi-root');
    if (!sc) { if (node && node.parentNode) node.parentNode.removeChild(node); return; }
    buCss(); biCss();
    var hero = sc.querySelector(':scope > .mt-hero'), list = sc.querySelector(':scope > .mt-bills'),
      hint = sc.querySelector(':scope > .mt-hint'), head = sc.querySelector(':scope > .mt-card-head');
    var d = biData(), sig = [d.key, d.rows.length, d.open, d.offN, d.paidN, Math.round(d.left), lang()].join('|');
    if (!node) { node = el('div', 'mbu'); node.id = 'mbi-root'; }
    node.style.display = '';
    if (node.getAttribute('data-sig') !== sig) { node.innerHTML = biHtml(d); node.setAttribute('data-sig', sig); }
    if (hero) hero.style.display = 'none';
    if (list) list.style.display = 'none';
    if (hint) hint.style.display = 'none';
    var emp = sc.querySelector(':scope > .mt-empty'); if (emp) emp.style.display = 'none';
    if (head) head.style.display = 'none';
    if (head ? head.nextElementSibling !== node : sc.lastElementChild !== node) sc.insertBefore(node, head ? head.nextSibling : null);
  }
  document.addEventListener('click', function (ev) {
    var tg = ev.target;
    if (!tg || !tg.closest) return;
    var b = tg.closest('[data-bi]');
    if (!b) return;
    ev.preventDefault(); ev.stopPropagation();
    var what = b.getAttribute('data-bi'), sc = biScreen();
    if (what === 'add' && sc) { var ab = sc.querySelector(':scope > .mt-card-head .mt-link'); if (ab) ab.click(); }
    else if ((what === 'pay' || what === 'edit' || what === 'resume') && sc) {
      var id = String(b.getAttribute('data-id')), nm = String(b.getAttribute('data-name') || ''), store = biRaw().slice().sort(function (p, q) { return p.day - q.day; }), idx = -1, q;
      for (q = 0; q < store.length; q++) if (String(store[q].id) === id) { idx = q; break; }
      var rows = sc.querySelectorAll('.mt-bill'), row = null, k, rn;
      for (k = 0; k < rows.length; k++) { rn = rows[k].querySelector('.mt-row-name'); if (rn && String(rn.textContent || '').trim() === nm) { row = rows[k]; break; } }
      if (!row && idx >= 0) row = rows[idx];
      if (row) {
        var target = what === 'pay' ? row.querySelector('.mt-check') : what === 'edit' ? row.querySelector('.mt-bill-main') : row.querySelector('.mt-bill-state');
        if (target) target.click();
      }
    }
    setTimeout(biPass, 80); setTimeout(biPass, 300); setTimeout(biPass, 700);
  }, true);
  setInterval(function () { try { biPass(); } catch (e) { } }, 500);
  function hiddenByText(sel, re) {
    var a = document.querySelectorAll(sel);
    for (var i = 0; i < a.length; i++) if (re.test(String(a[i].textContent || '').trim())) return a[i];
    return null;
  }
  function tap(el2) { if (el2 && el2.click) { try { el2.click(); } catch (e) { } } }
  document.addEventListener('visibilitychange', function () { if (!document.hidden) attachInline(); });
})();

/* Activity header: the scroller's top padding is measured from the absolutely positioned topbar.
   If that measurement lands while the bar is mid-render (or reports 0), the content starts under the
   header and the date bar rides up over the title. Re-measure at the moments the bar actually settles,
   and never write a padding smaller than the bar really needs. */
(function () {
  'use strict';
  if (window.__mlFitTop) return;
  window.__mlFitTop = true;
  var FLOOR = 90; /* topbar padding-top 38 + title row + the 6px gap */
  function sat() {
    var v = getComputedStyle(document.documentElement).getPropertyValue('--ml-sat');
    var n = parseFloat(v);
    return isFinite(n) && n > 0 ? n : 0;
  }
  /* In the Android shell a reported top inset of 0 means the status bar is not being accounted for at
     all, and the page title ends up drawn under it. Give the shell a minimum so the header clears it. */
  function shellFloor() {
    try {
      if (!window.__mlSatClamp) {
        window.__mlSatClamp = true;
        try {
          var proto = CSSStyleDeclaration.prototype, orig = proto.setProperty;
          proto.setProperty = function (k, v, pr) {
            if (k === '--ml-sat') {
              var n = parseFloat(v);
              if (!(n > 0)) v = '24px';
            }
            return orig.call(this, k, v, pr);
          };
        } catch (e) {}
      }
      if (sat() > 0) return;
      document.documentElement.style.setProperty('--ml-sat', '24px');
    } catch (e) {}
  }
  function fit() {
    shellFloor();
    var sc = document.querySelector('.mt-scroll'), bar = document.querySelector('.mt-topbar');
    if (!sc || !bar) return;
    var h = bar.offsetHeight || 0;
    if (!h) return; /* keep whatever we had rather than collapse to 6px */
    var want = Math.max(h, FLOOR + sat()) + 6;
    var now = parseFloat(sc.style.paddingTop) || 0;
    if (Math.abs(now - want) >= 1) sc.style.paddingTop = want + 'px';
  }
  function burst() {
    shellFloor();
    fit();
    requestAnimationFrame(fit);
    setTimeout(fit, 60);
    setTimeout(fit, 240);
    setTimeout(fit, 800);
    setTimeout(fit, 1600);
  }
  burst();
  window.addEventListener('resize', burst);
  window.addEventListener('orientationchange', burst);
  document.addEventListener('visibilitychange', function () { if (!document.hidden) burst(); });
  document.addEventListener('ml:applied', burst);
  document.addEventListener('transitionend', function (e) {
    var t = e.target;
    if (t && t.className && String(t.className).indexOf('mt-topbar') >= 0) fit();
  }, true);
  try {
    var bar = document.querySelector('.mt-topbar');
    if (bar && window.MutationObserver) new MutationObserver(fit).observe(bar, { attributes: true, attributeFilter: ['class', 'style'] });
    var host = document.querySelector('.mt-root') || document.body;
    if (host && window.MutationObserver) new MutationObserver(function () { fit(); }).observe(host, { childList: true, subtree: false });
  } catch (e) {}
  setInterval(fit, 1500);
})();
