import {json,authed} from "../_lib.js";
/* Ask about your money. Read-only: it reads the signed-in account's own ledger, builds a digest with the
   numbers already worked out, and asks the model to explain it. Nothing here writes to the store. */
const MODEL="@cf/meta/llama-3.3-70b-instruct-fp8-fast";
const DAILY=60;
const P=k=>"money-tracker."+k+".v1";
const pj=(s,d)=>{try{const v=JSON.parse(s);return v==null?d:v;}catch{return d;}};
const pad=n=>String(n).padStart(2,"0");
const money=m=>(Math.round(m)/100).toLocaleString("en-US",{minimumFractionDigits:2,maximumFractionDigits:2});
const clip=(s,n)=>String(s||"").replace(/\s+/g," ").trim().slice(0,n);
function cairoNow(){
  const f=new Intl.DateTimeFormat("en-CA",{timeZone:"Africa/Cairo",year:"numeric",month:"2-digit",day:"2-digit"}).format(new Date());
  return f;
}
const ymd=d8=>d8.slice(0,4)+"-"+d8.slice(4,6)+"-"+d8.slice(6,8);
const BUILTIN=[["groceries", "Groceries", "بقالة"], ["restaurants", "Restaurants", "مطاعم"], ["coffee", "Coffee", "قهوة"], ["delivery", "Delivery", "دليفري"], ["rent", "Rent", "إيجار"], ["electricity", "Electricity", "كهربا"], ["water", "Water", "مياه"], ["gas", "Gas", "غاز"], ["internet", "Internet", "إنترنت"], ["mobile", "Mobile", "موبايل"], ["supplies", "Home supplies", "مستلزمات البيت"], ["repairs", "Repairs", "صيانة"], ["furniture", "Furniture", "أثاث"], ["fuel", "Fuel", "بنزين"], ["taxi", "Taxi and ride-hailing", "تاكسي وأوبر"], ["transit", "Metro and bus", "مترو وأتوبيس"], ["car", "Car maintenance", "صيانة العربية"], ["parking", "Parking", "انتظار"], ["flights", "Flights", "طيران"], ["pharmacy", "Pharmacy", "صيدلية"], ["doctor", "Doctor", "دكتور"], ["dentist", "Dentist", "أسنان"], ["gym", "Gym", "جيم"], ["insurance", "Health insurance", "تأمين صحي"], ["clothing", "Clothing", "هدوم"], ["shoes", "Shoes", "جزم"], ["care", "Personal care", "حلاقة وعناية"], ["laundry", "Laundry", "غسيل"], ["family-support", "Family support", "مصاريف العيلة"], ["gifts", "Gifts", "هدايا"], ["weddings", "Weddings", "أفراح"], ["charity", "Charity and zakat", "صدقة وزكاة"], ["kids", "Kids", "العيال"], ["subscriptions", "Subscriptions", "اشتراكات"], ["entertainment", "Entertainment", "ترفيه"], ["travel", "Travel", "سفر"], ["education", "Education", "تعليم"], ["courses", "Courses", "كورسات"], ["books", "Books", "كتب"], ["electronics", "Electronics", "إلكترونيات"], ["savings", "Savings", "توفير"], ["debt", "Debt payment", "سداد دين"], ["fees", "Bank fees", "مصاريف بنك"], ["taxes", "Taxes", "ضرايب"], ["other", "Other", "أخرى"], ["salary", "Salary", "المرتب"], ["freelance", "Freelance", "شغل حر"], ["bonus", "Bonus", "بونص"], ["investment", "Investment", "استثمار"], ["gift-in", "Gift received", "هدية جاتلي"], ["refund", "Refund", "مبلغ رجع"], ["other-income", "Other income", "دخل تاني"]];
const BI={};BUILTIN.forEach((b,i)=>{BI[b[0]]=b;BI[i]=b;});
export function digest(data,today,lang){
  const ar=lang==="ar";
  const E=pj(data[P("entries")],[]),A=pj(data[P("accounts")],[]),B=pj(data[P("bills")],[]),BU=pj(data[P("budgets")],{}),G=pj(data[P("goals")],[]),CT=pj(data[P("categories")],[]);
  const cname={};
  if(Array.isArray(CT))for(const c of CT){if(c&&typeof c==="object"&&!Array.isArray(c)&&c.id){const nm=(ar?(c.ar||c.en):(c.en||c.ar));if(nm)cname[String(c.id)]=String(nm).trim();}}
  const cat=id=>{
    if(id==="other"||id==null||id==="")return ar?"أخرى (من غير فئة محددة)":"Other (no specific category)";
    if(cname[String(id)])return cname[String(id)];
    const b=BI[id];if(b)return ar?b[2]:b[1];
    return ar?"فئة محذوفة":"Deleted category";
  };
  const accs={};
  for(const a of (Array.isArray(A)?A:[])){const o=Array.isArray(a)?{id:a[0],name:a[1],opening:a[3]}:a;if(o&&o.id)accs[o.id]={name:String(o.name||""),bal:Number(o.opening)||0};}
  const rows=[];
  for(const n of (Array.isArray(E)?E:[])){
    if(!Array.isArray(n)||n.length<6)continue;
    const a=Number(n[3]),d=String(n[1]||"");if(!a||d.length!==8)continue;
    rows.push({d:ymd(d),t:n[2]===1?"in":n[2]===2?"xfer":"out",a,c:typeof n[4]==="string"?n[4]:((BI[Number(n[4])]||{})[0]||"other"),ac:Number(n[5])||0,n:typeof n[6]==="string"&&n[6].charCodeAt(0)!==0x2063?n[6]:"",to:Number(n[7])||0,m:typeof n[8]==="string"?n[8]:""});
  }
  for(const r of rows){
    if(r.t==="in"&&accs[r.ac])accs[r.ac].bal+=r.a;
    else if(r.t==="out"&&accs[r.ac])accs[r.ac].bal-=r.a;
    else if(r.t==="xfer"){if(accs[r.ac])accs[r.ac].bal-=r.a;if(accs[r.to])accs[r.to].bal+=r.a;}
  }
  const cm=today.slice(0,7);
  const pm=(()=>{let y=+cm.slice(0,4),m=+cm.slice(5,7)-1;if(m<1){m=12;y--;}return y+"-"+pad(m);})();
  const mon={};
  for(const r of rows){if(r.t==="xfer")continue;const k=r.d.slice(0,7);const o=mon[k]||(mon[k]={out:0,in:0,cats:{}});if(r.t==="out"){o.out+=r.a;o.cats[r.c]=(o.cats[r.c]||0)+r.a;}else o.in+=r.a;}
  const keys=Object.keys(mon).sort().slice(-12);
  const L=[];
  L.push("TODAY: "+today+" (Cairo). Currency: EGP. All money below is in EGP.");
  L.push("ACCOUNTS (balance = opening + income - expenses +/- transfers):");
  for(const id of Object.keys(accs))L.push("- "+accs[id].name+": "+money(accs[id].bal));
  L.push("MONTH TOTALS (expenses / income / net):");
  for(const k of keys)L.push("- "+k+": "+money(mon[k].out)+" / "+money(mon[k].in)+" / "+money(mon[k].in-mon[k].out));
  for(const k of [cm,pm]){
    if(!mon[k])continue;
    L.push("EXPENSES BY CATEGORY "+k+(k===cm?" (month so far)":"")+":");
    for(const [c,v] of Object.entries(mon[k].cats).sort((x,y)=>y[1]-x[1]).slice(0,14))L.push("- "+cat(c)+": "+money(v));
  }
  {
    const D=+today.slice(8,10),dim=new Date(Date.UTC(+cm.slice(0,4),+cm.slice(5,7),0)).getUTCDate();
    let same=0,cntPm=0;for(const r of rows){if(r.d.slice(0,7)===pm){cntPm++;if(r.t==="out"&&+r.d.slice(8,10)<=D)same+=r.a;}}
    const first=rows.reduce((m,r)=>!m||r.d<m?r.d:m,"");
    let line="THIS MONTH IS PARTIAL: today is day "+D+" of "+dim+". ";
    if(!cntPm)line+="There are NO entries at all in "+pm+" in this ledger (the earliest entry is "+(first||"none")+"), so there is nothing to compare with. Say that plainly. Do not write 0.00 for last month.";
    else if(!same)line+="In "+pm+" there are entries, but no expenses in its first "+D+" days. Say that plainly instead of writing 0.00.";
    else line+="Expenses in "+pm+" over the same first "+D+" days: "+money(same)+". Use this number, not the full "+pm+" total, when comparing this month with last month.";
    L.push(line);
    const oth=(mon[cm]&&mon[cm].cats.other)||0,tot=(mon[cm]&&mon[cm].out)||0;
    if(tot>0)L.push("UNCATEGORISED: "+money(oth)+" of "+money(tot)+" expenses this month ("+Math.round(oth*100/tot)+"%) have no specific category (shown as Other). Other is not a real category.");
  }
  const prior=keys.filter(k=>k<pm).slice(-3);
  if(prior.length){L.push("EXPENSES BY CATEGORY, EARLIER MONTHS (top 8 each):");for(const k of prior)L.push("- "+k+": "+Object.entries(mon[k].cats).sort((x,y)=>y[1]-x[1]).slice(0,8).map(([c,v])=>cat(c)+" "+money(v)).join("; "));}
  const bl=(Array.isArray(B)?B:[]).map(t=>Array.isArray(t)?{name:t[1],a:Number(t[2])||0,day:Number(t[3])||1,sub:t[5]===1,paid:String(t[6]||"").split("|").filter(Boolean)}:null).filter(Boolean);
  if(bl.length){L.push("BILLS (name, amount, due day of month, paid this month?):");for(const b of bl)L.push("- "+clip(b.name,40)+": "+money(b.a)+", day "+b.day+(b.sub?", subscription":"")+(b.paid.some(p=>String(p).startsWith(cm))?", paid":", not paid"));}
  const bk=Object.entries(BU&&typeof BU==="object"&&!Array.isArray(BU)?BU:{});
  if(bk.length){L.push("BUDGETS (category: limit, spent this month):");for(const [c,v] of bk){const lim=Number(v)||0;if(lim>0)L.push("- "+cat(c)+": "+money(lim)+", spent "+money(((mon[cm]||{cats:{}}).cats[c])||0));}}
  const gl=(Array.isArray(G)?G:[]).map(t=>Array.isArray(t)?{name:t[1],target:Number(t[2])||0,saved:Number(t[3])||0}:t).filter(t=>t&&t.name);
  if(gl.length){L.push("GOALS (saved / target):");for(const g of gl)L.push("- "+clip(g.name,40)+": "+money(g.saved)+" / "+money(g.target));}
  const cutoff=(()=>{const d=new Date(today+"T00:00:00Z");d.setUTCDate(d.getUTCDate()-60);return d.toISOString().slice(0,10);})();
  const recent=rows.filter(r=>r.d>=cutoff).sort((a,b)=>a.d<b.d?1:a.d>b.d?-1:0).slice(0,220);
  L.push("TOP 8 SINGLE EXPENSES THIS MONTH:");
  for(const r of rows.filter(r=>r.t==="out"&&r.d.slice(0,7)===cm).sort((a,b)=>b.a-a.a).slice(0,8))L.push("- "+r.d+" "+money(r.a)+" "+cat(r.c)+(r.m||r.n?" ("+clip(r.m||r.n,40)+")":""));
  L.push("ENTRIES, LAST 60 DAYS (date, type, amount, category, account, note):");
  for(const r of recent){
    const an=accs[r.ac]?accs[r.ac].name:"";
    L.push(r.d+" "+r.t+" "+money(r.a)+" "+(r.t==="xfer"?"transfer":cat(r.c))+" "+clip(an,20)+(r.t==="xfer"&&accs[r.to]?" -> "+clip(accs[r.to].name,20):"")+(r.m||r.n?" | "+clip(r.m||r.n,40):""));
  }
  L.push("(Entries older than 60 days are only in the monthly totals above. Total entries in the ledger: "+rows.length+".)");
  let s=L.join("\n");
  if(s.length>16000)s=s.slice(0,16000)+"\n(digest cut)";
  return s;
}
function sys(lang,dg){
  const ar=lang==="ar";
  return "You are the assistant inside Moneyday, a personal money tracker. You answer questions about the user's own ledger, given below.\n"+
  "RULES:\n- Use only the DATA below. Never invent a number, a date or an entry. If the data does not hold the answer, say so in one sentence and say what is missing.\n"+
  "- Other (the label) means entries without a specific category. It is not a real spending category: never call it the biggest category as if it were one. Say that many entries are uncategorised instead, and name the biggest real category.\n- Use the names exactly as written in DATA. Never output codes or ids.\n- The current month is not finished. When comparing it with last month, use the same-days figure from DATA and say it is so far.\n- The totals in DATA are already worked out. Quote them. Do your own arithmetic only for simple differences or percentages, and show the two numbers you used.\n"+
  "- You are read-only. You cannot add, change or delete anything. If asked to, say you cannot and say where in the app to do it.\n"+
  "- No financial, tax or investment advice. You can point out patterns and simple facts.\n"+
  "- Amounts are in EGP. Write them like 1,234.50 EGP.\n"+
  "- Be short: usually 2 to 6 lines. Use a short list only when comparing several items. No headings, no bold, no emoji.\n"+
  (ar?"- Reply in Egyptian Arabic, simple and friendly, as a friend would talk. Keep numbers in Western digits (0-9) and the currency as ج.م. Keep category and account names as they appear in DATA.\n":"- Reply in English, plain and friendly.\n")+
  "\nDATA:\n"+dg;
}
export async function onRequest({request,env}){
  if(!env.ACC||!env.STORE)return json({error:"not configured"},500);
  if(request.method!=="POST")return json({error:"method"},405);
  const s=await authed(request,env);
  if(!s)return json({error:"unauthorized"},401);
  if(!env.AI)return json({error:"ai_unavailable"},503);
  let b;try{b=await request.json();}catch{return json({error:"bad request"},400);}
  const q=clip(b&&b.q,600);if(!q)return json({error:"bad request"},400);
  const lang=b.lang==="ar"?"ar":"en";
  const hist=(Array.isArray(b.history)?b.history:[]).slice(-6).map(h=>({role:h&&h.r==="a"?"assistant":"user",content:clip(h&&h.c,800)})).filter(h=>h.content);
  const today=cairoNow();
  const key="chat:"+s.email+":"+new Date().toISOString().slice(0,10);
  const used=Number(await env.ACC.get(key))||0;
  if(used>=DAILY)return json({error:"limit",limit:DAILY,used},429);
  const r=await env.STORE.get(env.STORE.idFromName(s.email)).fetch("https://store/",{method:"GET"});
  if(r.status!==200)return json({error:"store"},502);
  const doc=await r.json();
  const dg=digest(doc.data||{},today,lang);
  let out;
  try{
    out=await env.AI.run(MODEL,{messages:[{role:"system",content:sys(lang,dg)},...hist,{role:"user",content:q}],max_tokens:600,temperature:0.2});
  }catch(e){
    const m=String(e&&e.message||e);
    if(/neuron|quota|limit|10000|4006|daily/i.test(m))return json({error:"ai_quota"},429);
    return json({error:"ai_failed"},502);
  }
  const text=clip0(out&&(out.response||(out.choices&&out.choices[0]&&out.choices[0].message&&out.choices[0].message.content)||""));
  if(!text)return json({error:"ai_failed"},502);
  await env.ACC.put(key,String(used+1),{expirationTtl:172800});
  return json({answer:text,left:DAILY-used-1,limit:DAILY,asof:doc.ts||null,entries:undefined});
}
function clip0(s){return String(s||"").trim().slice(0,3000);}
