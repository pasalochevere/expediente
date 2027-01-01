/* Easy Universal · acceso independiente de la comunicación.
 * No crea licencias. Solo la confirmación explícita llama a issue.
 * Enlaces en memoria del administrador, nunca en plantillas ni almacenamiento persistente. */
(()=>{
 const DEFAULT='¡Gracias por tu compra en PasaloChévere! 🎉\n\nProducto: {producto}\n\n{acceso}\n\nSi necesitás ayuda, escribinos por este medio.\n\n¡Que lo disfrutes!';
 const KEY='pc_universal_message_template_v2', issued=new Map(), pending=new Set(), drafts=new Map();
 const validUrl=u=>typeof u==='string'&&/^https:\/\/pasalochevere\.github\.io\/expediente\/activar\/#claim=[A-Za-z0-9_-]{43}$/.test(u);
 const live=e=>e&&validUrl(e.url)&&Date.parse(e.expires)>Date.now();
 const cleanTemplate=t=>typeof t==='string'&&t.trim()&&t.length<=4000&&!/#claim\s*=/i.test(t);
 function readTemplate(){try{const t=localStorage.getItem(KEY);if(cleanTemplate(t))return t}catch{}return DEFAULT}
 function format(t,access,name){return (t.includes('{acceso}')?t.split('{acceso}').join(access):t.trim()+'\n\n'+access).split('{producto}').join(name||'Tu compra')}
 function accessText(r,e,allowed){if(r.status==='active')return 'Ingresá a https://pasalochevere.github.io/expediente/portal-v2/ con el correo que usaste para activar tu compra. Verificá tu correo y abrí Mi biblioteca.';
 if(r.status!=='available'||archivedMap.has(r.id))return 'Escribinos por este medio para revisar el estado de tu compra.';
 if(live(e))return 'Abrí tu enlace personal:\n'+e.url+'\n\nIngresá tu correo y confirmalo desde tu bandeja de entrada, en el mismo navegador. Volvé a la primera pestaña: tu compra se activará automáticamente. Activá el enlace dentro de los próximos 7 días y no lo compartas.';
 if(allowed)return 'Abrí el enlace personal de tu compra que te enviaremos por este medio. Ingresá y confirmá tu correo desde el mismo navegador.';
 if(!r.license_key)return 'Escribinos por este medio para recibir los datos de acceso.';
 return 'Ingresá a https://pasalochevere.github.io/expediente/portal-v2/\nVerificá tu correo y en Activar compra ingresá este código una sola vez:\n'+r.license_key+'\nLuego ingresá a Mi biblioteca.';
 }
 const invoke=(action,r,email='')=>sb.functions.invoke('pc-easy01f',{body:{action,order_ref:r.order_ref,email,license_id:r.id,sale_verified:action==='issue'}});
 const make=(tag,txt,cls)=>{const n=document.createElement(tag);if(txt)n.textContent=txt;if(cls)n.className=cls;return n};
 const button=(txt)=>{const n=make('button',txt,'btn');n.type='button';return n};
 const hide=(n,v)=>{if(n)n.classList.toggle('hidden',v)};
 const listeners=[];
 function mount(anchor,owner,get,codeId,messageId,copyCodeId){
  const base=$(anchor),box=$(owner),legacyCode=$(codeId),legacyText=$(messageId),legacyCopy=$(copyCodeId);
  if(!base||!box)return;
  const panel=make('div',null,'template pc-easy-panel hidden');panel.style.cssText='margin:16px 0;padding:16px;white-space:normal;display:grid;gap:12px';
  const title=make('h3','Acceso personal');title.style.margin='0';
  const note=make('p','Verificando modalidad de entrega…');note.style.margin='0';
  const addr=make('input');addr.type='email';addr.placeholder='Correo confirmado del comprador';addr.setAttribute('aria-label',addr.placeholder);addr.autocomplete='off';addr.maxLength=254;addr.style.width='100%';
  const generate=button('Generar enlace personal'),copyLink=button('Copiar enlace'),edit=make('textarea');
  edit.rows=9;edit.maxLength=4000;edit.setAttribute('aria-label','Plantilla del mensaje al comprador');edit.style.cssText='width:100%;resize:vertical;box-sizing:border-box';
  const msgTitle=make('h3','Mensaje al comprador');msgTitle.style.margin='0';
  const help=make('small','Una sola plantilla: {producto} y {acceso} se completan automáticamente. Editar o copiar no modifica la licencia.');
  const copy=button('Copiar mensaje al comprador'),save=button('Guardar plantilla'),restore=button('Restaurar plantilla');
  const actions=make('div',null,'actions');actions.append(generate,copyLink);
  const msgActions=make('div',null,'actions');msgActions.append(copy,save,restore);
  const legacy=make('details',null,'hidden'),legacySummary=make('summary','Compatibilidad: instrucciones y código tradicionales');
  legacy.append(legacySummary);
  // Only the traditional communication is moved; the original click handlers remain intact.
  const legacyActions=make('div',null,'actions');legacyActions.id=owner==='resultCard'?'pcQrTools':'pcHistoryLegacyTools';legacyActions.append(base);if(legacyCopy)legacyActions.append(legacyCopy);
  legacy.append(legacyActions);hide(base,true);
  if(legacyCode)legacy.append(legacyCode);
  if(legacyText)legacy.append(legacyText);
  const target=owner==='resultCard'?$('resultMeta'):$('historyMessageStatus')?.parentElement;
  if(target){target.after(panel,legacy)}else{box.append(panel,legacy)}
  const preview=make('div',null,'template');preview.style.whiteSpace='pre-wrap';panel.append(title,note,addr,actions,msgTitle,help,edit,preview,msgActions);
  let currentKey='',generation=0,row=null,allowed=false,busy=false,checking=false;
  function render(){
   const e=row&&issued.get(row.id),ok=live(e);
   hide(addr,!allowed||ok);hide(generate,!allowed||ok);hide(copyLink,!allowed||!ok);
   hide(msgTitle,!row);hide(help,!row);hide(edit,!row);hide(msgActions,!row);hide(preview,!row);
   generate.disabled=busy||!!(row&&pending.has(row.id));copy.disabled=!row||checking;copyLink.disabled=!allowed||!ok;copy.textContent=allowed&&!ok&&row?.status==='available'?'Copiar instrucciones (enlace pendiente)':'Copiar mensaje al comprador';if(row)preview.textContent=format(edit.value,accessText(row,e,allowed),row.product_name||productName(row.product_code));
   if(allowed&&ok){note.textContent='Enlace generado para esta licencia. Podés copiarlo o editar el mensaje sin reemplazarlo.';addr.value=e.email}
   else if(allowed){note.textContent='Una sola licencia por venta. Confirmá el correo y generá su enlace antes de enviar las instrucciones.'}
  }
  async function update(force=false){
   const r=get(),visible=!!box.getClientRects().length;
   const key=visible&&r?.id?[r.id,r.status,r.order_ref,r.owner_email||'',archivedMap.has(r.id)].join('|'):'';
   if(!force&&key===currentKey)return;
   currentKey=key;const g=++generation;row=r;allowed=false;busy=false;checking=false;
   hide(panel,!visible||!r);hide(legacy,true);legacy.open=false;
   if(!visible||!r)return;
   edit.value=drafts.get(r.id)||readTemplate();
   // Active/historical/non-commercial access remains available without reissuing a claim.
   if(r.source!=='mercadolibre'||r.status!=='available'||archivedMap.has(r.id)||!/^[A-Z0-9-]+$/.test(r.product_code)||!new RegExp('^ML:'+r.product_code+':[0-9]{16}$').test(r.order_ref)){note.textContent='Acceso existente. El mensaje utiliza los datos de la misma licencia.';hide(legacy,false);render();return}
   checking=true;hide(panel,false);hide(legacy,true);note.textContent='Verificando acceso disponible…';render();
   try{
    const {data,error}=await invoke('can_issue',r);
    if(g!==generation||get()?.id!==r.id)return;
    if(error||!data?.ok)throw Error();
    checking=false;allowed=true;addr.value=r.owner_email||issued.get(r.id)?.email||'';addr.readOnly=!!r.owner_email;
    edit.value=drafts.get(r.id)||readTemplate();render();
   }catch{
    if(g!==generation)return;
    checking=false;note.textContent='El enlace automático no está disponible para esta compra. El mensaje incluye el código existente; verificá la entrega de los archivos si corresponde.';
    hide(legacy,false);legacy.open=false;render();
   }
  }
  generate.onclick=async()=>{
   const r=row,g=generation;
   if(!allowed||!r||get()?.id!==r.id||pending.has(r.id)||live(issued.get(r.id)))return;
   const mail=addr.value.trim().toLowerCase();
   if(!mail||!addr.checkValidity()){note.textContent='Ingresá el correo confirmado por un canal autorizado.';return}
   if(!confirm('Confirmá que la operación está pagada, sin devolución, que pertenece a tu cuenta vendedora y que el correo del titular es correcto.\n\nSi ya emitiste un enlace antes de abrir esta sesión, se reemplazará. No se crea otra licencia ni se envía ningún mensaje.'))return;
   pending.add(r.id);busy=true;render();
   try{
    const {data,error}=await invoke('issue',r,mail);
    if(error||!data?.ok||!validUrl(data.url)||!Number.isFinite(Date.parse(data.expires_at)))throw Error();
    issued.set(r.id,{url:data.url,expires:data.expires_at,email:mail});r.owner_email=mail;
    if(g===generation&&get()?.id===r.id){addr.readOnly=true;addr.value=mail}
   }catch{if(g===generation){busy=false;note.textContent='No se pudo generar el enlace. Verificá la licencia antes de reintentar.'}}
   finally{pending.delete(r.id);if(g===generation){const failed=!live(issued.get(r.id));busy=false;render();if(failed)note.textContent='No se pudo generar el enlace. Verificá la licencia antes de reintentar.'}listeners.forEach(fn=>{if(fn!==update)fn()})}
  };
  copyLink.onclick=async()=>{const e=row&&issued.get(row.id);if(!allowed||!row||get()?.id!==row.id||!live(e)){render();return}await copyText(e.url);note.textContent='Enlace copiado. No se modificó la licencia.'};
  copy.onclick=async()=>{const e=row&&issued.get(row.id);if(!row||checking||get()?.id!==row.id){render();return}if(!cleanTemplate(edit.value)){note.textContent='Usá una plantilla sin enlaces de activación de otras ventas.';return}await copyText(format(edit.value,accessText(row,e,allowed),row.product_name||productName(row.product_code)));note.textContent=allowed&&!live(e)&&row.status==='available'?'Instrucciones copiadas. Falta adjuntar el enlace personal.':'Mensaje copiado. El acceso sigue siendo el mismo.'};
  edit.oninput=()=>{if(row){drafts.set(row.id,edit.value);render()}};
  save.onclick=()=>{if(!row||!cleanTemplate(edit.value)){note.textContent='La plantilla no debe contener enlaces personales. Usá {acceso}.';return}try{localStorage.setItem(KEY,edit.value);note.textContent='Plantilla guardada en este navegador. No se modificó ningún acceso.'}catch{note.textContent='No se pudo guardar la plantilla en este navegador.'}};
  restore.onclick=()=>{edit.value=DEFAULT;if(row)drafts.set(row.id,DEFAULT);render();note.textContent='Plantilla original recuperada. Guardala si querés usarla en próximas ventas.'};
  const obs=new MutationObserver(()=>queueMicrotask(()=>update()));
  obs.observe(box,{attributes:true,attributeFilter:['class']});
  const label=owner==='resultCard'?$('resultTitle'):$('historyMessageTitle');
  if(label)obs.observe(label,{childList:true,subtree:true});
  listeners.push(update);update();
 }
 mount('copyMessageBtn','resultCard',()=>current,'purchaseCode','buyerMessage','copyCodeBtn');
 mount('historyCopyMessage','historyMessageOverlay',()=>historyMessageLicense,'historyMessageCode','historyMessageText','historyCopyCode');
 sb.auth.onAuthStateChange((event)=>{if(event==='SIGNED_OUT'){issued.clear();drafts.clear();listeners.forEach(fn=>fn(true))}});
})();
