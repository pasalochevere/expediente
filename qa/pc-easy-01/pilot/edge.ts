import {createClient} from "https://esm.sh/@supabase/supabase-js@2.49.4";
const admin=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,{auth:{autoRefreshToken:false,persistSession:false}});
const headers={"cache-control":"private,no-store","content-type":"application/json"};
const fail=(status=403)=>new Response(JSON.stringify({error:status===409?"limit":"denied"}),{status,headers});
Deno.serve(async req=>{
 try{
  if(req.method!=="POST")return fail(405);
  const {op,dev,mail,proof}=await req.json();
  if(!["status","activate","color","eco","game"].includes(op)||!(/^[a-f0-9]{64}$/.test(proof))||!(/^[a-f0-9]{64}$/.test(dev)))return fail();
  const params={proof_key:proof,dev};
  const {data:id,error:ie}=await admin.rpc("pc_easy01e_server",{...params,op:"identity"});
  if(ie||!id||id.mail!==mail)return fail();
  const {data:{user},error:ue}=await admin.auth.admin.getUserById(id.uid);
  if(ue||!user?.email_confirmed_at||user.is_anonymous||user.email?.toLowerCase()!==mail||user.id!==id.uid)return fail();
  const {data,error}=await admin.rpc("pc_easy01e_server",{...params,op,verified_uid:user.id});
  if(error||!data)return fail(error?.message==="Límite de dispositivos alcanzado"?409:403);
  if(op==="color"||op==="eco"){
   const name="BINGO-CACH-30_"+(op==="color"?"COLOR":"BN")+"_V4_1.pdf";
   const {data:a,error:e}=await admin.from("pc_digital_assets").select("object_path,file_size").eq("enabled",true).eq("product_code","BINGO-CACH-30").eq("file_name",name).single();
   if(e||!a||!/^BINGO-CACH-30\/[0-9a-f-]{36}\//.test(a.object_path)||!a.object_path.endsWith("/"+name))return fail();
   const {data:file,error:err}=await admin.storage.from("pc-digital-private").download(a.object_path);
   if(err||!file||file.size!==a.file_size||await file.slice(0,5).text()!=="%PDF-")return fail(502);
   return new Response(file,{headers:{...headers,"content-type":"application/pdf","content-disposition":"attachment; filename="+name}});
  }
  return new Response(JSON.stringify(data),{headers});
 }catch{return fail(502)}
});
