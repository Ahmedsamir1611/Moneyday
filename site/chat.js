/* Moneyday: ask about your money. A card on Home opens a full-screen chat page. Read-only. */
(function () {
  'use strict';
  if (window.mlChat) return;
  var HK = 'ml:chat:v1', OK = 'ml:chat:ok';
  function lang() { try { var s = JSON.parse(localStorage.getItem('money-tracker.settings.v1') || '{}'); return s && s.lang === 'ar' ? 'ar' : 'en'; } catch (e) { return 'en'; } }
  function t(en, ar) { return lang() === 'ar' ? ar : en; }
  function esc(s) { return String(s == null ? '' : s).replace(/[&<>"]/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]; }); }
  function root() { return document.querySelector('.mt-root'); }
  function page() { return document.getElementById('mlchat'); }
  function isOpen() { var p = page(); return !!(p && p.classList.contains('is-on')); }
  var CHEV = '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 6l6 6-6 6"/></svg>';
  var SPARK = '<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3l1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9z"/><path d="M19 15l.8 2.2L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-.8z"/></svg>';
  var SEND = '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 19V5"/><path d="M5 12l7-7 7 7"/></svg>';

  var CSS = '' +
    '#mlaskcard{display:flex;align-items:center;gap:13px;width:100%;text-align:start;padding:14px 16px;cursor:pointer;margin:0;border:1px solid var(--mt-line);font:inherit;color:inherit}' +
    '#mlaskcard .mlk-ic{flex:none;width:42px;height:42px;border-radius:14px;display:grid;place-items:center;color:#fff;background:linear-gradient(170deg,#6d97ff,#2f63f6 54%,#1e46d6);box-shadow:0 8px 18px -8px #2f63f6}' +
    '#mlaskcard .mlk-tx{min-width:0;flex:1;display:flex;flex-direction:column;gap:3px}' +
    '#mlaskcard .mlk-t{font-weight:700;font-size:15px;color:var(--mt-text)}' +
    '#mlaskcard .mlk-s{font-size:12.5px;color:var(--mt-ink2);line-height:1.4;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}' +
    '#mlaskcard .mlk-ch{flex:none;color:var(--mt-ink3);display:flex}[dir=rtl]#mlaskcard .mlk-ch svg{transform:scaleX(-1)}' +
    '#mlchat .mt-page-bar{position:absolute;top:0;left:0;right:0;z-index:3;transition:transform .28s cubic-bezier(.22,.8,.24,1),opacity .22s ease}#mlchat.mla-hide .mt-page-bar{transform:translateY(-100%);opacity:0;pointer-events:none}' +
    '#mlchat .mlc-new{position:absolute;inset-inline-end:14px;top:calc(var(--ml-sat,env(safe-area-inset-top,0px)) + 14px);z-index:4}#mlchat.mla-hide .mlc-new{opacity:0;pointer-events:none}#mlchat .mlc-new{transition:opacity .22s ease}' +
    '#mlchat .mlc-body{position:absolute;inset:0;overflow-y:auto;overscroll-behavior:contain;-webkit-overflow-scrolling:touch;padding:0 14px 0;display:flex;flex-direction:column;gap:10px}' +
    '#mlchat .mlc-msg{max-width:88%;padding:11px 14px;border-radius:19px;font-size:15px;line-height:1.5;word-break:break-word;white-space:normal;unicode-bidi:plaintext}' +
    '#mlchat .mlc-u{align-self:flex-end;background:linear-gradient(170deg,#6d97ff,#2f63f6 54%,#1e46d6);color:#fff;border-end-end-radius:7px}' +
    '#mlchat .mlc-a{align-self:flex-start;background:var(--mt-fill);border:1px solid var(--mt-line);color:var(--mt-text);border-end-start-radius:7px}' +
    '#mlchat .mlc-a ul{margin:6px 0 2px;padding-inline-start:18px}#mlchat .mlc-a li{margin:2px 0}' +
    '#mlchat .mlc-meta{align-self:flex-start;font-size:11.5px;color:var(--mt-ink3);margin:-4px 6px 2px}' +
    '#mlchat .mlc-err{align-self:flex-start;max-width:92%;padding:11px 14px;border-radius:16px;font-size:13.5px;line-height:1.5;color:var(--ds-red,#e0526a);background:color-mix(in srgb,var(--ds-red,#e0526a) 11%,transparent);border:1px solid color-mix(in srgb,var(--ds-red,#e0526a) 30%,transparent)}' +
    '#mlchat .mlc-note{font-size:12.5px;line-height:1.5;color:var(--mt-ink2);padding:11px 14px;border-radius:16px;background:var(--mt-fill);border:1px solid var(--mt-line)}' +
    '#mlchat .mlc-empty{display:flex;flex-direction:column;gap:14px;margin-top:6px}' +
    '#mlchat .mlc-hello{font-size:22px;font-weight:800;line-height:1.25;color:var(--mt-text)}' +
    '#mlchat .mlc-sub{font-size:14px;color:var(--mt-ink2);line-height:1.5}' +
    '#mlchat .mlc-chips{display:flex;flex-wrap:wrap;gap:8px}' +
    '#mlchat .mlc-chip{border:1px solid var(--mt-line);background:var(--mt-fill);color:var(--mt-text);border-radius:15px;padding:9px 13px;font:inherit;font-size:13.5px;line-height:1.3;text-align:start}' +
    '#mlchat .mlc-dots{align-self:flex-start;display:flex;gap:5px;padding:14px 16px;border-radius:19px;background:var(--mt-fill);border:1px solid var(--mt-line)}' +
    '#mlchat .mlc-dots i{width:7px;height:7px;border-radius:50%;background:var(--mt-ink3);animation:mlcd 1.1s infinite ease-in-out}#mlchat .mlc-dots i:nth-child(2){animation-delay:.15s}#mlchat .mlc-dots i:nth-child(3){animation-delay:.3s}' +
    '@keyframes mlcd{0%,80%,100%{opacity:.3;transform:translateY(0)}40%{opacity:1;transform:translateY(-3px)}}' +
    '#mlchat .mlc-bar{position:absolute;left:0;right:0;bottom:0;z-index:4;padding:10px 12px calc(var(--ml-sab,env(safe-area-inset-bottom,0px)) + 10px);display:flex;gap:9px;align-items:flex-end;background:color-mix(in srgb,var(--mt-dock) 62%,transparent);-webkit-backdrop-filter:blur(26px) saturate(180%);backdrop-filter:blur(26px) saturate(180%);border-top:1px solid var(--mt-line)}' +
    '#mlchat .mlc-in{flex:1;min-height:46px;max-height:120px;resize:none;border-radius:23px;padding:12px 16px;line-height:1.4;font-size:15px;unicode-bidi:plaintext}' +
    '#mlchat .mlc-go{flex:none;width:46px;height:46px;border-radius:50%;border:0;display:grid;place-items:center;color:#fff;background:linear-gradient(170deg,#6d97ff,#2f63f6 54%,#1e46d6);transition:opacity .15s ease,transform .15s ease}' +
    '#mlchat .mlc-go[disabled]{opacity:.35}#mlchat .mlc-go:active{transform:scale(.94)}' +
    '#mlchat .mlc-left{font-size:11.5px;color:var(--mt-ink3);text-align:center;margin-top:2px}';
  function ensureCss() { if (document.getElementById('mlc-css')) return; var s = document.createElement('style'); s.id = 'mlc-css'; s.textContent = CSS; document.head.appendChild(s); }

  var H = [], busy = false, left = null, asof = null, noteShown = false;
  try { H = JSON.parse(localStorage.getItem(HK) || '[]'); if (!Array.isArray(H)) H = []; } catch (e) { H = []; }
  function save() { try { localStorage.setItem(HK, JSON.stringify(H.slice(-40))); } catch (e) { } }

  function fmt(c) {
    var s = esc(c).split('\n'), out = '', inl = false;
    s.forEach(function (ln) {
      var m = /^\s*(?:[-*\u2022]|\d+[.)])\s+(.*)$/.exec(ln);
      if (m) { if (!inl) { out += '<ul>'; inl = true; } out += '<li>' + m[1].replace(/\*\*(.+?)\*\*/g, '$1') + '</li>'; }
      else { if (inl) { out += '</ul>'; inl = false; } if (ln.trim()) out += (out && !/<\/ul>$/.test(out) ? '<br>' : '') + ln.replace(/\*\*(.+?)\*\*/g, '$1'); }
    });
    if (inl) out += '</ul>';
    return out;
  }
  function clock(v) {
    var d = typeof v === 'number' ? new Date(v) : new Date();
    if (isNaN(d.getTime())) d = new Date();
    return d.toLocaleTimeString(lang() === 'ar' ? 'ar-EG-u-nu-latn' : 'en-GB', { hour: '2-digit', minute: '2-digit' });
  }
  var CHIPS = function () { return [
    t('Where did my money go this month?', 'فلوسي راحت فين الشهر ده؟'),
    t('Compare this month with last month', 'قارن الشهر ده بالشهر اللي فات'),
    t('What were my biggest spends?', 'إيه أكبر مصاريفي؟'),
    t('Which bills are coming up?', 'إيه الفواتير الجاية؟'),
    t('Give me insights', 'اديني ملاحظات على مصاريفي')
  ]; };

  function ensurePage() {
    var r = root(); if (!r) return null;
    var p = page(); if (p && p.parentNode === r) return p;
    ensureCss();
    p = document.createElement('div'); p.className = 'mt-page'; p.id = 'mlchat'; p.setAttribute('role', 'dialog'); p.setAttribute('aria-hidden', 'true');
    p.innerHTML = '<header class="mt-page-bar"><button type="button" class="mt-page-btn" data-c="close" aria-label="Back"><span class="mt-page-back">' + CHEV + '</span></button>' +
      '<div class="mt-page-heading"><h2 class="mt-page-title" id="mlc-title"></h2><span class="mt-page-sub" id="mlc-sub"></span></div></header>' +
      '<button type="button" class="mt-page-btn mlc-new" data-c="new" id="mlc-new" aria-label="New chat"><svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 20h9"/><path d="M16.5 3.5a2.1 2.1 0 013 3L7 19l-4 1 1-4z"/></svg></button>' +
      '<div class="mlc-body" id="mlc-body"></div>' +
      '<div class="mlc-bar"><textarea class="mt-input mlc-in" id="mlc-in" rows="1" maxlength="600"></textarea><button type="button" class="mlc-go" id="mlc-go" data-c="send" disabled aria-label="Send">' + SEND + '</button></div>';
    p.addEventListener('click', onClick);
    var b = p.querySelector('#mlc-body');
    b.addEventListener('scroll', function () { p.classList.toggle('mla-hide', b.scrollTop > 1 && !stick); }, { passive: true });
    var inp = p.querySelector('#mlc-in');
    inp.addEventListener('input', function () { grow(); p.querySelector('#mlc-go').disabled = busy || !inp.value.trim(); });
    inp.addEventListener('keydown', function (e) { if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) { e.preventDefault(); send(); } });
    r.appendChild(p); return p;
  }
  var stick = false;
  function grow() { var i = document.getElementById('mlc-in'); if (!i) return; i.style.height = 'auto'; i.style.height = Math.min(120, i.scrollHeight) + 'px'; fit(); }
  function fit() {
    var p = page(); if (!p) return; var bar = p.querySelector('.mt-page-bar'), body = p.querySelector('#mlc-body'), cb = p.querySelector('.mlc-bar');
    if (bar && body) body.style.paddingTop = (bar.offsetHeight + 10) + 'px';
    if (cb && body) body.style.paddingBottom = (cb.offsetHeight + 14) + 'px';
  }
  function dirty() { return localStorage.getItem('ml:dirty') === '1'; }
  function render(keep) {
    var p = ensurePage(); if (!p) return;
    var ar = lang() === 'ar';
    p.setAttribute('dir', ar ? 'rtl' : 'ltr');
    p.querySelector('#mlc-title').textContent = t('Ask about your money', 'اسأل عن فلوسك');
    p.querySelector('#mlc-sub').textContent = t('Reads your ledger, never changes it', 'بيقرأ حساباتك ومبيغيرش حاجة');
    var nb = p.querySelector('#mlc-new'); nb.setAttribute('aria-label', t('New chat', 'محادثة جديدة')); nb.style.display = H.length ? '' : 'none';
    var inp = p.querySelector('#mlc-in'); inp.placeholder = t('Ask about your spending', 'اسأل عن مصاريفك');
    var h = '';
    if (!localStorage.getItem(OK) || !H.length) {
      if (!localStorage.getItem(OK)) h += '<div class="mlc-note" id="mlc-notice">' + t('To answer, your entries, accounts, bills and budgets are sent to an AI model on our server. It can only read them.', 'عشان يجاوب، حركاتك وحساباتك والفواتير والميزانيات بتتبعت لموديل ذكاء اصطناعي على السيرفر بتاعنا. بيقراها بس.') + '</div>';
    }
    if (!H.length) {
      h += '<div class="mlc-empty"><div class="mlc-hello">' + t('What do you want to know about your money?', 'عايز تعرف إيه عن فلوسك؟') + '</div>' +
        '<div class="mlc-sub">' + t('Ask in your own words. I answer from your entries, accounts, bills and budgets.', 'اسأل بكلامك. هجاوبك من حركاتك وحساباتك والفواتير والميزانيات.') + '</div><div class="mlc-chips">' +
        CHIPS().map(function (c, i) { return '<button type="button" class="mlc-chip" data-c="chip" data-i="' + i + '">' + esc(c) + '</button>'; }).join('') + '</div></div>';
    } else {
      H.forEach(function (m, i) {
        if (m.r === 'u') h += '<div class="mlc-msg mlc-u" dir="auto">' + esc(m.c).replace(/\n/g, '<br>') + '</div>';
        else if (m.r === 'e') h += '<div class="mlc-err">' + esc(m.c) + '</div>';
        else { h += '<div class="mlc-msg mlc-a" dir="auto">' + fmt(m.c) + '</div>'; if (i === H.length - 1) h += '<div class="mlc-meta">' + t('From your ledger as of ', 'من حساباتك لحد ') + esc(clock(asof)) + (dirty() ? t('. Changes not synced yet from this phone are not included.', '. التعديلات اللي لسه ما اتزامنتش من التليفون مش داخلة.') : '') + (left != null && left <= 10 ? ' · ' + t(left + ' questions left today', 'فاضل ' + left + ' أسئلة النهارده') : '') + '</div>'; }
      });
    }
    if (busy) h += '<div class="mlc-dots"><i></i><i></i><i></i></div>';
    var b = p.querySelector('#mlc-body'); b.innerHTML = h;
    p.querySelector('#mlc-go').disabled = busy || !inp.value.trim();
    fit();
    if (!keep) { stick = true; b.scrollTop = b.scrollHeight; setTimeout(function () { stick = false; }, 60); }
  }
  function open() {
    var p = ensurePage(); if (!p) return;
    render(); p.classList.add('is-on'); p.setAttribute('aria-hidden', 'false'); p.classList.remove('mla-hide'); fit();
    try { localStorage.setItem(OK, '1'); } catch (e) { }
  }
  function close() {
    var p = page(); if (!p) return;
    var i = document.getElementById('mlc-in'); if (i) i.blur();
    p.classList.remove('is-on'); p.setAttribute('aria-hidden', 'true');
  }
  function onClick(ev) {
    var b = ev.target.closest && ev.target.closest('[data-c]'); if (!b) return;
    var c = b.getAttribute('data-c');
    if (c === 'close') close();
    else if (c === 'new') { if (!busy) { H = []; save(); render(); } }
    else if (c === 'chip') { var q = CHIPS()[+b.getAttribute('data-i')]; if (q) { document.getElementById('mlc-in').value = q; send(); } }
    else if (c === 'send') send();
  }
  function errText(code, status) {
    if (code === 'limit') return t('You reached today\u2019s limit of 60 questions. It resets tomorrow.', 'وصلت للحد النهارده، 60 سؤال. بيتجدد بكرة.');
    if (code === 'ai_quota') return t('The AI is out of its free daily allowance. Try again tomorrow.', 'الذكاء الاصطناعي خلّص الحصة المجانية النهارده. جرب بكرة.');
    if (status === 401) return t('You are signed out. Sign in again and ask once more.', 'اتسجل خروجك. سجّل دخول تاني واسأل تاني.');
    if (code === 'offline') return t('No connection. Check the internet and send it again.', 'مفيش اتصال. اتأكد من النت وابعت تاني.');
    return t('The answer did not come through. Try again in a moment.', 'الإجابة مجتش. جرب كمان شوية.');
  }
  function send() {
    var i = document.getElementById('mlc-in'); if (!i || busy) return;
    var q = i.value.trim(); if (!q) return;
    var tk = null; try { tk = localStorage.getItem('ml:token'); } catch (e) { }
    var hist = H.filter(function (m) { return m.r === 'u' || m.r === 'a'; }).slice(-6).map(function (m) { return { r: m.r, c: m.c }; });
    H.push({ r: 'u', c: q }); i.value = ''; grow(); busy = true; save(); render();
    var done = function (m) { busy = false; H.push(m); save(); render(); };
    if (!tk) { done({ r: 'e', c: errText('', 401) }); return; }
    var ctl = ('AbortController' in window) ? new AbortController() : null, to = setTimeout(function () { if (ctl) ctl.abort(); }, 60000);
    fetch('/api/chat', { method: 'POST', headers: { 'content-type': 'application/json', Authorization: 'Bearer ' + tk }, body: JSON.stringify({ q: q, history: hist, lang: lang() }), signal: ctl ? ctl.signal : undefined })
      .then(function (r) { return r.json().catch(function () { return {}; }).then(function (j) { return { s: r.status, j: j }; }); })
      .then(function (x) {
        clearTimeout(to);
        if (x.s === 200 && x.j.answer) { left = x.j.left; asof = typeof x.j.asof === 'number' ? x.j.asof : Date.now(); done({ r: 'a', c: x.j.answer }); }
        else done({ r: 'e', c: errText(x.j && x.j.error, x.s) });
      })
      .catch(function () { clearTimeout(to); done({ r: 'e', c: errText(navigator.onLine === false ? 'offline' : '', 0) }); });
  }

  /* the card on Home */
  function ensureCard() {
    var scr = null, all = document.querySelectorAll('.mt-screen'), i;
    for (i = 0; i < all.length; i++) if (all[i].querySelector(':scope > .mt-hero') && all[i].querySelector(':scope > .mt-quick')) { scr = all[i]; break; }
    var c = document.getElementById('mlaskcard');
    if (!scr) { if (c && !document.body.contains(c)) c.remove(); return; }
    var q = scr.querySelector(':scope > .mt-quick');
    if (c && c.parentNode === scr && c.previousSibling === q) { var d = lang() === 'ar' ? 'rtl' : 'ltr'; if (c.getAttribute('dir') !== d) fill(c); return; }
    ensureCss();
    if (!c) { c = document.createElement('button'); c.type = 'button'; c.id = 'mlaskcard'; c.className = 'mt-card'; c.addEventListener('click', function (e) { e.preventDefault(); open(); }); }
    fill(c);
    scr.insertBefore(c, q.nextSibling);
  }
  function fill(c) {
    c.setAttribute('dir', lang() === 'ar' ? 'rtl' : 'ltr');
    c.innerHTML = '<span class="mlk-ic">' + SPARK + '</span><span class="mlk-tx"><span class="mlk-t">' + t('Ask about your money', 'اسأل عن فلوسك') + '</span><span class="mlk-s">' + t('Where did it go? How am I doing? Ask in your own words', 'راحت فين؟ أنا ماشي إزاي؟ اسأل بكلامك') + '</span></span><span class="mlk-ch">' + CHEV + '</span>';
  }
  var mo = null, tm = 0;
  function soon() { if (tm) return; tm = setTimeout(function () { tm = 0; try { if (mo) mo.disconnect(); ensureCard(); } catch (e) { } if (mo) mo.observe(document.body, { childList: true, subtree: true }); }, 120); }
  mo = new MutationObserver(soon); mo.observe(document.body, { childList: true, subtree: true });
  setTimeout(soon, 900);

  window.mlChat = { open: open, close: close, isOpen: isOpen, draft: function () { var i = document.getElementById('mlc-in'); return !!(i && i.value.trim() && isOpen()); }, clearDraft: function () { var i = document.getElementById('mlc-in'); if (i) { i.value = ''; grow(); } } };
})();
