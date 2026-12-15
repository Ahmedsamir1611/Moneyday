/* One APK, one unguessable link.

   GET /api/dl/<32 hex>   -> the file, as a download

   The 32 hex characters ARE the storage key, so there is no table to enumerate and nothing
   is compared in a branch that could hint at how much of a wrong token matched: a near miss
   is simply a key that is not there. The object carries its own time to live in KV, so a
   link expires on its own, and deleting the key revokes it (KV caches reads at the edge, so
   allow about a minute for that to reach everyone).

   Store the object with metadata {"name":"moneyday-2026-12-16-arm64-v8a.apk"} to set the
   filename the phone shows in its downloads list. */
import {json} from "../../_lib.js";

const TOKEN=/^[0-9a-f]{32}$/;
const FALLBACK="moneyday.apk";

function notFound(){return json({error:"not found"},404);}

/* the filename comes from metadata this server wrote, but never trust it into a header raw */
function safeName(n){
  const s=String(n||"").trim();
  return /^[A-Za-z0-9._-]{1,80}\.apk$/.test(s)?s:FALLBACK;
}

export async function onRequest({request,env,params}){
  if(!env.ACC)return json({error:"not configured"},500);
  if(request.method!=="GET"&&request.method!=="HEAD")return json({error:"method"},405);
  const token=String(params.token||"").toLowerCase();
  if(!TOKEN.test(token))return notFound();
  const rec=await env.ACC.getWithMetadata("dl:"+token,"arrayBuffer");
  if(!rec||!rec.value)return notFound();
  return new Response(request.method==="HEAD"?null:rec.value,{status:200,headers:{
    "content-type":"application/vnd.android.package-archive",
    "content-disposition":'attachment; filename="'+safeName(rec.metadata&&rec.metadata.name)+'"',
    "cache-control":"no-store",
    "x-content-type-options":"nosniff"
  }});
}
