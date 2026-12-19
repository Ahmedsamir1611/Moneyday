/* Serve a published build straight from the store, in pieces.
   The app outgrew what one static asset or one KV value can hold (25 MiB each), so a
   build is written as numbered chunks plus a small manifest, and this route stitches
   them back into one download with the right name and type. No manifest for a name
   means the request is an ordinary static file, so every other /download/ path and
   the rest of the site behave exactly as before. */
const TYPES={apk:"application/vnd.android.package-archive"};
const NAME=/^[A-Za-z0-9][A-Za-z0-9._-]{0,119}$/;
export async function onRequest({request,env,params,next}){
  const name=String(params.file||"");
  if(!NAME.test(name))return next();
  let m=null;
  try{m=await env.ACC.get("dl:"+name,"json");}catch(e){m=null;}
  if(!m||!Array.isArray(m.parts)||!m.parts.length)return next();
  const size=Number(m.size)||0;
  const h=new Headers({
    "content-type":TYPES[m.type]||"application/octet-stream",
    "content-length":String(size),
    "content-disposition":'attachment; filename="'+name+'"',
    "cache-control":"public, max-age=600",
    "x-content-type-options":"nosniff"
  });
  if(m.sha256)h.set("x-sha256",String(m.sha256));
  if(request.method==="HEAD")return new Response(null,{status:200,headers:h});
  if(request.method!=="GET")return new Response(JSON.stringify({error:"method"}),{status:405,headers:{"content-type":"application/json","allow":"GET, HEAD"}});
  const parts=m.parts.slice();
  const body=new ReadableStream({
    async pull(c){
      if(!parts.length){c.close();return;}
      const key=parts.shift();
      let v;
      try{v=await env.ACC.get(key,"arrayBuffer");}catch(e){v=null;}
      if(!v){c.error(new Error("missing piece"));return;}
      c.enqueue(new Uint8Array(v));
    }
  });
  return new Response(body,{status:200,headers:h});
}
