// Habla account provisioning. No external packages; only Supabase's own API.
// Never log request bodies, tokens, passwords or invitation codes.
const origin='https://rothstein37.github.io';
const cors={'Access-Control-Allow-Origin':origin,'Access-Control-Allow-Headers':'apikey, authorization, content-type, x-client-info','Access-Control-Allow-Methods':'POST, OPTIONS','Vary':'Origin','Cache-Control':'no-store'};
const env=(name)=>Deno.env.get(name)||'';
const fromMap=(name)=>{try{const m=JSON.parse(env(name)||'{}');return m.default||Object.values(m)[0]||'';}catch{return '';}};
const url=env('SUPABASE_URL').replace(/\/$/,'');
const privileged=env('SUPABASE_SERVICE_ROLE_KEY')||fromMap('SUPABASE_SECRET_KEYS');
const publish=fromMap('SUPABASE_PUBLISHABLE_KEYS')||env('SUPABASE_ANON_KEY');
class Failure extends Error{constructor(status,message){super(message);this.status=status;}}
const fail=(status,msg)=>{throw new Failure(status,msg);};
const reply=(body,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,'Content-Type':'application/json'}});
const clean=x=>typeof x==='string'?x.normalize('NFC').trim().replace(/\s+/g,' '):'';
const key=x=>clean(x).toLowerCase();
const levels=['A0','A1','A2','B1','B2'];
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const hex=b=>Array.from(new Uint8Array(b),v=>v.toString(16).padStart(2,'0')).join('');
const digest=async s=>hex(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(s)));
const code=()=>hex(crypto.getRandomValues(new Uint8Array(16)));
const eq=(v)=>'eq.'+v;
function path(table,params={}){return '/rest/v1/'+table+'?'+new URLSearchParams(params);}
function db(table,params={},method='GET',body=undefined,prefer='return=representation'){return call(path(table,params),{method,body,admin:true,prefer});}
async function call(route,opt={}){
 const api=opt.admin?privileged:publish;
 if(!url||!api)fail(503,'השירות אינו זמין כרגע.');
 const headers={'apikey':api,'Content-Type':'application/json','Accept':'application/json'};
 if(opt.token)headers.Authorization='Bearer '+opt.token;
 else if(api.startsWith('eyJ'))headers.Authorization='Bearer '+api;
 if(opt.prefer)headers.Prefer=opt.prefer;
 let r;
 try{r=await fetch(url+route,{method:opt.method||'GET',headers,...(opt.body!==undefined?{body:JSON.stringify(opt.body)}:{}),signal:AbortSignal.timeout(18000)});}
 catch{fail(503,'שירות החשבונות אינו זמין כרגע.');}
 const data=await r.json().catch(()=>null);
 if(!r.ok){const e=new Failure(r.status,'שגיאה בביצוע הפעולה.');e.remote=true;throw e;}
 return data;
}
async function memberByName(name){return (await db('habla_members',{login_key:eq(key(name)),select:'user_id,display_name,member_role,enabled,initial_level,auth_email',limit:'1'}))[0];}
async function login(email,password){
 try{const s=await call('/auth/v1/token?grant_type=password',{method:'POST',body:{email,password}});
 if(!s?.access_token||!s?.refresh_token||!s?.user?.id)fail(401,'שם המשתמש או הסיסמה אינם נכונים.');
 return {access_token:s.access_token,refresh_token:s.refresh_token,expires_at:s.expires_at||Math.floor(Date.now()/1000)+s.expires_in,user_id:s.user.id};
 }catch(e){if(e.status===429)fail(429,'יותר מדי ניסיונות. נסה שוב מאוחר יותר.');if(e.status===503)throw e;fail(401,'שם המשתמש או הסיסמה אינם נכונים.');}
}
async function admin(req){
 const token=(req.headers.get('Authorization')||'').replace(/^Bearer\s+/i,'');
 if(!token||token.length>10000)fail(401,'נדרשת כניסה לחשבון.');
 let u;try{u=await call('/auth/v1/user',{token});}catch{fail(401,'נדרשת כניסה מחדש.');}
 if(!u?.id||!uuid.test(u.id)||u.is_anonymous)fail(401,'נדרשת כניסה לחשבון.');
 const m=(await db('habla_members',{user_id:eq(u.id),select:'user_id,member_role,enabled',limit:'1'}))[0];
 if(!m?.enabled||m.member_role!=='admin')fail(403,'הפעולה מיועדת למנהל בלבד.');
 return m;
}
async function release(inv,claim){try{await db('habla_invites',{code_hash:eq(inv.code_hash),claim_id:eq(claim)},'PATCH',{used_at:null,claim_id:null,provision_email:null});}catch{}}
async function redeem(b){
 const raw=typeof b.code==='string'?b.code.trim().toLowerCase().replace(/-/g,''):'';
 const pass=b.password;
 if(!/^[0-9a-f]{32}$/.test(raw)||typeof pass!=='string'||pass.length<10||pass.length>128)fail(400,'הזן קוד הזמנה וסיסמה באורך 10 תווים לפחות.');
 const hash=await digest(raw),claim=crypto.randomUUID(),now=new Date().toISOString();
 const rows=await db('habla_invites',{code_hash:eq(hash),used_at:'is.null',expires_at:'gt.'+now},'PATCH',{used_at:now,claim_id:claim});
 if(!Array.isArray(rows)||rows.length!==1)fail(400,'קוד ההזמנה אינו תקף, פג תוקף או כבר נוצל.');
 const inv=rows[0];let authId=null,memberCreated=false,email='';
 try{
  if(inv.purpose==='reset'){
   const m=(await db('habla_members',{user_id:eq(inv.target_user_id),select:'auth_email,enabled,member_role'}))[0];
   if(!m?.enabled||m.member_role!=='learner'||!m.auth_email)fail(403,'החשבון אינו זמין.');
   email=m.auth_email;
   await call('/auth/v1/admin/users/'+inv.target_user_id,{method:'PUT',admin:true,body:{password:pass}});
  }else{
   if(await memberByName(inv.display_name))fail(409,'כבר קיים חשבון בשם זה.');
   if(inv.member_role==='admin'&&(await db('habla_members',{member_role:'eq.admin',select:'user_id',limit:'1'})).length)fail(409,'כבר קיים מנהל.');
   email='u-'+crypto.randomUUID()+'@habla.example.com';
   const reserved=await db('habla_invites',{code_hash:eq(inv.code_hash),claim_id:eq(claim)},'PATCH',{provision_email:email});if(reserved?.length!==1)fail(409,'ההזמנה אינה תקפה.');
   const u=await call('/auth/v1/admin/users',{method:'POST',admin:true,body:{email,password:pass,email_confirm:true,app_metadata:{habla_invite_claim:claim}}});
   authId=u?.id||u?.user?.id;
   if(!authId||!uuid.test(authId))fail(500,'לא ניתן היה ליצור חשבון.');
   await db('habla_members',{},'POST',{user_id:authId,display_name:inv.display_name,login_key:inv.login_key,auth_email:email,member_role:inv.member_role,initial_level:inv.initial_level,enabled:true});
   memberCreated=true;
  }
 }catch(e){
  // On a timeout after creating the membership, do not delete a possibly successful account.
  if(authId&&!memberCreated){try{const m=(await db('habla_members',{user_id:eq(authId),select:'user_id'}))[0];if(!m){await call('/auth/v1/admin/users/'+authId,{method:'DELETE',admin:true});await release(inv,claim);}else memberCreated=true;}catch{}}
  else if(!authId&&inv.purpose==='create'&&e.status!==503)await release(inv,claim);
  if(memberCreated)return {created:true,display_name:inv.display_name,session:null};
  if(e instanceof Failure)throw e;fail(500,'לא ניתן היה להשלים את ההרשמה.');
 }
 try{return {created:true,display_name:inv.display_name,session:await login(email,pass)};}
 catch{return {created:true,display_name:inv.display_name,session:null};}
}
Deno.serve(async req=>{
 if(req.method==='OPTIONS')return new Response(null,{status:204,headers:cors});
 if(req.method!=='POST')return reply({error:'POST required'},405);
 const incoming=req.headers.get('Origin');if(incoming&&incoming!==origin)return reply({error:'Origin not allowed'},403);
 if(Number(req.headers.get('content-length')||0)>8192)return reply({error:'Invalid request'},413);
 try{
  const raw=await req.text();if(raw.length>8192)fail(413,'בקשה גדולה מדי.');
  let b;try{b=JSON.parse(raw);}catch{fail(400,'בקשה לא תקינה.');}
  if(!b||typeof b!=='object'||Array.isArray(b))fail(400,'בקשה לא תקינה.');
  if(b.action==='health')return reply({ok:true,version:'1.7.0'});
  if(b.action==='login'){
   const name=clean(b.name),pass=b.password;
   if(!name||name.length>35||typeof pass!=='string'||pass.length>128||!pass)fail(400,'יש להזין שם וסיסמה.');
   const m=await memberByName(name);
   // Unknown names get a password request to an impossible random alias too, to reduce enumeration.
   const s=await login(m?.enabled&&m.auth_email?m.auth_email:'missing-'+crypto.randomUUID()+'@habla.example.com',pass);
   if(!m?.enabled||s.user_id!==m.user_id)fail(401,'שם המשתמש או הסיסמה אינם נכונים.');
   return reply({session:s});
  }
  if(b.action==='redeem')return reply(await redeem(b));
  const actor=await admin(req);
  if(b.action==='roster'){
   const members=await db('habla_members',{select:'user_id,display_name,member_role,initial_level,enabled,created_at',order:'created_at.asc'});
   const invites=await db('habla_invites',{select:'display_name,purpose,expires_at,created_at',used_at:'is.null',expires_at:'gt.'+new Date().toISOString(),order:'created_at.desc'});
   return reply({members,invites});
  }
  if(b.action==='invite'||b.action==='reset'){
   let name=clean(b.name),level=b.level,target=null;
   if(b.action==='reset'){
    if(!uuid.test(b.user_id||''))fail(400,'חשבון לא תקין.');
    target=(await db('habla_members',{user_id:eq(b.user_id),select:'user_id,display_name,member_role,enabled,initial_level'}))[0];
    if(!target?.enabled||target.member_role!=='learner')fail(403,'ניתן לאפס רק חשבון לומד פעיל.');
    name=target.display_name;level=target.initial_level;
   }else if(!name||name.length>35||!levels.includes(level)||/[\x00-\x1f<>]/.test(name))fail(400,'הזן שם מדויק ובחר רמה.');
   if(!target&&await memberByName(name))fail(409,'השם כבר קיים.');
   const purpose=target?'reset':'create',created=code(),now=new Date().toISOString(),expiry=new Date(Date.now()+7*86400000).toISOString();
   await db('habla_invites',{login_key:eq(key(name)),purpose:eq(purpose),used_at:'is.null',member_role:'eq.learner'},'PATCH',{used_at:now});
   await db('habla_invites',{},'POST',{code_hash:await digest(created),display_name:name,login_key:key(name),member_role:'learner',initial_level:level,purpose,target_user_id:target?.user_id||null,created_by:actor.user_id,expires_at:expiry});
   return reply({code:created,display_name:name,expires_at:expiry});
  }
  if(b.action==='enabled'){
   if(!uuid.test(b.user_id||'')||typeof b.enabled!=='boolean')fail(400,'בקשה לא תקינה.');
   const rows=await db('habla_members',{user_id:eq(b.user_id),member_role:'eq.learner'},'PATCH',{enabled:b.enabled});
   if(!rows?.length)fail(403,'לא ניתן לשנות חשבון מנהל.');
   return reply({ok:true});
  }
  fail(400,'פעולה לא מוכרת.');
 }catch(e){return reply({error:e instanceof Failure?e.message:'לא ניתן להשלים את הפעולה.'},e instanceof Failure?Math.min(599,Math.max(400,e.status)):500);}
});