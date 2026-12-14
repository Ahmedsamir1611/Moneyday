/* Moneyday: read a spoken sentence (Egyptian Arabic or English) into amount, type, category, account, date. Pure functions, no screen. */
(function (root) {
  'use strict';
  var AD = '٠١٢٣٤٥٦٧٨٩', PD = '۰۱۲۳۴۵۶۷۸۹';
  function norm(s) {
    s = String(s || '');
    s = s.replace(/[٠-٩]/g, function (c) { return AD.indexOf(c); }).replace(/[۰-۹]/g, function (c) { return PD.indexOf(c); });
    s = s.replace(/[٫]/g, '.').replace(/[،]/g, ',').replace(/ـ/g, '');
    s = s.replace(/[\u064B-\u065F\u0670]/g, '');
    s = s.replace(/[أإآ]/g, 'ا').replace(/ى/g, 'ي').replace(/ة/g, 'ه').replace(/ؤ/g, 'و').replace(/ئ/g, 'ي');
    return s.toLowerCase().replace(/\s+/g, ' ').trim();
  }
  /* number words, already normalised spelling (ة->ه, hamza removed) */
  var U = { 'واحد': 1, 'واحده': 1, 'اتنين': 2, 'اثنين': 2, 'اتنان': 2, 'تلاته': 3, 'ثلاثه': 3, 'تلات': 3, 'ثلاث': 3, 'اربعه': 4, 'اربع': 4, 'خمسه': 5, 'خمس': 5, 'سته': 6, 'ست': 6, 'سبعه': 7, 'سبع': 7, 'تمانيه': 8, 'ثمانيه': 8, 'تمن': 8, 'ثمان': 8, 'تسعه': 9, 'تسع': 9,
    'عشره': 10, 'عشر': 10, 'احداشر': 11, 'حداشر': 11, 'اتناشر': 12, 'اثناعشر': 12, 'تلتاشر': 13, 'تلطاشر': 13, 'اربعتاشر': 14, 'خمستاشر': 15, 'ستاشر': 16, 'سبعتاشر': 17, 'تمنتاشر': 18, 'تسعتاشر': 19 };
  var T = { 'عشرين': 20, 'تلاتين': 30, 'ثلاثين': 30, 'اربعين': 40, 'خمسين': 50, 'ستين': 60, 'سبعين': 70, 'تمانين': 80, 'ثمانين': 80, 'تسعين': 90 };
  var H = { 'ميه': 100, 'مايه': 100, 'مئه': 100, 'ماءه': 100, 'مائه': 100, 'ميت': 100, 'تلتميت': 300, 'تلاتميت': 300, 'ربعميت': 400, 'خمسميت': 500, 'ستميت': 600, 'سبعميت': 700, 'تمنميت': 800, 'تسعميت': 900, 'ميتين': 200, 'مئتين': 200, 'مائتين': 200, 'ميتان': 200, 'تلتميه': 300, 'تلاتميه': 300, 'ثلاثميه': 300, 'ثلاثمائه': 300, 'تلتمايه': 300, 'ربعميه': 400, 'اربعميه': 400, 'اربعمائه': 400, 'خمسميه': 500, 'خمسمائه': 500, 'خمسمايه': 500, 'ستميه': 600, 'ستمائه': 600, 'سبعميه': 700, 'سبعمائه': 700, 'تمنميه': 800, 'ثمانميه': 800, 'ثمانمائه': 800, 'تسعميه': 900, 'تسعمائه': 900 };
  var TH = { 'الف': 1000, 'الفين': 2000, 'الاف': 1000, 'تلاف': 1000 };
  var EU = { one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9, ten: 10, eleven: 11, twelve: 12, thirteen: 13, fourteen: 14, fifteen: 15, sixteen: 16, seventeen: 17, eighteen: 18, nineteen: 19 };
  var ET = { twenty: 20, thirty: 30, forty: 40, fifty: 50, sixty: 60, seventy: 70, eighty: 80, ninety: 90 };

  /* returns {v, from, to} for the first number found in tokens, or null */
  function numberAt(tk, i) {
    var cur = 0, grp = 0, used = 0, j = i, scale = 0, any = false, lastScale = 0;
    function isNum(x) { return (x in U) || (x in T) || (x in H) || (x in TH); }
    function strip(w) { if (isNum(w)) return w; var c = w.charAt(0); if (w.length > 2 && (c === 'و' || c === 'ب')) { var r = w.slice(1); if (isNum(r)) return r; if (c === 'و' && r.length > 1 && r.charAt(0) === 'ب' && isNum(r.slice(1))) return r.slice(1); return c === 'و' ? r : w; } return w; }
    for (; j < tk.length; j++) {
      var w = tk[j], w0 = w;
      if (/^\d+(\.\d+)?$/.test(w)) { if (any) break; return { v: parseFloat(w), from: i, to: j + 1 }; }
      var wl = strip(w);
      var hadAnd = wl !== w0;
      if (w === 'و' && any) continue;
      if (wl in H) { grp += H[wl]; any = true; lastScale = 100; used = j; continue; }
      if (wl in TH) {
        var m = TH[wl];
        if (m === 1000 && !(wl === 'الف' && !grp)) { grp = (grp || 1) * 1000; } else if (m === 2000) { grp += 2000; } else { grp = (grp || 1) * 1000; }
        cur += grp; grp = 0; any = true; lastScale = 1000; used = j; continue;
      }
      if (wl in T) { grp += T[wl]; any = true; lastScale = 10; used = j; continue; }
      if (wl in U) { if (U[wl] <= 10 && (wl === 'عشره' || wl === 'عشر') && false) { } grp += U[wl]; any = true; lastScale = 1; used = j; continue; }
      if (wl in EU) { grp += EU[wl]; any = true; lastScale = 1; used = j; continue; }
      if (wl in ET) { grp += ET[wl]; any = true; lastScale = 10; used = j; continue; }
      if (wl === 'hundred' && any) { grp = (grp || 1) * 100; lastScale = 100; used = j; continue; }
      if (wl === 'thousand' && any) { cur += (grp || 1) * 1000; grp = 0; lastScale = 1000; used = j; continue; }
      if (wl === 'and' && any) continue;
      if ((wl === 'نص' || wl === 'نصف' || wl === 'ربع') && !any && (tk[j + 1] === 'الف' || tk[j + 1] === 'ألف')) { cur += wl === 'ربع' ? 250 : 500; any = true; lastScale = 1000; j++; used = j; continue; }
      if (wl === 'نص' || wl === 'نصف' || wl === 'half') { if (any) { var half = lastScale >= 100 ? lastScale / 2 : 0.5; grp += half; used = j; lastScale = 0; continue; } break; }
      if (wl === 'ربع' || wl === 'quarter') { if (any) { var q = lastScale >= 100 ? lastScale / 4 : 0.25; grp += q; used = j; lastScale = 0; continue; } break; }
      break;
    }
    if (!any) return null;
    return { v: cur + grp, from: i, to: used + 1 };
  }
  function findAmount(n) {
    var tk = n.replace(/(\d),(\d{3})(?!\d)/g, '$1$2').replace(/(\d),(\d{3})(?!\d)/g, '$1$2').split(' ');
    var cands = [];
    for (var i = 0; i < tk.length; i++) {
      var r = numberAt(tk, i);
      if (r && r.v > 0) { cands.push(r); i = r.to - 1; }
    }
    if (!cands.length) return null;
    var cur = /^(جنيه|جنيها|جنية|ج|جم|egp|le|l\.e|pound|pounds|بوند)$/;
    var marked = [];
    for (var k = 0; k < cands.length; k++) {
      var nx = tk[cands[k].to], pv = tk[cands[k].from - 1];
      if ((nx && cur.test(nx)) || (pv && /^(egp|le|جنيه)$/.test(pv))) marked.push(cands[k]);
    }
    if (marked.length === 1) return marked[0];
    if (marked.length > 1) { var m0 = marked[0]; m0.ambiguous = true; m0.all = marked.map(function (x) { return x.v; }); return m0; }
    /* no currency word: a number followed by a counting word is a count, not money */
    var CNT = /^(اشخاص|شخص|حاجات|حاجه|مرات|مره|قطع|قطعه|كيلو|لتر|ساعات|ساعه|ايام|يوم|اسبوع|اشهر|شهور|persons|people|items|times|kg|liters|hours|days)$/;
    if (cands.length === 1 && CNT.test(tk[cands[0].to] || '')) { var z = cands[0]; z.ambiguous = true; z.all = [z.v]; return z; }
    /* a sentence with several numbers and no currency word: refuse unless one is clearly larger context-free? take the first, but flag */
    var c0 = cands[0]; c0.ambiguous = cands.length > 1; c0.all = cands.map(function (x) { return x.v; }); return c0;
  }
  var INC = /(قبضت|قبض|استلمت|استلم|جالي|جاني|جاتلي|اتحول لي|اتحوّل|دخل لي|دخلي|مرتب|راتب|مكافا|بونص|رجع لي|رجعولي|ريفند|اتسلمت|received|salary|paid me|got paid|income|earned|refund|bonus|deposit)/;
  var XFER = /(حولت|تحويل|حول |transfer|moved to)/;
  var CATS = [
    ['groceries', /(بقاله|سوبر ماركت|سوبرماركت|هايبر|كارفور|خضار|فاكهه|فاكهة|اسبينيس|مترو ماركت|عطار|groceries|grocery|supermarket|carrefour|spinneys)/],
    ['restaurants', /(مطعم|عشاء|غدا|غداء|فطار|فطور|اكل بره|كشري|بيتزا|برجر|restaurant|lunch|dinner|breakfast|pizza|burger|kfc|mcdonald)/],
    ['coffee', /(قهوه|كافيه|ستاربكس|كوفي|نسكافيه|coffee|cafe|starbucks)/],
    ['delivery', /(طلبات|دليفري|ديليفري|توصيل اكل|delivery|talabat|elmenus|المنيوز)/],
    ['fuel', /(بنزين|سولار|وقود|fuel|petrol|gasoline)/],
    ['taxi', /(اوبر|تاكسي|كريم|انديرايف|اندرايف|مشوار|uber|taxi|careem|indrive)/],
    ['pharmacy', /(صيدليه|دوا|ادويه|pharmacy|medicine)/],
    ['doctor', /(دكتور|طبيب|كشف|عياده|doctor|clinic)/],
    ['electricity', /(كهربا|كهرباء|electric)/],
    ['water', /(مياه|ميه الشرب|water bill)/],
    ['internet', /(انترنت|النت|(^| )نت( |$)|راوتر|internet|wifi)/],
    ['mobile', /(رصيد|فودافون|اورنج|اتصالات|وي |موبايل|mobile|vodafone|orange|etisalat)/],
    ['rent', /(ايجار|rent)/],
    ['gym', /(جيم|نادي|gym)/]
  ];
  var DAYS = [[/(اول امبارح|اول امس|يومين فاتوا|day before yesterday)/, 2], [/(امبارح|امس|yesterday)/, 1]];
  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function iso(d) { return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()); }
  /* opts: {accounts:[{id,name}], customCats:[{id,en,ar}], today:Date} */
  /* ---------- bank alerts: amount, date, ATM ---------- */
  var MON = { jan: 1, feb: 2, mar: 3, apr: 4, may: 5, jun: 6, jul: 7, aug: 8, sep: 9, oct: 10, nov: 11, dec: 12 };
  function bankSms(n, res) {
    var t = n.replace(/(\d),(?=\d)/g, '$1').replace(/(\d),(?=\d)/g, '$1').replace(/(\d),(?=\d)/g, '$1');
    var looksBank = /(balance|رصيد|avail|atm|withdrawal|سحب|from \d{3}-\d{3}|account)/.test(t) && /egp|le|ج\.م|جنيه/.test(t);
    if (!looksBank) return false;
    /* the balance figure is never the amount: cut the text at the balance word */
    var cut = t.length, bi = t.search(/(available balance|balance is|balance:|رصيد)/);
    if (bi > 0) cut = bi;
    var head = t.slice(0, cut);
    var best = null, m;
    /* currency before the figure first: EGP 2,000.00- */
    var reA = /(?:egp|le|ج\.م|جنيه)\s*(\d+(?:\.\d{1,2})?)\s*(-)?/g;
    while ((m = reA.exec(head))) { var vA = parseFloat(m[1]); if (vA > 0) { best = { v: vA, debit: !!m[2] || /^\s*-/.test(head.slice(m.index + m[0].length, m.index + m[0].length + 2)) }; break; } }
    if (!best) {
      var reB = /(\d+(?:\.\d{1,2})?)\s*(-)?\s*(?:egp|le|ج\.م|جنيه)/g;
      while ((m = reB.exec(head))) { var vB = parseFloat(m[1]); if (vB > 0) { best = { v: vB, debit: !!m[2] }; break; } }
    }
    if (!best) return false;
    res.amount = Math.round(best.v * 100) / 100;
    res.ambiguous = false;
    res.type = best.debit ? 'out' : 'out';
    res.amountOut = best.debit;
    /* DDMMMYY */
    var dm = t.match(/(\d{2})([a-z]{3})(\d{2})/);
    if (dm && MON[dm[2]]) {
      var dd = +dm[1], mm = MON[dm[2]], yy = 2000 + (+dm[3]);
      res.date = yy + '-' + pad(mm) + '-' + pad(dd);
    }
    /* ATM cash withdrawal: money out of the bank, into cash */
    if (/atm|cash withdrawal|سحب/.test(t)) { res.cat = 'cashwd'; res.xfer = true; res.atm = true; }
    /* the balance line is kept as a note, never as the account balance */
    var bm = t.match(/(?:available balance|balance)[^\d]*(\d+(?:\.\d{1,2})?)/);
    if (bm) res.bankBalance = parseFloat(bm[1]);
    /* masked account: keep the stable head and tail digits */
    var am = t.match(/(\d{3})-(\d{3})\*{2,}-(\d{3})/);
    if (am) res.acctMask = { head: am[1], tail: am[3] };
    return true;
  }
  function parse(text, opts) {
    opts = opts || {};
    var n = norm(text), res = { text: String(text || ''), amount: null, type: 'out', cat: '', acct: '', date: '', note: '', xfer: false, ambiguous: false };
    if (!n) return res;
    var isBank = bankSms(n, res);
    var a = isBank ? null : findAmount(n);
    if (a) { res.ambiguous = !!a.ambiguous; if (a.ambiguous) res.candidates = a.all; else res.amount = Math.round(a.v * 100) / 100; }
    if (XFER.test(n)) res.xfer = true;
    var nn = n; (opts.accounts || []).forEach(function (ac) { var x = norm(ac.name); if (x) nn = nn.split(x).join(' '); });
    if (INC.test(nn)) res.type = 'in';
    var i;
    for (i = 0; i < CATS.length; i++) if (CATS[i][1].test(n)) { res.cat = CATS[i][0]; break; }
    var ccIn = opts.customCats, cc = [];
    if (Array.isArray(ccIn)) cc = ccIn;
    else if (ccIn && typeof ccIn === 'object') { for (var kk in ccIn) { var oo = ccIn[kk]; if (oo && typeof oo === 'object') { if (oo.id == null) oo.id = kk; cc.push(oo); } } }
    cc.forEach(function (c) { [c.en, c.ar].forEach(function (nm) { var x = norm(nm); if (x && x.length > 2 && n.indexOf(x) >= 0) res.cat = c.id; }); });
    (opts.accounts || []).forEach(function (ac) { var x = norm(ac.name); if (x && n.indexOf(x) >= 0 && (!res.acct || x.length > norm(res.acct).length)) res.acct = ac.name; });
    var t = opts.today || new Date(), off = 0;
    for (i = 0; i < DAYS.length; i++) if (DAYS[i][0].test(n)) { off = DAYS[i][1]; break; }
    if (!res.date) { var d = new Date(t.getFullYear(), t.getMonth(), t.getDate() - off); res.date = iso(d); }
    res.note = String(text || '').replace(/\s+/g, ' ').trim().slice(0, 100);
    return res;
  }
  root.mlParse = { parse: parse, norm: norm, findAmount: function (s) { var r = findAmount(norm(s)); return r ? r.v : null; } };
  if (typeof module !== 'undefined') module.exports = root.mlParse;
})(typeof window !== 'undefined' ? window : globalThis);
