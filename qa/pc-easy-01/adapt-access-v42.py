"""Generate the isolated candidate from the authenticated v42 export. Never deploy automatically."""
import hashlib,sys
from pathlib import Path
src=Path(sys.argv[1]).read_bytes()
if hashlib.sha256(src).hexdigest()!='c222e058dc3f1fe156182ea4e410454a5534d3c9425cbf31e663a8c7802d07e9':
    raise SystemExit('Unexpected access source. Review changes before adapting.')
s=src.decode()
a=s.index('    const registerDevice=')
b=s.index('    if(action==="activate")',a)
s=s[:a]+'''    const atomic=async(lic:any,mode:"device"|"owned"|"purchase")=>{
      if(!user.email_confirmed_at||!deviceId||String(body.device_id).trim().length>120)
        throw Error("Verificá tu correo y dispositivo.");
      const proof=mode==="device"?norm(body.activation_code):mode==="purchase"?lic.license_key:null;
      const {data,error}=await admin.rpc("pc_easy_redeem_candidate",{
        p_mode:mode,p_id:lic.id,p_product:lic.product_code,p_proof:proof,p_token_hash:null,
        p_user_id:user.id,p_email:email,p_device_id:deviceId,p_label:label,
        p_activation_code:lic.activation_code||await uniqueActivation(admin)
      });
      if(error||!data) throw Error(error?.message==="Límite de dispositivos alcanzado"
        ?"Alcanzaste el límite de dispositivos. Liberá uno desde Mi biblioteca."
        :"No pudimos validar tu compra. Revisá la cuenta y la vigencia.");
      return data;
    };
    const finishActivation=(lic:any)=>atomic(lic,action==="activate_owned"?"owned":"purchase");
'''+s[b:]
a=s.index('await registerDevice(lic);')
b=s.index('entitlement:',a)
s=s[:a]+'''const current=await atomic(lic,"device");return json({ok:true,license:{...publicLicense(current),devices_used:current.devices_used,'''+s[b:]
s=s.replace('lic.activated_by_user_id===user.id || String(lic.owner_email','lic.activated_by_user_id ? lic.activated_by_user_id===user.id : String(lic.owner_email')
with Path(sys.argv[2]).open('x') as target:
    target.write(s)
