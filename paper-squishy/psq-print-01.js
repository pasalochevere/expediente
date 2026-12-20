/* PSQ-PRINT-01 • A4 vertical. La impresora y el PDF reciben el mismo lienzo. */
(()=>{
'use strict';
let en=document.documentElement.lang.startsWith('en'), id=s=>document.getElementById(s);
const style=document.createElement('style');
style.textContent=`
#psqPaper{display:none}
@media screen{#print.active{overflow-x:auto}#print .print-controls{max-width:100%}}
@media print{
 @page{size:A4 portrait;margin:0}
 html:has(#psqPaper),html:has(#psqPaper) body{display:block!important;margin:0!important;padding:0!important;height:auto!important;min-height:0!important;overflow:visible!important;background:white!important}
 body:has(#psqPaper)>*:not(#psqPaper){display:none!important}
 #psqPaper{display:block!important;margin:0;padding:0}
 #psqPaper section{display:block} #psqPaper canvas{display:block;width:99.4%;margin:0 auto;height:auto;object-fit:contain;break-inside:avoid;page-break-inside:avoid}
 #psqPaper section+section{page-break-before:always;break-before:page}
 /* Impresión por atajo de teclado desde la vista previa */
 body:not(:has(#psqPaper)):has(#print.active) #app,
 body:not(:has(#psqPaper)):has(#print.active) main,
 #print.active{display:block!important;width:auto!important;max-width:none!important;margin:0!important;padding:0!important;overflow:visible!important}
 #print.active .print-area:not(.print-xl),#print.active .print-xl-page{box-sizing:border-box!important;width:100%!important;min-height:0!important;height:296mm!important;break-inside:avoid!important;page-break-inside:avoid!important}
 #print.active .print-xl-page{break-after:auto!important;page-break-after:auto!important}
 #print.active .print-xl-page+.print-xl-page{break-before:page}
 body:has(#psqV28.on):not(:has(#psqPaper)) #app{display:none!important}
 body #psqV28.on .v28-media img{width:186mm!important;height:270mm!important;object-fit:contain!important}
}`;
document.head.append(style);
function load(src){
 const im=new Image();if(/^https?:/.test(src))im.crossOrigin='anonymous';
 im.src=src;return im.decode().then(()=>im);
}
async function compose({urls,size,title,mirror=false}){
 const images=await Promise.all(urls.map(load)),single=images.length===1,xl=size===170;
 const pages=[];
 for(let n=0;n<(xl&&!single?2:1);n++){
  const c=document.createElement('canvas');c.width=1680;c.height=2376;
  const g=c.getContext('2d');g.scale(8,8);g.fillStyle='white';g.fillRect(0,0,210,297);
  g.fillStyle='#34251f';g.imageSmoothingQuality='high';
  const label=(t,x,y,w=180)=>{g.font='bold 3.2px Arial,sans-serif';g.textAlign='center';g.fillText(t,x,y,w)};
  if(!single){
   label('PASALOCHEVERE  ·  PAPER SQUISHY',48,17,70);label(title,157,17,80);
   g.fillRect(12,21,186,.16);g.fillRect(12,272,186,.16);
   label(en?'A4 · 100% · Cut, join the edges, stuff and seal.':'A4 · 100 % · Recortá, uní los bordes, rellená y cerrá.',105,279);
  }
  images.forEach((im,i)=>{
   if(!single&&xl&&n!==i)return;
   const cx=single||xl?105:i?153:57,cy=single?148.5:151;
   const k=Math.min((single?186:xl?174:90)/im.naturalWidth,(single?273:size)/im.naturalHeight);
   const w=k*im.naturalWidth,h=k*im.naturalHeight;
   if(!single)label(i?(en?'BACK':'DORSO'):(en?'FRONT':'FRENTE'),cx,cy-h/2-5,88);
   g.save();g.translate(cx,cy);if(i&&mirror)g.scale(-1,1);g.drawImage(im,-w/2,-h/2,w,h);g.restore();
  });
  pages.push(c);
 }
 return pages;
}
// PDF 1.4, una imagen JPEG por página. Los desplazamientos cuentan bytes.
function pdf(pages){
 const chunks=[],offsets=[0];let pos=0;
 const put=s=>{const a=typeof s==='string'?new TextEncoder().encode(s):s;chunks.push(a);pos+=a.length};
 const obj=(i,body,stream)=>{offsets[i]=pos;put(i+' 0 obj\n'+body+'\n');if(stream){put('stream\n');put(stream);put('\nendstream\n')}put('endobj\n')};
 put('%PDF-1.4\n');
 obj(1,'<< /Type /Catalog /Pages 2 0 R >>');
 obj(2,'<< /Type /Pages /Count '+pages.length+' /Kids ['+pages.map((_,i)=>(3+i*3)+' 0 R').join(' ')+'] >>');
 pages.forEach((c,i)=>{
  const j=3+i*3,bin=atob(c.toDataURL('image/jpeg',.97).split(',')[1]),data=new Uint8Array(bin.length);
  for(let k=0;k<bin.length;k++)data[k]=bin.charCodeAt(k);
  const draw='q 595.276 0 0 841.89 0 0 cm /Sheet Do Q';
  obj(j,'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595.276 841.89] /Resources << /XObject << /Sheet '+(j+1)+' 0 R >> >> /Contents '+(j+2)+' 0 R >>');
  obj(j+1,'<< /Type /XObject /Subtype /Image /Width '+c.width+' /Height '+c.height+' /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length '+data.length+' >>',data);
  obj(j+2,'<< /Length '+draw.length+' >>',draw);
 });
 const start=pos;put('xref\n0 '+offsets.length+'\n0000000000 65535 f \n');
 offsets.slice(1).forEach(n=>put(String(n).padStart(10,'0')+' 00000 n \n'));
 put('trailer\n<< /Size '+offsets.length+' /Root 1 0 R >>\nstartxref\n'+start+'\n%%EOF\n');
 return new Blob(chunks,{type:'application/pdf'});
}
let busy=false;
const cleanup=()=>id('psqPaper')?.remove();
window.addEventListener('afterprint',cleanup);
async function run(job,save,btn){
 if(busy)return;busy=true;btn.disabled=true;
 try{
  cleanup();const pages=await compose(job);
  if(save){
   const a=document.createElement('a');a.href=URL.createObjectURL(pdf(pages));
   a.download='PSQ-'+job.title.replace(/[^\p{L}0-9]+/gu,'-')+'-'+({80:'Mini',120:'Normal',170:'XL'}[job.size]||'Hoja')+'-A4.pdf';
   document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(a.href),60000);
  }else{
   const root=document.createElement('div');root.id='psqPaper';for(const c of pages){const sheet=document.createElement("section");sheet.append(c);root.append(sheet)}document.body.append(root);
   void root.offsetHeight;window.print();
  }
 }catch(e){cleanup();console.error(e);alert(en?'Sheet unavailable. Retry once loaded.':'No se pudo preparar la hoja completa. Esperá a que cargue y reintentá.')}
 finally{btn.disabled=false;busy=false}
}
window.PSQPrint={compose,pdf,run};
function bind(button,job){
 const b=document.createElement('button');b.id=button.id+'PDF';b.className=button.className.replace('primary','');b.textContent=en?'Download PDF A4':'Descargar PDF A4';button.after(b);
 button.onclick=()=>run(job(),false,button);b.onclick=()=>run(job(),true,b);
}
window.addEventListener('psq:languagechange',()=>{
 en=document.documentElement.lang.startsWith('en');
 for(const name of ['doPrintPDF','viewerPrintPDF']){
  const el=id(name);if(el)el.textContent=en?'Download PDF A4':'Descargar PDF A4';
 }
});
if(id('doPrint')){
 bind(id('doPrint'),()=>({urls:Array.from(document.querySelectorAll('#printArea img'),i=>i.src),title:id('printTitle').textContent,size:+document.querySelector('#print [data-size].active').dataset.size,mirror:!!document.querySelector('#printArea img[data-mirror]')}));
 bind(id('viewerPrint'),()=>({urls:[id('viewerImage').src],title:id('viewerImage').alt}));
}
})();
