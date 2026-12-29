// PC-EASY-01B candidate only. DO NOT DEPLOY until DB and legacy write paths are certified.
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
 // Fail closed even if accidentally deployed.
 if(Deno.env.get("PC_EASY_ENABLED")!=="true")return out(503,{ok:false,error:"Acceso rápido aún no habilitado."});
 try{
  const auth=req.headers.get("Authorization")||"";
  if(!auth.startsWith("Bearer "))return out(401,{ok:false});
  const url=Deno.env.get("SUPABASE_URL")!,anon=Deno.env.get("SUPABASE_ANON_KEY")!,service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const userClient=createClient(url,anon,{global:{headers:{Authorization:auth}},auth:{persistSession:false}});
  const {data:{user},error:authError}=await userClient.auth.getUser();
  if(authError||!user||user.is_anonymous||!user.email||!user.email_confirmed_at)return out(401,{ok:false,error:"Verificá tu correo para continuar."});
  const admin=createClient(url,service,{auth:{persistSession:false}});
  const body=await req.json();
  if(body.action!=="issue"&&body.action!=="redeem")return invalid();
  const quota=await admin.rpc("pc_easy_allow_attempt_candidate",{p_user_id:user.id,p_action:body.action});
  if(quota.error)return out(503,{ok:false,error:"Acceso rápido no disponible."});
  if(quota.data!==true)return out(429,{ok:false,error:"Demasiados intentos. Probá más tarde."});
  if(body.action==="issue"){
   const owner=Deno.env.get("PC_EASY_ADMIN_EMAIL")?.trim().toLowerCase();
   if(!owner||user.email.toLowerCase()!==owner)return out(403,{ok:false});
   if(body.sale_verified!==true||typeof body.license_id!=="string"||!(/^[0-9a-f-]{36}$/i.test(body.license_id)))return invalid();
   // Operator attestation is not independent ML payment verification; do not automate issuing.
   const t=token(),expires=new Date(Date.now()+7*86400000).toISOString();
   const {error}=await admin.rpc("pc_easy_issue_candidate",{p_license_id:body.license_id,p_token_hash:await hash(t),p_expires_at:expires});
   if(error)return invalid();
   return out(200,{ok:true,url:origin+"/expediente/portal-v2/#claim="+t,expires_at:expires});
  }
  if(body.action==="redeem"){
   if(typeof body.token!=="string"||!(/^[A-Za-z0-9_-]{43}$/.test(body.token))||typeof body.device_id!=="string"||body.device_id.length>120||!body.device_id.trim())return invalid();
   // Required before enabling flag: shared row locks across ALL legacy routes,
   // distributed abuse controls and independent concurrency tests.
   const {data,error}=await admin.rpc("pc_easy_redeem_candidate",{p_token_hash:await hash(body.token),p_user_id:user.id,p_email:user.email,p_device_id:body.device_id,p_label:String(body.device_label||"").slice(0,160),p_activation_code:code()});
   if(error)return invalid();
   return out(200,{ok:true,license:data});
  }
  return invalid();
 }catch{return invalid();}
});
