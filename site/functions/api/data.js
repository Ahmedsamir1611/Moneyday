import {json,authed,KEYS} from "../_lib.js";
export async function onRequest({request,env}){
  if(!env.ACC||!env.STORE)return json({error:"not configured"},500);
  const s=await authed(request,env);
  if(!s)return json({error:"unauthorized"},401);
  const stub=env.STORE.get(env.STORE.idFromName(s.email));
  if(request.method==="GET"){
    const r=await stub.fetch("https://store/",{method:"GET"});
    return new Response(await r.text(),{status:r.status,headers:{"content-type":"application/json","cache-control":"no-store"}});
  }
  if(request.method!=="PUT")return json({error:"method"},405);
  let b;try{b=await request.json();}catch{return json({error:"bad request"},400);}
  if(!b||typeof b.data!=="object"||b.data===null||typeof b.base!=="number")return json({error:"bad request"},400);
  const data={};let size=0;
  for(const k of KEYS){const v=b.data[k];if(typeof v==="string"){data[k]=v;size+=v.length;}}
  if(size>4000000)return json({error:"too large"},413);
  const r=await stub.fetch("https://store/",{method:"PUT",body:JSON.stringify({base:b.base,data})});
  return new Response(await r.text(),{status:r.status,headers:{"content-type":"application/json","cache-control":"no-store"}});
}
