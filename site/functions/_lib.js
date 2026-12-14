const enc=new TextEncoder();
export const KEYS=["accounts","bills","budgets","categories","entries","goals","settings"].map(k=>"money-tracker."+k+".v1");
export const json=(o,s=200)=>new Response(JSON.stringify(o),{status:s,headers:{"content-type":"application/json","cache-control":"no-store"}});
const hex=b=>[...new Uint8Array(b)].map(x=>x.toString(16).padStart(2,"0")).join("");
const unhex=h=>new Uint8Array((h.match(/../g)||[]).map(x=>parseInt(x,16)));
export const sha=async s=>hex(await crypto.subtle.digest("SHA-256",enc.encode(s)));
export async function pbkdf2(pw,saltHex){
  const k=await crypto.subtle.importKey("raw",enc.encode(pw),"PBKDF2",false,["deriveBits"]);
  return hex(await crypto.subtle.deriveBits({name:"PBKDF2",hash:"SHA-256",salt:unhex(saltHex),iterations:100000},k,256));
}
export const teq=(a,b)=>{if(a.length!==b.length)return false;let d=0;for(let i=0;i<a.length;i++)d|=a.charCodeAt(i)^b.charCodeAt(i);return d===0;};
export async function authed(request,env){
  const m=(request.headers.get("Authorization")||"").match(/^Bearer ([A-Za-z0-9_-]{20,80})$/);
  if(!m)return null;
  const s=await env.ACC.get("s:"+await sha(m[1]),"json");
  if(!s||!s.email)return null;
  const u=await env.ACC.get("u:"+s.email,"json");
  if(!u||u.disabled)return null;
  return s;
}
export function canonEmail(e){
  e=String(e||"").trim().toLowerCase();
  const i=e.lastIndexOf("@");if(i<1)return e;
  let l=e.slice(0,i),d=e.slice(i+1);
  l=l.split("+")[0];
  if(d==="googlemail.com")d="gmail.com";
  if(d==="gmail.com")l=l.replace(/\./g,"");
  return l+"@"+d;
}
const regStub=env=>env.STORE.get(env.STORE.idFromName("reg:v2"));
async function regLoad(env){
  const r=await regStub(env).fetch("https://store/",{method:"GET"});
  const j=await r.json();
  let map={};try{map=JSON.parse((j.data&&j.data.reg)||"{}")||{};}catch(e){}
  return {rev:j.rev||0,map};
}
export async function regLookup(env,key){return (await regLoad(env)).map[key]||null;}
/* atomic claim: all keys must be free or already owned by owner. Uses the store's compare-and-swap revision. */
export async function regClaim(env,keys,owner,release){
  for(let a=0;a<8;a++){
    const {rev,map}=await regLoad(env);
    const ent=keys.map(k=>Array.isArray(k)?k:[k,owner]);
    for(const [k,o] of ent){if(map[k]&&map[k]!==o)return {conflict:k};}
    for(const [k,o] of ent)map[k]=o;
    for(const k of (release||[]))if(map[k]===owner&&!ent.some(e=>e[0]===k))delete map[k];
    const r=await regStub(env).fetch("https://store/",{method:"PUT",body:JSON.stringify({base:rev,data:{reg:JSON.stringify(map)}})});
    if(r.status===200)return {ok:true};
    if(r.status!==409)return {error:true};
    await new Promise(z=>setTimeout(z,15+Math.random()*40));
  }
  return {error:true};
}
export async function regFree(env,keys,owner){
  for(let a=0;a<8;a++){
    const {rev,map}=await regLoad(env);
    let ch=false;for(const k of keys)if(map[k]===owner){delete map[k];ch=true;}
    if(!ch)return true;
    const r=await regStub(env).fetch("https://store/",{method:"PUT",body:JSON.stringify({base:rev,data:{reg:JSON.stringify(map)}})});
    if(r.status===200)return true;
    await new Promise(z=>setTimeout(z,15+Math.random()*40));
  }
  return false;
}
export async function regDrop(env,keys){
  for(let a=0;a<8;a++){
    const {rev,map}=await regLoad(env);
    let ch=false;for(const k of keys)if(k in map){delete map[k];ch=true;}
    if(!ch)return true;
    const r=await regStub(env).fetch("https://store/",{method:"PUT",body:JSON.stringify({base:rev,data:{reg:JSON.stringify(map)}})});
    if(r.status===200)return true;
    await new Promise(z=>setTimeout(z,15+Math.random()*40));
  }
  return false;
}
