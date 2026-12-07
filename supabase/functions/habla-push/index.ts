// Habla push: RFC 8291 (aes128gcm) + RFC 8292 VAPID, no third-party packages.
const ORIGIN='https://rothstein37.github.io',APP=ORIGIN+'/Habla/';
const cors={'Access-Control-Allow-Origin':ORIGIN,'Access-Control-Allow-Headers':'apikey, authorization, content-type, x-client-info','Access-Control-Allow-Methods':'POST, OPTIONS','Cache-Control':'no-store','Vary':'Origin'};
const env=k=>Deno.env.get(k)||'';
const fromMap=k=>{try{const a=JSON.parse(env(k)||'{}');return a.default||Object.values(a)[0]||'';}catch{return '';}};
const url=env('SUPABASE_URL').replace(/\/$/,'');
const service=env('SUPABASE_SERVICE_ROLE_KEY')||fromMap('SUPABASE_SECRET_KEYS'),pub=fromMap('SUPABASE_PUBLISHABLE_KEYS')||env('SUPABASE_ANON_KEY');
const reply=(body,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,'Content-Type':'application/json'}});
class Fail extends Error{constructor(status,message){super(message);this.status=status;}}
const fail=(status,msg)=>{throw new Fail(status,msg);};
const eq=x=>'eq.'+x;
async function request(path,{method='GET',body,token,admin=true,prefer}={}){
 const key=admin?service:pub;if(!url||!key)fail(503,'שירות לא זמין.');
 const headers={'apikey':key,'Accept':'application/json','Content-Type':'application/json'};
 if(token)headers.Authorization='Bearer '+token;else if(key.startsWith('eyJ'))headers.Authorization='Bearer '+key;
 if(prefer)headers.Prefer=prefer;
 const r=await fetch(url+path,{method,headers,...(body===undefined?{}:{body:JSON.stringify(body)}),signal:AbortSignal.timeout(12000)});
 const data=await r.json().catch(()=>null);if(!r.ok)fail(r.status,'שירות החשבון אינו זמין.');return data;
}
const db=(table,params={},method='GET',body,prefer='return=representation')=>request('/rest/v1/'+table+'?'+new URLSearchParams(params),{method,body,prefer});
const encode=new TextEncoder();
const bytes=s=>encode.encode(s);
function concat(...parts){const b=new Uint8Array(parts.reduce((n,x)=>n+x.length,0));let i=0;for(const p of parts){b.set(p,i);i+=p.length;}return b;}
function b64(x){return btoa(String.fromCharCode(...new Uint8Array(x))).replace(/\+/g,'-').replace(/\//g,'_').replace(/=+$/,'');}
function un64(x){if(typeof x!=='string'||!/^[A-Za-z0-9_-]+$/.test(x)||x.length>300)throw new Error('Invalid key');return Uint8Array.from(atob(x.replace(/-/g,'+').replace(/_/g,'/')+'='.repeat((4-x.length%4)%4)),s=>s.charCodeAt(0));}
async function hkdf(secret,salt,info,size){const k=await crypto.subtle.importKey('raw',secret,'HKDF',false,['deriveBits']);return new Uint8Array(await crypto.subtle.deriveBits({name:'HKDF',hash:'SHA-256',salt,info},k,size*8));}
async function encrypt(payload,p256dh,auth){
 const ua=un64(p256dh),authSecret=un64(auth);
 const client=await crypto.subtle.importKey('raw',ua,{name:'ECDH',namedCurve:'P-256'},false,[]);
 const ephemeral=await crypto.subtle.generateKey({name:'ECDH',namedCurve:'P-256'},true,['deriveBits']);
 const sender=new Uint8Array(await crypto.subtle.exportKey('raw',ephemeral.publicKey));
 const shared=new Uint8Array(await crypto.subtle.deriveBits({name:'ECDH',public:client},ephemeral.privateKey,256));
 const ikm=await hkdf(shared,authSecret,concat(bytes('WebPush: info\0'),ua,sender),32);
 const salt=crypto.getRandomValues(new Uint8Array(16));
 const cek=await hkdf(ikm,salt,bytes('Content-Encoding: aes128gcm\0'),16),nonce=await hkdf(ikm,salt,bytes('Content-Encoding: nonce\0'),12);
 const key=await crypto.subtle.importKey('raw',cek,{name:'AES-GCM'},false,['encrypt']);
 const encrypted=new Uint8Array(await crypto.subtle.encrypt({name:'AES-GCM',iv:nonce,tagLength:128},key,concat(bytes(payload),new Uint8Array([2]))));
 const rs=new Uint8Array(4);new DataView(rs.buffer).setUint32(0,4096);
 return concat(salt,rs,new Uint8Array([sender.length]),sender,encrypted);
}
function endpointURL(s){
 try{const u=new URL(s),h=u.hostname.toLowerCase();if(u.protocol!=='https:'||u.username||u.password||u.port||u.hash||s.length>2048)return null;
 if(h==='fcm.googleapis.com'||h==='updates.push.services.mozilla.com'||h==='push.services.mozilla.com'||h.endsWith('.push.apple.com')||h==='web.push.apple.com'||h.endsWith('.notify.windows.com')||h.endsWith('.push.microsoft.com'))return u;
 }catch{}return null;
}
async function config(){
 let c=(await db('habla_push_config',{id:'eq.1',select:'job_token,public_key,private_key'}))[0];if(!c)fail(503,'שירות לא זמין.');
 if(!c.public_key){
  const kp=await crypto.subtle.generateKey({name:'ECDSA',namedCurve:'P-256'},true,['sign','verify']);
  const public_key=b64(await crypto.subtle.exportKey('raw',kp.publicKey)),private_key=JSON.stringify(await crypto.subtle.exportKey('jwk',kp.privateKey));
  await db('habla_push_config',{id:'eq.1',public_key:'is.null'},'PATCH',{public_key,private_key});
  c=(await db('habla_push_config',{id:'eq.1',select:'job_token,public_key,private_key'}))[0];
 }
 return c;
}
async function sendPush(s,c,title,body){
 const u=endpointURL(s.endpoint);if(!u)throw new Error('Invalid endpoint');
 const key=await crypto.subtle.importKey('jwk',JSON.parse(c.private_key),{name:'ECDSA',namedCurve:'P-256'},false,['sign']);
 const claims={aud:u.origin,exp:Math.floor(Date.now()/1000)+6*3600,sub:APP};
 const token=b64(bytes(JSON.stringify({typ:'JWT',alg:'ES256'})))+'.'+b64(bytes(JSON.stringify(claims)));
 const sig=new Uint8Array(await crypto.subtle.sign({name:'ECDSA',hash:'SHA-256'},key,bytes(token)));
 if(sig.length!==64)throw new Error('Unexpected signature');
 const encrypted=await encrypt(JSON.stringify({title,body}),s.p256dh,s.auth_key);
 return await fetch(u.href,{method:'POST',headers:{'Authorization':'vapid t='+token+'.'+b64(sig)+', k='+c.public_key,'Content-Encoding':'aes128gcm','Content-Type':'application/octet-stream','TTL':'14400','Urgency':'normal','Topic':'habla_daily'},body:encrypted,redirect:'error',signal:AbortSignal.timeout(10000)});
}
const day=()=>new Intl.DateTimeFormat('sv-SE',{timeZone:'Asia/Jerusalem',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date());
const hour=()=>new Intl.DateTimeFormat('en-GB',{timeZone:'Asia/Jerusalem',hour:'2-digit',hourCycle:'h23'}).format(new Date());
async function member(req){
 const token=(req.headers.get('Authorization')||'').replace(/^Bearer\s+/i,'');if(!token||token.length>10000)fail(401,'יש להתחבר.');
 let u;try{u=await request('/auth/v1/user',{admin:false,token});}catch{fail(401,'יש להתחבר מחדש.');}
 if(!u?.id||u.is_anonymous)fail(401,'יש להתחבר.');
 const m=(await db('habla_members',{user_id:eq(u.id),enabled:'eq.true',select:'user_id,progress_epoch',limit:'1'}))[0];if(!m)fail(403,'החשבון אינו מורשה.');return m;
}
function sameSecret(a,b){if(typeof a!=='string'||typeof b!=='string'||a.length!==b.length||a.length!==64)return false;let d=0;for(let i=0;i<a.length;i++)d|=a.charCodeAt(i)^b.charCodeAt(i);return d===0;}
Deno.serve(async req=>{
 if(req.method==='OPTIONS')return new Response(null,{status:204,headers:cors});
 if(req.method!=='POST')return reply({error:'POST required'},405);
 if(req.headers.get('Origin')&&req.headers.get('Origin')!==ORIGIN)return reply({error:'Origin not allowed'},403);
 try{
  const raw=await req.text();if(raw.length>8192)fail(413,'בקשה גדולה מדי.');let b;try{b=JSON.parse(raw);}catch{fail(400,'בקשה לא תקינה.');}
  if(b?.action==='health')return reply({ok:true,version:'1.7.1'});
  if(b?.action==='run'||b?.action==='initialize'){
   const t=(await db('habla_push_config',{id:'eq.1',select:'job_token'}))[0];
   if(!sameSecret(req.headers.get('x-habla-job'),t?.job_token))fail(403,'Forbidden');
   const c=await config();if(b.action==='initialize'||hour()!=='20')return reply({ready:!!c.public_key,sent:0});
   const rows=await db('habla_push_due',{select:'user_id,endpoint,p256dh,auth_key,reminder_day',limit:'100'});
   let sent=0,failed=0;
   for(const s of rows){
    const claimed=await db('habla_reminder_deliveries',{on_conflict:'user_id,reminder_day'},'POST',{user_id:s.user_id,reminder_day:s.reminder_day,status:'claimed'},'resolution=ignore-duplicates,return=representation');
    if(!claimed?.length)continue;
    let status='failed';
    try{
     // Recheck activity after claiming, to avoid reminding users who just opened the app.
     const activity=await db('habla_learning_events',{user_id:eq(s.user_id),event_type:'in.(app_visit,attempt,session,study_segment)',occurred_at:'gte.'+new Date(Date.now()-26*3600000).toISOString(),select:'occurred_at',limit:'1000'});
     const visited=activity.some(e=>new Intl.DateTimeFormat('sv-SE',{timeZone:'Asia/Jerusalem',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date(e.occurred_at))===s.reminder_day);
     const enabled=(await db('habla_members',{user_id:eq(s.user_id),enabled:'eq.true',select:'user_id',limit:'1'})).length>0;
     if(visited||!enabled){await db('habla_reminder_deliveries',{user_id:eq(s.user_id),reminder_day:eq(s.reminder_day)},'DELETE');continue;}
     const r=await sendPush(s,c,'¡Hola! הגיע הזמן לספרדית 🇦🇷','עדיין לא נכנסת היום ל־Habla. גם חמש דקות של תרגול יעשו את ההבדל!');
     if(r.ok){status='sent';sent++;}
     else if(r.status===404||r.status===410){status='expired';await db('habla_push_subscriptions',{endpoint:eq(s.endpoint),user_id:eq(s.user_id)},'DELETE');failed++;}
     else failed++;
    }catch{failed++;}
    await db('habla_reminder_deliveries',{user_id:eq(s.user_id),reminder_day:eq(s.reminder_day)},'PATCH',{status});
   }
   return reply({ready:true,sent,failed});
  }
  const m=await member(req);
  if(b?.action==='key'){const c=await config();return reply({public_key:c.public_key});}
  if(b?.action==='subscribe'){
   const s=b.subscription,endpoint=s?.endpoint,p256dh=s?.keys?.p256dh,auth_key=s?.keys?.auth;
   if(typeof endpoint!=='string'||!endpointURL(endpoint))fail(400,'שירות התראות זה אינו נתמך.');
   try{if(un64(p256dh).length!==65||un64(auth_key).length!==16)throw new Error();await crypto.subtle.importKey('raw',un64(p256dh),{name:'ECDH',namedCurve:'P-256'},false,[]);}catch{fail(400,'מפתחות ההתראה אינם תקינים.');}
   await db('habla_push_subscriptions',{on_conflict:'endpoint'},'POST',{endpoint,user_id:m.user_id,p256dh,auth_key,updated_at:new Date().toISOString()},'resolution=merge-duplicates,return=minimal');
   await db('habla_learning_events',{on_conflict:'user_id,event_id'},'POST',{user_id:m.user_id,event_id:'visit:'+day(),event_type:'app_visit',occurred_at:new Date().toISOString(),payload:{day:day(),progress_epoch:m.progress_epoch}},'resolution=ignore-duplicates,return=minimal');
   return reply({ok:true});
  }
  if(b?.action==='unsubscribe'){if(typeof b.endpoint!=='string'||!endpointURL(b.endpoint))fail(400,'בקשה לא תקינה.');await db('habla_push_subscriptions',{endpoint:eq(b.endpoint),user_id:eq(m.user_id)},'DELETE');return reply({ok:true});}
  fail(400,'פעולה לא מוכרת.');
 }catch(e){return reply({error:e instanceof Fail?e.message:'לא ניתן להשלים את הפעולה.'},e instanceof Fail?Math.max(400,Math.min(599,e.status)):500);}
});