/* Web Push (RFC 8030 / 8291 aes128gcm / RFC 8292 VAPID) with WebCrypto only. */
const te=new TextEncoder();
export const b64u=a=>{a=a instanceof Uint8Array?a:new Uint8Array(a);let s="";for(const x of a)s+=String.fromCharCode(x);return btoa(s).replace(/\+/g,"-").replace(/\//g,"_").replace(/=+$/,"");};
export const unb64u=s=>{s=s.replace(/-/g,"+").replace(/_/g,"/");while(s.length%4)s+="=";const b=atob(s);return Uint8Array.from(b,c=>c.charCodeAt(0));};
const cat=(...a)=>{const n=a.reduce((x,y)=>x+y.length,0),o=new Uint8Array(n);let i=0;for(const y of a){o.set(y,i);i+=y.length;}return o;};
async function hkdf(salt,ikm,info,len){
  const k=await crypto.subtle.importKey("raw",ikm,"HKDF",false,["deriveBits"]);
  return new Uint8Array(await crypto.subtle.deriveBits({name:"HKDF",hash:"SHA-256",salt,info},k,len*8));
}
export async function encryptPayload(sub,text,fixed){
  const ua=unb64u(sub.keys.p256dh),auth=unb64u(sub.keys.auth);
  const salt=fixed&&fixed.salt||crypto.getRandomValues(new Uint8Array(16));
  const eph=fixed&&fixed.eph||await crypto.subtle.generateKey({name:"ECDH",namedCurve:"P-256"},true,["deriveBits"]);
  const asPub=new Uint8Array(await crypto.subtle.exportKey("raw",eph.publicKey));
  const uaKey=await crypto.subtle.importKey("raw",ua,{name:"ECDH",namedCurve:"P-256"},false,[]);
  const secret=new Uint8Array(await crypto.subtle.deriveBits({name:"ECDH",public:uaKey},eph.privateKey,256));
  const prk=await hkdf(auth,secret,cat(te.encode("WebPush: info\0"),ua,asPub),32);
  const cek=await hkdf(salt,prk,te.encode("Content-Encoding: aes128gcm\0"),16);
  const nonce=await hkdf(salt,prk,te.encode("Content-Encoding: nonce\0"),12);
  const key=await crypto.subtle.importKey("raw",cek,"AES-GCM",false,["encrypt"]);
  const pt=cat(te.encode(text),new Uint8Array([2]));
  const ct=new Uint8Array(await crypto.subtle.encrypt({name:"AES-GCM",iv:nonce},key,pt));
  const rs=new Uint8Array([0,0,16,0]);
  return cat(salt,rs,new Uint8Array([asPub.length]),asPub,ct);
}
export async function vapidAuth(jwk,endpoint,subject){
  const aud=new URL(endpoint).origin;
  const h=b64u(te.encode(JSON.stringify({typ:"JWT",alg:"ES256"})));
  const c=b64u(te.encode(JSON.stringify({aud,exp:Math.floor(Date.now()/1000)+12*3600,sub:subject||"mailto:push@moneyloops.pages.dev"})));
  const key=await crypto.subtle.importKey("jwk",{kty:"EC",crv:"P-256",x:jwk.x,y:jwk.y,d:jwk.d,ext:true},{name:"ECDSA",namedCurve:"P-256"},false,["sign"]);
  const sig=new Uint8Array(await crypto.subtle.sign({name:"ECDSA",hash:"SHA-256"},key,te.encode(h+"."+c)));
  const pub=b64u(cat(new Uint8Array([4]),unb64u(jwk.x),unb64u(jwk.y)));
  return {jwt:h+"."+c+"."+b64u(sig),pub};
}
/* returns status code of the push service (201 ok, 404/410 gone) */
export async function sendPush(jwk,sub,payloadObj,opts){
  const body=await encryptPayload(sub,JSON.stringify(payloadObj));
  const {jwt,pub}=await vapidAuth(jwk,sub.endpoint);
  const r=await fetch(sub.endpoint,{method:"POST",headers:{"content-encoding":"aes128gcm","content-type":"application/octet-stream",ttl:String((opts&&opts.ttl)||43200),urgency:(opts&&opts.urgency)||"normal",authorization:"vapid t="+jwt+", k="+pub},body});
  return r.status;
}

/* ---------- message text ---------- */
const AR_DIG="٠١٢٣٤٥٦٧٨٩";
const fmtAmt=(minor,ar)=>{const v=Math.round((+minor||0))/100;let s=v.toLocaleString("en-US",{minimumFractionDigits:v%1?2:0,maximumFractionDigits:2});if(ar)s=s.replace(/\d/g,d=>AR_DIG[d]).replace(/,/g,"٬").replace(/\./g,"٫");return s;};
export function firstName(n){return String(n||"").trim().split(/\s+/)[0]||"";}
export function dueMessage(lang,name,bills){
  const ar=lang==="ar",n=firstName(name);
  const item=b=>b.name+" ("+fmtAmt(b.amount,ar)+(ar?" جنيه":" EGP")+")";
  let title,body;
  if(ar){
    title=n?n+"، عندك مستحقات النهاردة":"عندك مستحقات النهاردة";
    body=bills.length===1?bills[0].name+" ("+fmtAmt(bills[0].amount,true)+" جنيه) ميعاد سداده النهاردة.":bills.length+" مستحقات ميعادها النهاردة: "+bills.map(item).join("، ");
  }else{
    title=n?n+", you have a payment due today":"You have a payment due today";
    body=bills.length===1?bills[0].name+" ("+fmtAmt(bills[0].amount,false)+" EGP) is due today.":bills.length+" payments are due today: "+bills.map(item).join(", ");
  }
  return {title,body,tag:"due",url:"/#bills"};
}
export function remindMessage(lang,name){
  const ar=lang==="ar",n=firstName(name);
  return ar?{title:n?n+"، سجّل مصروفاتك":"سجّل مصروفاتك",body:"خد ثانية وسجّل اللي صرفته من آخر مرة.",tag:"log",url:"/"}
           :{title:n?n+", log your expenses":"Log your expenses",body:"Take a second to record what you spent since last time.",tag:"log",url:"/"};
}
export function testMessage(lang,name){
  const ar=lang==="ar",n=firstName(name);
  return ar?{title:n?n+"، الإشعارات شغالة":"الإشعارات شغالة",body:"هتوصلك تنبيهات المستحقات وتذكير تسجيل المصروفات.",tag:"test",url:"/"}
           :{title:n?n+", notifications are on":"Notifications are on",body:"You will get due-day alerts and expense reminders.",tag:"test",url:"/"};
}
/* ---------- schedule logic (pure) ---------- */
export const REMIND_HOURS=[9,13,17,21];
export function localParts(ms,tz){
  let p;try{p=new Intl.DateTimeFormat("en-CA",{timeZone:tz||"Africa/Cairo",year:"numeric",month:"2-digit",day:"2-digit",hour:"2-digit",hourCycle:"h23"}).formatToParts(new Date(ms));}
  catch(e){p=new Intl.DateTimeFormat("en-CA",{timeZone:"Africa/Cairo",year:"numeric",month:"2-digit",day:"2-digit",hour:"2-digit",hourCycle:"h23"}).formatToParts(new Date(ms));}
  const g=t=>+p.find(x=>x.type===t).value;
  return {y:g("year"),m:g("month"),d:g("day"),h:g("hour")};
}
export function dueToday(billsJson,lp){
  let arr;try{arr=JSON.parse(billsJson||"[]");}catch(e){return [];}
  if(!Array.isArray(arr))return [];
  const ym=lp.y+"-"+String(lp.m).padStart(2,"0"),dim=new Date(Date.UTC(lp.y,lp.m,0)).getUTCDate();
  const out=[];
  for(const b of arr){
    if(!Array.isArray(b))continue;
    const day=Math.min(Math.max(1,+b[3]||1),dim);
    if(day!==lp.d)continue;
    if(b[6]===ym)continue;
    out.push({name:String(b[1]||""),amount:+b[2]||0});
  }
  return out;
}
export async function accountName(env,id){
  let n="";
  try{const p=await env.ACC.get("pr:"+id,"json");n=firstName(p&&p.name);}catch(e){}
  if(!n){try{const u=await env.ACC.get("u:"+id,"json");n=(u&&u.un)||id.split("@")[0];}catch(e){n=id.split("@")[0];}}
  return n;
}
export const PUSH_HOSTS=[/(^|\.)fcm\.googleapis\.com$/,/(^|\.)push\.services\.mozilla\.com$/,/(^|\.)push\.apple\.com$/,/(^|\.)notify\.windows\.com$/];
export const okEndpoint=e=>{try{const u=new URL(e);return u.protocol==="https:"&&PUSH_HOSTS.some(r=>r.test(u.hostname))&&e.length<700;}catch(x){return false;}};
