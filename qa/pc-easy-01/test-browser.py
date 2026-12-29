from playwright.sync_api import sync_playwright
from http.server import ThreadingHTTPServer,SimpleHTTPRequestHandler
from threading import Thread
from pathlib import Path
import os,tempfile,shutil,qrcode,zxingcpp,secrets
tmp=tempfile.TemporaryDirectory();base=Path(tmp.name)/'portal-v2'
shutil.copytree('portal-v2',base,dirs_exist_ok=True)
shutil.copy('node_modules/@supabase/supabase-js/dist/umd/supabase.js',base)
p=base/'index.html'
p.write_text(p.read_text().replace('https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2','./supabase.js'))
class Handler(SimpleHTTPRequestHandler):
 def __init__(self,*a,**kw):super().__init__(*a,directory=tmp.name,**kw)
 def log_message(self,*a):pass
server=ThreadingHTTPServer(('127.0.0.1',0),Handler)
Thread(target=server.serve_forever,daemon=True).start()
url=f'http://127.0.0.1:{server.server_port}/portal-v2/'
with sync_playwright() as pw:
 b=pw.chromium.launch(executable_path=os.environ.get('CHROMIUM'),args=['--disable-gpu'])
 print('Chromium',b.version)
 for width in [390,1366]:
  for i,s in enumerate(['?code=QA-TEST-010D','#code=QA-TEST-010D','#claim='+secrets.token_urlsafe(32)]):
   page=b.new_page(viewport={'width':width,'height':850})
   page.on('pageerror',lambda e: print('ERROR',str(e)[:90]))
   page.route('**/*',lambda r:r.continue_() if r.request.url.startswith(url) else r.abort())
   qr=qrcode.make(url+s).convert('RGB')
   dest=zxingcpp.read_barcode(qr).text
   assert dest==url+s
   page.goto(dest,wait_until='domcontentloaded')
   box=page.locator('#pcEasyBox')
   box.get_by_text('Ingresá tu correo',exact=False).wait_for(timeout=15000)
   assert page.url==url and not box.get_by_text('ACTIVAR MI COMPRA').is_visible()
   page.reload(wait_until='domcontentloaded')
   box.get_by_text('Ingresá tu correo',exact=False).wait_for(timeout=15000)
   page.wait_for_selector('body.pcV56Ready')
   page.wait_for_timeout(900)
   assert 0<=box.bounding_box()['y']<350,box.bounding_box()
   page.screenshot(path=f'qr-{width}-{i}.png')
   box.get_by_text('INGRESAR CON MI CORREO').click(timeout=3000)
   page.locator('#pcV50Email').wait_for(timeout=3000)
   page.reload(wait_until='load')
   box.get_by_text('Cancelar acceso rápido').click(timeout=7000)
   page.reload(wait_until='load')
   assert not box.count()
   print(width,i,'PASS')
   page.close()
 b.close()
