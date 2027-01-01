/* PC-EASY: post-pilot repair. Build offline on exact reviewed sources.
   No deploy, no SQL, no customer data or credentials in output. */
'use strict';
const CACH='BINGO-CACH-30';
function pickCumbia(products, now=Date.now()){
 const group=products.filter(p=>p.product_code==='BINGO-CACH-30');
 if(group.length===0)return products;
 const active=p=>p.status==='active'&&Date.parse(p.expires_at)>now;
 const score=p=>!active(p)?0:p.device_ready===true?3:p.can_register===true?2:1;
 // When the server is still v16, keep all licenses visible; never guess authorization.
 if(group.some(p=>active(p)&&typeof p.device_ready!=='boolean'))return products;
 const sorted=group.slice().sort((a,b)=>score(b)-score(a)||(Date.parse(b.expires_at)||0)-(Date.parse(a.expires_at)||0)||String(a.license_id).localeCompare(String(b.license_id)));
 const selected={...sorted[0],license_count:group.length};
 let emitted=false;
 return products.flatMap(p=>p.product_code!==CACH?[p]:emitted?[]:(emitted=true,[selected]));
}
function build(src){
 const once=(s,a,b)=>{if(s.split(a).length!==2)throw Error('BASE DRIFT: '+a.slice(0,100));return s.replace(a,()=>b)};
 let delivery=src.delivery,downloads=src.downloads,activate=src.activate;
 // Use the existing server-side Cumbia guard and the transactional register RPC.
 delivery=once(delivery,'id,product_code,owner_email,activated_by_user_id,status,expires_at,activated_at,order_ref,device_limit',
 'id,product_code,owner_email,activated_by_user_id,status,expires_at,activated_at,order_ref,device_limit,activation_code');
 // Include ownership/archive metadata only in the private service query, not in the response.
 delivery=delivery.replaceAll('id,product_code,status,activated_at,expires_at,order_ref,activated_by_user_id,device_limit").eq(', 'id,product_code,status,activated_at,expires_at,order_ref,activated_by_user_id,device_limit,owner_email,first_user_id,archived_at").eq(');
 delivery=once(delivery,'if(allowed.has(l.product_code))set.set(l.id,l);','if(l.product_code==="BINGO-CACH-30"&&l.archived_at)continue;\n    if(allowed.has(l.product_code))set.set(l.id,l);');
 const oldReturn='return json({ok:true,products:licenseList.map(l=>({license_id:l.id,product_code:l.product_code,title:allowed.get(l.product_code).title,status:l.status,expires_at:l.expires_at,files:(files||[]).filter((f:any)=>f.product_code===l.product_code&&!privateGame(f))}))});';
 const newReturn='const rows=await Promise.all(licenseList.map(async l=>{const row:any={license_id:l.id,product_code:l.product_code,title:allowed.get(l.product_code).title,status:l.status,expires_at:l.expires_at,files:(files||[]).filter((f:any)=>f.product_code===l.product_code&&!privateGame(f))};\n'+
 '    if(l.product_code==="BINGO-CACH-30"&&l.status==="active"&&Date.parse(l.expires_at)>Date.now()){\n'+
 '     const device=clean(body.device_id,120);\n'+
 '     const {data:ok,error:ge}=await db.rpc("pc_cach_delivery",{p_id:l.id,p_uid:user.id,p_mail:email,p_device:device});if(ge)throw ge;\n'+
 '     const {count,error:ce}=await db.from("pc_license_devices").select("id",{head:true,count:"exact"}).eq("license_id",l.id);if(ce)throw ce;\n'+
 '     row.device_ready=ok===true;row.can_register=!!device&&!!user.email_confirmed_at&&l.activated_by_user_id===user.id&&String(l.owner_email||"").trim().toLowerCase()===email&&(!l.first_user_id||l.first_user_id===user.id)&&typeof count==="number"&&count<Number(l.device_limit)&&Number(l.device_limit)===2;\n'+
 '    }return row;}));return json({ok:true,products:rows});';
 delivery=once(delivery,oldReturn,newReturn);
 const oldGuard='const {data:guard,error:ge}=await db.rpc("pc_cach_delivery",{p_id:lic.id,p_uid:user.id,p_mail:email,p_device:clean(body.device_id,120)});\n    if(ge||!guard)return fail("Revisá tu dispositivo en Mi biblioteca.",403);';
 const newGuard='const device=clean(body.device_id,120);\n    const args={p_id:lic.id,p_uid:user.id,p_mail:email,p_device:device};\n    let {data:guard,error:ge}=await db.rpc("pc_cach_delivery",args);\n    if(ge)throw ge;\n    if(!guard&&device&&user.email_confirmed_at&&lic.activated_by_user_id===user.id&&String(lic.owner_email||"").trim().toLowerCase()===email&&Number(lic.device_limit)===2&&lic.activation_code){\n     const {error:reg}=await db.rpc("pc_cach_access",{...args,p_mode:"device",p_label:"Navegador de descarga",p_code:lic.activation_code,p_proof:lic.activation_code,p_target:null});\n     if(reg)return fail("No pudimos autorizar este dispositivo. Revisá tus dos dispositivos en Mi biblioteca.",403);\n     const checked=await db.rpc("pc_cach_delivery",args);guard=checked.data;ge=checked.error;\n    }\n    if(ge||!guard)return fail("Revisá tu dispositivo en Mi biblioteca.",403);';
 delivery=once(delivery,oldGuard,newGuard);
 downloads=once(downloads,'function render(products){','const CACH="BINGO-CACH-30";\n'+pickCumbia.toString().replace("===CACH","===CACH").replace("!==CACH","!==CACH")+'\nfunction render(products){\nproducts=pickCumbia(products);');
 downloads=once(downloads,'var buttons=!good?', 'var blocked=p.product_code==="BINGO-CACH-30"&&good&&p.device_ready===false&&p.can_register!==true;\nvar buttons=blocked?\'<p class="sub">Los dispositivos de esta licencia están ocupados o necesitan revisión. <a href="../portal-v2/?view=library">Administrá tus licencias en Mi biblioteca</a>.</p>\':!good?');
 downloads=once(downloads,'return \'<section class="card"><div class="header">','if(p.license_count>1)buttons+=\'<p class="sub">Mostramos la licencia más adecuada para este navegador. Tus demás licencias siguen disponibles en <a href="../portal-v2/?view=library">Mi biblioteca</a>.</p>\';\nreturn \'<section class="card"><div class="header">');
 downloads=once(downloads,'var result=await api({action:"me",device_id:localStorage.getItem("pc_device_id")||""});','var device=localStorage.getItem("pc_device_id");if(!device){device=crypto.randomUUID();localStorage.setItem("pc_device_id",device)}\nvar result=await api({action:"me",device_id:device});');
 // Automatic redeem only once per confirmed sign-in, in the original tab.
 // A failed request exposes the existing explicit confirmation as retry; no automatic retry loop.
 activate=once(activate,'let entry=JSON.parse(sessionStorage.getItem(\'pc01f\')||\'null\'),busy=false;','let entry=JSON.parse(sessionStorage.getItem(\'pc01f\')||\'null\'),busy=false,autoTried=null;');
 activate=once(activate,'function reset(){delete entry.email;','function reset(){autoTried=null;delete entry.email;');
 activate=once(activate,"$('confirm').hidden=false;$('change').hidden=false;\n}","$('confirm').hidden=false;$('change').hidden=false;\n if(autoTried!==s.user.last_sign_in_at){autoTried=s.user.last_sign_in_at;await redeem()}\n}");
 activate=once(activate,"$('confirm').onclick=async()=>{","async function redeem(){");
 // On success give printable buyers the direct download button; all other products keep the library link.
 activate=once(activate,"stop();$('title').textContent='¡Tu compra está activa!';","if(data.license.product_code==='BINGO-CACH-30'){$('go').href='../descargas/';$('go').textContent='Descargar mis cartones';}stop();$('title').textContent='¡Tu compra está activa!';");
 activate=once(activate,"}catch{$('error').textContent='No se pudo activar. Revisá tu cuenta o entrá a Mi biblioteca si ya usaste el enlace.';$('go').hidden=false}","}catch{$('error').textContent='No se pudo completar la activación. Tocá Activar mi compra para reintentar.';$('confirm').hidden=false;$('go').hidden=true}");
 activate=once(activate,"};\nif(!valid())invalid();else if(entry.email)","}\n$('confirm').onclick=redeem;\nif(!valid())invalid();else if(entry.email)");
 activate=once(activate,"'Abrí el enlace enviado a '+entry.email+' en este mismo navegador. Luego volvé a esta pestaña. Si no lo ves, revisá Spam.'","'Abrí el enlace enviado a '+entry.email+' en este mismo navegador. La compra se activará en esta pestaña al confirmar tu correo. Si no lo ves, revisá Spam.'");
 return {delivery,downloads,activate};
}
if(typeof module!=='undefined')module.exports={pickCumbia,build};
