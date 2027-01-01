-- Ejecutar solo tras GAS y con comprobación privada del comprador, pago y canal.
-- Usar psql interactivo. Verificar cuenta vendedora, pago sin devolución y correo por canal permitido.
\prompt 'SKU ' sku
\prompt 'Venta de 16 dígitos ' venta
\prompt 'Correo verificado ' correo
\set ON_ERROR_STOP on
begin;
select set_config('easy.sku', :'sku', true) is not null, set_config('easy.venta', :'venta', true) is not null,
       set_config('easy.correo', lower(trim(:'correo')), true) is not null;
do $$
declare item text:=current_setting('easy.sku'); l public.exp_licenses%rowtype; mail text:=current_setting('easy.correo');
begin
 if item !~ '^BINGO-(HIT|CACH|ROCK|2000|URB)-30$' or mail !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' or length(mail)>254 or current_setting('easy.venta')!~'^[0-9]{16}$' then raise exception 'Datos inválidos';end if;
 select * into strict l from public.exp_licenses where order_ref='ML:'||item||':'||current_setting('easy.venta')
 and product_code=item and source='mercadolibre' and status='available' and archived_at is null
 and duration_hours=8760 and device_limit=2 and activated_at is null and first_user_id is null and activated_by_user_id is null
 and expires_at is null and activation_code is null and (owner_email is null or lower(trim(owner_email))=mail)
 and coalesce(notes,'') not ilike '%PROMO/PRUEBA%' for update;
 if exists(select from public.pc_license_devices where license_id=l.id) or not exists(select from public.pc_digital_catalog where product_code=item and delivery_type='download' and enabled)
 or (select count(distinct a.file_name) from public.pc_digital_assets a
 join storage.objects o on o.name=a.object_path and o.bucket_id='pc-digital-private'
 join storage.buckets b on b.id=o.bucket_id and not b.public
 where a.product_code=item and a.enabled and a.mime_type='application/pdf' and a.file_size>0 and (o.metadata->>'size')::bigint=a.file_size
 and starts_with(a.object_path,item||'/') and right(a.object_path,length(a.file_name)+1)='/'||a.file_name
 and a.file_name in (item||'_COLOR_V4_1.pdf',item||'_BN_V4_1.pdf'))<>2 then raise exception 'Revisar estado';end if;
 insert into easy01f.first_sale(license_id,order_ref,email_hash) values(l.id,l.order_ref,encode(sha256(convert_to(mail,'UTF8')),'hex'));
 update public.exp_licenses set owner_email=mail where id=l.id;
 update easy01f.products set enabled=true where sku=item;
 if not found then raise exception 'Falta producto';end if;
end;$$;
commit;
