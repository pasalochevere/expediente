/* PC-EASY-01G.1 · Reservas por licencia. */
(()=>{


 const invoke=(action,id,order_ref,email='')=>sb.functions.invoke('pc-easy01f',{body:{action,order_ref,email,license_id:id,sale_verified:action==='issue'}});
 function mount(anchor,owner,get){
  const base=$(anchor),box=$(owner);
  if(!base||!box)return;
  const b=document.createElement('button'),preview=document.createElement('div'),link=document.createElement('a'),copy=document.createElement('button');
  for(const el of [b,copy]){el.type='button';el.className='btn'}
  b.textContent='Generar enlace por correo';copy.textContent='Copiar mensaje';link.textContent='Enlace personal';link.target='_blank';link.rel='noopener noreferrer';
  b.hidden=preview.hidden=true;b.style.display=preview.style.display='none';
  preview.append(link,copy);base.after(b,preview);
  const hint=document.createElement('p');b.before(hint);hint.hidden=true;
  let generation=0,id=null,armed=false,mail='';
  const addr=document.createElement('input');
  addr.type='email';addr.placeholder='Correo verificado del comprador';addr.setAttribute('aria-label',addr.placeholder);
  addr.autocomplete='off';addr.maxLength=254;addr.hidden=true;b.before(addr);
  function reset(){armed=false;addr.disabled=false;hint.hidden=true;b.textContent='Generar enlace por correo'}
  async function update(){
   const g=++generation,r=get();id=null;reset();addr.hidden=true;addr.value="";mail="";
   b.hidden=preview.hidden=true;b.style.display=preview.style.display='none';link.removeAttribute('href');
   if(!r?.id||r.source!=='mercadolibre'||!/^[A-Z0-9-]+$/.test(r.product_code)||!new RegExp('^ML:'+r.product_code+':[0-9]{16}$').test(r.order_ref)||r.status!=='available'||archivedMap.has(r.id)||!box.getClientRects().length)return;
   try{const {data,error}=await invoke('can_issue',r.id,r.order_ref);if(error||!data?.ok||g!==generation||get()?.id!==r.id)return;
    id=r.id;addr.hidden=false;addr.value=r.owner_email||'';addr.readOnly=!!r.owner_email;b.hidden=false;b.disabled=false;b.style.display='inline-flex'}catch{}
  }
  b.onclick=async()=>{
   const current=id,g=generation;
   if(!current||current!==get()?.id||b.disabled)return;
   if(!armed){
    mail=addr.value.trim().toLowerCase();
    if(!mail||!addr.checkValidity()){hint.hidden=false;hint.textContent='Ingresá el correo confirmado por un canal autorizado.';return}
    armed=true;addr.disabled=true;hint.hidden=false;hint.textContent='Confirmá pago sin devolución, cuenta vendedora y titular de '+get().order_ref+' · '+mail+'. Se vinculará este correo y se reemplazará el enlace anterior. Vence en 7 días. No se envía ningún mensaje.';b.textContent='Confirmar emisión';setTimeout(()=>{if(generation===g&&armed)reset()},60000);return}
   reset();addr.disabled=true;
   b.disabled=true;preview.hidden=true;preview.style.display='none';link.removeAttribute('href');
   try{
    const {data,error}=await invoke('issue',current,get().order_ref,mail);
    if(g!==generation||current!==get()?.id)return;
    if(error||!data?.ok||!/^https:\/\/pasalochevere\.github\.io\/expediente\/activar\/#claim=[A-Za-z0-9_-]{43}$/.test(data.url))throw Error();
    addr.readOnly=true;addr.value=mail;get().owner_email=mail;link.hidden=false;link.href=data.url;preview.hidden=false;preview.style.display='flex';preview.style.gap='10px';preview.style.flexWrap='wrap';
   }catch{hint.hidden=false;hint.textContent='No se generó el enlace. Revisá la licencia antes de reintentar.'}finally{if(g===generation){b.disabled=false;addr.disabled=false}}
  };
  copy.onclick=async()=>{
   if(!id||id!==get()?.id||!link.hasAttribute('href'))return;
   await copyText('¡Gracias por elegir PasaloChévere! Abrí tu enlace personal en tu navegador habitual, ingresá tu correo y confirmalo desde tu bandeja de entrada. Volvé a la primera pestaña. Tu compra se activa automáticamente al confirmar el correo en el mismo navegador. El enlace vence en 7 días. No lo compartas.\n'+link.href);
   copy.textContent='Mensaje copiado';setTimeout(()=>copy.textContent='Copiar mensaje',2000);
  };
  const obs=new MutationObserver(()=>queueMicrotask(update));
  obs.observe(box,{attributes:true,attributeFilter:['class']});
  const label=$(anchor==='copyMessageBtn'?'purchaseCode':'historyMessageTitle');
  if(label)obs.observe(label,{childList:true,subtree:true});
  update()
 }
 mount('copyMessageBtn','resultCard',()=>current);
 mount('historyCopyMessage','historyMessageOverlay',()=>historyMessageLicense);
})();
