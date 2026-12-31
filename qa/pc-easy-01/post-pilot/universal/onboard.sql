-- Solo para productos nuevos compatibles. Ejecutar desde psql administrativo.
\set ON_ERROR_STOP on
\prompt 'SKU nuevo ' sku
\prompt 'Correo interno de QA del operador ' operator
begin;
select set_config('easy.sku', :'sku', true) is not null, set_config('easy.operator',lower(trim(:'operator')),true) is not null;
select easy01f.sync_catalog();
do $$
declare i easy01f.inventory%rowtype; addr text;
begin
 select * into strict i from easy01f.inventory where sku=current_setting('easy.sku') and not enabled and approved is null and reason is null and adapter='standard';
 select u.email into strict addr from auth.users u join easy_g3.operators op on op.uid=u.id where lower(u.email)=current_setting('easy.operator') and u.email_confirmed_at is not null and u.deleted_at is null;
 insert into easy_g3.pc_digital_catalog select * from public.pc_digital_catalog where product_code=i.sku;
 insert into easy_g3.pc_digital_assets select * from public.pc_digital_assets where product_code=i.sku and enabled;
 insert into easy_g3.products(sku,adapter,prefix) values(i.sku,i.adapter,i.prefix);
 update easy_g3.products e set approved=i.revision,verified_at=now() where sku=i.sku and exists(select from easy_g3.inventory q where q.sku=i.sku and q.revision=i.revision and q.reason is null);
 if not found then raise exception 'Configuración de prueba incompatible';end if;
 insert into easy_g3.exp_licenses(license_key,product_code,order_ref,source,owner_email,device_limit,duration_hours)
 values(gen_random_uuid()::text,i.sku,'DIRECT:'||i.sku||':UNIVERSAL-QA','direct',addr,i.devices,i.hours);
end;$$;
commit;
