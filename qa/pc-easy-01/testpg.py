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
 cols=[x['column_name']+' '+x['udt_name']+(' not null' if x['is_nullable']=='NO' else '')+(' default '+x['column_default'] if x['column_default'] else '') for x in json.load(open('qa/pc-easy-01/ddl.json')) if x['table_name']==t]
 q.execute('create table '+t+'('+','.join(cols)+',primary key(id),'+('unique(license_key),unique(activation_code),unique(order_ref),check(duration_hours between 1 and 17520),check(status in (\'available\',\'active\',\'revoked\',\'expired\'))' if t=='exp_licenses' else 'unique(license_id,device_id),foreign key(license_id) references exp_licenses(id) on delete cascade')+')')
q.execute("create table pc_digital_catalog(product_code text primary key,enabled boolean);insert into pc_digital_catalog values ('PC-TP-PREMIUM',true); grant all on all tables in schema public to service_role")
for f in ['transactional-claim','rate-limit']:q.execute(Path('qa/pc-easy-01/'+f+'.candidate.sql').read_text())
uid=lambda:str(uuid.uuid4())
A,B=uid(),uid()
def setup(product='BINGO-HIT-30'):
 global lid,key,h,sku
 sku=product
 lid,key=uid(),uid()
 h=hashlib.sha256(uid().encode()).hexdigest()
 q.execute("insert into exp_licenses(id,license_key,product_code,order_ref,source) values(%s,%s,%s,%s,'mercadolibre')",(lid,key,sku,uid()))
 q.execute("set role service_role;select pc_easy_issue_candidate(%s,%s,now()+interval '1 day'); reset role",(lid,h))
def run(mode,user,d,gate=None,proof=None):
 c=db()
 c.execute('set role service_role')
 if gate:gate.wait(5)
 try:
  args=(h if mode=='claim' else None,user,user+'@example.invalid',d,'test',uid())
  if mode!='claim':args+=(mode,lid,sku,proof or key)
  c.execute('select pc_easy_redeem_candidate('+','.join(['%s']*len(args))+')',args)
  return c.fetchone()[0]
 except pg.errors.RaiseException as e:return e.diag.message_primary
 finally:c.connection.close()
def race(*cases):
 gate=threading.Barrier(len(cases))
 with ThreadPoolExecutor(len(cases)) as pool:
  jobs=[pool.submit(run,*case,gate) for case in cases]
  return [j.result() for j in jobs]
for i in range(25):
 setup()
 r=race(('purchase',A,'one'),('claim',B,'two'))
 assert sum(isinstance(x,dict) for x in r)==1 and any(z in r for z in ['Acceso no disponible para esta cuenta','Acceso requiere revisión']),r
 winner=A if isinstance(r[0],dict) else B
 q.execute("select activated_by_user_id,expires_at-activated_at,(select count(*) from pc_license_devices where license_id=%s) from exp_licenses where id=%s",(lid,lid))
 assert q.fetchone()==(winner,__import__('datetime').timedelta(days=365),1)
 res=race(('claim',winner,'three'),('purchase',winner,'four'))
 assert 'Límite de dispositivos alcanzado' in res and sum(isinstance(x,dict) for x in res)==1,res
 first=next(x for x in r if isinstance(x,dict))
 retry=run('device',winner,'one' if winner==A else 'two',proof=first['activation_code'])
 assert retry['devices_used']==2 and retry['expires_at']==first['expires_at'] and retry['activation_code']==first['activation_code']
print('25 mixed owner races + 25 mixed last-slot races PASS')
for sku in ['BINGO-HIT-30','PC-MV27-PACK','PC-TP-PREMIUM','RUNAS-24','TAROT-78','VINC-001','PSQ-BUTTER-20','QMR-001']:
 setup(sku)
 q.execute('update exp_licenses set owner_email=%s where id=%s',(A+'@example.invalid',lid))
 assert type(run('claim',B,'x'))==str
 x=run('owned',A,'a')
 assert x['product_code']==sku and run('claim',A,'b')['devices_used']==2
 assert run('device',A,'c',proof=x['activation_code'])=='Límite de dispositivos alcanzado'
 q.execute("update exp_licenses set expires_at=now()-interval '1 second' where id=%s",(lid,))
 assert all(type(run(m,A,'a'))==str for m in ['purchase','claim'])
 print(sku,'PASS')
setup()
q.execute("begin;select id from exp_licenses where id=%s for update;update pc_easy_private.claims set expires_at=clock_timestamp()+interval '350 ms' where license_id=%s",(lid,lid))
with ThreadPoolExecutor(1) as pool:
 job=pool.submit(run,'claim',A,'a')
 time.sleep(.15)
 q.execute("select count(*) from pg_stat_activity where wait_event_type='Lock' and query like 'select pc_easy_redeem%%'")
 assert q.fetchone()[0]==1
 time.sleep(.3)
 q.execute('commit')
 assert job.result()=='Enlace no disponible'
print('expiry while blocked PASS')
for clause in ["status='revoked'","archived_at=now()","status='expired'"]:
 setup()
 q.execute('update exp_licenses set '+clause+' where id=%s',(lid,))
 assert all(isinstance(run(m,A,'x'),str) for m in ('claim','purchase'))
setup('PC-TP-PREMIUM')
q.execute('update pc_digital_catalog set enabled=false')
assert all(isinstance(run(m,A,'x'),str) for m in ('claim','purchase'))
setup()
assert isinstance(run('purchase',A,'x',proof=uid()),str)
assert isinstance(run('device',A,'x',proof=uid()),str)
q.execute("select pc_easy_issue_candidate(%s,%s,now()+interval '1 day')",(lid,hashlib.sha256(uid().encode()).hexdigest()))
assert run('claim',A,'x')=='Enlace no disponible'
q.execute("select status,(select count(*) from pc_license_devices where license_id=%s) from exp_licenses where id=%s",(lid,lid))
assert q.fetchone()==('available',0)
for role in ['anon','authenticated']:
 q.execute('set role '+role)
 try:
  q.execute('select pc_easy_redeem_candidate(null,null,null,null,null,null)')
  raise AssertionError
 except pg.errors.InsufficientPrivilege:pass
 q.execute('reset role')
print('revocation, archive, expiry, disabled TP, invalid proof, link replacement, role denial PASS')
setup()
q.execute("alter table pc_license_devices add constraint test_failure check(device_id<>'force-failure')")
try:
 run('claim',A,'force-failure')
 raise AssertionError
except pg.errors.CheckViolation:pass
q.execute('select status,activated_at,consumed_at from exp_licenses join pc_easy_private.claims on id=license_id where id=%s',(lid,))
assert q.fetchone()==('available',None,None)
assert run('purchase',A,'x')['devices_used']==1
print('rollback after rejected device insert PASS')
