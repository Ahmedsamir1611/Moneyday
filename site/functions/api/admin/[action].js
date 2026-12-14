import {json,authed,sha,canonEmail,regDrop} from "../../_lib.js";
import {sendPush,testMessage,accountName,firstName} from "../../_push.js";
const DAY=86400000;
async function listAll(env,prefix){
  const out=[];let cursor;
  for(let i=0;i<60;i++){const r=await env.ACC.list({prefix,limit:1000,cursor});out.push(...r.keys);if(r.list_complete)break;cursor=r.cursor;}
  return out;
}
async function killSessions(env,id){
  for(const k of await listAll(env,"s:")){const v=await env.ACC.get(k.name,"json");if(v&&v.email===id)await env.ACC.delete(k.name);}
}
const pubMail=(id,u)=>(u&&u.em)||(id.includes("@")?id:"");
const unameOf=(id,u)=>(u&&u.un)||id.split("@")[0];
async function summary(env,id){
  let r;try{r=await env.STORE.get(env.STORE.idFromName(id)).fetch("https://store/",{method:"GET"});}catch(e){return null;}
  const j=await r.json(),d=j.data||{},o={rev:j.rev||0,ts:j.ts||0,bytes:0,counts:{}};
  for(const [k,v] of Object.entries(d)){o.bytes+=String(v).length;try{const a=JSON.parse(v);if(Array.isArray(a))o.counts[k.replace(/^money-tracker\.|\.v1$/g,"")]=a.length;}catch(e){}}
  return o;
}
export async function onRequest({request,env,params}){
  if(!env.ACC||!env.STORE)return json({error:"not configured"},500);
  const s=await authed(request,env);
  if(!s)return json({error:"unauthorized"},401);
  const admins=(await env.ACC.get("cfg:admins","json"))||["ahmedsamir"];
  if(!admins.includes(s.email))return json({error:"forbidden"},403);
  const a=params.action;
  if(a==="overview"){
    const us=await listAll(env,"u:"),ps=await listAll(env,"ps:"),now=Date.now();
    const psSet=new Set(ps.map(k=>k.name.slice(3)));
    const rows=[];let ver=0,dis=0,w7=0,w30=0,act7=0;const perDay={};
    for(const k of us){
      const id=k.name.slice(2),u=await env.ACC.get(k.name,"json");if(!u)continue;
      const row={id,username:unameOf(id,u),email:pubMail(id,u),created:u.created||0,verified:!!u.ev,disabled:!!u.disabled,last:u.last||0,push:psSet.has(id)};
      rows.push(row);
      if(row.verified)ver++;if(row.disabled)dis++;
      if(row.created>now-7*DAY)w7++;if(row.created>now-30*DAY)w30++;
      if(row.last>now-7*DAY)act7++;
      if(row.created>1000){const dk=new Date(row.created).toISOString().slice(0,10);perDay[dk]=(perDay[dk]||0)+1;}
    }
    rows.sort((x,y)=>y.created-x.created);
    const series=[];for(let i=13;i>=0;i--){const dk=new Date(now-i*DAY).toISOString().slice(0,10);series.push([dk,perDay[dk]||0]);}
    const cfg=(await env.ACC.get("cfg:app","json"))||{};
    return json({stats:{accounts:rows.length,verified:ver,disabled:dis,new7:w7,new30:w30,active7:act7,pushAccounts:ps.length,pushDevices:0},series,accounts:rows,cfg:{signupClosed:!!cfg.signupClosed,banner:cfg.banner||{on:false,en:"",ar:""}},admins});
  }
  if(request.method!=="POST")return json({error:"method"},405);
  let b;try{b=await request.json();}catch{return json({error:"bad request"},400);}
  const id=String(b.id||"");
  if(a==="detail"){
    const u=await env.ACC.get("u:"+id,"json");if(!u)return json({error:"not found"},404);
    const pr=(await env.ACC.get("pr:"+id,"json"))||{};
    const ps=(await env.ACC.get("ps:"+id,"json"))||{subs:[]};
    return json({id,username:unameOf(id,u),email:pubMail(id,u),created:u.created||0,last:u.last||0,verified:!!u.ev,disabled:!!u.disabled,name:pr.name||"",hasAvatar:!!pr.avatar,accent:pr.accent||"",devices:ps.subs.map(x=>({lang:x.lang,tz:x.tz,at:x.at})),data:await summary(env,id)});
  }
  if(a==="config"){
    const c=(await env.ACC.get("cfg:app","json"))||{};
    if(typeof b.signupClosed==="boolean")c.signupClosed=b.signupClosed;
    if(b.banner&&typeof b.banner==="object")c.banner={on:!!b.banner.on,en:String(b.banner.en||"").slice(0,300),ar:String(b.banner.ar||"").slice(0,300)};
    await env.ACC.put("cfg:app",JSON.stringify(c));
    return json({ok:true});
  }
  if(a==="broadcast"){
    const vk=await env.ACC.get("cfg:vapid","json");if(!vk)return json({error:"push not configured"},503);
    const title=String(b.title||"").slice(0,80),body=String(b.body||"").slice(0,240);
    if(!title)return json({error:"title required"},400);
    let sent=0,gone=0;
    for(const k of await listAll(env,"ps:")){
      const rec=await env.ACC.get(k.name,"json");if(!rec)continue;let ch=false;
      for(const e of [...rec.subs]){
        const st=await sendPush(vk,e.sub,{title,body,tag:"broadcast",url:"/"}).catch(()=>0);
        if(st>=200&&st<300)sent++;else if(st===404||st===410){gone++;rec.subs=rec.subs.filter(x=>x.h!==e.h);ch=true;}
      }
      if(ch){if(rec.subs.length)await env.ACC.put(k.name,JSON.stringify(rec));else await env.ACC.delete(k.name);}
    }
    return json({ok:true,sent,gone});
  }
  const u=await env.ACC.get("u:"+id,"json");
  if(!u)return json({error:"not found"},404);
  if(a==="signout"){await killSessions(env,id);return json({ok:true});}
  if(a==="pushtest"){
    const vk=await env.ACC.get("cfg:vapid","json");const ps=(await env.ACC.get("ps:"+id,"json"))||{subs:[]};
    const name=await accountName(env,id);const out=[];
    for(const e of ps.subs)out.push(await sendPush(vk,e.sub,testMessage(e.lang,name)).catch(()=>0));
    return json({ok:true,sent:out});
  }
  if(id===s.email||admins.includes(id))return json({error:"you cannot do that to an admin account"},400);
  if(a==="disable"||a==="enable"){
    u.disabled=a==="disable"?1:0;await env.ACC.put("u:"+id,JSON.stringify(u));
    if(a==="disable")await killSessions(env,id);
    return json({ok:true});
  }
  if(a==="delete"){
    if(String(b.confirm||"").toLowerCase()!==unameOf(id,u).toLowerCase())return json({error:"type the username to confirm"},400);
    await killSessions(env,id);
    const keys=["u:"+id,"pr:"+id,"ps:"+id];
    if(u.un)keys.push("n:"+u.un);
    if(u.em)keys.push("e:"+u.em);
    for(const k of keys)await env.ACC.delete(k);
    const claims=["c:"+canonEmail(id)];if(u.em)claims.push("c:"+canonEmail(u.em));if(u.un)claims.push("n:"+u.un);
    await regDrop(env,[...claims,"u:"+id]);
    try{await env.STORE.get(env.STORE.idFromName(id)).fetch("https://store/",{method:"PUT",body:JSON.stringify({base:(await (await env.STORE.get(env.STORE.idFromName(id)).fetch("https://store/",{method:"GET"})).json()).rev,data:Object.fromEntries(["accounts","bills","budgets","categories","entries","goals","settings"].map(k=>["money-tracker."+k+".v1",""]))})});}catch(e){}
    return json({ok:true});
  }
  return json({error:"not found"},404);
}
