import {json,sha,pbkdf2,teq,authed,canonEmail,regClaim,regLookup,regFree} from "../../_lib.js";
const TTL_VERIFY=60*60*24, TTL_RESET=60*30;
const EMAIL_RE=/^[a-z0-9][a-z0-9._+-]{0,58}@[a-z0-9-]{1,40}(\.[a-z0-9-]{2,20})+$/;
function b64u(a){return btoa(String.fromCharCode(...a)).replace(/\+/g,"-").replace(/\//g,"_").replace(/=+$/,"");}
async function mint(env,email){
  const token=b64u(crypto.getRandomValues(new Uint8Array(32)));
  await env.ACC.put("s:"+await sha(token),JSON.stringify({email,at:Date.now()}),{expirationTtl:60*60*24*180});
  return token;
}
async function killSessions(env,email,keepToken){
  const keep=keepToken?await sha(keepToken):null;
  let cursor;
  for(let i=0;i<10;i++){
    const page=await env.ACC.list({prefix:"s:",limit:1000,cursor});
    for(const k of page.keys){
      if(keep&&k.name==="s:"+keep)continue;
      const v=await env.ACC.get(k.name,"json");
      if(v&&v.email===email)await env.ACC.delete(k.name);
    }
    if(page.list_complete)break;
    cursor=page.cursor;
  }
}
function mailHtml(heading,line,url,btn){
  return `<!doctype html><html><body style="margin:0;padding:24px;background:#eef2ff;font-family:-apple-system,Segoe UI,Roboto,Arial,sans-serif;color:#191417">
<div style="max-width:480px;margin:0 auto;background:#fff;border-radius:20px;padding:28px">
<h1 style="font-size:20px;margin:0 0 10px">${heading}</h1>
<p style="font-size:15px;line-height:1.5;color:#3c3640;margin:0 0 20px">${line}</p>
<p style="margin:0 0 22px"><a href="${url}" style="display:inline-block;background:#2f63f6;color:#fff;text-decoration:none;padding:14px 22px;border-radius:14px;font-weight:700;font-size:15px">${btn}</a></p>
<p style="font-size:13px;color:#7a7280;margin:0 0 6px">If the button does not work, copy this link:</p>
<p style="font-size:12px;color:#2f63f6;word-break:break-all;margin:0">${url}</p>
</div>
<p style="max-width:480px;margin:16px auto 0;font-size:12px;color:#8b8492;text-align:center">Moneyday</p>
</body></html>`;
}
async function sendMail(env,to,subject,html){
  const from=env.MAIL_FROM;
  if(!from)return false;
  try{
    if(env.BREVO_KEY){
      const r=await fetch("https://api.brevo.com/v3/smtp/email",{method:"POST",headers:{"api-key":env.BREVO_KEY,"content-type":"application/json"},body:JSON.stringify({sender:{name:env.MAIL_NAME||"Moneyday",email:from},to:[{email:to}],subject,htmlContent:html})});
      return r.ok;
    }
    if(env.RESEND_KEY){
      const r=await fetch("https://api.resend.com/emails",{method:"POST",headers:{authorization:"Bearer "+env.RESEND_KEY,"content-type":"application/json"},body:JSON.stringify({from:(env.MAIL_NAME||"Moneyday")+" <"+from+">",to:[to],subject,html})});
      return r.ok;
    }
    return false;
  }catch(e){return false;}
}
const UN_RE=/^[a-z0-9_.]{3,20}$/;
async function resolveId(env,ident){
  if(!ident)return null;
  let u=await env.ACC.get("u:"+ident,"json");
  if(u)return {id:ident,u};
  const al=await env.ACC.get("e:"+ident);
  if(al){u=await env.ACC.get("u:"+al,"json");if(u)return {id:al,u};}
  return null;
}
const pubMail=(id,u)=>(u&&u.em)||(id.includes("@")?id:"");
const userName=(id,u)=>(u&&u.un)||id.split("@")[0];
async function bump(env,key,ttl){
  const c=await env.ACC.get(key);
  await env.ACC.put(key,String((+c||0)+1),{expirationTtl:ttl});
  return +c||0;
}
export async function onRequest({request,env,params}){
  if(!env.ACC||!env.STORE)return json({error:"not configured"},500);
  const a=params.action, APP=env.APP_URL||"https://moneyloops.pages.dev";
  if(a==="logout"){
    if(request.method!=="POST")return json({error:"method"},405);
    const m=(request.headers.get("Authorization")||"").match(/^Bearer (.+)$/);
    if(m)await env.ACC.delete("s:"+await sha(m[1]));
    return json({ok:true});
  }
  if(a==="me"){
    const s=await authed(request,env);
    if(!s)return json({error:"unauthorized"},401);
    const u=await env.ACC.get("u:"+s.email,"json");
    const adm=(await env.ACC.get("cfg:admins","json"))||["ahmedsamir"];
    return json({email:pubMail(s.email,u),id:s.email,username:userName(s.email,u),verified:!!(u&&u.ev),admin:adm.includes(s.email)});
  }
  if(request.method!=="POST")return json({error:"method"},405);
  let b;try{b=await request.json();}catch{return json({error:"bad request"},400);}
  const ip=request.headers.get("CF-Connecting-IP")||"x";
  const email=String(b.email||"").trim().toLowerCase().slice(0,60);
  const pw=String(b.password||"").slice(0,200);

  if(a==="verify"){
    const t=String(b.token||"").slice(0,120);
    if(!t)return json({error:"missing"},400);
    const k="v:"+await sha(t);
    const rec=await env.ACC.get(k,"json");
    if(!rec)return json({error:"this link has expired or was already used"},400);
    if(rec.attach&&rec.id){
      const u=await env.ACC.get("u:"+rec.id,"json");
      if(!u)return json({error:"this link has expired or was already used"},400);
      const owner=await env.ACC.get("e:"+rec.email);
      if((await env.ACC.get("u:"+rec.email))&&rec.email!==rec.id)return json({error:"that email is already used by another account"},409);
      if(owner&&owner!==rec.id)return json({error:"that email is already used by another account"},409);
      const cl=await regClaim(env,["c:"+canonEmail(rec.email)],rec.id);
      if(cl.conflict)return json({error:"that email is already used by another account"},409);
      if(cl.error)return json({error:"try again in a moment"},503);
      if(u.em&&u.em!==rec.email){await env.ACC.delete("e:"+u.em);if(canonEmail(u.em)!==canonEmail(rec.email)&&canonEmail(u.em)!==canonEmail(rec.id))await regFree(env,["c:"+canonEmail(u.em)],rec.id);}
      u.em=rec.email;u.ev=1;
      await env.ACC.put("u:"+rec.id,JSON.stringify(u));
      if(rec.email!==rec.id)await env.ACC.put("e:"+rec.email,rec.id);
      await env.ACC.delete(k);
      return json({ok:true,email:rec.email,attached:true});
    }
    const u=await env.ACC.get("u:"+rec.email,"json");
    if(u){u.ev=1;await env.ACC.put("u:"+rec.email,JSON.stringify(u));}
    await env.ACC.delete(k);
    return json({ok:true,email:rec.email});
  }

  if(a==="resend"){
    if(!email)return json({error:"missing"},400);
    if(await bump(env,"rl:rv:"+await sha(email),3600)>=3)return json({ok:true});
    const u=await env.ACC.get("u:"+email,"json");
    if(u&&!u.ev){
      const t=b64u(crypto.getRandomValues(new Uint8Array(32)));
      await env.ACC.put("v:"+await sha(t),JSON.stringify({email}),{expirationTtl:TTL_VERIFY});
      await sendMail(env,email,"Confirm your email - Moneyday",mailHtml("Confirm your email","Tap the button to confirm this address for your Moneyday account. The link works for 24 hours.",APP+"/?verify="+t,"Confirm email"));
    }
    return json({ok:true});
  }

  if(a==="forgot"){
    if(!email)return json({error:"missing"},400);
    if(await bump(env,"rl:fp:"+await sha(ip),3600)>=12)return json({error:"too many requests, try again later"},429);
    if(await bump(env,"rl:fe:"+await sha(email),3600)>=3)return json({ok:true});
    const rs=EMAIL_RE.test(email)?await resolveId(env,email):null;
    if(rs){
      const t=b64u(crypto.getRandomValues(new Uint8Array(32)));
      await env.ACC.put("p:"+await sha(t),JSON.stringify({email:rs.id}),{expirationTtl:TTL_RESET});
      await sendMail(env,email,"Reset your password - Moneyday",mailHtml("Reset your password","Tap the button to choose a new password. The link works for 30 minutes and can be used once.",APP+"/?reset="+t,"Set a new password"));
    }
    return json({ok:true});
  }

  if(a==="reset"){
    const t=String(b.token||"").slice(0,120);
    if(!t)return json({error:"missing"},400);
    if(pw.length<8)return json({error:"password must be at least 8 characters"},400);
    const k="p:"+await sha(t);
    const rec=await env.ACC.get(k,"json");
    if(!rec)return json({error:"this link has expired or was already used"},400);
    const u=await env.ACC.get("u:"+rec.email,"json");
    if(!u)return json({error:"this link has expired or was already used"},400);
    const sb=crypto.getRandomValues(new Uint8Array(16));
    const salt=[...sb].map(x=>x.toString(16).padStart(2,"0")).join("");
    u.salt=salt;u.hash=await pbkdf2(pw,salt);
    await env.ACC.put("u:"+rec.email,JSON.stringify(u));
    await env.ACC.delete(k);
    const token=await mint(env,rec.email);
    await killSessions(env,rec.email,token);
    return json({token,email:pubMail(rec.email,u),id:rec.email,username:userName(rec.email,u)});
  }

  if(a==="setemail"){
    const s=await authed(request,env);
    if(!s)return json({error:"unauthorized"},401);
    if(!EMAIL_RE.test(email))return json({error:"enter a valid email address"},400);
    if(await bump(env,"rl:se:"+await sha(s.email),3600)>=5)return json({error:"too many requests, try again later"},429);
    const u=await env.ACC.get("u:"+s.email,"json");
    if(!u)return json({error:"unauthorized"},401);
    const h=await pbkdf2(pw,u.salt);
    if(!teq(h,u.hash))return json({error:"wrong password"},403);
    if(pubMail(s.email,u)===email&&u.ev)return json({ok:true,already:true});
    const other=await env.ACC.get("u:"+email),al=await env.ACC.get("e:"+email),co=await regLookup(env,"c:"+canonEmail(email));
    if((other&&email!==s.email)||(al&&al!==s.email)||(co&&co!==s.email))return json({error:"that email is already used by another account"},409);
    const t=b64u(crypto.getRandomValues(new Uint8Array(32)));
    await env.ACC.put("v:"+await sha(t),JSON.stringify({email,id:s.email,attach:1}),{expirationTtl:TTL_VERIFY});
    const mailed=await sendMail(env,email,"Confirm your email - Moneyday",mailHtml("Confirm your email","Tap the button to add this address to your Moneyday account. After that you can sign in with this email and your password. The link works for 24 hours.",APP+"/?verify="+t,"Confirm email"));
    return json({ok:true,mailed});
  }

  if(a==="signup"){
    const cfg=(await env.ACC.get("cfg:app","json"))||{};
    if(cfg.signupClosed)return json({error:"new sign-ups are closed right now"},403);
    if(!EMAIL_RE.test(email))return json({error:"enter a valid email address"},400);
    if(pw.length<8)return json({error:"password must be at least 8 characters"},400);
    const un=String(b.username||"").trim().toLowerCase();
    if(!UN_RE.test(un))return json({error:"username: 3 to 20 letters, numbers, dot or underscore"},400);
    const s1="rl:si:"+await sha(ip), s2="rl:sd:"+await sha(ip);
    const [d1,d2]=await Promise.all([env.ACC.get(s1),env.ACC.get(s2)]);
    if((+d1||0)>=5)return json({error:"too many accounts created from this network, try again in an hour"},429);
    if((+d2||0)>=20)return json({error:"too many accounts created from this network today"},429);
    if((await env.ACC.get("u:"+email))||(await env.ACC.get("e:"+email)))return json({error:"an account with that email already exists"},409);
    if((await env.ACC.get("n:"+un))||(await env.ACC.get("u:"+un)))return json({error:"that username is already taken"},409);
    const cl=await regClaim(env,["n:"+un,"c:"+canonEmail(email),["u:"+email,crypto.randomUUID()]],email);
    if(cl.conflict)return json({error:cl.conflict[0]==="n"?"that username is already taken":"an account with that email already exists"},409);
    if(cl.error)return json({error:"try again in a moment"},503);
    await Promise.all([env.ACC.put(s1,String((+d1||0)+1),{expirationTtl:3600}),env.ACC.put(s2,String((+d2||0)+1),{expirationTtl:86400})]);
    const sb=crypto.getRandomValues(new Uint8Array(16));
    const salt=[...sb].map(x=>x.toString(16).padStart(2,"0")).join("");
    const hash=await pbkdf2(pw,salt);
    await env.ACC.put("u:"+email,JSON.stringify({salt,hash,created:Date.now(),ev:0,un}));
    await env.ACC.put("n:"+un,email);
    const t=b64u(crypto.getRandomValues(new Uint8Array(32)));
    await env.ACC.put("v:"+await sha(t),JSON.stringify({email}),{expirationTtl:TTL_VERIFY});
    const mailed=await sendMail(env,email,"Confirm your email - Moneyday",mailHtml("Confirm your email","Tap the button to confirm this address for your Moneyday account. The link works for 24 hours.",APP+"/?verify="+t,"Confirm email"));
    return json({token:await mint(env,email),email,id:email,username:un,verified:false,mailed});
  }

  if(a!=="login")return json({error:"not found"},404);
  if(!email||!pw)return json({error:"missing"},400);
  const k1="rl:i:"+await sha(ip), k2="rl:e:"+await sha(email);
  const [c1,c2]=await Promise.all([env.ACC.get(k1),env.ACC.get(k2)]);
  if((+c1||0)>=15||(+c2||0)>=8)return json({error:"too many attempts, try again in 15 minutes"},429);
  const rs=await resolveId(env,email);
  const u=rs?rs.u:null,uid=rs?rs.id:email;
  const salt=u?u.salt:"00000000000000000000000000000000";
  const h=await pbkdf2(pw,salt);
  if(!u||!teq(h,u.hash)){
    await Promise.all([env.ACC.put(k1,String((+c1||0)+1),{expirationTtl:900}),env.ACC.put(k2,String((+c2||0)+1),{expirationTtl:900})]);
    return json({error:"wrong email or password"},401);
  }
  if(u.disabled)return json({error:"this account is disabled"},403);
  await env.ACC.delete(k2);
  u.last=Date.now();await env.ACC.put("u:"+uid,JSON.stringify(u));
  return json({token:await mint(env,uid),email:pubMail(uid,u),id:uid,username:userName(uid,u),verified:!!u.ev});
}
