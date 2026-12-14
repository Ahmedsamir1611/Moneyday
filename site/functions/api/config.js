import {json} from "../_lib.js";
export async function onRequest({env}){
  const c=(env.ACC&&await env.ACC.get("cfg:app","json"))||{};
  return json({signupClosed:!!c.signupClosed,banner:c.banner&&c.banner.on?{en:String(c.banner.en||"").slice(0,300),ar:String(c.banner.ar||"").slice(0,300)}:null});
}
