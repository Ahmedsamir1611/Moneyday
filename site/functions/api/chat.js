import {json,authed} from "../_lib.js";
/* Ask about your money. Read-only: it reads the signed-in account's own ledger, builds a digest with the
   numbers already worked out, and asks the model to explain it. Nothing here writes to the store. */
const MODEL="@cf/meta/llama-3.3-70b-instruct-fp8-fast";
const DAILY=60;
const P=k=>"money-tracker."+k+".v1";
const pj=(s,d)=>{try{const v=JSON.parse(s);return v==null?d:v;}catch{return d;}};
const pad=n=>String(n).padStart(2,"0");
const money=m=>(Math.round(m)/100).toLocaleString("en-US",{minimumFractionDigits:2,maximumFractionDigits:2});
const clip=(s,n)=>String(s||"").replace(/\s+/g," ").trim().slice(0,n);
function cairoNow(){
  const f=new Intl.DateTimeFormat("en-CA",{timeZone:"Africa/Cairo",year:"numeric",month:"2-digit",day:"2-digit"}).format(new Date());
  return f;
}
const ymd=d8=>d8.slice(0,4)+"-"+d8.slice(4,6)+"-"+d8.slice(6,8);
/* The same tree the app draws: 15 parents, 106 built-in children, each child under its parent.
   Names here are only a fallback: a name the user renamed in the app always wins (see CT below). */
