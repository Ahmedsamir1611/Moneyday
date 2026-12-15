/* Email verification by 6 digit code.
   POST /api/verify/start  { email? }      -> sends a code to the account's own address
   POST /api/verify/check  { email?, code } -> confirms it, sets u.ev=1 (the Verified badge)

   The destination is never taken from the request. It is read from the account record that
   owns the session, so this endpoint cannot be used to send mail to an arbitrary address.
   The code is never returned and never logged. */
import {json,sha,teq,authed,canonEmail} from "../../_lib.js";

const CODE_TTL=600;      // seconds a code stays valid
const RESEND_SEC=60;     // one send per address per minute
const MAX_TRIES=5;       // wrong codes before the address locks
const LOCK_SEC=900;      // how long a locked address stays locked
const ADDR_HOUR_MAX=5;   // sends per address per hour
const IP_MIN_MAX=3;      // sends per IP per minute
const IP_HOUR_MAX=15;    // sends per IP per hour
const EMAIL_RE=/^[a-z0-9][a-z0-9._+-]{0,58}@[a-z0-9-]{1,40}(\.[a-z0-9-]{2,20})+$/;

/* six digits, no modulo bias */
function sixDigits(){
  const a=new Uint32Array(1);
  let n;
  do{crypto.getRandomValues(a);n=a[0];}while(n>=4294000000);
  return String(n%1000000).padStart(6,"0");
}
const randHex=n=>[...crypto.getRandomValues(new Uint8Array(n))].map(x=>x.toString(16).padStart(2,"0")).join("");

function codeMail(code){
  const html=`<!doctype html><html><body style="margin:0;padding:24px;background:#eef2ff;font-family:-apple-system,Segoe UI,Roboto,Arial,sans-serif;color:#191417">
<div style="max-width:480px;margin:0 auto;background:#fff;border-radius:20px;padding:28px">
<h1 style="font-size:20px;margin:0 0 10px">Your verification code</h1>
<p style="font-size:15px;line-height:1.5;color:#3c3640;margin:0 0 18px">Enter this code in Moneyday to confirm your email address.</p>
<p style="font-size:34px;letter-spacing:10px;font-weight:700;margin:0 0 18px;color:#191417">${code}</p>
<p style="font-size:14px;line-height:1.5;color:#3c3640;margin:0 0 6px">The code works once and expires in 10 minutes.</p>
<p style="font-size:13px;line-height:1.5;color:#7a7280;margin:0">If you did not ask for it, ignore this email. Nobody can use the code without it.</p>
</div>
<p style="max-width:480px;margin:16px auto 0;font-size:12px;color:#8b8492;text-align:center">Moneyday</p>
</body></html>`;
  const text=`Your Moneyday verification code is ${code}\n\nEnter it in Moneyday to confirm your email address. The code works once and expires in 10 minutes.\n\nIf you did not ask for it, ignore this email.\n`;
  return {html,text};
}

/* returns {ok, status, id} ; never throws */
async function sendCode(env,to,code){
  const from=env.MAIL_FROM, key=env.BREVO_KEY;
  if(!from||!key)return {ok:false,status:0};
  const {html,text}=codeMail(code);
  try{
    const r=await fetch("https://api.brevo.com/v3/smtp/email",{
      method:"POST",
      headers:{"api-key":key,"content-type":"application/json","accept":"application/json"},
      body:JSON.stringify({
        sender:{name:env.MAIL_NAME||"Moneyday",email:from},
        to:[{email:to}],
        subject:"Your Moneyday verification code",
        htmlContent:html,
        textContent:text,
        tags:["verify-code"]
      })
    });
    let j=null;try{j=await r.json();}catch(e){}
    return {ok:r.ok,status:r.status,id:(j&&(j.messageId||j.messageIds&&j.messageIds[0]))||null};
  }catch(e){return {ok:false,status:0};}
}

const locked=(retryAfter)=>json({ok:false,verified:false,error:"too many wrong codes, try again later",code:"locked",retryAfter},429);

