/* PC-EASY-01D candidate, not deployed. Uses existing portal auth and protected library. */
(()=>{
'use strict';
const key='pc_easy_input_v2';
let entry=window.pcEasyInput||null;delete window.pcEasyInput;
const valid=e=>e&&e.until>Date.now()&&((e.kind==='claim'&&/^[A-Za-z0-9_-]{43}$/.test(e.value))||(e.kind==='code'&&/^[A-Za-z0-9-]{8,100}$/.test(e.value)));
if(!valid(entry)){try{entry=JSON.parse(sessionStorage.getItem(key)||'null')}catch{}}
if(!valid(entry)){try{sessionStorage.removeItem(key)}catch{};return;}
let token=entry.value;const kind=entry.kind;
let busy=false,done=false;
const box=document.createElement('section');box.className='box';box.id='pcEasyBox';
const title=document.createElement('h2');title.textContent='Tu compra está lista';
const note=document.createElement('p');note.setAttribute('role','status');note.setAttribute('aria-live','polite');
const confirm=document.createElement('button');confirm.type='button';confirm.className='btn primary';confirm.textContent='ACTIVAR MI COMPRA';confirm.hidden=true;
const cancel=document.createElement('button');cancel.type='button';cancel.className='btn';cancel.textContent='Cancelar acceso rápido';
const change=document.createElement('button');change.type='button';change.className='btn';change.textContent='Usar otro correo';change.hidden=true;
const actions=document.createElement('div');actions.className='authrow';const enter=document.createElement('button');enter.type='button';enter.className='btn primary';enter.textContent='INGRESAR CON MI CORREO';
enter.onclick=()=>{if(typeof window.pcV50RequireEmail==='function')window.pcV50RequireEmail('library');else document.getElementById('email')?.focus()};
actions.append(enter,confirm,change,cancel);box.append(title,note,actions);box.style.cssText='max-width:680px;margin:16px auto;scroll-margin-top:12px';
const css=document.createElement('style');css.textContent='#pcEasyBox [hidden]{display:none!important} #pcEasyBox .authrow{display:flex;flex-wrap:wrap;gap:10px} #pcEasyBox button{white-space:normal}';box.append(css);
document.body.prepend(box);
function clear(){token=null;try{sessionStorage.removeItem(key)}catch{}}
let generation=0;
async function paint(){const current=++generation;if(done||busy)return;
 const {data:{session}}=await sb.auth.getSession();if(current!==generation||done||busy)return;
 const email=session?.user?.email;const logged=!!email&&!session.user.is_anonymous;
 enter.hidden=logged;confirm.hidden=!logged;change.hidden=!logged;
 note.textContent=logged?'Confirmá que esta es tu cuenta: '+email+'. La compra quedará vinculada a ella.':'Ingresá tu correo y abrí el enlace que recibas. Si el correo abre otra pestaña, volvé a abrir tu enlace de compra. No hace falta copiar el código.';
}
cancel.onclick=()=>{if(busy)return;clear();done=true;box.remove()};
change.onclick=async()=>{if(busy)return;busy=true;confirm.disabled=true;change.disabled=true;try{await sb.auth.signOut();}finally{busy=false;confirm.disabled=false;change.disabled=false;paint()}};
confirm.onclick=async()=>{if(busy||done||!token)return;if(!valid(entry)){clear();note.textContent='Volvé a escanear el QR o abrí tu enlace de compra.';confirm.disabled=true;return}busy=true;confirm.disabled=true;change.disabled=true;cancel.disabled=true;
 note.textContent='Verificando tu compra…';
 try{
  const {data:{user},error:authError}=await sb.auth.getUser();
  if(authError||!user?.email||user.is_anonymous||!user.email_confirmed_at)throw new Error('Verificá tu correo para continuar.');
  let data,error;
  if(kind==='code'){
   // Reuse the existing manual path, including its entitlement checks. No automatic redemption.
   data=await callAccess({action:'activate',purchase_code:token,device_id:deviceId(),device_label:deviceLabel()});
   if(data.master){done=true;clear();title.textContent='¡Ya es tuyo!';note.textContent='Acceso activado. Tus juegos aparecen en Mi biblioteca.';confirm.hidden=true;change.hidden=true;cancel.hidden=true;await loadMyGames();return;}
  }else ({data,error}=await sb.functions.invoke('pasalochevere-easy-access',{body:{action:'redeem',token,device_id:deviceId(),device_label:deviceLabel()}}));
  if(error||!data?.ok||!data?.license)throw new Error('No pudimos completar el acceso. Revisá tu enlace o contactá a soporte.');
  done=true;clear();title.textContent='¡Ya es tuyo!';note.textContent='Compra activada. Tu acceso quedó asociado a esta cuenta.';confirm.hidden=true;change.hidden=true;cancel.hidden=true;
  const open=document.createElement('button');open.className='btn primary';open.textContent='VER MI JUEGO';actions.append(open);
  const show=async()=>{const loaded=await loadMyGames();const cards=[...document.querySelectorAll('#myGamesGrid article[data-product-code]')];const target=cards.find(c=>c.dataset.productCode===data.license.product_code&&c.querySelector('code')?.textContent===data.license.activation_code)||document.getElementById('myGames');if(loaded&&target&&!target.classList.contains('hidden'))target.scrollIntoView({behavior:'smooth',block:'start'});else note.textContent='Compra activada. No pudimos actualizar la biblioteca; recargá el portal para verla.'};
  open.onclick=show;await show();
 }catch(e){note.textContent=e instanceof Error?e.message:'No se pudo completar la activación.'}
 finally{busy=false;confirm.disabled=false;change.disabled=false;cancel.disabled=false}
};
sb.auth.onAuthStateChange(()=>setTimeout(paint,0));paint();const reveal=()=>{if(!done&&box.isConnected&&!document.body.classList.contains('pcV50GateOpen'))box.scrollIntoView({block:'start',behavior:'instant'})};
const observer=new MutationObserver(()=>{if(document.body.classList.contains('pcV56Ready')){observer.disconnect();requestAnimationFrame(reveal)}});
observer.observe(document.body,{attributes:true,attributeFilter:['class']});setTimeout(()=>observer.disconnect(),8000);reveal();
})();

