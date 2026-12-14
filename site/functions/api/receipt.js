import {json,authed} from "../_lib.js";
/* Read a receipt photo. The image is sent to the model once and is not stored here. Nothing is written to his ledger. */
const MODEL="@cf/qwen/qwen3.8-27b";
const DAILY=40;
const PROMPT="This is a photo of a store or restaurant receipt, in Arabic or English. Arabic receipts may use Arabic-Indic digits (٠١٢٣٤٥٦٧٨٩); convert every number to Western digits. Read it and answer with one JSON object only, no other text: {\"merchant\":string or null,\"date\":\"YYYY-MM-DD\" or null,\"total\":number or null,\"confidence\":\"high\"|\"medium\"|\"low\"}. total is the final amount actually paid, including tax and service charge, as a plain number with a dot as the decimal point. If you cannot read the total with certainty, set total to null and confidence to low. Never guess. Answer now, without long deliberation.";
function pick(out){
  const c=out&&out.choices&&out.choices[0]&&out.choices[0].message;
  let t=(c&&c.content)||(out&&out.response)||"";
  if(typeof t!=="string")t="";
  const m=t.match(/\{[\s\S]*\}/);if(!m)return null;
  try{return JSON.parse(m[0]);}catch{return null;}
}
export async function onRequest({request,env}){
  if(!env.ACC)return json({error:"not configured"},500);
  if(request.method!=="POST")return json({error:"method"},405);
  const s=await authed(request,env);
  if(!s)return json({error:"unauthorized"},401);
  if(!env.AI)return json({error:"ai_unavailable"},503);
  let b;try{b=await request.json();}catch{return json({error:"bad request"},400);}
  const img=String(b&&b.image||"");
  if(!/^data:image\/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$/.test(img)||img.length>2200000)return json({error:"bad image"},400);
  const key="rcpt:"+s.email+":"+new Date().toISOString().slice(0,10);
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
