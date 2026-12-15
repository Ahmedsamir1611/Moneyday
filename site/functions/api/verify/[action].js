/* Email verification, and account recovery by the same 6 digit code.

   POST /api/verify/start  { email?, purpose? }        -> sends a code
   POST /api/verify/check  { email?, code, purpose? }  -> confirms it

   One capability, three purposes:
     "verify" (default) confirms the address already on the signed-in account and sets the
              Verified badge. Needs a session, exactly as before.
     "reset"  proves control of the account's address for someone who cannot sign in, and on
              success hands back the same one-time token POST /api/auth/reset already accepts.
              It works without a session because a locked-out person has none; the account
              email in the body is an identifier, never a destination.
     "signup" confirms the address an account was created with and marks the account verified.
              Same code, same mail path, same limits; reachable with the session sign-up handed
              back or, if that was not kept, by naming the account.

   The destination never comes from the request. For "reset" the code goes to the address
   stored on the account that the identifier resolves to, and an address with no account gets
   the same answer as one that has, with nothing sent, so this can neither mail an arbitrary
   address nor reveal who is registered.
   The code is never returned and never logged. */
import {json,sha,teq,authed,canonEmail} from "../../_lib.js";

const CODE_TTL=600;      // seconds a code stays valid
const RESEND_SEC=60;     // one send per address per minute
const MAX_TRIES=5;       // wrong codes before the address locks
const LOCK_SEC=900;      // how long a locked address stays locked
const ADDR_HOUR_MAX=5;   // sends per address per hour
const IP_MIN_MAX=3;      // sends per IP per minute
const IP_HOUR_MAX=15;    // sends per IP per hour
const RESET_TTL=60*30;   // life of the reset token, same as TTL_RESET in api/auth/[action].js
const EMAIL_RE=/^[a-z0-9][a-z0-9._+-]{0,58}@[a-z0-9-]{1,40}(\.[a-z0-9-]{2,20})+$/;