export async function onRequest({request,env,params}){
  if(!env.ACC)return json({error:"not configured"},500);
  if(request.method!=="POST")return json({error:"method"},405);
  const s=await authed(request,env);
  if(!s)return json({error:"unauthorized"},401);
  const u=await env.ACC.get("u:"+s.email,"json");
  if(!u)return json({error:"unauthorized"},401);

  /* the only address this endpoint can ever mail: the one already on the signed-in account */
  const target=String(u.em||"").trim().toLowerCase();
  const acct=s.email;
  const ip=request.headers.get("CF-Connecting-IP")||"x";
  let b;try{b=await request.json();}catch{b={};}
  if(b===null||typeof b!=="object")b={};

  if(!target||!EMAIL_RE.test(target)){
    return json({ok:false,verified:false,error:"this account has no email address to verify yet",code:"no_email"},409);
  }
  /* if the client sends the address it is showing, it must be this account's own address */
  if(b.email&&canonEmail(String(b.email))!==canonEmail(target)){
    return json({ok:false,verified:false,error:"that address is not on this account",code:"address_mismatch"},403);
  }

  const a=params.action;
  const k="vc:"+await sha(acct);
  const lockKey="vl:"+await sha(target);

  if(a==="start"){
    const lockUntil=+(await env.ACC.get(lockKey))||0;
    if(lockUntil>Date.now())return locked(Math.ceil((lockUntil-Date.now())/1000));

    const aMin="rl:vs:a:"+await sha(target);
    const aHour="rl:vs:ah:"+await sha(target);
    const iMin="rl:vs:im:"+await sha(ip);
    const iHour="rl:vs:ih:"+await sha(ip);
    const [last,ah,im,ih]=await Promise.all([env.ACC.get(aMin),env.ACC.get(aHour),env.ACC.get(iMin),env.ACC.get(iHour)]);
    const t=Date.now();
    if(last&&t-(+last)<RESEND_SEC*1000){
      return json({ok:false,error:"a code was just sent, wait before asking for another",code:"throttled",retryAfter:Math.ceil((RESEND_SEC*1000-(t-(+last)))/1000)},429);
    }
    if((+ah||0)>=ADDR_HOUR_MAX)return json({ok:false,error:"too many codes requested for this address, try again later",code:"throttled",retryAfter:3600},429);
    if((+im||0)>=IP_MIN_MAX)return json({ok:false,error:"too many codes requested, try again in a minute",code:"throttled",retryAfter:60},429);
    if((+ih||0)>=IP_HOUR_MAX)return json({ok:false,error:"too many codes requested, try again later",code:"throttled",retryAfter:3600},429);

    const code=sixDigits(), salt=randHex(16);
    const rec={h:await sha(code+"|"+salt),salt,em:target,exp:t+CODE_TTL*1000,at:t,tries:0};
    /* claim the minute slot before sending so two taps cannot both send */
    await env.ACC.put(aMin,String(t),{expirationTtl:RESEND_SEC*2});
    const r=await sendCode(env,target,code);
    if(!r.ok){
      await env.ACC.delete(aMin);
      return json({ok:false,error:"the code could not be sent right now, try again",code:"send_failed"},502);
    }
    if(r.id)rec.mid=r.id;
    await env.ACC.put(k,JSON.stringify(rec),{expirationTtl:CODE_TTL+120});
    await Promise.all([
      env.ACC.put(aHour,String((+ah||0)+1),{expirationTtl:3600}),
      env.ACC.put(iMin,String((+im||0)+1),{expirationTtl:120}),
      env.ACC.put(iHour,String((+ih||0)+1),{expirationTtl:3600})
    ]);
    return json({ok:true,sent:true,verified:!!u.ev,email:target,expiresIn:CODE_TTL,retryAfter:RESEND_SEC});
  }

  if(a!=="check")return json({error:"not found"},404);

  const lockUntil=+(await env.ACC.get(lockKey))||0;
  if(lockUntil>Date.now())return locked(Math.ceil((lockUntil-Date.now())/1000));

  const code=String(b.code==null?"":b.code).replace(/[\s-]/g,"").slice(0,10);
  if(!/^\d{6}$/.test(code))return json({ok:false,verified:false,error:"enter the 6 digit code",code:"bad_format"},400);

  const rec=await env.ACC.get(k,"json");
  if(!rec||!rec.h||rec.em!==target){
    return json({ok:false,verified:false,error:"no code is waiting for this address, ask for a new one",code:"expired"},410);
  }
  if(rec.exp<Date.now()){
    await env.ACC.delete(k);
    return json({ok:false,verified:false,error:"that code has expired, ask for a new one",code:"expired"},410);
  }
  const ok=teq(await sha(code+"|"+rec.salt),rec.h);
  if(!ok){
    const tries=(+rec.tries||0)+1;
    if(tries>=MAX_TRIES){
      /* lock the address, drop the code: the right code cannot be used while locked */
      await Promise.all([
        env.ACC.delete(k),
        env.ACC.put(lockKey,String(Date.now()+LOCK_SEC*1000),{expirationTtl:LOCK_SEC+60})
      ]);
      return locked(LOCK_SEC);
    }
    /* wrong attempts never move exp or h, so they cannot extend the life of a code */
    rec.tries=tries;
    await env.ACC.put(k,JSON.stringify(rec),{expirationTtl:Math.max(60,Math.ceil((rec.exp-Date.now())/1000))});
    return json({ok:false,verified:false,error:"wrong code",code:"wrong_code",attemptsLeft:MAX_TRIES-tries},400);
  }

  await env.ACC.delete(k);
  u.ev=1;
  u.evat=Date.now();
  await env.ACC.put("u:"+acct,JSON.stringify(u));
  return json({ok:true,verified:true,email:target,at:u.evat});
}
