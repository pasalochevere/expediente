window.pcLibrary=(()=>{
 const types={
  game:['Juegos','JUGAR'],packs:['Packs de juegos','VER PACK'],cases:['Misterio','INVESTIGAR'],
  guide:['Guías','CONSULTAR'],links:['Vínculos','EXPLORAR'],learn:['Aprendizaje','PRACTICAR'],
  create:['Fábricas creativas','CREAR'],print:['Imprimibles','VER DESCARGAS'],other:['Otros','ABRIR']
 };
 const defaults={
 "BINGO-2000-30": [
  "print",
  ""
 ],
 "BINGO-CACH-30": [
  "print",
  ""
 ],
 "BINGO-HIT-30": [
  "print",
  ""
 ],
 "BINGO-ROCK-30": [
  "print",
  ""
 ],
 "BINGO-URB-30": [
  "print",
  ""
 ],
 "DI-CHISPA": [
  "game",
  ""
 ],
 "DI-TRILOGIA": [
  "game",
  ""
 ],
 "EXP-001": [
  "cases",
  ""
 ],
 "EXP-001-PDF": [
  "print",
  ""
 ],
 "EXP-002": [
  "cases",
  ""
 ],
 "FUT-AMERICA": [
  "game",
  ""
 ],
 "FUT-AMERICA-DIG": [
  "game",
  ""
 ],
 "FUT-AMERICA-PHY": [
  "game",
  ""
 ],
 "MASK-HAL-20": [
  "print",
  ""
 ],
 "MASK-HAL-ADULT-20": [
  "print",
  ""
 ],
 "MASK-NAV-20": [
  "print",
  ""
 ],
 "MON-001": [
  "create",
  ""
 ],
 "MON-MEGA-20": [
  "print",
  ""
 ],
 "MON-REC-20": [
  "print",
  ""
 ],
 "MON-SQ-20": [
  "print",
  ""
 ],
 "MONSTER-001": [
  "game",
  "JUEGO CL\u00c1SICO"
 ],
 "MP-001": [
  "game",
  ""
 ],
 "PC-BMF27-PACK": [
  "packs",
  "JUGAR AHORA"
 ],
 "PC-TP-PREMIUM": ["packs","JUGAR ONLINE"],
 "PC-MV27-PACK": [
  "packs",
  "JUGAR ONLINE"
 ],
 "PSQ-ANIMALES-20": [
  "print",
  ""
 ],
 "PSQ-BUTTER-20": [
  "print",
  ""
 ],
 "PSQ-DULCES-20": [
  "print",
  ""
 ],
 "PSQ-FACTORY": [
  "create",
  ""
 ],
 "PSQ-MAGIA-20": [
  "print",
  ""
 ],
 "PSQ-MEGA-60": [
  "print",
  ""
 ],
 "PSQ-NAV-20": [
  "print",
  ""
 ],
 "QMR-001": [
  "cases",
  ""
 ],
 "RETOS-800-PDF": [
  "print",
  ""
 ],
 "RUNAS-24": [
  "guide",
  ""
 ],
 "T5XL-001": [
  "game",
  "JUEGO CL\u00c1SICO"
 ],
 "TAROT-78": [
  "guide",
  ""
 ],
 "TBR-001": [
  "game",
  ""
 ],
 "TK-MAT-79": [
  "learn",
  ""
 ],
 "TK-MAT-79-DIG": [
  "learn",
  ""
 ],
 "TK-MAT-79-PHY": [
  "learn",
  ""
 ],
 "TORRE-MEGA": [
  "game",
  "JUEGO CL\u00c1SICO"
 ],
 "TOWER-JAM": [
  "game",
  ""
 ],
 "VINC-001": [
  "links",
  ""
 ]
};
 const settings=new Map();
 function info(code){
  const row=settings.get(code);
  const key=row?.category||defaults[code]?.[0]||'other';
  const [label,cta]=types[key]||types.other;
  const custom=row?row.button_text:defaults[code]?.[1];
  return {key,label,custom:custom||'',action:custom||cta};
 }
 let loading;
 function load(client){
  if(!loading)loading=(async()=>{
   try{
    const {data,error}=await client.from('pc_library_display').select('product_code,category,button_text').abortSignal(AbortSignal.timeout(4000));
    if(error)throw error;
    data.forEach(r=>settings.set(r.product_code,r));
    return true;
   }catch(e){console.warn('Se usarán las categorías predeterminadas',e);return false}
  })();
  return loading;
 }
 function filters(grid){
  const nav=document.getElementById('pcTypes');
  const sections=[...grid.querySelectorAll('.libraryGroup')];
  const keys=sections.map(s=>s.dataset.type);
  function choose(value){
   nav.dataset.value=value;
   sections.forEach(s=>s.hidden=!!value&&value!==s.dataset.type);
   for(const b of nav.children)b.setAttribute('aria-pressed',String(value===b.dataset.value));
   window.pcApplyLibraryExperience?.();
  }
  nav.replaceChildren();
  for(const key of ['',...keys]){
   const btn=document.createElement('button');
   btn.type='button';btn.dataset.value=key;btn.textContent=key?types[key][0]:'Todas las categorías';
   btn.onclick=()=>choose(key);nav.append(btn);
  }
  nav.hidden=keys.length<2;
  choose(keys.length>1&&keys.includes(nav.dataset.value)?nav.dataset.value:'');
 }
 async function editor(client,items){
  const root=document.getElementById('pcDisplay');
  if(!root||root.dataset.ready)return;
  if(!await load(client)){root.textContent='No se pudo cargar la configuración de Mi biblioteca. Recargá para editar.';return}
  root.dataset.ready='1';
  root.innerHTML=`<h3>Mi biblioteca</h3><div class="fields">
   <div class="field"><label for="libProduct">Producto</label><select id="libProduct"></select></div>
   <div class="field"><label for="libType">Categoría</label><select id="libType"></select></div>
   <div class="field"><label for="libButton">Texto del botón</label><input id="libButton" maxlength="28"></div>
   </div><p class="dd-note">Dejá el texto vacío para usar la acción de la categoría. El destino y los permisos se mantienen.</p>
   <button type="button" class="btn primary" id="libSave">Guardar cambios</button> <span role="status"></span>`;
  const [product,category]=root.querySelectorAll('select'),button=root.querySelector('input'),save=root.querySelector('button'),status=root.querySelector('span');
  items.forEach(p=>product.add(new Option(p.title+' · '+p.product_code,p.product_code)));
  Object.entries(types).forEach(([k,[label]])=>category.add(new Option(label,k)));
  button.oninput=()=>status.textContent='Vista previa · '+(button.value.trim()||button.placeholder);
  category.onchange=()=>{button.placeholder=types[category.value][1];button.oninput()};
  product.onchange=()=>{const v=info(product.value);category.value=v.key;button.value=v.custom;category.onchange()};
  if(items.length)product.onchange();
  save.onclick=async()=>{
   const row={product_code:product.value,category:category.value,button_text:button.value.trim()};
   if(!row.product_code||/[<>\x00-\x1f]/.test(row.button_text)){status.textContent='Revisá el producto y el texto.';return}
   const enable=busy=>[save,product,category,button].forEach(el=>el.disabled=busy);
   enable(true);status.textContent='Guardando…';
   try{
    const {data,error}=await client.from('pc_library_display').upsert(row).select().single();
    if(error||!data)throw error;
    settings.set(data.product_code,data);
    status.textContent='Guardado · '+info(data.product_code).action;
   }catch{status.textContent='No se guardaron los cambios. Verificá tu sesión y volvé a intentar.'}
   finally{enable(false)}
  };
 }
 return {types,info,load,filters,editor};
})();
