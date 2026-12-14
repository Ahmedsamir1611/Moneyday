import {json,authed} from "../_lib.js";
/* Receipt images for entries. One KV record per image, keyed by the signed-in email, so an account can only ever read its own.
   GET ?map=1 -> the entry-to-image map. GET ?k=<key> -> the image. PUT {k,data} stores an image. PUT {map} stores the map. DELETE ?k=<key>. */
const okKey=k=>/^[a-z0-9]{6,24}$/.test(String(k||""));
export async function onRequest({request,env}){
  if(!env.ACC)return json({error:"not configured"},500);
  const s=await authed(request,env);
  if(!s)return json({error:"unauthorized"},401);
  const u=new URL(request.url),pre="rc:"+s.email+":";
  if(request.method==="GET"){
    if(u.searchParams.get("map")){
      const m=await env.ACC.get("rm:"+s.email,"json");
      return json({map:m&&typeof m==="object"?m:{}});
    }
    const k=u.searchParams.get("k");if(!okKey(k))return json({error:"bad request"},400);
    const d=await env.ACC.get(pre+k);
    if(!d)return json({error:"not found"},404);
    return json({data:d});
  }
  if(request.method==="PUT"){
    let b;try{b=await request.json();}catch{return json({error:"bad request"},400);}
    if(b&&b.map&&typeof b.map==="object"){
      const m={};let n=0;
      for(const [id,v] of Object.entries(b.map)){if(++n>2000)break;if(/^\d{1,9}$/.test(id)&&v&&okKey(v.k))m[id]={k:v.k,w:Number(v.w)||0};}
      await env.ACC.put("rm:"+s.email,JSON.stringify(m));
      return json({ok:true});
    }
    if(!b||!okKey(b.k)||typeof b.data!=="string"||!/^data:image\/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$/.test(b.data)||b.data.length>1600000)return json({error:"bad request"},400);
    await env.ACC.put(pre+b.k,b.data);
    return json({ok:true});
  }
  if(request.method==="DELETE"){
    const k=u.searchParams.get("k");if(!okKey(k))return json({error:"bad request"},400);
    await env.ACC.delete(pre+k);
    return json({ok:true});
  }
  return json({error:"method"},405);
}
