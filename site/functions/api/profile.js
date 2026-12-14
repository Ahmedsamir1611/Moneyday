import {json,authed} from "../_lib.js";
export async function onRequest({request,env}){
  if(!env.ACC)return json({error:"not configured"},500);
  const s=await authed(request,env);
  if(!s)return json({error:"unauthorized"},401);
  const k="pr:"+s.email;
  if(request.method==="GET"){
    const p=await env.ACC.get(k,"json");
    return json(p&&typeof p==="object"?p:{name:"",avatar:"",accent:""});
  }
  if(request.method==="PUT"){
    let b;try{b=await request.json();}catch{return json({error:"bad request"},400);}
    const name=String(b.name||"").slice(0,40);
    const avatar=String(b.avatar||"");
    if(avatar.length>220000)return json({error:"image too large"},413);
    if(avatar&&!/^(av:[0-5]|data:image\/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+)$/.test(avatar))return json({error:"bad avatar"},400);
    const accent=["blue","violet","teal","rose","orange","green","black","gray","burgundy","babyblue","mint"].includes(b.accent)?b.accent:"";
    const p={name,avatar,accent,at:Date.now()};
    await env.ACC.put(k,JSON.stringify(p));
    return json(p);
  }
  return json({error:"method"},405);
}
