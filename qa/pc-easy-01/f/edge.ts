import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.4";
const origin="https://pasalochevere.github.io";
const headers={"Access-Control-Allow-Origin":origin,"Access-Control-Allow-Headers":"authorization, apikey, x-client-info, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Content-Type":"application/json","Cache-Control":"no-store","Referrer-Policy":"no-referrer"};
const out=(status:number,body:unknown)=>new Response(JSON.stringify(body),{status,headers});
const hash=async(t:string)=>Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",new TextEncoder().encode(t))),b=>b.toString(16).padStart(2,"0")).join("");
const token=()=>btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32)))).replace(/=/g,"").replace(/\+/g,"-").replace(/\//g,"_");
const code=()=>{const alphabet="ABCDEFGHJKLMNPQRSTUVWXYZ23456789";const bytes=crypto.getRandomValues(new Uint8Array(8));const s=Array.from(bytes,b=>alphabet[b%32]).join("");return "PC-"+s.slice(0,4)+"-"+s.slice(4);};
const invalid=()=>out(400,{ok:false,error:"No se pudo procesar el acceso. Revisá el enlace o pedí ayuda."});
Deno.serve(async req=>{
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers});
 if(req.method!=="POST")return out(405,{ok:false});
 if(req.headers.get("origin")!==origin)return invalid();
 try{
  const url=Deno.env.get("SUPABASE_URL")!,anon=Deno.env.get("SUPABASE_ANON_KEY")!;
  const opts={auth:{persistSession:false,autoRefreshToken:false}};
  const admin=createClient(url,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,opts);
  const body=await req.json(),op=body.action;
  if(!["issue","redeem","mail","can_issue"].includes(op))return invalid();
  const issue=op==="issue"||op==="can_issue";
  if(issue?!/^[0-9a-f-]{36}$/i.test(body.license_id):!/^[A-Za-z0-9_-]{43}$/.test(body.token))return invalid();
  const raw=issue?token():body.token,digest=await hash(raw);
  if(op==="mail"){
   const mail=String(body.email||"").trim().toLowerCase();
   if(mail.length>254||!/^\S+@\S+\.\S+$/.test(mail))return invalid();
   const {data:yes,error}=await admin.rpc("pc_easy01f_mail",{p_hash:digest,p_mail:mail});
   if(error||!yes)return invalid();
   const {error:send}=await createClient(url,anon,opts).auth.signInWithOtp({email:mail,options:{emailRedirectTo:origin+"/expediente/portal-v2/",shouldCreateUser:Deno.env.get("PC_EASY_ALLOW_SIGNUP")==="true"}});
   if(send)return out(send.status===429?429:400,{ok:false});
   return out(200,{ok:true});
  }
  const jwt=(req.headers.get("Authorization")||"").replace(/^Bearer /,"");
  const {data:{user},error:authError}=await admin.auth.getUser(jwt);
  if(authError||!user||user.is_anonymous||!user.email_confirmed_at||!user.email)return invalid();
  const sid=JSON.parse(atob(jwt.split(".")[1].replace(/-/g,"+").replace(/_/g,"/"))).session_id;
  if(!sid)return invalid();
  if(op==="issue"&&body.sale_verified!==true)return invalid();
  const device=String(body.device_id||"").trim();
  if(!issue&&(!device||device.length>120))return invalid();
  if(op!=="can_issue"){
   const quota=await admin.rpc("pc_easy01f_limit",{p_user_id:user.id,p_action:op});
   if(quota.error||!quota.data)return out(429,{ok:false});
  }
  const {data,error}=await admin.rpc("pc_easy01f_gate",{p_op:op,p_uid:user.id,p_session:sid,p_hash:digest,p_id:issue?body.license_id:null,p_device:device,p_label:String(body.label||"").slice(0,100),p_code:code()});
  if(error||!data)return invalid();
  if(op==="issue")return out(200,{ok:true,url:origin+"/expediente/activar/#claim="+raw,expires_at:data.expires_at});
  return out(200,{ok:true,license:data});
 }catch{return invalid()}
});