function b64u(a){return btoa(String.fromCharCode(...a)).replace(/\+/g,"-").replace(/\//g,"_").replace(/=+$/,"");}

/* six digits, no modulo bias */
function sixDigits(){
  const a=new Uint32Array(1);
  let n;
  do{crypto.getRandomValues(a);n=a[0];}while(n>=4294000000);
  return String(n%1000000).padStart(6,"0");
}
const randHex=n=>[...crypto.getRandomValues(new Uint8Array(n))].map(x=>x.toString(16).padStart(2,"0")).join("");

function codeMail(code,purpose){
  const reset=purpose==="reset";
  const heading=reset?"Your reset code":"Your verification code";
  const lead=reset
    ?"Enter this code in Moneyday to reset the password on your account."
    :"Enter this code in Moneyday to confirm your email address.";
  const html=`<!doctype html><html><body style="margin:0;padding:24px;background:#eef2ff;font-family:-apple-system,Segoe UI,Roboto,Arial,sans-serif;color:#191417">
<div style="max-width:480px;margin:0 auto;background:#fff;border-radius:20px;padding:28px">
<h1 style="font-size:20px;margin:0 0 10px">${heading}</h1>
<p style="font-size:15px;line-height:1.5;color:#3c3640;margin:0 0 18px">${lead}</p>
<p style="font-size:34px;letter-spacing:10px;font-weight:700;margin:0 0 18px;color:#191417">${code}</p>
<p style="font-size:14px;line-height:1.5;color:#3c3640;margin:0 0 6px">The code works once and expires in 10 minutes.</p>
<p style="font-size:13px;line-height:1.5;color:#7a7280;margin:0">If you did not ask for it, ignore this email. Nobody can use the code without it.</p>
</div>
<p style="max-width:480px;margin:16px auto 0;font-size:12px;color:#8b8492;text-align:center">Moneyday</p>
</body></html>`;
  const text=`${heading}: ${code}\n\n${lead} The code works once and expires in 10 minutes.\n\nIf you did not ask for it, ignore this email.\n`;
  return {html,text};
}

/* returns {ok, status, id} ; never throws */
async function sendCode(env,to,code,purpose){
  const from=env.MAIL_FROM, key=env.BREVO_KEY;
  if(!from||!key)return {ok:false,status:0};
  const {html,text}=codeMail(code,purpose);
  try{
    const r=await fetch("https://api.brevo.com/v3/smtp/email",{
      method:"POST",
      headers:{"api-key":key,"content-type":"application/json","accept":"application/json"},
      body:JSON.stringify({
        sender:{name:env.MAIL_NAME||"Moneyday",email:from},
        to:[{email:to}],
        subject:purpose==="reset"?"Your Moneyday reset code":"Your Moneyday verification code",
        htmlContent:html,
        textContent:text,
        tags:[purpose==="reset"?"reset-code":"verify-code"]
      })
    });
    let j=null;try{j=await r.json();}catch(e){}
    return {ok:r.ok,status:r.status,id:(j&&(j.messageId||j.messageIds&&j.messageIds[0]))||null};
  }catch(e){return {ok:false,status:0};}
}

const locked=(retryAfter)=>json({ok:false,verified:false,error:"too many wrong codes, try again later",code:"locked",retryAfter},429);

/* the account an identifier belongs to: the address itself, or an alias pointing at one.
   A disabled account is treated as no account at all. */
async function resolveAccount(env,ident){
  const e=String(ident||"").trim().toLowerCase();
  if(!e||!EMAIL_RE.test(e))return null;
  let id=e,u=await env.ACC.get("u:"+e,"json");
  if(!u){const al=await env.ACC.get("e:"+e);if(al){u=await env.ACC.get("u:"+al,"json");id=al;}}
  if(!u||u.disabled)return null;
  return {id,u};
}

/* codes are kept per purpose, so a code issued to confirm an address can never reset a
   password, and the reverse */
async function codeKey(acct,purpose){
  return (purpose==="reset"?"vcr:":(purpose==="signup"?"vcs:":"vc:"))+await sha(acct);
}
/* one body for an address with an account and one without, so the two cannot be told apart */
const genericOk=(purpose)=>json({ok:true,sent:true,purpose,expiresIn:CODE_TTL,retryAfter:RESEND_SEC});

export async function onRequest({request,env,params}){
  if(!env.ACC)return json({error:"not configured"},500);
  if(request.method!=="POST")return json({error:"method"},405);
  let b;try{b=await request.json();}catch{b={};}
  if(b===null||typeof b!=="object")b={};
  const purpose=b.purpose==="reset"?"reset":(b.purpose==="signup"?"signup":"verify");
  const a=params.action;

  /* Who is asking. A session settles it. For "reset" only, an account email may stand in,
     because someone locked out of their account has no session to offer. */
  const s=await authed(request,env);
  let acct=null,u=null;
  if(s){acct=s.email;u=await env.ACC.get("u:"+acct,"json");}
  if(!u&&purpose!=="verify"){
    const rs=await resolveAccount(env,b.email);
    if(rs){acct=rs.id;u=rs.u;}
  }
  if(!u){
    /* verify needs a session: it confirms an address on an account you are signed in to.
       reset and signup may name the account instead, because neither can count on a session. */
    if(purpose==="verify")return json({error:"unauthorized"},401);
    if(a==="check")return json({ok:false,verified:false,error:"no code is waiting for this address, ask for a new one",code:"expired"},410);
    if(a!=="start")return json({error:"not found"},404);
    /* No account. A reset or signup start still claims the whole budget below and answers exactly
       as it would for an account that exists, so this path cannot be told apart from the real one. */
  }

  /* the only address this endpoint can ever mail */
  const stored=u?String(u.em||"").trim().toLowerCase():"";
  const dest=purpose==="verify"?stored:(stored||(u&&acct.includes("@")?acct:""));
  /* the budget follows the address that was asked about, so an unknown address spends its own
     rather than someone else's, and never skips the counters */
  const addrId=purpose==="verify"?dest:(canonEmail(String(b.email||""))||dest);
  const ip=request.headers.get("CF-Connecting-IP")||"x";
  const lockKey="vl:"+await sha(dest||addrId||ip);

  if(a==="start"){
    if(purpose==="verify"){
      if(!EMAIL_RE.test(stored)){
        return json({ok:false,verified:false,error:"this account has no email address to verify yet",code:"no_email"},409);
      }
      /* if the client sends the address it is showing, it must be this account's own address */
      if(b.email&&canonEmail(String(b.email))!==canonEmail(stored)){
        return json({ok:false,verified:false,error:"that address is not on this account",code:"address_mismatch"},403);
      }
    }
    /* signup takes the same check when there is a session to compare the typed address to */
    if(purpose==="signup"&&s&&dest&&b.email&&canonEmail(String(b.email))!==canonEmail(dest)){
      return json({ok:false,verified:false,error:"that address is not on this account",code:"address_mismatch"},403);
    }
    /* a signed-in signup on an account with no address can be told the truth; every other case
       with nothing to mail is answered after the budget is claimed, further down */
    if(purpose==="signup"&&s&&!dest){
      return json({ok:false,verified:false,error:"this account has no email address to verify yet",code:"no_email"},409);
    }
    /* a session-less caller is never told whether the account exists or whether the mail went
       out; the pattern /api/auth/forgot already uses, so this cannot enumerate accounts */
    const canTell=!!s;

    const lockUntil=+(await env.ACC.get(lockKey))||0;
    if(lockUntil>Date.now())return locked(Math.ceil((lockUntil-Date.now())/1000));

    const aMin="rl:vs:a:"+await sha(addrId||ip);
    const aHour="rl:vs:ah:"+await sha(addrId||ip);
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

    /* claim the minute slot before sending so two taps cannot both send */
    await env.ACC.put(aMin,String(t),{expirationTtl:RESEND_SEC*2});

    if(purpose!=="verify"){
      /* reset and signup claim the hourly budgets up front too, for an address with an account
         and for one without, so the next call inside the minute answers the same either way */
      await Promise.all([
        env.ACC.put(aHour,String((+ah||0)+1),{expirationTtl:3600}),
        env.ACC.put(iMin,String((+im||0)+1),{expirationTtl:120}),
        env.ACC.put(iHour,String((+ih||0)+1),{expirationTtl:3600})
      ]);
      /* nothing to mail: an address with no account, or an account with no address at all */
      if(!u||!dest)return genericOk(purpose);
    }

    const code=sixDigits(), salt=randHex(16);
    const rec={h:await sha(code+"|"+salt),salt,em:dest,exp:t+CODE_TTL*1000,at:t,tries:0,purpose,acct};
    const r=await sendCode(env,dest,code,purpose);
    if(!r.ok){
      /* a signed-out caller hears the same thing as one whose address has no account */
      if(!canTell)return genericOk(purpose);
      await env.ACC.delete(aMin);
      return json({ok:false,error:"the code could not be sent right now, try again",code:"send_failed"},502);
    }
    if(r.id)rec.mid=r.id;
    await env.ACC.put(await codeKey(acct,purpose),JSON.stringify(rec),{expirationTtl:CODE_TTL+120});
    if(purpose==="verify"){
      await Promise.all([
        env.ACC.put(aHour,String((+ah||0)+1),{expirationTtl:3600}),
        env.ACC.put(iMin,String((+im||0)+1),{expirationTtl:120}),
        env.ACC.put(iHour,String((+ih||0)+1),{expirationTtl:3600})
      ]);
      return json({ok:true,sent:true,verified:!!u.ev,email:dest,expiresIn:CODE_TTL,retryAfter:RESEND_SEC});
    }
    if(purpose==="reset")return genericOk("reset");
    return canTell
      ? json({ok:true,sent:true,purpose:"signup",verified:!!u.ev,email:dest,expiresIn:CODE_TTL,retryAfter:RESEND_SEC})
      : genericOk("signup");
  }

  if(a!=="check")return json({error:"not found"},404);

  const lockUntil=+(await env.ACC.get(lockKey))||0;
  if(lockUntil>Date.now())return locked(Math.ceil((lockUntil-Date.now())/1000));

  const code=String(b.code==null?"":b.code).replace(/[\s-]/g,"").slice(0,10);
  if(!/^\d{6}$/.test(code))return json({ok:false,verified:false,error:"enter the 6 digit code",code:"bad_format"},400);

  const rec=await env.ACC.get(await codeKey(acct,purpose),"json");
  if(!rec||!rec.h||rec.purpose!==purpose||rec.em!==dest){
    return json({ok:false,verified:false,error:"no code is waiting for this address, ask for a new one",code:"expired"},410);
  }
  if(rec.exp<Date.now()){
    await env.ACC.delete(await codeKey(acct,purpose));
    return json({ok:false,verified:false,error:"that code has expired, ask for a new one",code:"expired"},410);
  }
  const ok=teq(await sha(code+"|"+rec.salt),rec.h);
  if(!ok){
    const tries=(+rec.tries||0)+1;
    if(tries>=MAX_TRIES){
      /* lock the address, drop the code: the right code cannot be used while locked */
      await Promise.all([
        env.ACC.delete(await codeKey(acct,purpose)),
        env.ACC.put(lockKey,String(Date.now()+LOCK_SEC*1000),{expirationTtl:LOCK_SEC+60})
      ]);
      return locked(LOCK_SEC);
    }
    /* wrong attempts never move exp or h, so they cannot extend the life of a code */
    rec.tries=tries;
    await env.ACC.put(await codeKey(acct,purpose),JSON.stringify(rec),{expirationTtl:Math.max(60,Math.ceil((rec.exp-Date.now())/1000))});
    return json({ok:false,verified:false,error:"wrong code",code:"wrong_code",attemptsLeft:MAX_TRIES-tries},400);
  }

  await env.ACC.delete(await codeKey(acct,purpose));

  if(purpose==="reset"){
    /* the same one-time token POST /api/auth/reset already consumes, nothing else changes there */
    const t=b64u(crypto.getRandomValues(new Uint8Array(32)));
    await env.ACC.put("p:"+await sha(t),JSON.stringify({email:acct}),{expirationTtl:RESET_TTL});
    return json({ok:true,verified:true,purpose:"reset",token:t,expiresIn:RESET_TTL,email:dest});
  }

  u.ev=1;
  u.evat=Date.now();
  await env.ACC.put("u:"+acct,JSON.stringify(u));
  if(purpose==="signup")return json({ok:true,verified:true,purpose:"signup",email:dest,at:u.evat});
  return json({ok:true,verified:true,email:dest,at:u.evat});
}
