import psycopg2 as pg,uuid,json,threading,hashlib,time
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
def db():
 c=pg.connect('host=127.0.0.1 port=55931 user=postgres connect_timeout=3')
 c.autocommit=True
 return c.cursor()
q=db()
q.execute('create role anon;create role authenticated;create role service_role bypassrls;')
for t in ['exp_licenses','pc_license_devices']:
 cols=[x['column_name']+' '+x['udt_name']+(' not null' if x['is_nullable']=='NO' else '')+(' default '+x['column_default'] if x['column_default'] else '') for x in json.load(open('tests/ddl.json')) if x['table_name']==t]
 q.execute('create table '+t+'('+','.join(cols)+',primary key(id),'+('unique(license_key),unique(activation_code),unique(order_ref),check(duration_hours between 1 and 17520),check(status in (\'available\',\'active\',\'revoked\',\'expired\'))' if t=='exp_licenses' else 'unique(license_id,device_id),foreign key(license_id) references exp_licenses(id) on delete cascade')+')')
q.execute("create table pc_digital_catalog(product_code text primary key,enabled boolean);insert into pc_digital_catalog values ('PC-TP-PREMIUM',true); grant all on all tables in schema public to service_role")
q.execute("""create schema auth;create schema extensions;
create table auth.users(id uuid primary key,email text,email_confirmed_at timestamptz default now(),is_anonymous boolean default false,deleted_at timestamptz,banned_until timestamptz);
create table auth.sessions(id uuid,user_id uuid,created_at timestamptz default now(),not_after timestamptz);
insert into pc_digital_catalog values('BINGO-CACH-30',true)""")
q.execute(Path('tests/install.sql').read_text())
q.execute(Path('integracion.sql').read_text())
def one(sql,*args):
 cur=db()
 try:
  cur.execute(sql,args)
  return cur.fetchone()[0]
 finally:cur.connection.close()
def uid():return str(uuid.uuid4())
A,B,O,S=uid(),uid(),uid(),uid()
email='a@example.invalid'
q.execute("insert into auth.users(id,email) values(%s,%s),(%s,'b@example.invalid'),(%s,'op@example.invalid');insert into auth.sessions(id,user_id) values(%s,%s);insert into easy01f.operators values(%s)",(A,email,B,O,S,O,O))
def access(mode,device='d1',user=A,target=None):
 return one('select pc_cach_access(%s,%s,%s,%s,%s,null,%s,%s,%s)',mode,lid,user,email if user==A else 'b@example.invalid',device,('CODE'+str(i)),key if mode=='purchase' else ('CODE'+str(i)),target)
def gate(op):
 return one('select pc_easy01f_gate(%s,%s,%s,%s,%s,%s,null,%s)',op,A if op=='redeem' else O,sid if op=='redeem' else S,h,lid,'d1',('CODE'+str(i)))
def attempt(fn):
 try:fn();return 'ok'
 except pg.errors.RaiseException as e:return e.diag.message_primary
def send():return one('select pc_easy01f_mail(%s,%s)',h,email)
def delivered(d,user=A):return one('select pc_cach_delivery(%s,%s,%s,%s)',lid,user,email,d)
for i in range(12):
 lid,key,sid,h=uid(),uid(),uid(),hashlib.sha256(uid().encode()).hexdigest()
 ref='ML:BINGO-CACH-30:'+str(1000000000000000+i)
 q.execute("truncate easy01f.first_sale,easy01f.mail_log;update easy01f.products set enabled=false;insert into exp_licenses(id,license_key,product_code,order_ref,source,owner_email) values(%s,%s,'BINGO-CACH-30',%s,'mercadolibre',%s)",(lid,key,ref,None))
 assert attempt(lambda:gate('issue'))=='Denied'
 q.execute('begin;'+Path('autorizar.sql').read_text().split('begin;',1)[1].replace(":'venta'","%s").replace(":'correo'","%s").replace("%rowtype","%%rowtype").replace("%PROMO/PRUEBA%","%%PROMO/PRUEBA%%"),(ref[-16:],email))
 assert gate('can_issue')['ok']
 gate('issue')
 assert not one("select pc_easy01f_mail(%s,'b@example.invalid')",h)
 if not i:
  q.execute('insert into easy01f.mail_log values(now()),(now())')
  assert attempt(send)=='Mail quota'
  q.execute('truncate easy01f.mail_log')
 assert send() and not send()
 q.execute("insert into auth.sessions(id,user_id) values(%s,%s)",(sid,A))
 assert attempt(lambda:access('purchase',user=B))!='ok'
 def race(n):
  barrier.wait()
  if (i%2)==n:time.sleep(.004)
  return attempt(lambda:gate('redeem') if n==0 else access('purchase' if i%3 else 'owned'))
 barrier=threading.Barrier(2)
 with ThreadPoolExecutor(2) as pool:res=list(pool.map(race,range(2)))
 assert res in [['ok','ok'],['Denied','ok']],res
 assert one("select consumed_by=%s and revoked_at is null or revoked_at is not null and consumed_at is null from easy01f.claims where token_hash=%s",A,h)
 assert one("select activated_by_user_id=%s and expires_at-activated_at=interval '365 days' from exp_licenses where id=%s",A,lid)
 assert delivered('d1') and not delivered('d1',B) and not delivered('other')
 with ThreadPoolExecutor(4) as pool:r=list(pool.map(lambda d:attempt(lambda:access('device',d)),['d2','d3','d4','d5']))
 assert r.count('ok')==1,r
 assert access('release',target='d'+str(2+r.index('ok')))['devices_used']==1
 assert attempt(lambda:gate('redeem'))=='Denied'
 print(i,res,r.count('ok'))
q.execute(Path('detener.sql').read_text())
assert not one('select bool_or(enabled) from easy01f.products')
assert delivered('d1')
assert not one("select has_function_privilege('authenticated','public.pc_cach_access(text,uuid,uuid,text,text,text,text,text,text)','execute')")
assert not one("select has_function_privilege('anon','public.pc_cach_delivery(uuid,uuid,text,text)','execute')")
assert one("select has_function_privilege('service_role','public.pc_cach_delivery(uuid,uuid,text,text)','execute')")
for status in ['archived_at=now()', "status='revoked'", "expires_at=now()-interval '1 day'"]:
 q.execute('begin;update exp_licenses set '+status+' where id=%s',(lid,))
 try:
  q.execute("select pc_cach_access('device',%s,%s,%s,'d1',null,null,%s,null)",(lid,A,email,'CODE'+str(i)))
  raise AssertionError('Invalid license')
 except pg.errors.RaiseException:pass
 finally:q.execute('rollback')
try:
 q.execute("update easy01f.products set enabled=true where sku='PC-TP-PREMIUM'")
 raise AssertionError('SKU guard')
except pg.errors.CheckViolation:pass
print('OK: permissions, archive, revocation, expiry, rollback and SKU guard')