const PARENTS=[
["food","Food","\u0627\u0644\u0623\u0643\u0644"],
["home","Home","\u0627\u0644\u0628\u064a\u062a"],
["transport","Transport","\u0627\u0644\u0645\u0648\u0627\u0635\u0644\u0627\u062a"],
["health","Health","\u0627\u0644\u0635\u062d\u0629"],
["personal","Personal","\u0634\u062e\u0635\u064a"],
["family","Family and social","\u0627\u0644\u0639\u064a\u0644\u0629 \u0648\u0627\u0644\u0645\u0646\u0627\u0633\u0628\u0627\u062a"],
["shopping","Shopping","\u062a\u0633\u0648\u0642"],
["study","Education","\u062a\u0639\u0644\u064a\u0645"],
["trips","Travel","\u0633\u0641\u0631"],
["work","Work","\u0627\u0644\u0634\u063a\u0644"],
["money","Money and banks","\u0641\u0644\u0648\u0633 \u0648\u0628\u0646\u0648\u0643"],
["installments","Installments","\u0623\u0642\u0633\u0627\u0637"],
["pets","Pets","\u062d\u064a\u0648\u0627\u0646\u0627\u062a"],
["life","Life","\u0627\u0644\u062d\u064a\u0627\u0629"],
["income","Income","\u0627\u0644\u062f\u062e\u0644"]
];
const CHILDREN=[
["groceries","Groceries","\u0628\u0642\u0627\u0644\u0629","food"],
["restaurants","Restaurants","\u0645\u0637\u0627\u0639\u0645","food"],
["coffee","Coffee","\u0642\u0647\u0648\u0629","food"],
["delivery","Delivery","\u062f\u0644\u064a\u0641\u0631\u064a","food"],
["bakery","Bakery","\u0641\u0631\u0646 \u0648\u0639\u064a\u0634","food"],
["butcher","Butcher","\u0644\u062d\u0645\u0629 \u0648\u062c\u0632\u0627\u0631\u0629","food"],
["produce","Fruit and veg","\u062e\u0636\u0627\u0631 \u0648\u0641\u0627\u0643\u0647\u0629","food"],
["snacks","Snacks and sweets","\u0633\u0646\u0627\u0643\u0633 \u0648\u062d\u0644\u0648\u064a\u0627\u062a","food"],
["rent","Rent","\u0625\u064a\u062c\u0627\u0631","home"],
["electricity","Electricity","\u0643\u0647\u0631\u0628\u0627","home"],
["water","Water","\u0645\u064a\u0627\u0647","home"],
["gas","Gas","\u063a\u0627\u0632","home"],
["internet","Internet","\u0625\u0646\u062a\u0631\u0646\u062a","home"],
["mobile","Mobile","\u0645\u0648\u0628\u0627\u064a\u0644","home"],
["supplies","Home supplies","\u0645\u0633\u062a\u0644\u0632\u0645\u0627\u062a \u0627\u0644\u0628\u064a\u062a","home"],
["repairs","Repairs","\u0635\u064a\u0627\u0646\u0629","home"],
["furniture","Furniture","\u0623\u062b\u0627\u062b","home"],
["home-cleaning","Cleaning help","\u062a\u0646\u0638\u064a\u0641","home"],
["building","Building fees","\u0645\u0635\u0627\u0631\u064a\u0641 \u0639\u0645\u0627\u0631\u0629","home"],
["fuel","Fuel","\u0628\u0646\u0632\u064a\u0646","transport"],
["taxi","Taxi and ride-hailing","\u062a\u0627\u0643\u0633\u064a \u0648\u0623\u0648\u0628\u0631","transport"],
["transit","Metro and bus","\u0645\u062a\u0631\u0648 \u0648\u0623\u062a\u0648\u0628\u064a\u0633","transport"],
["car","Car maintenance","\u0635\u064a\u0627\u0646\u0629 \u0627\u0644\u0639\u0631\u0628\u064a\u0629","transport"],
["parking","Parking","\u0627\u0646\u062a\u0638\u0627\u0631","transport"],
["car-insurance","Car insurance","\u062a\u0623\u0645\u064a\u0646 \u0627\u0644\u0639\u0631\u0628\u064a\u0629","transport"],
["car-license","Car licence","\u0631\u062e\u0635\u0629 \u0648\u062a\u0631\u062e\u064a\u0635","transport"],
["tolls","Tolls","\u0643\u0648\u0628\u0631\u064a \u0648\u0645\u062d\u0627\u0648\u0631","transport"],
["pharmacy","Pharmacy","\u0635\u064a\u062f\u0644\u064a\u0629","health"],
["doctor","Doctor","\u062f\u0643\u062a\u0648\u0631","health"],
["dentist","Dentist","\u0623\u0633\u0646\u0627\u0646","health"],
["gym","Gym","\u062c\u064a\u0645","health"],
["insurance","Health insurance","\u062a\u0623\u0645\u064a\u0646 \u0635\u062d\u064a","health"],
["lab","Labs and scans","\u062a\u062d\u0627\u0644\u064a\u0644 \u0648\u0623\u0634\u0639\u0629","health"],
["hospital","Hospital","\u0645\u0633\u062a\u0634\u0641\u0649","health"],
["therapy","Therapy","\u0639\u0644\u0627\u062c \u0646\u0641\u0633\u064a","health"],
["glasses","Glasses","\u0646\u0636\u0627\u0631\u0629","health"],
["clothing","Clothing","\u0647\u062f\u0648\u0645","personal"],
["shoes","Shoes","\u062c\u0632\u0645","personal"],
["care","Personal care","\u062d\u0644\u0627\u0642\u0629 \u0648\u0639\u0646\u0627\u064a\u0629","personal"],
["laundry","Laundry","\u063a\u0633\u064a\u0644","personal"],
["perfume","Perfume","\u0628\u0631\u0641\u0627\u0646","personal"],
["cosmetics","Cosmetics","\u0645\u0633\u062a\u062d\u0636\u0631\u0627\u062a \u062a\u062c\u0645\u064a\u0644","personal"],
["spa","Massage and spa","\u0645\u0633\u0627\u062c \u0648\u0633\u0628\u0627","personal"],
["family-support","Family support","\u0645\u0635\u0627\u0631\u064a\u0641 \u0627\u0644\u0639\u064a\u0644\u0629","family"],
["gifts","Gifts","\u0647\u062f\u0627\u064a\u0627","family"],
["weddings","Weddings","\u0623\u0641\u0631\u0627\u062d","family"],
["charity","Charity and zakat","\u0635\u062f\u0642\u0629 \u0648\u0632\u0643\u0627\u0629","family"],
["kids","Kids","\u0627\u0644\u0639\u064a\u0627\u0644","family"],
["kids-school","School fees","\u0645\u0635\u0627\u0631\u064a\u0641 \u0645\u062f\u0631\u0633\u0629","family"],
["babysitter","Babysitter","\u062c\u0644\u064a\u0633 \u0623\u0637\u0641\u0627\u0644","family"],
["electronics","Electronics","\u0625\u0644\u0643\u062a\u0631\u0648\u0646\u064a\u0627\u062a","shopping"],
["appliances","Home appliances","\u0623\u062c\u0647\u0632\u0629 \u0628\u064a\u062a","shopping"],
["phones","Phones","\u0645\u0648\u0628\u0627\u064a\u0644 \u062c\u062f\u064a\u062f","shopping"],
["games","Games","\u0623\u0644\u0639\u0627\u0628","shopping"],
["jewelry","Jewellery","\u0645\u062c\u0648\u0647\u0631\u0627\u062a","shopping"],
["online","Online orders","\u0623\u0648\u0646\u0644\u0627\u064a\u0646","shopping"],
["tuition","Tuition","\u0645\u0635\u0627\u0631\u064a\u0641 \u062f\u0631\u0627\u0633\u0629","study"],
["courses","Courses","\u0643\u0648\u0631\u0633\u0627\u062a","study"],
["books","Books","\u0643\u062a\u0628","study"],
["school-supplies","School supplies","\u0623\u062f\u0648\u0627\u062a \u0645\u062f\u0631\u0633\u064a\u0629","study"],
["exams","Exams and certificates","\u0627\u0645\u062a\u062d\u0627\u0646\u0627\u062a \u0648\u0634\u0647\u0627\u062f\u0627\u062a","study"],
["education","Education","\u062a\u0639\u0644\u064a\u0645","study"],
["flights","Flights","\u0637\u064a\u0631\u0627\u0646","trips"],
["hotels","Hotels","\u0641\u0646\u0627\u062f\u0642","trips"],
["visa","Visa and passport","\u0641\u064a\u0632\u0627 \u0648\u0628\u0627\u0633\u0628\u0648\u0631","trips"],
["travel","Travel","\u0633\u0641\u0631","trips"],
["trip-food","Food on the trip","\u0623\u0643\u0644 \u0641\u064a \u0627\u0644\u0633\u0641\u0631","trips"],
["tools","Tools","\u0623\u062f\u0648\u0627\u062a \u0634\u063a\u0644","work"],
["office","Office","\u0645\u0643\u062a\u0628 \u0648\u0645\u0633\u062a\u0644\u0632\u0645\u0627\u062a","work"],
["coworking","Workspace","\u0645\u0633\u0627\u062d\u0629 \u0639\u0645\u0644","work"],
["marketing","Marketing","\u062a\u0633\u0648\u064a\u0642 \u0648\u0625\u0639\u0644\u0627\u0646\u0627\u062a","work"],
["work-license","Licences","\u062a\u0631\u0627\u062e\u064a\u0635","work"],
["fees","Bank fees","\u0645\u0635\u0627\u0631\u064a\u0641 \u0628\u0646\u0643","money"],
["taxes","Taxes","\u0636\u0631\u0627\u064a\u0628","money"],
["savings","Savings","\u062a\u0648\u0641\u064a\u0631","money"],
["debt","Debt payment","\u0633\u062f\u0627\u062f \u062f\u064a\u0646","money"],
["cash-withdrawal","Cash withdrawal","\u0633\u062d\u0628 \u0643\u0627\u0634","money"],
["transfer-out","Transfer","\u062a\u062d\u0648\u064a\u0644","money"],
["insurance-general","Insurance","\u062a\u0623\u0645\u064a\u0646","money"],
["gold","Gold","\u0630\u0647\u0628","money"],
["inst-car","Car installment","\u0642\u0633\u0637 \u0639\u0631\u0628\u064a\u0629","installments"],
["inst-mobile","Mobile installment","\u0642\u0633\u0637 \u0645\u0648\u0628\u0627\u064a\u0644","installments"],
["inst-phone","Phone installment","\u0642\u0633\u0637 \u062a\u0644\u064a\u0641\u0648\u0646","installments"],
["inst-furniture","Furniture installment","\u0642\u0633\u0637 \u0623\u062b\u0627\u062b","installments"],
["inst-appliance","Appliance installment","\u0642\u0633\u0637 \u0623\u062c\u0647\u0632\u0629","installments"],
["inst-tv","TV and electronics installment","\u0642\u0633\u0637 \u0625\u0644\u0643\u062a\u0631\u0648\u0646\u064a\u0627\u062a","installments"],
["inst-education","Education installment","\u0642\u0633\u0637 \u062a\u0639\u0644\u064a\u0645","installments"],
["inst-other","Other installment","\u0642\u0633\u0637 \u062a\u0627\u0646\u064a","installments"],
["pet-food","Pet food","\u0623\u0643\u0644 \u062d\u064a\u0648\u0627\u0646\u0627\u062a","pets"],
["vet","Vet","\u062f\u0643\u062a\u0648\u0631 \u0628\u064a\u0637\u0631\u064a","pets"],
["pet-supplies","Pet supplies","\u0645\u0633\u062a\u0644\u0632\u0645\u0627\u062a \u062d\u064a\u0648\u0627\u0646\u0627\u062a","pets"],
["subscriptions","Subscriptions","\u0627\u0634\u062a\u0631\u0627\u0643\u0627\u062a","life"],
["entertainment","Entertainment","\u062a\u0631\u0641\u064a\u0647","life"],
["hobbies","Hobbies","\u0647\u0648\u0627\u064a\u0627\u062a","life"],
["other","Other","\u0623\u062e\u0631\u0649","life"],
["salary","Salary","\u0627\u0644\u0645\u0631\u062a\u0628","income"],
["freelance","Freelance","\u0634\u063a\u0644 \u062d\u0631","income"],
["bonus","Bonus","\u0628\u0648\u0646\u0635","income"],
["investment","Investment","\u0627\u0633\u062a\u062b\u0645\u0627\u0631","income"],
["gift-in","Gift received","\u0647\u062f\u064a\u0629 \u062c\u0627\u062a\u0644\u064a","income"],
["refund","Refund","\u0645\u0628\u0644\u063a \u0631\u062c\u0639","income"],
["other-income","Other income","\u062f\u062e\u0644 \u062a\u0627\u0646\u064a","income"],
["transfer-in","Transfer","\u062a\u062d\u0648\u064a\u0644","income"],
["rent-in","Rent received","\u0625\u064a\u062c\u0627\u0631 \u0639\u0642\u0627\u0631","income"],
["dividends","Dividends","\u0623\u0631\u0628\u0627\u062d \u0648\u0623\u0633\u0647\u0645","income"],
["side-hustle","Side project","\u0645\u0634\u0631\u0648\u0639 \u0635\u063a\u064a\u0631","income"]
];
const OLD_ORDER=["groceries","restaurants","coffee","delivery","rent","electricity","water","gas","internet","mobile","supplies","repairs","furniture","fuel","taxi","transit","car","parking","flights","pharmacy","doctor","dentist","gym","insurance","clothing","shoes","care","laundry","family-support","gifts","weddings","charity","kids","subscriptions","entertainment","travel","education","courses","books","electronics","savings","debt","fees","taxes","other","salary","freelance","bonus","investment","gift-in","refund","other-income"];
const BI={};PARENTS.forEach(p=>{BI[p[0]]={en:p[1],ar:p[2],par:null};});
CHILDREN.forEach(c=>{BI[c[0]]={en:c[1],ar:c[2],par:c[3]};});
export function digest(data,today,lang){
  const ar=lang==="ar";
  const E=pj(data[P("entries")],[]),A=pj(data[P("accounts")],[]),B=pj(data[P("bills")],[]),BU=pj(data[P("budgets")],{}),G=pj(data[P("goals")],[]),CT=pj(data[P("categories")],[]);
  const cname={},cpar={};
  if(Array.isArray(CT))for(const c of CT){if(c&&typeof c==="object"&&!Array.isArray(c)&&c.id){const k=String(c.id);const nm=(ar?(c.ar||c.en):(c.en||c.ar));if(nm)cname[k]=String(nm).trim();if(c.g)cpar[k]=String(c.g);}}
  const cat=id=>{
    if(id==="other"||id==null||id==="")return ar?"أخرى (من غير فئة محددة)":"Other (no specific category)";
    const k=String(id);
    if(cname[k])return cname[k];
    const b=BI[k];if(b){const nm=ar?(b.ar||b.en):(b.en||b.ar);if(nm)return nm;}
    return ar?"غير مصنّف":"Uncategorised";
  };
  const parOf=id=>{const k=String(id);if(cpar[k])return cpar[k];const b=BI[k];if(b)return b.par||k;return "";};
  const accs={};
  for(const a of (Array.isArray(A)?A:[])){const o=Array.isArray(a)?{id:a[0],name:a[1],opening:a[3]}:a;if(o&&o.id)accs[o.id]={name:String(o.name||""),bal:Number(o.opening)||0};}
  const rows=[];
  for(const n of (Array.isArray(E)?E:[])){
    if(!Array.isArray(n)||n.length<6)continue;
    const a=Number(n[3]),d=String(n[1]||"");if(!a||d.length!==8)continue;
    rows.push({d:ymd(d),t:n[2]===1?"in":n[2]===2?"xfer":"out",a,c:typeof n[4]==="string"?n[4]:(OLD_ORDER[Number(n[4])]||"other"),ac:Number(n[5])||0,n:typeof n[6]==="string"&&n[6].charCodeAt(0)!==0x2063?n[6]:"",to:Number(n[7])||0,m:typeof n[8]==="string"?n[8]:""});
  }
  for(const r of rows){
    if(r.t==="in"&&accs[r.ac])accs[r.ac].bal+=r.a;
    else if(r.t==="out"&&accs[r.ac])accs[r.ac].bal-=r.a;
    else if(r.t==="xfer"){if(accs[r.ac])accs[r.ac].bal-=r.a;if(accs[r.to])accs[r.to].bal+=r.a;}
  }
  const cm=today.slice(0,7);
  const pm=(()=>{let y=+cm.slice(0,4),m=+cm.slice(5,7)-1;if(m<1){m=12;y--;}return y+"-"+pad(m);})();
  const mon={};
  for(const r of rows){if(r.t==="xfer")continue;const k=r.d.slice(0,7);const o=mon[k]||(mon[k]={out:0,in:0,cats:{},par:{}});if(r.t==="out"){o.out+=r.a;o.cats[r.c]=(o.cats[r.c]||0)+r.a;const pp=parOf(r.c);if(pp)o.par[pp]=(o.par[pp]||0)+r.a;}else o.in+=r.a;}
  const keys=Object.keys(mon).sort().slice(-12);
  const L=[];
  L.push("TODAY: "+today+" (Cairo). Currency: EGP. All money below is in EGP.");
  L.push("ACCOUNTS (balance = opening + income - expenses +/- transfers):");
  for(const id of Object.keys(accs))L.push("- "+accs[id].name+": "+money(accs[id].bal));
  L.push("MONTH TOTALS (expenses / income / net):");
  for(const k of keys)L.push("- "+k+": "+money(mon[k].out)+" / "+money(mon[k].in)+" / "+money(mon[k].in-mon[k].out));
  const parLines=(m,n)=>{const out=[];for(const [p,v] of Object.entries(m.par||{}).sort((x,y)=>y[1]-x[1]).slice(0,n)){
      const kids=Object.entries(m.cats).filter(([c])=>c!==p&&parOf(c)===p).sort((x,y)=>y[1]-x[1]).slice(0,6);
      out.push("- "+cat(p)+": "+money(v)+(kids.length?" ("+kids.map(([c,x])=>cat(c)+" "+money(x)).join(", ")+")":""));
    }return out;};
  for(const k of [cm,pm]){
    if(!mon[k])continue;
    L.push("EXPENSES BY CATEGORY "+k+(k===cm?" (month so far)":"")+" - grouped by parent exactly as the app's Analysis screen groups it. A parent total includes its children:");
    for(const line of parLines(mon[k],12))L.push(line);
  }
  {
    const D=+today.slice(8,10),dim=new Date(Date.UTC(+cm.slice(0,4),+cm.slice(5,7),0)).getUTCDate();
    let same=0,cntPm=0;for(const r of rows){if(r.d.slice(0,7)===pm){cntPm++;if(r.t==="out"&&+r.d.slice(8,10)<=D)same+=r.a;}}
    const first=rows.reduce((m,r)=>!m||r.d<m?r.d:m,"");
    let line="THIS MONTH IS PARTIAL: today is day "+D+" of "+dim+". ";
    if(!cntPm)line+="There are NO entries at all in "+pm+" in this ledger (the earliest entry is "+(first||"none")+"), so there is nothing to compare with. Say that plainly. Do not write 0.00 for last month.";
    else if(!same)line+="In "+pm+" there are entries, but no expenses in its first "+D+" days. Say that plainly instead of writing 0.00.";
    else line+="Expenses in "+pm+" over the same first "+D+" days: "+money(same)+". Use this number, not the full "+pm+" total, when comparing this month with last month.";
    L.push(line);
    const oth=(mon[cm]&&mon[cm].cats.other)||0,tot=(mon[cm]&&mon[cm].out)||0;
    if(tot>0)L.push("UNCATEGORISED: "+money(oth)+" of "+money(tot)+" expenses this month ("+Math.round(oth*100/tot)+"%) have no specific category (shown as Other). Other is not a real category.");
  }
  const prior=keys.filter(k=>k<pm).slice(-3);
  if(prior.length){L.push("EXPENSES BY CATEGORY, EARLIER MONTHS (parent totals, top 8 each):");for(const k of prior)L.push("- "+k+": "+parLines(mon[k],8).map(x=>x.slice(2).split(" (")[0]).join("; "));}
  const bl=(Array.isArray(B)?B:[]).map(t=>Array.isArray(t)?{name:t[1],a:Number(t[2])||0,day:Number(t[3])||1,sub:t[5]===1,paid:String(t[6]||"").split("|").filter(Boolean),pz:t[7]===1,sk:String(t[8]||"")}:null).filter(Boolean);
  if(bl.length){L.push("BILLS (name, amount, due day of month, state this month):");
    for(const b of bl){const off=!!b.pz||b.sk===cm;
      L.push("- "+clip(b.name,40)+": "+money(b.a)+", day "+b.day+(b.sub?", subscription":"")+
        (off?(b.pz?", paused - counts in no cycle until resumed":", skipped this month - counts again next month"):
             (b.paid.some(p=>String(p).startsWith(cm))?", paid":", not paid")));}}
  const bk=Object.entries(BU&&typeof BU==="object"&&!Array.isArray(BU)?BU:{});
  if(bk.length){L.push("BUDGETS (category: limit, spent this month - a parent budget's spent includes its children, the same as the app's Budgets screen):");
    const mc=mon[cm]||{cats:{},par:{}};
    for(const [c,v] of bk){const lim=Number(v)||0;if(lim<=0)continue;const k=String(c);const b=BI[k];
      const isParent=!!b&&!b.par;
      const spent=isParent?(mc.par[k]||0):(mc.cats[k]||0);
      L.push("- "+cat(c)+": "+money(lim)+", spent "+money(spent));}}
  const gl=(Array.isArray(G)?G:[]).map(t=>Array.isArray(t)?{name:t[1],target:Number(t[2])||0,saved:Number(t[3])||0}:t).filter(t=>t&&t.name);
  if(gl.length){L.push("GOALS (saved / target):");for(const g of gl)L.push("- "+clip(g.name,40)+": "+money(g.saved)+" / "+money(g.target));}
  const cutoff=(()=>{const d=new Date(today+"T00:00:00Z");d.setUTCDate(d.getUTCDate()-60);return d.toISOString().slice(0,10);})();
  const recent=rows.filter(r=>r.d>=cutoff).sort((a,b)=>a.d<b.d?1:a.d>b.d?-1:0).slice(0,220);
  L.push("TOP 8 SINGLE EXPENSES THIS MONTH:");
  for(const r of rows.filter(r=>r.t==="out"&&r.d.slice(0,7)===cm).sort((a,b)=>b.a-a.a).slice(0,8))L.push("- "+r.d+" "+money(r.a)+" "+cat(r.c)+(r.m||r.n?" ("+clip(r.m||r.n,40)+")":""));
  L.push("ENTRIES, LAST 60 DAYS (date, type, amount, category, account, note):");
  for(const r of recent){
    const an=accs[r.ac]?accs[r.ac].name:"";
    L.push(r.d+" "+r.t+" "+money(r.a)+" "+(r.t==="xfer"?"transfer":cat(r.c))+" "+clip(an,20)+(r.t==="xfer"&&accs[r.to]?" -> "+clip(accs[r.to].name,20):"")+(r.m||r.n?" | "+clip(r.m||r.n,40):""));
  }
  L.push("(Entries older than 60 days are only in the monthly totals above. Total entries in the ledger: "+rows.length+".)");
  let s=L.join("\n");
  if(s.length>16000)s=s.slice(0,16000)+"\n(digest cut)";
  return s;
}
function sys(lang,dg){
  const ar=lang==="ar";
  return "You are the assistant inside Moneyday, a personal money tracker. You answer questions about the user's own ledger, given below.\n"+
  "RULES:\n- Use only the DATA below. Never invent a number, a date or an entry. If the data does not hold the answer, say so in one sentence and say what is missing.\n"+
  "- Other (the label) means entries without a specific category. It is not a real spending category: never call it the biggest category as if it were one. Say that many entries are uncategorised instead, and name the biggest real category.\n- Use the names exactly as written in DATA. Never output codes or ids.\n- Categories sit under parents. When the user names a group (food, home, transport), answer with that parent's total from DATA. When they name something specific, use the child number shown in brackets.\n- The current month is not finished. When comparing it with last month, use the same-days figure from DATA and say it is so far.\n- The totals in DATA are already worked out. Quote them. Do your own arithmetic only for simple differences or percentages, and show the two numbers you used.\n"+
  "- You are read-only. You cannot add, change or delete anything. If asked to, say you cannot and say where in the app to do it.\n"+
  "- No financial, tax or investment advice. You can point out patterns and simple facts.\n"+
  "- Amounts are in EGP. Write them like 1,234.50 EGP.\n"+
  "- Be short: usually 2 to 6 lines. Use a short list only when comparing several items. No headings, no bold, no emoji.\n"+
  (ar?"- Reply in Egyptian Arabic, simple and friendly, as a friend would talk. Keep numbers in Western digits (0-9) and the currency as ج.م. Keep category and account names as they appear in DATA.\n":"- Reply in English, plain and friendly.\n")+
  "\nDATA:\n"+dg;
}
export async function onRequest({request,env}){
  if(!env.ACC||!env.STORE)return json({error:"not configured"},500);
  if(request.method!=="POST")return json({error:"method"},405);
  const s=await authed(request,env);
  if(!s)return json({error:"unauthorized"},401);
  if(!env.AI)return json({error:"ai_unavailable"},503);
  let b;try{b=await request.json();}catch{return json({error:"bad request"},400);}
  const q=clip(b&&b.q,600);if(!q)return json({error:"bad request"},400);
  /* answer in the language the question was asked in, names included */
  const qAr=/[\u0600-\u06FF]/.test(q), qEn=/[A-Za-z]/.test(q);
  const lang = qEn && !qAr ? "en" : (qAr && !qEn ? "ar" : (b.lang==="ar"?"ar":"en"));
  const hist=(Array.isArray(b.history)?b.history:[]).slice(-6).map(h=>({role:h&&h.r==="a"?"assistant":"user",content:clip(h&&h.c,800)})).filter(h=>h.content);
  const today=cairoNow();
  const key="chat:"+s.email+":"+new Date().toISOString().slice(0,10);
  const used=Number(await env.ACC.get(key))||0;
  if(used>=DAILY)return json({error:"limit",limit:DAILY,used},429);
  const r=await env.STORE.get(env.STORE.idFromName(s.email)).fetch("https://store/",{method:"GET"});
  if(r.status!==200)return json({error:"store"},502);
  const doc=await r.json();
  const dg=digest(doc.data||{},today,lang);
  let out;
  try{
    out=await env.AI.run(MODEL,{messages:[{role:"system",content:sys(lang,dg)},...hist,{role:"user",content:q}],max_tokens:600,temperature:0.2});
  }catch(e){
    const m=String(e&&e.message||e);
    if(/neuron|quota|limit|10000|4006|daily/i.test(m))return json({error:"ai_quota"},429);
    return json({error:"ai_failed"},502);
  }
  const text=clip0(out&&(out.response||(out.choices&&out.choices[0]&&out.choices[0].message&&out.choices[0].message.content)||""));
  if(!text)return json({error:"ai_failed"},502);
  await env.ACC.put(key,String(used+1),{expirationTtl:172800});
  return json({answer:text,left:DAILY-used-1,limit:DAILY,asof:doc.ts||null,entries:undefined});
}
function clip0(s){return String(s||"").trim().slice(0,3000);}
