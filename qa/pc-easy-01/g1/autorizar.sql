-- Ejecutar solo tras GAS y con comprobación privada del comprador, pago y canal.
-- psql -v venta=... -v correo=... -f autorizar.sql (usar entrada segura, sin historial)
\\set ON_ERROR_STOP on
begin;
select set_config('easy.venta', :'venta', true) is not null,
       set_config('easy.correo', lower(trim(:'correo')), true) is not null;
do $$
declare l public.exp_licenses%rowtype; mail text:=current_setting('easy.correo');
begin
 if mail !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' or length(mail)>254 or current_setting('easy.venta')!~'^[0-9]{16}$' then raise exception 'Datos inválidos';end if;
 select * into strict l from public.exp_licenses where order_ref='ML:BINGO-CACH-30:'||current_setting('easy.venta')
 and product_code='BINGO-CACH-30' and source='mercadolibre' and status='available' and archived_at is null
 and duration_hours=8760 and device_limit=2 and activated_at is null and first_user_id is null and activated_by_user_id is null
 and expires_at is null and activation_code is null and (owner_email is null or lower(trim(owner_email))=mail)
 and coalesce(notes,'') not ilike '%PROMO/PRUEBA%' for update;
 if exists(select from public.pc_license_devices where license_id=l.id) or exists(select from easy01f.products where enabled) then raise exception 'Revisar estado';end if;
 insert into easy01f.first_sale(license_id,order_ref,email_hash) values(l.id,l.order_ref,encode(sha256(convert_to(mail,'UTF8')),'hex'));
 update public.exp_licenses set owner_email=mail where id=l.id;
 update easy01f.products set enabled=true where sku='BINGO-CACH-30';
 if not found then raise exception 'Falta producto';end if;
end;$$;
commit;
