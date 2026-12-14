import {json,authed,sha} from "../_lib.js";
import {sendPush,testMessage,accountName,okEndpoint,b64u,unb64u} from "../_push.js";
export async function onRequest({request,env}){
  if(!env.ACC)return json({error:"not configured"},500);
  const s=await authed(request,env);
  if(!s)return json({error:"unauthorized"},401);
  const vk=await env.ACC.get("cfg:vapid","json");
  if(!vk)return json({error:"push not configured"},503);
  const k="ps:"+s.email;
  const rec=(await env.ACC.get(k,"json"))||{subs:[]};
  if(request.method==="GET"){
    const pub=b64u(new Uint8Array([4,...unb64u(vk.x),...unb64u(vk.y)]));
    return json({key:pub,count:rec.subs.length});
  }
  let b;try{b=await request.json();}catch{return json({error:"bad request"},400);}
  const lang=b.lang==="ar"?"ar":"en";
  const tz=typeof b.tz==="string"&&/^[A-Za-z_\/+-]{3,40}$/.test(b.tz)?b.tz:"Africa/Cairo";
  if(request.method==="POST"&&b.test){
    const name=await accountName(env,s.email);
    const out=[];
    for(const e of rec.subs)out.push(await sendPush(vk,e.sub,testMessage(lang,name)).catch(()=>0));
    rec.subs=rec.subs.filter((e,i)=>!(out[i]===404||out[i]===410));
    await env.ACC.put(k,JSON.stringify(rec));
    return json({ok:true,sent:out});
  }
  if(request.method==="POST"){
    const sub=b.sub;
    if(!sub||!okEndpoint(sub.endpoint)||!sub.keys||typeof sub.keys.p256dh!=="string"||typeof sub.keys.auth!=="string"||sub.keys.p256dh.length>120||sub.keys.auth.length>40)return json({error:"bad subscription"},400);
    const h=await sha(sub.endpoint);
    const e={h,sub:{endpoint:sub.endpoint,keys:{p256dh:sub.keys.p256dh,auth:sub.keys.auth}},lang,tz,at:Date.now()};
    const i=rec.subs.findIndex(x=>x.h===h);
    if(i>=0)rec.subs[i]=e;else rec.subs.push(e);
    while(rec.subs.length>5)rec.subs.shift();
    await env.ACC.put(k,JSON.stringify(rec));
    return json({ok:true,count:rec.subs.length});
  }
  if(request.method==="DELETE"){
    const h=await sha(String(b.endpoint||""));
    rec.subs=rec.subs.filter(x=>x.h!==h);
    if(rec.subs.length)await env.ACC.put(k,JSON.stringify(rec));else await env.ACC.delete(k);
    return json({ok:true,count:rec.subs.length});
  }
  return json({error:"method"},405);
}
