import {json,authed} from "../_lib.js";
/* Read a receipt photo. The image is sent to the model once and is not stored here. Nothing is written to his ledger.

   Two doors, one cap. The web app still signs in to this server and sends its own
   session token; the phone app signs in to Supabase and sends that access token
   instead. The Supabase token is checked locally against the project's published
   ES256 keys, with Supabase's own /auth/v1/user as the fallback. The 40-a-day cap
   is server-side in the same KV namespace, keyed to whoever the token proves. */
const MODEL="@cf/qwen/qwen3.8-27b";
const DAILY=40;
const SUPA="https://kgzwyfjllqduttngwheh.supabase.co";
const SUPA_KEY="sb_publishable_CNYNgvKBWVD7KD1OBhY4Ug_f56l9tdm";
const ISSUER=SUPA+"/auth/v1";
const PROMPT="This is a photo of a store or restaurant receipt, in Arabic or English. Arabic receipts may use Arabic-Indic digits (٠١٢٣٤٥٦٧٨٩); convert every number to Western digits. Read it and answer with one JSON object only, no other text: {\"merchant\":string or null,\"date\":\"YYYY-MM-DD\" or null,\"total\":number or null,\"confidence\":\"high\"|\"medium\"|\"low\"}. total is the final amount actually paid, including tax and service charge, as a plain number with a dot as the decimal point. If you cannot read the total with certainty, set total to null and confidence to low. Never guess. Answer now, without long deliberation.";
function pick(out){
  const c=out&&out.choices&&out.choices[0]&&out.choices[0].message;
  let t=(c&&c.content)||(out&&out.response)||"";
  if(typeof t!=="string")t="";
  const m=t.match(/\{[\s\S]*\}/);if(!m)return null;
  try{return JSON.parse(m[0]);}catch{return null;}
}
/* --- Supabase access token --- */
const td=new TextDecoder();
function b64u(s){
  s=String(s).replace(/-/g,"+").replace(/_/g,"/");
  const p=s.length%4; if(p)s+="=".repeat(4-p);
  const b=atob(s); const o=new Uint8Array(b.length);
  for(let i=0;i<b.length;i++)o[i]=b.charCodeAt(i);
  return o;
}
let jwks={at:0,keys:null};
async function keys(fresh){
  const now=Date.now();
  if(!fresh&&jwks.keys&&now-jwks.at<3600000)return jwks.keys;
  try{
    const r=await fetch(SUPA+"/auth/v1/.well-known/jwks.json",{cf:{cacheTtl:3600}});
    if(!r.ok)return jwks.keys||null;
    const j=await r.json();
    if(j&&Array.isArray(j.keys))jwks={at:now,keys:j.keys};
  }catch(e){}
  return jwks.keys||null;
}
async function verifyJwt(t){
  const p=t.split(".");
  if(p.length!==3)return null;
  let h,c;try{h=JSON.parse(td.decode(b64u(p[0])));c=JSON.parse(td.decode(b64u(p[1])));}catch(e){return null;}
  if(!h||h.alg!=="ES256"||!h.kid)return null;
  if(!c||!c.sub)return null;
  const now=Math.floor(Date.now()/1000);
  if(typeof c.exp!=="number"||c.exp<=now)return null;
  if(c.iss!==ISSUER&&c.iss!==SUPA)return null;
  if(c.aud!=="authenticated")return null;
  for(const fresh of [false,true]){
    const ks=await keys(fresh);
    const k=(ks||[]).find(x=>x&&x.kid===h.kid&&x.kty==="EC"&&x.crv==="P-256");
    if(!k)continue;
    let key;
    try{key=await crypto.subtle.importKey("jwk",{kty:k.kty,crv:k.crv,x:k.x,y:k.y,ext:true},{name:"ECDSA",namedCurve:"P-256"},false,["verify"]);}catch(e){continue;}
    let ok=false;
    try{ok=await crypto.subtle.verify({name:"ECDSA",hash:"SHA-256"},key,b64u(p[2]),new TextEncoder().encode(p[0]+"."+p[1]));}catch(e){ok=false;}
    if(ok)return {id:c.sub,email:typeof c.email==="string"?c.email:""};
  }
  return null;
}
async function askSupabase(t){
  try{
    const r=await fetch(SUPA+"/auth/v1/user",{headers:{apikey:SUPA_KEY,Authorization:"Bearer "+t}});
    if(r.status!==200)return null;
    const u=await r.json();
    if(u&&typeof u.id==="string"&&u.id)return {id:u.id,email:typeof u.email==="string"?u.email:""};
  }catch(e){}
  return null;
}
async function identify(request,env){
  const s=await authed(request,env);
  if(s&&s.email)return {id:s.email,email:s.email};
  const m=(request.headers.get("Authorization")||"").match(/^Bearer ([A-Za-z0-9_.\-]{20,4000})$/);
  if(!m)return null;
  const t=m[1];
  if(t.split(".").length!==3)return null;
  const v=await verifyJwt(t);
  if(v)return v;
  return await askSupabase(t);
}
export async function onRequest({request,env}){
  if(!env.ACC)return json({error:"not configured"},500);
  if(request.method!=="POST")return json({error:"method"},405);
  const s=await identify(request,env);
  if(!s)return json({error:"unauthorized"},401);
  if(!env.AI)return json({error:"ai_unavailable"},503);
  let b;try{b=await request.json();}catch(e){return json({error:"bad request"},400);}
  const img=String(b&&b.image||"");
  if(!/^data:image\/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$/.test(img)||img.length>2200000)return json({error:"bad image"},400);
  const key="rcpt:"+s.id+":"+new Date().toISOString().slice(0,10);
  const used=Number(await env.ACC.get(key))||0;
  if(used>=DAILY)return json({error:"limit",limit:DAILY},429);
  let out;
  try{
    out=await env.AI.run(MODEL,{messages:[{role:"user",content:[{type:"text",text:PROMPT},{type:"image_url",image_url:{url:img}}]}],max_tokens:2500,temperature:0});
  }catch(e){
    const m=String(e&&e.message||e);
    if(/neuron|quota|limit|10000|4006|daily/i.test(m))return json({error:"ai_quota"},429);
    return json({error:"ai_failed"},502);
  }
  await env.ACC.put(key,String(used+1),{expirationTtl:172800});
  const r=pick(out);
  if(!r)return json({ok:false,reason:"unreadable"});
  let total=typeof r.total==="number"?r.total:(typeof r.total==="string"?parseFloat(r.total.replace(/,/g,"")):null);
  if(!(total>0)||!isFinite(total)||total>10000000)return json({ok:false,reason:"no_total"});
  let date=typeof r.date==="string"&&/^\d{4}-\d{2}-\d{2}$/.test(r.date)?r.date:null;
  return json({ok:true,total:Math.round(total*100)/100,date,merchant:r.merchant?String(r.merchant).replace(/\s+/g," ").trim().slice(0,60):"",confidence:["high","medium","low"].indexOf(r.confidence)>=0?r.confidence:"low",left:DAILY-used-1});
}
