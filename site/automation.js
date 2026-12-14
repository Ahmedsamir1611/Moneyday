/* Automation: bank messages, linking, import and activity, as a page inside the app.
   Looks like the app because it uses the app's own classes and colour variables.
   Talks to the phone through window.MoneydayAuto (Android app only). On the plain website the
   bridge is missing and the page says so instead of breaking. */
(function () {
  'use strict';
  if (window.mlAutomation) return;
  function A() { return window.MoneydayAuto || null; }
  function lang() { try { var s = JSON.parse(localStorage.getItem('money-tracker.settings.v1') || '{}'); return s && s.lang === 'ar' ? 'ar' : 'en'; } catch (e) { return 'en'; } }
  function t(en, ar) { return lang() === 'ar' ? ar : en; }
  function esc(s) { return String(s == null ? '' : s).replace(/[&<>"]/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]; }); }
  function money(m) { return ((+m || 0) / 100).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 }); }
  var MAR = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
  function mlabel(k) { var p = String(k).split('-'); if (p.length !== 2 || !p[1]) return k; var M = lang() === 'ar' ? MAR : ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December']; return M[(+p[1]) - 1] + ' ' + p[0]; }
  function dlabel(d) {
    if (!d || d.length !== 10) return '';
    var p = d.split('-'), M = lang() === 'ar' ? MAR : ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return (+p[2]) + ' ' + M[(+p[1]) - 1] + ' ' + p[0];
  }
  function ago(ms) { try { return new Date(ms).toLocaleString(lang() === 'ar' ? 'ar-EG' : 'en-GB', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' }); } catch (e) { return ''; } }
  function initials(n) { var p = String(n || '?').trim().split(/[\s-]+/); return (p[0] || '?').charAt(0).toUpperCase(); }

  var S = null, TICK = null, POLL = null;
  var UI = { exp: {}, rm: {}, add: {}, teach: { body: '', bank: '', res: null, amt: 0, dir: -1 }, sel: {}, group: 'month', days: 30, note: '' };

  var CSS = '' +
    '#mlauto .mla-sw{flex:none;width:52px;height:31px;border-radius:999px;border:1px solid var(--mt-line);background:var(--mt-track);position:relative;padding:0;transition:background .2s ease}' +
    '#mlauto .mla-sw i{position:absolute;top:2px;inset-inline-start:2px;width:25px;height:25px;border-radius:50%;background:#fff;box-shadow:0 2px 6px #0004;transition:inset-inline-start .2s ease}' +
    '#mlauto .mla-sw.on{background:var(--mt-accent);border-color:transparent}' +
    '#mlauto .mla-sw.on i{inset-inline-start:23px}' +
    '#mlauto .mla-chips{display:flex;flex-wrap:wrap;gap:7px;align-items:center}' +
    '#mlauto .mla-chips .mt-chip{height:32px;padding:0 11px;font-size:12px}' +
    '#mlauto .mla-x{border:0;background:none;color:inherit;opacity:.6;font:inherit;padding:0 0 0 2px;line-height:1}' +
    '#mlbar{white-space:nowrap}#mlauto .mt-page-bar{position:absolute;top:0;left:0;right:0;z-index:3;transition:transform .28s cubic-bezier(.22,.8,.24,1),opacity .22s ease}#mlauto.mla-hide .mt-page-bar{transform:translateY(-100%);opacity:0;pointer-events:none}#mlauto.mla-pill .mt-page-bar{padding-top:calc(14px + 36px + var(--ml-sat,env(safe-area-inset-top,0px)))}#mlauto .mla-sec{margin:6px 4px 0;font-size:10.5px;font-weight:700;letter-spacing:.07em;text-transform:uppercase;color:var(--mt-ink2);display:flex;gap:8px;align-items:baseline}' +
    '#mlauto .mla-raw{font-size:12px;line-height:1.45;color:var(--mt-ink2);word-break:break-word;direction:ltr;text-align:start;margin:4px 0 8px}' +
    '#mlauto .mla-note{font-size:12px;color:var(--mt-ink2);line-height:1.5}' +
    '#mlauto .mla-warn{font-size:12px;color:var(--ds-red,#e0526a);line-height:1.5}' +
    '#mlauto .mla-acts{display:flex;gap:8px;flex-wrap:wrap;align-items:center;margin-top:10px}' +
    '#mlauto .mla-acts .mt-wide,#mlauto .mla-acts .mt-primary{width:auto;flex:1 1 auto;min-height:44px;font-size:14px;border-radius:15px}' +
    '#mlauto .mla-row{display:flex;align-items:center;gap:11px;padding:10px 0;border-top:1px solid var(--mt-hair)}' +
    '#mlauto .mla-row:first-child{border-top:0}' +
    '#mlauto .mla-amt{font-weight:700;font-variant-numeric:tabular-nums;direction:ltr;unicode-bidi:isolate}' +
    '#mlauto .mla-amt.in{color:var(--mt-in)}' +
    '#mlauto input[type=checkbox]{width:22px;height:22px;flex:none;accent-color:var(--mt-accent)}' +
    '#mlauto select.mt-input{height:44px}' +
    '#mlauto textarea.mt-input{height:auto;min-height:92px;padding:11px 14px;line-height:1.45;direction:ltr;text-align:start}' +
    '#mlauto .mla-bar{height:6px;border-radius:3px;background:var(--mt-track);overflow:hidden;margin-top:10px}' +
    '#mlauto .mla-bar i{display:block;height:100%;width:38%;background:var(--mt-accent);animation:mla 1s ease-in-out infinite alternate}' +
    '@keyframes mla{from{margin-inline-start:0}to{margin-inline-start:62%}}' +
    '#mlautocard .mla-dot{width:9px;height:9px;border-radius:50%;background:var(--ds-red,#e0526a);flex:none}' +
    '#mlauto .mla-del{color:var(--ds-red,#e0526a);border-color:var(--ds-red,#e0526a)}' +
    '#mlauto .mla-del.on{background:#d63a55!important;color:#fff!important;border-color:#d63a55!important}' +
    '#mlauto .mla-confirm{display:flex;flex-direction:column;gap:8px;margin-top:6px;padding:12px;border-radius:14px;border:1px solid var(--ds-red,#e0526a);background:var(--mt-track)}' +
    '#mlautocard{margin:0}';

  var OUTL = {
    added: ['Added', 'اتضافت'], duplicate: ['Already there, skipped', 'موجودة، اتخطت'], code: ['Ignored as a code', 'اتجاهلت كأنها كود'],
    sender_not_allowed: ['Sender not allowed', 'المرسل مش مسموح'], could_not_read: ['Could not read', 'مفهمتهاش'],
    empty_notification: ['Notification had no text', 'الإشعار من غير نص'], empty_sms: ['Message was empty', 'الرسالة فاضية'],
    paired: ['Transfer between your accounts: {n} paired, counted once, not as spending or income', 'تحويل بين حساباتك: {n} اتربطوا، واتحسب مرة واحدة مش مصروف ولا دخل'],
    paired_fee: ['Fee on that transfer recorded as an expense', 'رسوم التحويل اتسجلت كمصروف'], xfer_one: ['Transfer added on its own, other side not matched', 'اتضاف تحويل لوحده، الطرف التاني مش متطابق'],
    written: ['Added {n} to your ledger', 'اتضاف {n} لحسابك'], skipped: ['{n} already in your ledger, not added twice', '{n} موجودة قبل كده، متضافتش مرتين'],
    waiting: ['{n} waiting to be written: another screen is open', '{n} مستنيين يتكتبوا: فيه شاشة تانية مفتوحة'], queue_fail: ['Could not write to your ledger', 'معرفتش أكتب في حسابك'],
    import_sent: ['Old messages: {n} sent to your ledger', 'رسايل قديمة: {n} اتبعتوا لحسابك'], import_refused: ['Old messages: {n} not added, no account for that bank', 'رسايل قديمة: {n} ماتضافوش، مفيش حساب للبنك'], notif_blocked: ['A notification could not be shown (notifications are off for Moneyday in Android settings)', 'مقدرناش نعرض إشعار (الإشعارات مقفولة لـ Moneyday من إعدادات أندرويد)'],
    listener_up: ['Notification access connected', 'وصول الإشعارات اتصل'], listener_down: ['Notification access disconnected', 'وصول الإشعارات اتفصل'],
    error: ['Something went wrong', 'حصلت مشكلة'], no_account: ['Refused: no valid account for this bank', 'اترفضت: مفيش حساب صالح للبنك ده'], switch_off: ['Switch is off', 'المفتاح مقفول']
  };
  var CHEV = '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 6l6 6-6 6"/></svg>';
  var BOLT = '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M13 2L4 14h7l-1 8 9-12h-7z"/></svg>';

  function api() { var a = A(); return a && a.apiVersion && a.apiVersion() >= 2 ? a : null; }
  /* What is really in the ledger now. The app uses it, not its own memory, to say what is already added. */
  function pushLedger(a) {
    try {
      if (!a || !a.setLedger || a.apiVersion() < 3) return;
      var arr = JSON.parse(localStorage.getItem('money-tracker.entries.v1') || '[]'), out = [];
      if (!Array.isArray(arr)) arr = [];
      var fees = {};
      arr.forEach(function (e) { if (Array.isArray(e) && e[2] === 0 && e[4] === 'fees' && String(e[6] || '').charCodeAt(0) === 0x2063) { var fm = /ref ([A-Za-z0-9]+)/.exec(String(e[6])); if (fm) fees[fm[1] + '|' + e[5]] = (fees[fm[1] + '|' + e[5]] || 0) + e[3]; } });
      arr.forEach(function (e) {
        if (!Array.isArray(e)) return;
        var m = /ref ([A-Za-z0-9]+)/.exec(String(e[6] || ''));
        if (e[2] === 2) {
          /* a paired transfer stands for both messages: the debit (credit plus any fee line) and the credit */
          var outs = [e[3]], f = m ? fees[m[1] + '|' + e[5]] : 0; if (f) outs.push(e[3] + f);
          outs.forEach(function (am) { out.push('D|' + e[1] + '|0|' + am + '|' + e[5]); if (m) out.push('R|' + m[1] + '|0|' + am + '|' + e[5]); });
          out.push('D|' + e[1] + '|1|' + e[3] + '|' + e[7]); if (m) out.push('R|' + m[1] + '|1|' + e[3] + '|' + e[7]);
          return;
        }
        var base = '|' + (e[2] ? 1 : 0) + '|' + e[3] + '|' + e[5];
        out.push('D|' + e[1] + base);
        if (m) out.push('R|' + m[1] + base);
      });
      a.setLedger(JSON.stringify(out));
    } catch (e) { }
  }
  function load() { var a = api(); if (!a) { S = null; return; } pushLedger(a); try { S = JSON.parse(a.state()); } catch (e) { S = null; } }
  function bankOf(id) { return ((S && S.banks) || []).filter(function (b) { return b.id === id; })[0] || {}; }

  /* ---------- page shell ---------- */
  function ensureCss() {
    if (document.getElementById('mla-css')) return;
    var s = document.createElement('style'); s.id = 'mla-css'; s.textContent = CSS; document.head.appendChild(s);
  }
  function root() { return document.querySelector('.mt-root'); }
  function page() { return document.getElementById('mlauto'); }
  function ensurePage() {
    var r = root(); if (!r) return null;
    var p = page();
    if (p && p.parentNode === r) return p;
    ensureCss();
    p = document.createElement('div');
    p.className = 'mt-page'; p.id = 'mlauto'; p.setAttribute('role', 'dialog'); p.setAttribute('aria-hidden', 'true');
    p.innerHTML = '<header class="mt-page-bar"><button type="button" class="mt-page-btn" data-act="close" aria-label="Back"><span class="mt-page-back">' + CHEV + '</span></button>' +
      '<div class="mt-page-heading"><h2 class="mt-page-title" id="mla-title"></h2><span class="mt-page-sub" id="mla-sub"></span></div></header>' +
      '<div class="mt-page-body" id="mla-body"></div>';
    p.addEventListener('click', onClick);
    /* same rule as the other screens: bar hides the moment the page leaves the top, back only at the very top */
    p.querySelector('#mla-body').addEventListener('scroll', function () { var y = this.scrollTop; p.classList.toggle('mla-hide', y > 1); }, { passive: true });
    p.addEventListener('change', onChange);
    r.appendChild(p);
    return p;
  }
  function isOpen() { var p = page(); return !!(p && p.classList.contains('is-on')); }
  function fitBar() { var p = page(); if (!p) return; var b = p.querySelector('.mt-page-bar'), d = p.querySelector('#mla-body'); if (b && d) d.style.paddingTop = (b.offsetHeight + 4) + 'px'; }
  var LOADED_AT = 0;
  function paintLoading() {
    var body = document.getElementById('mla-body'); if (!body) return;
    var p = page();
    if (p) p.setAttribute('dir', lang() === 'ar' ? 'rtl' : 'ltr');
    var ti = document.getElementById('mla-title'); if (ti) ti.textContent = t('Automation', 'الأتمتة');
    var su = document.getElementById('mla-sub'); if (su) su.textContent = '';
    body.innerHTML = '<div class="mt-card"><span class="mla-note">' + t('Loading...', 'بحمّل...') + '</span></div>';
  }
  /* The phone answers state() on the JS thread, so it is never called before the page is on screen:
     with a state from the last visit the page is painted from it at once and refreshed afterwards,
     otherwise the page slides in first and the state is read on the next frame. */
  function open() {
    var p = ensurePage(); if (!p) return;
    var cached = !!S;
    if (cached) render(); else paintLoading();
    p.classList.add('is-on'); p.setAttribute('aria-hidden', 'false'); p.classList.remove('mla-hide'); fitBar();
    try { sessionStorage.setItem('mla:open', '1'); } catch (e) { }
    function doLoad() { if (!isOpen()) return; load(); LOADED_AT = Date.now(); render(); refreshCard(); }
    if (cached) { setTimeout(doLoad, 0); return; }
    requestAnimationFrame(function () { requestAnimationFrame(function () { setTimeout(doLoad, 0); }); });
  }
  function close() {
    var p = page(); if (!p) return;
    p.classList.remove('is-on'); p.setAttribute('aria-hidden', 'true');
    try { sessionStorage.removeItem('mla:open'); } catch (e) { }
    if (POLL) { clearInterval(POLL); POLL = null; }
    refreshCard();
  }

  /* ---------- rendering ---------- */
  function statusLine() {
    var p = [];
    if (S.pending > 0) p.push(t(S.pending + ' waiting to be added.', S.pending + ' مستنية تتضاف.'));
    if (S.apFail > 0 && S.pending > 0) p.push(t('Last try failed: ', 'آخر محاولة فشلت: ') + esc(S.apWhy || ''));
    if (!p.length && S.apT) p.push(t('Last added ' + S.apN + ' at ', 'آخر إضافة ' + S.apN + ' الساعة ') + ago(S.apT));
    if (!p.length) p.push(t('Nothing waiting.', 'مفيش حاجة مستنية.'));
    var out = p.join(' ');
    if (S.pending > 0) out += ' <button type="button" class="mt-chip" data-act="qnow">' + t('Write now', 'اكتبها دلوقتي') + '</button> <button type="button" class="mt-chip" data-act="qdrop">' + t('Discard', 'امسحها') + '</button>';
    return out;
  }
  function sw(on, act, attrs) {
    return '<button type="button" class="mla-sw' + (on ? ' on' : '') + '" role="switch" aria-checked="' + (on ? 'true' : 'false') + '" data-act="' + act + '" ' + (attrs || '') + '><i></i></button>';
  }
  function row(title, meta, right) {
    return '<div class="mla-row"><div class="mt-row-main" style="min-width:0"><span class="mt-row-name" style="white-space:normal">' + title + '</span>' +
      (meta ? '<span class="mt-row-meta" style="white-space:normal">' + meta + '</span>' : '') + '</div>' + (right || '') + '</div>';
  }

  function removeBlock(b, name) {
    var id = esc(b.id);
    if (!UI.rm[b.id]) return '<div class="mla-acts" style="margin-top:2px"><button type="button" class="mt-wide mla-del" data-act="rmbank" data-id="' + id + '">' + t('Remove this bank', 'شيل البنك ده') + '</button></div>';
    return '<div class="mla-confirm" role="alertdialog"><b>' + t('Remove ', 'تشيل ') + esc(name) + t(' from automation?', ' من الأوتوميشن؟') + '</b>' +
      '<span class="mla-note">' + t('The app stops reading its messages. Every entry already in your ledger from it stays exactly as it is. You can add the bank again any time.',
        'التطبيق هيبطل يقرأ رسايله. كل الحركات اللي عندك في حسابك منه هتفضل زي ما هي. تقدر تضيف البنك تاني في أي وقت.') + '</span>' +
      '<div class="mla-acts"><button type="button" class="mt-wide mla-del on" data-act="rmbankyes" data-id="' + id + '">' + t('Remove', 'شيل') + '</button>' +
      '<button type="button" class="mt-wide" data-act="rmbankno" data-id="' + id + '">' + t('Cancel', 'إلغاء') + '</button></div></div>';
  }
  function bankCard(b) {
    var name = (lang() === 'ar' && b.ar) ? b.ar : b.en;
    var ok = !!b.acct;
    var meta;
    if (ok) meta = t('Into ', 'بيتسجل في ') + '<b>' + esc(b.acctName) + '</b>';
    else meta = '<span class="mla-warn">' + ({
      missing: t('The account you chose is not in the app any more.', 'الحساب اللي اخترته مش موجود في التطبيق.'),
      ambiguous: t('More than one account matches. Choose one.', 'فيه أكتر من حساب مطابق. اختار واحد.')
    }[b.acctStatus] || t('No account matches this bank yet.', 'مفيش حساب مطابق للبنك ده لسه.')) + '</span>';
    var h = '<div class="mt-card">' +
      '<div class="mla-row"><span class="mt-row-icon">' + esc(initials(b.en)) + '</span><div class="mt-row-main" style="min-width:0"><span class="mt-row-name">' + esc(name) + '</span><span class="mt-row-meta" style="white-space:normal">' + meta + '</span></div>' +
      '<button type="button" class="mt-chip" data-act="exp" data-id="' + esc(b.id) + '">' + (UI.exp[b.id] ? t('Hide', 'إخفاء') : t('Details', 'تفاصيل')) + '</button></div>' +
      row(t('SMS', 'الرسائل'), t('Read the bank text messages', 'يقرأ رسايل البنك'), sw(b.sms, 'tog', 'data-id="' + esc(b.id) + '" data-src="sms"'));
    if ((b.apps && b.apps.length) || b.notif)
      h += row(t('App notifications', 'إشعارات التطبيق'), t('Read what the bank app shows', 'يقرأ اللي تطبيق البنك بيظهره'), sw(b.notif, 'tog', 'data-id="' + esc(b.id) + '" data-src="notif"'));
    else h += row(t('App notifications', 'إشعارات التطبيق'), t('No bank app found on this phone', 'مفيش تطبيق بنك على الموبايل'), '');
    if (UI.exp[b.id] || !ok) {
      var senders = (b.senders || []).map(function (s) { return '<span class="mt-chip">' + esc(s) + '<button type="button" class="mla-x" data-act="rmsender" data-id="' + esc(b.id) + '" data-v="' + esc(s) + '">&#10005;</button></span>'; }).join('');
      var pkgs = (b.pkgs || []).map(function (p) { return '<span class="mt-chip">' + esc(p.split('.').pop()) + '<button type="button" class="mla-x" data-act="rmpkg" data-id="' + esc(b.id) + '" data-v="' + esc(p) + '">&#10005;</button></span>'; }).join('');
      var rules = (b.rules || []).map(function (r, i) { return '<span class="mt-chip">' + esc(lang() === 'ar' ? r.ar : r.en) + '<button type="button" class="mla-x" data-act="rmrule" data-id="' + esc(b.id) + '" data-i="' + i + '">&#10005;</button></span>'; }).join('');
      var opts = (b.acct ? '' : '<option value="" selected>' + t('Choose an account', 'اختار حساب') + '</option>') + (S.accounts || []).map(function (a) {
        return '<option value="' + esc(a.id) + '"' + (String(b.acct) === String(a.id) ? ' selected' : '') + '>' + esc(a.name) + '</option>';
      }).join('');
      h += '<div style="padding:10px 0 2px;display:flex;flex-direction:column;gap:10px">' +
        '<span class="mt-field-label">' + t('Goes into', 'يتسجل في') + '</span><select class="mt-input" data-chg="acct" data-id="' + esc(b.id) + '">' + opts + '</select>' +
        '<span class="mt-field-label">' + t('Senders it accepts', 'الأرقام اللي بيقبلها') + '</span><div class="mla-chips">' + senders + '<button type="button" class="mt-chip" data-act="addsender" data-id="' + esc(b.id) + '">+ ' + t('add', 'ضيف') + '</button></div>' +
        (UI.add[b.id + ':s'] ? '<div class="mla-chips"><input class="mt-input" id="mla-s-' + esc(b.id) + '" placeholder="HSBC" style="flex:1"><button type="button" class="mt-chip" data-act="savesender" data-id="' + esc(b.id) + '">' + t('Save', 'حفظ') + '</button></div>' : '');
      if (b.notif) {
        h += '<span class="mt-field-label">' + t('Apps it reads', 'التطبيقات اللي بيقرأها') + '</span><div class="mla-chips">' + (pkgs || '<span class="mla-note">' + t('none yet', 'مفيش') + '</span>') + '</div>';
        if (b.apps && b.apps.length) h += '<div class="mla-chips">' + b.apps.map(function (a) {
          var on = (b.pkgs || []).indexOf(a.pkg) >= 0;
          return '<button type="button" class="mt-chip" data-act="togapp" data-id="' + esc(b.id) + '" data-v="' + esc(a.pkg) + '" data-on="' + (on ? '0' : '1') + '">' + (on ? '&#10003; ' : '+ ') + esc(a.label) + '</button>';
        }).join('') + '</div>';
      }
      h += '<span class="mt-field-label">' + t('Rules you taught', 'قواعد علّمتها') + '</span><div class="mla-chips">' + (rules || '<span class="mla-note">' + t('none yet', 'مفيش') + '</span>') + '</div>' + removeBlock(b, name) + '</div>';
    }
    return h + '</div>';
  }

  function unreadCard() {
    var u = S.unread || [], h = '<div class="mla-sec"><span>' + t('Could not read', 'رسائل مفهمتهاش') + '</span><span>' + u.length + '</span></div>';
    if (UI.note) h += '<div class="mt-card"><span class="mla-note">' + esc(UI.note) + '</span></div>';
    if (!u.length) return h + '<div class="mt-card"><span class="mla-note">' + t('Nothing missed.', 'مفيش حاجة فاتت.') + '</span></div>';
    h += '<div class="mt-card">';
    u.slice(0, 8).forEach(function (m, i) {
      var bk = bankOf(m.bank), cg = ((S.catalog || []).filter(function (x) { return x.id === m.bank; })[0]) || {}; var bank = (lang() === 'ar' ? (bk.ar || cg.ar) : '') || bk.en || cg.en || m.s || '';
      var banks = (S.banks || []).map(function (b) { return '<option value="' + esc(b.id) + '"' + (b.id === m.bank ? ' selected' : '') + '>' + esc((lang() === 'ar' && b.ar) ? b.ar : b.en) + '</option>'; }).join('');
      var wraw = String(m.why || '');
      var WM = { 'account missing': ['No matching account yet', 'مفيش حساب مطابق لسه'], 'account ambiguous': ['More than one account matches', 'أكتر من حساب مطابق'], 'account none': ['No account linked', 'مفيش حساب مربوط'], 'sender not allowed': ['Sender not on the list', 'المرسل مش في القايمة'],
        'direction unclear': ['Could not tell money in from out', 'مش واضح داخل ولا خارج'], 'transfer, in or out not clear': ['Could not tell money in from out', 'مش واضح داخل ولا خارج'],
        'debit and credit wording': ['The message has both in and out wording', 'الرسالة فيها كلام دخل وكلام مصروف'],
        'no amount': ['No amount in the message', 'مفيش مبلغ في الرسالة'], 'transfer, amount not found': ['No amount in the message', 'مفيش مبلغ في الرسالة'],
        'two currencies': ['Two currencies in one message', 'فيه عملتين في رسالة واحدة'], 'transfer, two currencies': ['Two currencies in one message', 'فيه عملتين في رسالة واحدة'],
        'empty': ['The message was empty', 'الرسالة فاضية'] };
      var why = WM[wraw] ? t(WM[wraw][0], WM[wraw][1]) : (wraw || t('Could not read it', 'مفهمتهاش'));
      h += '<div class="mla-row" style="display:block"><span class="mt-row-meta" style="white-space:normal"><b>' + esc(bank) + '</b> &middot; ' + esc(m.s) + ' &middot; ' + esc(why) + '</span>' +
        '<div class="mla-raw">' + esc(String(m.b).slice(0, 220)) + '</div><div class="mla-acts">';
      if (wraw === 'sender not allowed')
        h += '<select class="mt-input" id="mla-lb-' + i + '" style="flex:1 1 140px">' + banks + '</select><button type="button" class="mt-wide" data-act="relink" data-i="' + i + '">' + t('Link and add', 'اربط وضيف') + '</button>';
      else if (wraw.indexOf('account') === 0)
        h += '<span class="mla-note">' + t('Choose an account for this bank above.', 'اختار حساب للبنك ده فوق.') + '</span>';
      else h += '<button type="button" class="mt-wide" data-act="teachthis" data-i="' + i + '">' + t('Teach this message', 'علّم الرسالة دي') + '</button>';
      h += '</div></div>';
    });
    if (u.length > 8) h += '<span class="mla-note">+ ' + (u.length - 8) + ' ' + t('more', 'كمان') + '</span>';
    h += '<div class="mla-acts"><button type="button" class="mt-wide" data-act="clearu">' + t('Clear the list', 'فضّي القائمة') + '</button></div></div>';
    return h;
  }

  function addBankCard() {
    var have = {}; (S.banks || []).forEach(function (b) { have[b.id] = 1; });
    var opts = (S.catalog || []).filter(function (c) { return !have[c.id]; }).map(function (c) { return '<option value="' + esc(c.id) + '">' + esc((lang() === 'ar' && c.ar) ? c.ar : c.en) + '</option>'; }).join('');
    var h = '<div class="mla-sec"><span>' + t('Add a bank', 'ضيف بنك') + '</span></div><div class="mt-card" style="display:flex;flex-direction:column;gap:10px">';
    if (opts) h += '<div class="mla-chips"><select class="mt-input" id="mla-newbank" style="flex:1">' + opts + '</select><button type="button" class="mt-chip" data-act="addbank">' + t('Add', 'ضيف') + '</button></div>';
    h += '<span class="mt-field-label">' + t('Or your own', 'أو بتاعك') + '</span>' +
      '<input class="mt-input" id="mla-cbn" placeholder="' + t('Bank name', 'اسم البنك') + '"><input class="mt-input" id="mla-cbs" placeholder="' + t('Sender name or number', 'اسم أو رقم المرسل') + '">' +
      '<button type="button" class="mt-wide" data-act="addcustom">' + t('Add', 'ضيف') + '</button></div>';
    return h;
  }

  function teachCard() {
    var T = UI.teach, R = T.res, bankOpts = (S.banks || []).map(function (b) { return '<option value="' + esc(b.id) + '"' + ((T.bank || '') === b.id ? ' selected' : '') + '>' + esc((lang() === 'ar' && b.ar) ? b.ar : b.en) + '</option>'; }).join('');
    var h = '<div class="mla-sec"><span>' + t('Teach a message', 'علّم رسالة') + '</span></div><div class="mt-card" id="mla-teach" style="display:flex;flex-direction:column;gap:10px">' +
      '<span class="mla-note">' + t('Paste a message from the bank, check what the app understood, then save. Messages shaped like it will be read the same way.', 'الصق رسالة من البنك وراجع اللي التطبيق فهمه وبعدين احفظ. الرسائل الجاية بنفس الشكل هتتقرا كده.') + '</span>' +
      '<textarea class="mt-input" id="mla-tbody">' + esc(T.body) + '</textarea>' +
      '<div class="mla-chips"><select class="mt-input" id="mla-tbank" style="flex:1">' + bankOpts + '</select><button type="button" class="mt-chip" data-act="analyze">' + t('Analyze', 'حلّل') + '</button></div>';
    if (R) {
      if (R.otp) h += '<span class="mla-note">' + t('This looks like a one-time code, so the app ignores it.', 'دي شكلها كود تحقق، التطبيق بيتجاهلها.') + '</span>';
      else if (!(R.cands || []).length) h += '<span class="mla-note">' + t('No amount with decimals found in this message.', 'مفيش مبلغ بكسور في الرسالة دي.') + '</span>';
      else {
        h += '<span class="mt-field-label">' + (R.ok ? t('Understood as', 'فهمتها كده') : t('Not sure. Choose below', 'مش متأكد. اختار تحت')) + '</span>' +
          '<div class="mla-chips"><select class="mt-input" data-chg="tamt" style="flex:1">' + R.cands.map(function (c) { return '<option value="' + c + '"' + (String(T.amt) === String(c) ? ' selected' : '') + '>' + money(c) + ' EGP</option>'; }).join('') + '</select>' +
          '<select class="mt-input" data-chg="tdir" style="flex:1"><option value="-1"' + (T.dir < 0 ? ' selected' : '') + '>' + t('Money out', 'مصروف') + '</option><option value="1"' + (T.dir > 0 ? ' selected' : '') + '>' + t('Money in', 'دخل') + '</option></select></div>' +
          '<span class="mla-note">' + (R.date ? esc(dlabel(R.date)) + (R.time ? ' &middot; ' + esc(R.time) : '') : t('No date found, arrival day is used', 'مفيش تاريخ، هيتحط يوم الوصول')) + (R.mer ? ' &middot; ' + esc(R.mer) : '') + '</span>' +
          '<button type="button" class="mt-primary" data-act="saverule">' + t('Save as rule', 'احفظ كقاعدة') + '</button>';
      }
    }
    return h + '</div>';
  }

  function importCard() {
    var im = S.imp || {}, l = S.impl || [], h = '<div class="mla-sec"><span>' + t('Old messages', 'رسائل قديمة') + '</span></div><div class="mt-card">';
    if (im.run) {
      h += '<span class="mla-note">' + t('Reading... ' + (im.read || 0) + ' messages so far', 'بقرا... ' + (im.read || 0) + ' رسالة لحد دلوقتي') + '</span><div class="mla-bar"><i></i></div>';
      if (!POLL) POLL = setInterval(function () { if (!isOpen()) return; load(); render(); }, 900);
      return h + '</div>';
    }
    if (POLL) { clearInterval(POLL); POLL = null; }
    if (l.length) {
      var nsel = 0, groups = {}, order = [];
      l.forEach(function (c) { if (UI.sel[c.i] === undefined) UI.sel[c.i] = false; if (UI.sel[c.i] && !c.dup) nsel++; });
      l.forEach(function (c) { var k = UI.group === 'bank' ? c.n : ((c.d || '').slice(0, 7) || '?'); if (!groups[k]) { groups[k] = []; order.push(k); } groups[k].push(c); });
      h += '<span class="mla-note">' + t(l.length + ' messages understood. Tick the ones to add.', l.length + ' رسالة مفهومة. علّم اللي عايز تضيفه.') + '</span>' +
        '<div class="mla-chips" style="margin:10px 0"><button type="button" class="mt-chip" data-act="grp" data-v="month" style="opacity:' + (UI.group === 'month' ? 1 : .6) + '">' + t('By month', 'بالشهر') + '</button><button type="button" class="mt-chip" data-act="grp" data-v="bank" style="opacity:' + (UI.group === 'bank' ? 1 : .6) + '">' + t('By bank', 'بالبنك') + '</button>' +
        '<button type="button" class="mt-chip" data-act="impall" data-v="1">' + t('Select all', 'الكل') + '</button><button type="button" class="mt-chip" data-act="impall" data-v="0">' + t('Clear all', 'ولا واحدة') + '</button></div>';
      order.forEach(function (k) {
        h += '<div class="mla-sec" style="margin-top:12px"><span>' + esc(UI.group === 'bank' ? k : mlabel(k)) + '</span><span>' + groups[k].length + '</span></div>';
        groups[k].forEach(function (c) {
          var out = c.dir < 0;
          h += '<label class="mla-row" style="opacity:' + (c.dup ? .45 : 1) + '"><input type="checkbox" data-chk="' + c.i + '" ' + (c.dup ? 'disabled ' : '') + (UI.sel[c.i] && !c.dup ? 'checked' : '') + '>' +
            '<div class="mt-row-main" style="min-width:0"><span class="mt-row-name mla-amt ' + (out ? '' : 'in') + '">' + (out ? '-' : '+') + money(c.a) + ' ' + esc(c.cur || 'EGP') + '</span>' +
            '<span class="mt-row-meta" style="white-space:normal">' + esc(dlabel(c.d)) + (c.tm ? ' &middot; ' + esc(c.tm) : '') + ' &middot; ' + esc(c.n) + (c.mer ? ' &middot; ' + esc(c.mer) : '') + (c.st === 'no_account' ? ' &middot; ' + t('no account to put it in', 'مفيش حساب يتحط فيه') : (c.dup ? ' &middot; ' + t('already added', 'متضافة قبل كده') : '')) + '</span></div></label>';
        });
      });
      return h + '<div class="mla-acts"><button type="button" class="mt-primary" data-act="impcommit">' + t('Add ' + nsel + ' selected', 'ضيف ' + nsel + ' محددة') + '</button><button type="button" class="mt-wide" data-act="impcancel">' + t('Cancel', 'إلغاء') + '</button></div></div>';
    }
    if (im.done) h += '<span class="mla-note">' + (im.months && im.months.length ? t('Where: ', 'فين: ') + im.months.map(mlabel).join(', ') + '. ' : '') + (S.pending ? t('Still being written to your ledger. ', 'لسه بتتكتب في حسابك. ') : '') + t('Sent ' + im.added + (im.dup ? ', skipped ' + im.dup + ' already there' : '') + (im.refused ? ', ' + im.refused + ' not added: no account for that bank' : ''), 'اتبعتت ' + im.added + (im.dup ? '، واتخطت ' + im.dup + ' موجودة' : '') + (im.refused ? '، و' + im.refused + ' ماتضافوش: مفيش حساب للبنك ده' : '')) + '</span><br>';
    else if (im.scanned) h += '<span class="mla-note">' + t('Nothing new found.' + (im.unread ? ' ' + im.unread + ' could not be read.' : ''), 'مفيش جديد.' + (im.unread ? ' ' + im.unread + ' مفهمتهاش.' : '')) + '</span><br>';
    if (im.err) h += '<span class="mla-warn">' + esc(im.err) + '</span><br>';
    h += '<span class="mla-note">' + t('Reads old messages from your allowed senders only. Nothing is added until you tick it.', 'بيقرا الرسايل القديمة من الأرقام المسموحة بس. مفيش حاجة بتتضاف غير اللي تعلّمه.') + '</span>' +
      '<div class="mla-acts"><select class="mt-input" data-chg="days" style="flex:1 1 120px"><option value="30"' + (UI.days === 30 ? ' selected' : '') + '>' + t('Last month', 'آخر شهر') + '</option><option value="90"' + (UI.days === 90 ? ' selected' : '') + '>' + t('Last 3 months', 'آخر 3 شهور') + '</option><option value="365"' + (UI.days === 365 ? ' selected' : '') + '>' + t('Last year', 'آخر سنة') + '</option></select>' +
      '<button type="button" class="mt-wide" data-act="impscan">' + t('Read old messages', 'اقرا الرسايل القديمة') + '</button></div>' +
      (S.readSms ? '' : '<div class="mla-note" style="margin-top:8px">' + t('Needs permission to read messages. It will ask once.', 'محتاج صلاحية قراءة الرسايل. هيسأل مرة.') + '</div>');
    return h + '</div>';
  }

  /* ---------- two sides of one transfer, both already in the ledger ---------- */
  var KLED = 'money-tracker.entries.v1', KNOT = 'mla:notpair';
  var REFRX = /(?:ref|reference|\u0631\u0642\u0645 \u0627\u0644\u0645\u0639\u0627\u0645\u0644\u0629|\u0631\u0642\u0645 \u0627\u0644\u0639\u0645\u0644\u064a\u0629|\u0627\u0644\u0645\u0631\u062c\u0639)\s*[:#]?\s*([A-Za-z0-9]{4,})/i;
  function refIn(n) { var m = REFRX.exec(String(n || '')); return m ? m[1] : ''; }
  function acctName(id) {
    var a = (S && S.accounts) || [];
    for (var i = 0; i < a.length; i++) if (String(a[i][0]) === String(id)) return a[i][1];
    return t('account ', 'حساب ') + id;
  }
  /* One out, one in, same reference, two different accounts of his, more left than arrived.
     Nothing is rewritten without his tap. A pair he says is not a transfer is not asked again. */
  function pairCands() {
    var arr = [], skip = [];
    try { arr = JSON.parse(localStorage.getItem(KLED) || '[]'); } catch (e) { arr = []; }
    try { skip = JSON.parse(localStorage.getItem(KNOT) || '[]'); } catch (e) { skip = []; }
    if (!Array.isArray(arr)) arr = [];
    if (!Array.isArray(skip)) skip = [];
    var by = {}, out = [];
    arr.forEach(function (e, i) {
      if (!Array.isArray(e) || e[2] === 2) return;
      var r = refIn(e[6]); if (!r || !appWrote(e)) return;
      (by[r] = by[r] || []).push(i);
    });
    Object.keys(by).forEach(function (r) {
      var ix = by[r];
      if (ix.length !== 2 || skip.indexOf(r) >= 0) return;
      var a = arr[ix[0]], b = arr[ix[1]];
      if (a[2] === b[2]) return;
      if (String(a[5]) === String(b[5])) return;
      var d = a[2] === 0 ? a : b, c = a[2] === 1 ? a : b;
      if (d[3] < c[3]) return;
      out.push({ ref: r, d: d, c: c, fee: d[3] - c[3] });
    });
    return out;
  }
  /* Only an entry the app wrote itself, never one he typed: the invisible marker it puts in front of
     every note it writes. A typed entry has no marker, so it is never offered. */
  function appWrote(e) { return String(e[6] || '').charCodeAt(0) === 0x2063; }
  function mergedNote() {
    var mg = [];
    try { mg = JSON.parse(localStorage.getItem('mla:merged') || '[]'); } catch (e) { mg = []; }
    if (!mg || !mg.length) return '';
    var h = '<div class="mt-card">';
    mg.forEach(function (m) {
      h += '<div class="mla-note" style="margin:2px 0">' + t(
        'Merged: ' + m.f + ' to ' + m.t2 + ', ' + money(m.a) + (m.fee > 0 ? ', fee ' + money(m.fee) : '') + '.',
        'اتدمج: ' + m.f + ' إلى ' + m.t2 + '، ' + money(m.a) + (m.fee > 0 ? '، رسوم ' + money(m.fee) : '') + '.') + '</div>';
    });
    h += '<div class="mla-acts"><button type="button" class="mt-wide" data-act="hidemerged">' + t('Got it', 'تمام') + '</button></div></div>';
    return h;
  }
  function pairsCard() {
    var cs = pairCands(), mn = mergedNote();
    if (!cs.length) return mn;
    var h = mn + '<div class="mla-sec"><span>' + t('Two sides of one transfer', 'نفس التحويل في مكانين') + '</span><span>' + cs.length + '</span></div>';
    cs.forEach(function (x) {
      h += '<div class="mt-card">' +
        '<span class="mt-row-name">' + esc(acctName(x.d[5])) + ' &rarr; ' + esc(acctName(x.c[5])) + '</span>' +
        '<div class="mla-note" style="margin-top:6px">' +
        t('Out ' + money(x.d[3]) + ', in ' + money(x.c[3]) + ', ref ' + x.ref + '. One transfer?',
          'خارج ' + money(x.d[3]) + '، داخل ' + money(x.c[3]) + '، رقم ' + x.ref + '. نفس التحويل؟') + '</div>' +
        '<div class="mla-note" style="margin-top:4px">' +
        (x.fee > 0
          ? t('Merging leaves one transfer of ' + money(x.c[3]) + ' and a fee of ' + money(x.fee) + ' under Bank fees, so it stops counting as spending.',
              'لو دمجتهم هيبقى تحويل واحد ' + money(x.c[3]) + ' ورسوم ' + money(x.fee) + ' تحت رسوم البنك، ومش هيتحسب كمصروف.')
          : t('Merging leaves one transfer, so it stops counting as spending.', 'لو دمجتهم هيبقى تحويل واحد، ومش هيتحسب كمصروف.')) + '</div>' +
        '<div class="mla-acts"><button type="button" class="mt-primary" data-act="merge" data-v="' + esc(x.ref) + '">' + t('Merge into one transfer', 'ادمجهم تحويل واحد') + '</button>' +
        '<button type="button" class="mt-wide" data-act="notpair" data-v="' + esc(x.ref) + '">' + t('Not a transfer', 'مش تحويل') + '</button></div></div>';
    });
    return h;
  }

  function activityCard() {
    var ev = S.events || [], h = '<div class="mla-sec"><span>' + t('Recent activity', 'آخر نشاط') + '</span><span>' + ev.length + '</span></div><div class="mt-card">';
    if (!ev.length && !S.others) return h + '<span class="mla-note">' + t('Nothing yet.', 'لسه مفيش.') + '</span></div>';
    ev.slice(0, 12).forEach(function (e) {
      var o = (OUTL[e.o] || [e.o, e.o]).map(function (z) { return String(z).replace('{n}', e.n || 0); });
      if (e.o === 'xfer_one' && e.w) {
        var wp = String(e.w).split(':'), nm = wp[0] === 'named' ? wp[1] : '', sfx = /noref$/.test(e.w);
        var en = wp[0] === 'amb' ? 'more than one possible match' : wp[0] === 'odd' ? 'the other message shows more money arriving than leaving' : wp[0] === 'refdiff' ? 'the other message has a different reference and amount' : nm ? 'it names ' + nm + ' but no matching message from it' : 'it names no account of yours';
        var ar = wp[0] === 'amb' ? 'فيه أكتر من احتمال' : wp[0] === 'odd' ? 'الرسالة التانية بتقول داخل أكتر من الخارج' : wp[0] === 'refdiff' ? 'الرسالة التانية رقمها المرجعي ومبلغها مختلفين' : nm ? 'بيذكر ' + nm + ' ومفيش رسالة مطابقة منه' : 'مش بيذكر حساب من حساباتك';
        o = [o[0] + ': ' + en + (sfx ? ', no shared reference' : ''), o[1] + ': ' + ar + (sfx ? '، مفيش رقم مرجع مشترك' : '')];
      } else if (e.o === 'paired_fee' && e.w) {
        var fp = String(e.w).split(':'), fv = (+fp[1] / 100).toFixed(2), big = fp[2] === 'big';
        o = [o[0] + ': ' + fv + ' EGP' + (big ? ' (larger than usual, check it)' : ''), o[1] + ': ' + fv + ' جنيه' + (big ? ' (أكبر من العادي، راجعها)' : '')];
      } else if (e.w) o = [o[0] + ' (' + e.w + ')', o[1] + ' (' + e.w + ')'];
      h += row(esc(lang() === 'ar' ? o[1] : o[0]), (e.s === 'sms' ? t('SMS', 'رسالة') : e.s === 'app' ? t('Moneyday', 'Moneyday') : t('App notification', 'إشعار تطبيق')) + ' &middot; ' + ago(e.t), '');
    });
    if (S.others) h += '<div class="mla-note" style="margin-top:8px">' + t(S.others + ' other messages ignored (not from your banks)', S.others + ' رسالة تانية اتجاهلت (مش من بنوكك)') + '</div>';
    return h + '<div class="mla-acts"><button type="button" class="mt-wide" data-act="clearev">' + t('Clear', 'امسح') + '</button></div></div>';
  }

  function accessCard() {
    var h = '<div class="mla-sec"><span>' + t('Access', 'الصلاحيات') + '</span></div><div class="mt-card">';
    h += row(t('SMS permission', 'صلاحية الرسائل'), S.smsPerm ? t('Allowed', 'مسموحة') : t('Not allowed yet', 'مش مسموحة'),
      S.smsPerm ? '' : '<button type="button" class="mt-chip" data-act="smsperm">' + t('Allow', 'اسمح') + '</button>');
    var nm = S.notifAccess ? (S.listenerUp ? t('Allowed and connected', 'مسموح ومتصل') : t('Allowed, but not connected. Switch it off and on again.', 'مسموح بس مش متصل. اقفله وافتحه تاني.')) : t('Needed for bank apps', 'محتاجه لتطبيقات البنوك');
    h += row(t('Notification access', 'الوصول للإشعارات'), nm, (S.notifAccess && S.listenerUp) ? '' : '<button type="button" class="mt-chip" data-act="notifperm">' + t('Open settings', 'افتح الإعدادات') + '</button>');
    return h + '</div>';
  }

  function render() {
    var p = page(); if (!p) return;
    var lg = lang();
    p.setAttribute('dir', lg === 'ar' ? 'rtl' : 'ltr');
    document.getElementById('mla-title').textContent = t('Automation', 'الأتمتة');
    var body = document.getElementById('mla-body');
    var keepTop = body.scrollTop;
    if (!api()) {
      document.getElementById('mla-sub').textContent = '';
      body.innerHTML = '<div class="mt-card"><span class="mt-row-name">' + t('Available in the Android app', 'متاحة في تطبيق الأندرويد') + '</span><div class="mla-note" style="margin-top:6px">' +
        t('Reading bank messages needs the phone. Open Moneyday on your phone to set this up. Your entries show here as usual.', 'قراءة رسايل البنك محتاجة الموبايل. افتح Moneyday على موبايلك وظبّطها من هناك. قيودك بتظهر هنا عادي.') + '</div></div>';
      return;
    }
    if (!S) { load(); if (!S) { body.innerHTML = '<div class="mt-card"><span class="mla-warn">' + t('Could not load this screen. Close it and try again.', 'مقدرتش أحمّل الشاشة. اقفلها وجرب تاني.') + '</span></div>'; return; } }
    document.getElementById('mla-sub').textContent = 'Moneyday ' + (S.version || '');
    var h = '<div class="mt-card"><span class="mla-note">' + t('Choose which banks the app reads. What it understands is added to your money on its own. What it cannot read waits below so you can teach it.', 'اختار البنوك اللي التطبيق يقرأ رسايلها. اللي يفهمه بيتضاف لحسابك لوحده، واللي ميفهموش بيستنى تحت علشان تعلّمه.') + '</span>' +
      '<div class="' + (S.pending > 0 && S.apFail > 0 ? 'mla-warn' : 'mla-note') + '" style="margin-top:8px">' + statusLine() + '</div></div>';
    h += '<div class="mla-sec"><span>' + t('Your banks', 'بنوكك') + '</span><span>' + (S.banks || []).length + '</span></div>';
    if (!(S.banks || []).length) h += '<div class="mt-card"><span class="mla-note">' + t('No bank found in your accounts yet. Add one below.', 'مفيش بنك في حساباتك لسه. ضيف واحد تحت.') + '</span></div>';
    (S.banks || []).forEach(function (b) { h += bankCard(b); });
    h += pairsCard() + unreadCard() + addBankCard() + teachCard() + importCard() + activityCard() + accessCard();
    body.innerHTML = h;
    body.scrollTop = keepTop;
  }

  /* ---------- actions ---------- */
  function reload() { load(); render(); refreshCard(); }
  function val(id) { var e = document.getElementById(id); return e ? e.value : ''; }
  function onClick(ev) {
    var el = ev.target.closest('[data-act]'); if (!el) return;
    var a = api(), act = el.getAttribute('data-act'), id = el.getAttribute('data-id'), v = el.getAttribute('data-v'), i = +el.getAttribute('data-i');
    if (act === 'close') { ev.preventDefault(); goHome(); return; }
    if (!a) return;
    ev.preventDefault();
    var b = bankOf(id);
    switch (act) {
      case 'exp': UI.exp[id] = !UI.exp[id]; render(); return;
      case 'tog': a.setSource(id, el.getAttribute('data-src'), !el.classList.contains('on'));
        if (el.getAttribute('data-src') === 'notif' && !el.classList.contains('on') && !(b.pkgs || []).length && b.apps && b.apps.length === 1) a.setList(id, 'pkgs', b.apps[0].pkg);
        reload(); return;
      case 'addsender': UI.add[id + ':s'] = !UI.add[id + ':s']; render(); return;
      case 'savesender': var sv = val('mla-s-' + id).trim(); if (!sv) return; a.setList(id, 'senders', (b.senders || []).concat([sv]).join(',')); UI.add[id + ':s'] = false; reload(); return;
      case 'rmsender': a.setList(id, 'senders', (b.senders || []).filter(function (x) { return x !== v; }).join(',')); reload(); return;
      case 'rmpkg': a.setList(id, 'pkgs', (b.pkgs || []).filter(function (x) { return x !== v; }).join(',')); reload(); return;
      case 'togapp': var list = (b.pkgs || []).slice(); if (el.getAttribute('data-on') === '1') { if (list.indexOf(v) < 0) list.push(v); } else list = list.filter(function (x) { return x !== v; }); a.setList(id, 'pkgs', list.join(',')); reload(); return;
      case 'rmrule': a.removeRule(id, i); reload(); return;
      case 'rmbank': UI.rm[id] = 1; render(); return;
      case 'rmbankno': UI.rm[id] = 0; render(); return;
      case 'rmbankyes':
        if (typeof a.removeBank !== 'function') { UI.rm[id] = 0; render(); try { alert(t('Update the app to remove a bank.', 'حدّث التطبيق عشان تقدر تشيل بنك.')); } catch (e) { } return; }
        a.removeBank(id); UI.rm[id] = 0; UI.exp[id] = 0; reload(); return;
      case 'addbank': var nb = val('mla-newbank'); if (nb) { a.addBank(nb, ''); reload(); } return;
      case 'addcustom': var n = val('mla-cbn').trim(), sd = val('mla-cbs').trim(); if (!n) return; a.addCustomBank(n, sd); reload(); return;
      case 'clearu': a.clearUnread(); reload(); return;
      case 'clearev': a.clearEvents(); reload(); return;
      case 'relink': var u = (S.unread || [])[i]; if (!u) return; var tb = val('mla-lb-' + i) || u.bank; a.relink(tb, u.s, u.b); reload(); return;
      case 'teachthis': var m = (S.unread || [])[i]; if (!m) return; UI.teach = { body: m.b, bank: m.bank, res: null, amt: 0, dir: -1 }; render(); analyze(); var tc = document.getElementById('mla-teach'); if (tc && tc.scrollIntoView) tc.scrollIntoView({ block: 'start' }); return;
      case 'analyze': analyze(); return;
      case 'saverule': saveRule(); return;
      case 'merge': {
        var arr = [], cand = null;
        try { arr = JSON.parse(localStorage.getItem(KLED) || '[]'); } catch (e) { arr = []; }
        pairCands().forEach(function (x) { if (x.ref === v) cand = x; });
        if (!cand) return;
        var di = -1, ci = -1;
        arr.forEach(function (e, i) {
          if (!Array.isArray(e) || String(e[0]) !== String(cand.d[0]) || String(e[5]) !== String(cand.d[5]) || e[2] !== 0) return;
          di = i;
        });
        arr.forEach(function (e, i) {
          if (!Array.isArray(e) || String(e[0]) !== String(cand.c[0]) || String(e[5]) !== String(cand.c[5]) || e[2] !== 1) return;
          ci = i;
        });
        if (di < 0 || ci < 0) return;
        var mx = 0;
        arr.forEach(function (e) { if (Array.isArray(e) && (+e[0] || 0) > mx) mx = +e[0]; });
        var fee = cand.d[3] - cand.c[3];
        arr[di] = [cand.d[0], cand.d[1], 2, cand.c[3], transferCat(), cand.d[5], cand.d[6], cand.c[5], cand.d[8] || '', cand.d[9] || '', cand.d[10] || ''];
        arr.splice(ci, 1);
        if (fee > 0) arr.push([mx + 1, cand.d[1], 0, fee, 'fees', cand.d[5], '\u2063ref ' + cand.ref + ' \u00b7 Fee on transfer', 0, '', cand.d[9] || '', '']);
        localStorage.setItem(KLED, JSON.stringify(arr));
        localStorage.setItem('ml:dirty', '1');
        var mg = [];
        try { mg = JSON.parse(localStorage.getItem('mla:merged') || '[]'); } catch (e) { mg = []; }
        if (!Array.isArray(mg)) mg = [];
        mg.unshift({ r: cand.ref, f: acctName(cand.d[5]), t2: acctName(cand.c[5]), a: cand.c[3], fee: fee, at: Date.now() });
        localStorage.setItem('mla:merged', JSON.stringify(mg.slice(0, 5)));
        location.reload(); return;
      }
      case 'hidemerged': localStorage.removeItem('mla:merged'); reload(); return;
      case 'notpair': {
        var sk = [];
        try { sk = JSON.parse(localStorage.getItem(KNOT) || '[]'); } catch (e) { sk = []; }
        if (sk.indexOf(v) < 0) sk.push(v);
        localStorage.setItem(KNOT, JSON.stringify(sk.slice(-500)));
        reload(); return;
      }
      case 'impscan': pushLedger(a); var r = a.importScan(UI.days); if (r === 1) UI.sel = {}; reload(); return;
      case 'grp': UI.group = v; render(); return;
      case 'impall': (S.impl || []).forEach(function (c) { UI.sel[c.i] = v === '1' && !c.dup; }); render(); return;
      case 'impcommit': var ids = []; (S.impl || []).forEach(function (c) { if (UI.sel[c.i] && !c.dup) ids.push(c.i); }); if (!ids.length) return; pushLedger(a); a.importCommit(ids.join(',')); UI.sel = {}; reload(); setTimeout(tick, 300); return;
      case 'impcancel': a.importCancel(); UI.sel = {}; reload(); return;
      case 'smsperm': a.openSmsPermission(); return;
      case 'qnow': tick(); setTimeout(reload, 600); return;
      case 'qdrop': try { var qq = JSON.parse(a.queue() || '[]'); if (qq.length && confirm(t('Throw away ' + qq.length + ' waiting items? They will not be added.', 'تمسح ' + qq.length + ' مستنيين؟ مش هيتضافوا.'))) { a.queueDone(qq.length, 0); reload(); } } catch (e) { } return;
      case 'notifperm': a.openNotifAccess(); return;
    }
  }
  function onChange(ev) {
    var el = ev.target, a = api(); if (!a) return;
    var c = el.getAttribute('data-chg');
    if (c === 'acct') { a.setAccount(el.getAttribute('data-id'), el.value); reload(); }
    else if (c === 'tamt') UI.teach.amt = el.value;
    else if (c === 'tdir') UI.teach.dir = +el.value;
    else if (c === 'days') UI.days = +el.value;
    else if (el.hasAttribute('data-chk')) { UI.sel[el.getAttribute('data-chk')] = el.checked; render(); }
  }
  function analyze() {
    var a = api(); if (!a) return;
    var b = val('mla-tbody') || UI.teach.body; UI.teach.body = b;
    UI.teach.bank = val('mla-tbank') || UI.teach.bank || ((S.banks || [])[0] || {}).id || '';
    if (!String(b).trim()) return;
    try { UI.teach.res = JSON.parse(a.preview(b)); } catch (e) { UI.teach.res = null; }
    var R = UI.teach.res || {};
    UI.teach.amt = (R.cands || []).indexOf(R.amt) >= 0 ? R.amt : ((R.cands || [])[0] || 0);
    UI.teach.dir = R.dir || -1;
    render();
  }
  function saveRule() {
    var a = api(), T = UI.teach; if (!a) return;
    if (!T.bank && (S.banks || []).length) T.bank = S.banks[0].id;
    if (!T.bank) return;
    var res = null;
    if (a.teachApply && a.apiVersion() >= 5) { try { res = JSON.parse(a.teachApply(T.bank, T.body, String(T.amt), T.dir)); } catch (e) { res = null; } }
    if (!res) { if (a.saveRule(T.bank, T.body, String(T.amt), T.dir)) res = { ok: true, wrote: 'rule' }; }
    if (!res || !res.ok) { UI.note = t('Could not save that rule.', 'معرفتش أحفظ القاعدة دي.'); render(); return; }
    var amtTxt = money(T.amt) + ' EGP';
    UI.note = res.wrote === 'added' || res.wrote === 'duplicate'
      ? t('Saved. That message was read and ' + amtTxt + ' is going into your money.', 'اتحفظت. الرسالة اتقرت و' + amtTxt + ' بتتسجل في حسابك.')
      : (res.wrote === 'no_account' ? t('Saved. That bank still has no account to go into.', 'اتحفظت. بس البنك ده لسه مفيش حساب يتسجل فيه.')
      : t('Saved. The app still cannot read that message, so it stays in the list.', 'اتحفظت. بس التطبيق لسه مش قادر يقرا الرسالة دي، ففضلت في القايمة.'));
    UI.teach = { body: '', bank: T.bank, res: null, amt: 0, dir: -1 };
    reload();
    if (res.wrote === 'added' || res.wrote === 'duplicate') setTimeout(tick, 300);
  }

  /* ---------- the Activity doorway ---------- */
  function summary() {
    var a = api(); if (!a) return null;
    try { return JSON.parse(a.summary()); } catch (e) { return null; }
  }
  function cardHtml() {
    var a = api(), sm = a ? summary() : null, meta, dot = false;
    if (!a) meta = t('Android app only', 'في تطبيق الأندرويد بس');
    else if (!sm) meta = t('Banks, messages and import', 'البنوك والرسايل والاستيراد');
    else {
      var p = [];
      if (sm.pending > 0) p.push(t(sm.pending + ' waiting to be added', sm.pending + ' مستنية تتضاف'));
      if (sm.unread > 0) p.push(t(sm.unread + ' need a look', sm.unread + ' محتاجة نظرة'));
      if (sm.apFail > 0 && sm.pending > 0) dot = true;
      if (sm.unread > 0) dot = true;
      if (sm.notifBroken) { p.push(t('Notification access not connected', 'وصول الإشعارات مش متصل')); dot = true; }
      meta = p.length ? p.join(' · ') : t('Banks, messages and import', 'البنوك والرسايل والاستيراد');
    }
    return '<button type="button" class="mt-row" data-act="open" style="border-top:0;min-height:62px"><span class="mt-row-icon">' + BOLT + '</span>' +
      '<span class="mt-row-main"><span class="mt-row-name">' + t('Automation', 'الأتمتة') + '</span><span class="mt-row-meta">' + esc(meta) + '</span></span>' + (dot ? '<span class="mla-dot"></span>' : '') + '<span style="flex:none;opacity:.6;display:grid" class="mla-chev">' + CHEV + '</span></button>';
  }
  function refreshCard() {
    var c = document.getElementById('mlautocard'); if (!c) return;
    var html = cardHtml();
    if (c.getAttribute('data-h') !== html) { c.innerHTML = html; c.setAttribute('data-h', html); }
  }
  function ensureCard() {
    var scr = document.querySelector('.mt-screen');
    var days = scr && scr.querySelector(':scope > .mt-days');
    var c = document.getElementById('mlautocard');
    if (!scr || !days || !scr.querySelector('.mt-monthbar')) { if (c && !document.body.contains(c)) c.remove(); return; }
    if (c && c.parentNode === scr && c.nextSibling === days) { refreshCard(); return; }
    ensureCss();
    if (!c) {
      c = document.createElement('div'); c.id = 'mlautocard'; c.className = 'mt-card';
      c.addEventListener('click', function (ev) { if (ev.target.closest('[data-act="open"]')) { ev.preventDefault(); open(); } });
    }
    scr.insertBefore(c, days);
    c.setAttribute('dir', lang() === 'ar' ? 'rtl' : 'ltr');
    c.removeAttribute('data-h'); refreshCard();
  }

  /* ---------- the queue writer ----------
     Entries read from messages wait in a queue on the phone. While the app is open and signed in,
     this writes them into the app's own storage, checks the write, and only then tells the phone to
     forget them. Each entry has a key, so a retry can never write one twice. */
  function busy() {
    if (document.querySelector('dialog[open]')) return true;
    var ps = document.querySelectorAll('.mt-page.is-on');
    for (var i = 0; i < ps.length; i++) if (ps[i].id !== 'mlauto') return true;
    var sh = document.querySelector('.mt-sheet.is-on,.mt-sheet[aria-hidden="false"]');
    return !!sh;
  }
  var BUSY0 = 0;
  function tick() {
    var a = api(); if (!a || !a.queue) return;
    var q; try { q = JSON.parse(a.queue()); } catch (e) { return; }
    if (!q || !q.length) { ensureCard(); return; }
    if (!document.querySelector('nav.mt-tabs')) { a.queueFail('app not ready'); return; }
    if (busy()) { if (!BUSY0) BUSY0 = Date.now(); else if (Date.now() - BUSY0 > 20000 && a.queueNote) a.queueNote('waiting', q.length); return; }
    BUSY0 = 0;
    try {
      var K = 'money-tracker.entries.v1', AP = 'md:applied';
      var arr = JSON.parse(localStorage.getItem(K) || '[]'); if (!Array.isArray(arr)) arr = [];
      var ap = JSON.parse(localStorage.getItem(AP) || '[]'); if (!Array.isArray(ap)) ap = [];
      var mx = 0; arr.forEach(function (e) { if (e[0] > mx) mx = e[0]; });
      var added = 0, paired = 0, tcat = '', notes = [], plain = [];
      function refOf(e) { var m = /ref ([A-Za-z0-9]+)/.exec(String(e[6] || '')); return m ? m[1] : ''; }
      function mins(y, tm) { if (!tm || !/^\d\d:\d\d$/.test(tm)) return null; y = String(y); return Date.UTC(+y.slice(0, 4), +y.slice(4, 6) - 1, +y.slice(6, 8), +tm.slice(0, 2), +tm.slice(3)) / 60000; }
      /* Is this capture already in the ledger, as a plain entry or as one side of a paired transfer? */
      function same(e, d) {
        if (d.r && e[2] === 2 && refOf(e) === d.r && ((d.t === 0 && e[5] === d.acc) || (d.t === 1 && e[7] === d.acc))) return true;
        return String(e[1]) === String(d.y) && e[3] === d.a && ((e[2] === d.t && e[5] === d.acc) || (e[2] === 2 && ((d.t === 0 && e[5] === d.acc) || (d.t === 1 && e[7] === d.acc))));
      }
      function catStore() {
        var cs = []; try { cs = JSON.parse(localStorage.getItem('money-tracker.categories.v1') || '[]'); } catch (e) { }
        if (!Array.isArray(cs)) cs = [];
        return cs;
      }
      function catByName(en, ar) {
        var cs = catStore();
        for (var i = 0; i < cs.length; i++) if (cs[i] && (cs[i].en === en || cs[i].ar === ar)) return cs[i].id;
        return '';
      }
      function catNew(id0, en, ar, ic) {
        var cs = catStore(), id = catByName(en, ar);
        if (id) return id;
var id2 = id0, k2 = 0; while (cs.some(function (c) { return c && c.id === id2; })) { k2++; id2 = id0 + k2; }
        id = id2;
        cs.push({ id: id, en: en, ar: ar, ic: ic, g: 'life' });
        localStorage.setItem('money-tracker.categories.v1', JSON.stringify(cs));
        return id;
      }
      var cashCatId = '';
      function cashCat() { if (!cashCatId) cashCatId = catNew('cashwd', 'Cash withdrawal', 'سحب كاش', 'cash'); return cashCatId; }
      function cashAccount() {
        var ac = []; try { ac = JSON.parse(localStorage.getItem('money-tracker.accounts.v1') || '[]'); } catch (e) { }
        if (!Array.isArray(ac)) return '';
        for (var i = 0; i < ac.length; i++) if (ac[i] && String(ac[i][2] || '').toLowerCase() === 'cash') return ac[i][0];
        return '';
      }
      function isAtm(d) {
        if (/\batm\b/i.test(String(d.m || ''))) return true;
        var x = String(d.n || '') + ' ' + String(d.m || '');
        return /(\batm\b|صراف|ماكين\S* صراف|سحب نقدي|cash withdrawal|cash out)/i.test(x);
      }
      function isXferText(d) {
        if (d.xf) return true;
        var x = String(d.n || '');
        return /(تحويل|حولت|حوّل|حوالة|instapay|\bipn\b|\btransfer\b|\btransferred\b)/i.test(x);
      }
      function transferCat() {
        if (tcat) return tcat;
        var cs = []; try { cs = JSON.parse(localStorage.getItem('money-tracker.categories.v1') || '[]'); } catch (e) { }
        if (!Array.isArray(cs)) cs = [];
        /* the built-in id: it reads Transfer even when no record for it exists, so a lost record can
           never turn a transfer into an unnamed category again */
        for (var i = 0; i < cs.length; i++) if (cs[i] && cs[i].id === 'transfer') { tcat = 'transfer'; return tcat; }
        cs.push({ id: 'transfer', en: 'Transfer', ar: 'تحويل', ic: 'swap', g: 'life' });
        localStorage.setItem('money-tracker.categories.v1', JSON.stringify(cs)); tcat = 'transfer'; return 'transfer';
      }

      /* The other half of a transfer: a plain Transfer entry this app wrote, opposite direction, different account.
         Same ref is the strongest signal (amounts may differ by a fee). Without a ref it needs the same amount within 10 minutes. */
      function findMate(d) {
        var c = [], why = '';
        arr.forEach(function (e, i) {
          if (e[4] !== tcat || e[2] === 2 || e[2] === d.t || e[5] === d.acc) return;
          if (String(e[6] || '').charCodeAt(0) !== 0x2063) return;
          var er = refOf(e), byRef = !!(d.r && er && er === d.r);
          var dm = mins(e[1], e[9]), nm = mins(d.y, d.tm);
          if (!byRef && d.r && er && e[3] !== d.a) why = 'refdiff';
          if (byRef) {
            var deb = d.t === 0 ? d.a : e[3], cre = d.t === 1 ? d.a : e[3];
            if (deb < cre) { why = 'odd'; return; }
            if (dm !== null && nm !== null && Math.abs(dm - nm) > 1440) return;
            c.push({ i: i, ref: 1 }); return;
          }
          if (e[3] !== d.a || dm === null || nm === null || Math.abs(dm - nm) > 10) return;
          c.push({ i: i, ref: 0 });
        });
        var rc = c.filter(function (x) { return x.ref; }), pick = rc.length ? rc : c;
        return pick.length === 1 ? pick[0] : (pick.length > 1 ? { amb: pick.length } : (why ? { why: why } : null));
      }
      q.forEach(function (d) {
        /* Already written means: this exact capture was applied before AND the ledger still holds it. A key from an entry he later deleted, or one that never stuck, must not block it. */
        var inLedgerNow = arr.some(function (e) { return same(e, d); });
        if (ap.indexOf(d.k) >= 0 && inLedgerNow) return;
        var mr = /ref ([A-Za-z0-9]{6,})/.exec(d.n || '');
        if (mr && arr.some(function (e) { return same(e, d) && String(e[6] || '').indexOf('ref ' + mr[1]) >= 0; })) { ap.push(d.k); return; }
        var cat = d.c, atm = isAtm(d), ca = atm ? cashAccount() : '';
        if (atm) cat = cashCat();
        else if (cat === '@transfer' || isXferText(d)) cat = transferCat();
        if (atm && ca !== '' && String(ca) !== String(d.acc) && d.t === 0) {
          /* an ATM withdrawal moves money out of the bank into cash: one transfer row, category Cash withdrawal */
          mx++; arr.push([mx, d.y, 2, d.a, cat, d.acc, d.n, ca, d.m || '', d.tm || '', '']); ap.push(d.k); added++; return;
        }
        if (atm) d.acc = ca !== '' ? ca : d.acc;
        if (d.xf && !atm) {
          var mate = findMate(d);
          if (mate && mate.i !== undefined) {
            var e = arr[mate.i], debit = d.t === 0 ? { a: d.a, acc: d.acc, y: d.y, tm: d.tm } : { a: e[3], acc: e[5], y: e[1], tm: e[9] }, credit = d.t === 1 ? { a: d.a, acc: d.acc } : { a: e[3], acc: e[5] };
            arr[mate.i] = [e[0], e[1], 2, credit.a, transferCat(), debit.acc, e[6], credit.acc, e[8], e[9], e[10]];
            var fee = debit.a - credit.a;
            if (fee > 0) { mx++; arr.push([mx, debit.y, 0, fee, 'fees', debit.acc, '\u2063ref ' + (d.r || refOf(e)) + ' \u00b7 Fee on transfer', 0, '', debit.tm || '', '']); notes.push(['paired_fee', fee, 'f:' + fee + (fee > Math.max(5000, debit.a * 0.1) ? ':big' : '')]); }
            ap.push(d.k); paired++; return;
          }
          plain.push({ id: mx + 1, w: mate && mate.amb ? 'amb' : mate && mate.why ? mate.why : (d.nb ? 'named:' + d.nb : 'none') + (d.r ? '' : ':noref') });
        }
        mx++; arr.push([mx, d.y, d.t, d.a, cat, d.acc, d.n, 0, d.m || '', d.tm || '', '']); ap.push(d.k); added++;
      });
      /* only transfers still standing alone at the end of the batch get the "not matched" line */
      plain.forEach(function (x) { if (arr.some(function (e) { return e[0] === x.id && e[2] !== 2; })) notes.push(['xfer_one', 1, x.w]); });
      if (added || paired) {
        localStorage.setItem(K, JSON.stringify(arr));
        localStorage.setItem(AP, JSON.stringify(ap.slice(-3000)));
        localStorage.setItem('ml:dirty', '1');
        var back = JSON.parse(localStorage.getItem(K) || '[]');
        if (back.length !== arr.length) { a.queueFail('write not kept'); return; }
      }
      if (a.queueNoteW) notes.forEach(function (x) { a.queueNoteW(x[0], x[1], x[2]); });
      if (a.queueDone3) a.queueDone3(q.length, added, paired); else a.queueDone(q.length, added + paired);
      if (added || paired) { try { if (isOpen()) sessionStorage.setItem('mla:open', '1'); } catch (e) { } location.reload(); }
    } catch (e) { a.queueFail(String(e && e.message || e)); }
  }
  window.mlAutoTick = tick;
  window.mlAutoRefresh = function () { if (isOpen()) reload(); else refreshCard(); tick(); };

  /* Back, anywhere: close whatever is open on top, then land on Home. Returns 'moved' if anything changed, 'home' if already there with nothing open. */
  function visible(e) { var r = e.getBoundingClientRect(), cs = getComputedStyle(e); return r.height > 0 && r.width > 0 && cs.visibility !== 'hidden' && cs.opacity !== '0'; }
  /* Unsaved work: Back never throws it away silently. */
  function entryPage() { var ps = document.querySelectorAll('.mt-page.is-on'), i; for (i = 0; i < ps.length; i++) if (ps[i].id !== 'mlauto' && ps[i].querySelector('.mt-bigamt')) return ps[i]; return null; }
  function entrySig(p) {
    var b = p.querySelector('.mt-bigamt'), v = [b ? b.textContent.replace(/\s+/g, '') : ''];
    p.querySelectorAll('input,textarea,select').forEach(function (e) { if (e.type === 'checkbox' || e.type === 'radio') v.push(e.checked ? 1 : 0); else v.push(e.value); });
    return v.join('\u0001');
  }
  var BASE = null;
  setInterval(function () { try { var p = entryPage(); if (!p) { BASE = null; return; } if (!BASE) BASE = entrySig(p); } catch (e) { } }, 250);
  function drafts() {
    var d = [];
    try {
      var ep = entryPage(); if (ep && BASE !== null && entrySig(ep) !== BASE) d.push(t('the entry you are typing', 'القيد اللي بتكتبه'));
      if (window.mlChat && window.mlChat.draft()) d.push(t('the question you are typing', 'السؤال اللي بتكتبه'));
      if (isOpen()) {
        var tb = document.getElementById('mla-tbody'); if ((tb && tb.value.trim()) || (UI.teach && String(UI.teach.body || '').trim())) d.push(t('the message you are teaching', 'الرسالة اللي بتعلمها'));
        var n = 0; Object.keys(UI.sel || {}).forEach(function (k) { if (UI.sel[k]) n++; }); if (n) d.push(t('the messages you ticked to import', 'الرسايل اللي علّمت عليها للاستيراد'));
        var a = document.getElementById('mla-cbn'), b = document.getElementById('mla-cbs'); if ((a && a.value.trim()) || (b && b.value.trim())) d.push(t('the bank you are adding', 'البنك اللي بتضيفه'));
      }
    } catch (e) { }
    return d;
  }
  var FORCE = false;
  function stayAsk(list) {
    var o = document.createElement('div'); o.id = 'mlstay';
    var ar = lang() === 'ar';
    o.setAttribute('dir', ar ? 'rtl' : 'ltr');
    o.style.cssText = 'position:fixed;inset:0;z-index:2147483600;display:flex;align-items:center;justify-content:center;padding:24px;background:rgba(0,0,0,.45);-webkit-backdrop-filter:blur(6px);backdrop-filter:blur(6px)';
    o.innerHTML = '<div role="alertdialog" style="width:100%;max-width:340px;border-radius:22px;padding:20px;background:var(--mt-card,#fff);color:var(--mt-text,inherit);box-shadow:0 24px 60px -20px #000c;border:1px solid rgba(128,128,128,.25);font:inherit">' +
      '<div style="font-weight:700;font-size:17px;margin-bottom:6px">' + t('Leave without saving?', 'تسيب من غير ما تحفظ؟') + '</div>' +
      '<div style="font-size:14px;opacity:.75;margin-bottom:16px">' + t('You have ' + list.join(' and ') + '. Cancelling throws it away.', 'عندك ' + list.join(' و ') + '. لو لغيت هتتمسح.') + '</div>' +
      '<div style="display:flex;flex-direction:column;gap:8px"><button type="button" data-stay="1" class="mt-primary" style="width:100%">' + t('Stay where I am', 'أفضل مكاني') + '</button>' +
      '<button type="button" data-stay="0" class="mt-wide" style="width:100%;color:#e5484d">' + t('Cancel what I was doing', 'الغي اللي كنت بعمله') + '</button></div></div>';
    o.addEventListener('click', function (ev) {
      var b = ev.target.closest && ev.target.closest('[data-stay]');
      if (!b && ev.target !== o) return;
      o.remove();
      if (b && b.getAttribute('data-stay') === '0') {
        UI.teach = { body: '', bank: '', res: null, amt: 0, dir: -1 }; UI.sel = {};
        BASE = null; FORCE = true; try { goHome(); } finally { FORCE = false; }
        if (isOpen()) { try { render(); } catch (e) { } }
      }
    });
    try { o.style.fontFamily = getComputedStyle(document.querySelector('.mt-root') || document.body).fontFamily; } catch (e) { }
    document.body.appendChild(o);
  }
  function goHome() {
    var moved = false;
    var ask = document.getElementById('mlstay'); if (ask && !FORCE) { ask.remove(); return 'moved'; }
    if (!FORCE) { var dl = drafts(); if (dl.length) { stayAsk(dl); return 'moved'; } }
    try {
      if (window.mlChat && window.mlChat.isOpen()) { window.mlChat.clearDraft(); window.mlChat.close(); moved = true; }
      if (isOpen()) { close(); moved = true; }
      var pr = document.getElementById('mlprof'); if (pr) { var x = pr.querySelector('.mlpx'); if (x) x.click(); else pr.remove(); moved = true; }
      var sh = document.getElementById('mlsheet'); if (sh) { sh.remove(); moved = true; }
      var dlgs = document.querySelectorAll('dialog[open], .mt-dialog'), i;
      for (i = 0; i < dlgs.length; i++) {
        var d = dlgs[i]; if (!visible(d) && !d.hasAttribute('open')) continue;
        var cb = d.querySelector('[aria-label*="lose" i],[aria-label*="ancel" i],[aria-label*="ack" i],.mt-sheet-close,.mt-dialog-close,[data-close]');
        if (cb) cb.click(); else { try { d.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })); if (d.close) d.close(); } catch (e) { } }
        moved = true;
      }
      var sheets = document.querySelectorAll('.mt-sheet.is-on');
      for (i = 0; i < sheets.length; i++) {
        var c2 = sheets[i].querySelector('[aria-label*="lose" i],[aria-label*="ancel" i],.mt-sheet-close,[data-close]');
        if (c2) c2.click(); else document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));
        moved = true;
      }
      var pages = document.querySelectorAll('.mt-page.is-on');
      for (i = 0; i < pages.length; i++) {
        if (pages[i].id === 'mlauto') continue;
        var bk = pages[i].querySelector('.mt-page-btn[aria-label="Back"],.mt-page-btn[aria-label*="ack" i],.mt-page-btn[aria-label*="رجوع"],.mt-page-btn');
        if (bk) { bk.click(); moved = true; }
      }
      var nav = document.querySelector('nav.mt-tabs'), b = nav && nav.querySelectorAll('button');
      if (b && b.length) {
        var on = nav.querySelector('.mt-tab.is-on') || nav.querySelector('[aria-current=page]');
        if (on && on !== b[0]) { b[0].click(); moved = true; }
      }
    } catch (e) { }
    return moved ? 'moved' : 'home';
  }
  window.mlGoHome = goHome;
  window.mlAutomation = { open: open, close: close, isOpen: isOpen };

  /* ---------- boot ---------- */
  var mo = null, timer = 0;
  function soon() { if (!timer) timer = setTimeout(function () { timer = 0; try { if (mo) mo.disconnect(); ensurePage(); ensureCard(); var pg = document.getElementById('mlauto'); if (pg) pg.classList.toggle('mla-pill', !!document.getElementById('mlbar')); fitBar(); } catch (e) { } if (mo) mo.observe(document.body, { childList: true, subtree: true }); }, 200); }
  mo = new MutationObserver(soon); mo.observe(document.body, { childList: true, subtree: true });
  setTimeout(function () {
    ensurePage(); ensureCard(); tick();
    try { if (sessionStorage.getItem('mla:open') === '1' && api()) open(); } catch (e) { }
  }, 1200);
  TICK = setInterval(function () { if (!document.hidden) tick(); }, 5000);
  document.addEventListener('visibilitychange', function () { if (!document.hidden) { tick(); if (isOpen()) reload(); } });
})();
