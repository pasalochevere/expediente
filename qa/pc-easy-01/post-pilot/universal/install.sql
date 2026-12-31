alter table easy01f.products drop constraint only_classic,
 add column adapter text not null default 'standard',
 add column approved text, add column verified_at timestamptz,
 add column hold text, add column prefix text;
alter table easy01f.first_sale drop constraint first_sale_order_ref_check,
 add constraint first_sale_order_ref_check check(order_ref ~ '^ML:[A-Z0-9-]+:[0-9]{16}$');
create function easy01f.sync_catalog() returns void language sql set search_path='' as $$
 insert into easy01f.products(sku) select product_code from public.pc_digital_catalog
 where product_code ~ '^[A-Z0-9-]+$' and product_code<>'MASTER-ALL' on conflict do nothing;
$$;
revoke all on function easy01f.sync_catalog() from public,anon,authenticated;
select easy01f.sync_catalog();
update easy01f.products set adapter=case
 when sku in ('PC-BMF27-PACK','PC-MV27-PACK','PC-TP-PREMIUM') then 'protected'
 when sku like 'PC-BMK-%' then 'kids'
 when sku like 'BINGO-%' then 'classic'
 when sku='PSQ-NAV-20' then 'bundle'
 else 'standard' end,
 hold=case sku when 'QMR-001' then 'En rediseño en el portal'
 when 'MON-001' then 'La ruta publicada es una presentación, sin editor verificable'
 when 'EXP-002' then 'Pendiente validar la apertura de la aplicación por partes'
 when 'TK-MAT-79' then 'Código histórico sin variante comercial. Usar DIG o PHY' end;
create view easy01f.inventory as
with assets as (
 select a.product_code,count(*) total,count(*) filter(where a.mime_type='application/pdf' and a.file_name ~* '[.]pdf$') pdf,
 count(*) filter(where a.mime_type='text/html' and a.file_name ~* '[.]html$') games,
 count(*) filter(where a.mime_type='application/zip' and a.file_name ~* '[.]zip$') packs,
 bool_and(o.id is not null and b.public is false and a.file_size>0 and starts_with(a.object_path,a.product_code||'/')
 and position('..' in a.object_path)=0 and (right(a.object_path,length(a.file_name)+1)='/'||a.file_name or a.mime_type='text/html' and right(a.object_path,length(a.file_name)+5)='/'||a.file_name||'.zip')
 and (o.metadata->>'size'=a.file_size::text or (a.mime_type='text/html' and (o.metadata->>'size')::bigint>a.file_size))) valid,
 jsonb_agg(jsonb_build_array(a.id,a.file_name,a.object_path,a.mime_type,a.file_size,o.id,o.version,o.metadata->>'eTag') order by a.id) manifest
 from public.pc_digital_assets a left join storage.objects o on o.bucket_id='pc-digital-private' and o.name=a.object_path
 left join storage.buckets b on b.id=o.bucket_id where a.enabled group by a.product_code
), profile as (
 select e.*,c.title,c.enabled live,c.delivery_type source_type,
 case when e.adapter='protected' then 'mixed' else c.delivery_type end modality,
 p.game_url route,coalesce(p.duration_hours,8760) hours,coalesce(p.device_limit,2) devices,
 coalesce(a.total,0) total,coalesce(a.pdf,0) pdf,coalesce(a.games,0) games,coalesce(a.packs,0) packs,a.valid,a.manifest
 from easy01f.products e join public.pc_digital_catalog c on c.product_code=e.sku
 left join public.pc_products p on p.product_code=e.sku left join assets a on a.product_code=e.sku
), checked as (
 select *,case
 when not live then 'Catálogo comercial desactivado'
 when hold is not null then hold
 when hours<>8760 or devices<>2 then 'Revisar vigencia o dispositivos'
 when adapter='kids' then 'Requiere autorización específica por volumen y pack'
 when modality in ('app','mixed') and adapter='standard' and coalesce(route,'') !~ '^https://pasalochevere[.]github[.]io/expediente/[A-Za-z0-9_/-]*$' then 'Ruta no validada'
 when modality in ('download','mixed') and pdf=0 then 'Sin PDF privado habilitado en el catálogo'
 when modality in ('download','mixed') and valid is not true then 'Revisar archivo, ubicación o tamaño'
 when adapter='classic' and (pdf<>2 or total<>2) then 'Falta el par de cartones'
 when adapter='protected' and (games<>1 or total<>pdf+1) then 'Juego protegido incompleto'
 when adapter='bundle' and (packs<>1 or total<>pdf+1) then 'Paquete incompleto'
 when adapter='standard' and (total<>pdf or (modality='app' and total<>0)) then 'Recursos sin modalidad compatible'
 when modality not in ('app','mixed','download') or adapter not in ('classic','standard','bundle','protected') then 'Modalidad no admitida'
 end reason, encode(sha256(convert_to(jsonb_build_array(sku,title,source_type,live,adapter,route,hours,devices,manifest,prefix)::text,'UTF8')),'hex') revision from profile
)
select *,coalesce(enabled and reason is null and approved=revision,false) eligible from checked;
revoke all on easy01f.inventory from public,anon,authenticated;
create function public.pc_easy_profiles() returns jsonb language sql security definer stable set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('sku',sku,'title',title,'mode',modality,'route',route,'adapter',adapter,'prefix',prefix,'eligible',eligible,'hours',hours,'devices',devices)), '[]') from easy01f.inventory where approved is not null or adapter='classic'
$$;
revoke all on function public.pc_easy_profiles() from public,anon,authenticated;
grant execute on function public.pc_easy_profiles() to service_role;
CREATE OR REPLACE FUNCTION easy01f.pc_easy_redeem_candidate(p_token_hash text, p_user_id uuid, p_email text, p_device_id text, p_label text, p_activation_code text, p_mode text DEFAULT 'claim'::text, p_id uuid DEFAULT NULL::uuid, p_product text DEFAULT NULL::text, p_proof text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare l public.exp_licenses%rowtype; c easy01f.claims%rowtype; lid uuid; used integer; stamp timestamptz;
begin
 if p_user_id is null or coalesce(trim(p_email),'')='' or coalesce(trim(p_device_id),'')='' or length(p_device_id)>120 then raise exception 'Identidad o dispositivo inválido'; end if;
 if p_mode='claim' then
  select license_id into lid from easy01f.claims where token_hash=p_token_hash;
 elsif p_mode in ('purchase','owned','device') and p_token_hash is null then
  lid:=p_id;
 else raise exception 'Modo inválido'; end if;
 select * into l from public.exp_licenses where id=lid for update;
 if not found then raise exception 'Acceso no disponible'; end if;
 if p_mode='claim' then
  select * into c from easy01f.claims where token_hash=p_token_hash and license_id=lid for update;
  if not found or c.revoked_at is not null or c.expires_at<=clock_timestamp()
   or l.source not in ('mercadolibre','direct') or l.order_ref is null or l.product_code='MASTER-ALL'
   or (c.consumed_by is not null and c.consumed_by<>p_user_id) then raise exception 'Enlace no disponible'; end if;
 elsif l.product_code is distinct from p_product
  or (p_mode='purchase' and (p_proof is null or l.license_key is distinct from p_proof))
  or (p_mode='owned' and lower(trim(l.owner_email)) is distinct from lower(trim(p_email)))
  or (p_mode='device' and (l.status<>'active' or p_proof is null or l.activation_code is distinct from p_proof))
 then raise exception 'Acceso no disponible'; end if;
 if coalesce(l.product_code,'') not in (select sku from easy01f.products where approved is not null or adapter='classic') then raise exception 'Invalid mode';end if;
 if exists(select from easy01f.first_sale f where f.license_id=l.id and
 (f.order_ref is distinct from l.order_ref or f.email_hash is distinct from encode(sha256(convert_to(lower(trim(p_email)),'UTF8')),'hex'))) then raise exception 'Titular incorrecto';end if;
 if l.product_code='PC-TP-PREMIUM' then
  perform 1 from public.pc_digital_catalog where product_code=l.product_code and enabled is true for share;
  if not found or l.duration_hours is distinct from 8760 or l.device_limit is distinct from 2 then raise exception 'Producto no disponible'; end if;
 end if;
 stamp:=clock_timestamp();
 if p_mode='claim' and c.expires_at<=stamp then raise exception 'Enlace no disponible'; end if;
 if coalesce(l.device_limit,0)<1 or l.duration_hours is null or exists(
   select 1 from public.pc_license_devices where license_id=l.id and user_id is distinct from p_user_id
 ) then raise exception 'Acceso requiere revisión'; end if;
 if l.archived_at is not null or l.status not in ('available','active')
 or (l.activated_by_user_id is not null and l.activated_by_user_id<>p_user_id)
 or (l.first_user_id is not null and l.first_user_id<>p_user_id)
 or (l.owner_email is not null and lower(trim(l.owner_email))<>lower(trim(p_email)))
 or (l.expires_at is not null and l.expires_at<=stamp) then raise exception 'Acceso no disponible para esta cuenta'; end if;
 if l.status='active' and (l.activated_by_user_id is distinct from p_user_id or l.activated_at is null or l.expires_at is null or l.activation_code is null) then raise exception 'Acceso requiere revisión'; end if;
 if not exists(select 1 from public.pc_license_devices where license_id=l.id and device_id=p_device_id) then
  select count(*) into used from public.pc_license_devices where license_id=l.id;
  if used>=l.device_limit then raise exception 'Límite de dispositivos alcanzado'; end if;
 end if;
 if l.status='available' then
  if l.activated_at is not null or l.expires_at is not null or l.duration_hours<=0 or coalesce(trim(p_activation_code),'')='' then raise exception 'Acceso requiere revisión'; end if;
  update public.exp_licenses set activation_code=coalesce(activation_code,p_activation_code),
   activated_by_user_id=p_user_id,first_user_id=p_user_id,owner_email=lower(trim(p_email)),activated_at=stamp,
   expires_at=stamp+make_interval(hours=>l.duration_hours),status='active'
   where id=l.id returning * into l;
 end if;
 insert into public.pc_license_devices(license_id,user_id,device_id,label,last_seen_at)
 values(l.id,p_user_id,p_device_id,left(p_label,160),stamp)
 on conflict(license_id,device_id) do update set last_seen_at=excluded.last_seen_at,label=coalesce(excluded.label,public.pc_license_devices.label);
 if p_mode<>'claim' then
  update easy01f.claims set revoked_at=stamp where license_id=l.id and consumed_at is null and revoked_at is null;
 end if;
 update easy01f.claims set consumed_at=coalesce(consumed_at,stamp),consumed_by=p_user_id where token_hash=p_token_hash;
 select count(*) into used from public.pc_license_devices where license_id=l.id;
 return jsonb_build_object('product_code',l.product_code,'activation_code',l.activation_code,'activated_at',l.activated_at,
 'expires_at',l.expires_at,'duration_hours',l.duration_hours,'device_limit',l.device_limit,'devices_used',used,'status',l.status);
end;$function$
;
CREATE OR REPLACE FUNCTION public.pc_cach_access(p_mode text, p_id uuid, p_uid uuid, p_mail text, p_device text, p_label text, p_code text, p_proof text, p_target text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare l public.exp_licenses%rowtype;
begin
 if not exists(select from auth.users where id=p_uid and lower(email)=p_mail and email_confirmed_at is not null and not is_anonymous and deleted_at is null and (banned_until is null or banned_until<now())) then raise exception 'Cuenta inválida';end if;
 select * into l from public.exp_licenses where id=p_id and product_code in (select sku from easy01f.products where approved is not null or adapter='classic') for update;
 if not found then raise exception 'Producto inválido';end if;
 if p_mode in ('purchase','owned','device') then
  return easy01f.pc_easy_redeem_candidate(null,p_uid,p_mail,p_device,p_label,p_code,p_mode,p_id,l.product_code,p_proof);
 end if;
 if p_mode is distinct from 'release' or nullif(trim(p_device),'') is null or p_device=p_target then raise exception 'Acción inválida';end if;
 select * into l from public.exp_licenses where id=p_id and product_code in (select sku from easy01f.products where approved is not null or adapter='classic') and archived_at is null and activated_by_user_id=p_uid and (first_user_id is null or first_user_id=p_uid) and lower(trim(owner_email))=p_mail and activation_code=p_proof and status='active' and expires_at>clock_timestamp() for update;
 if not found or not exists(select from public.pc_license_devices where license_id=p_id and user_id=p_uid and device_id=p_device) then raise exception 'Acceso denegado';end if;
 delete from public.pc_license_devices where license_id=p_id and device_id=p_target and user_id=p_uid;
 if not found then raise exception 'Dispositivo inexistente';end if;
 return jsonb_build_object('ok',true,'device_limit',l.device_limit,'devices_used',(select count(*) from public.pc_license_devices where license_id=p_id));
end;$function$
;
CREATE OR REPLACE FUNCTION public.pc_cach_delivery(p_id uuid, p_uid uuid, p_mail text, p_device text)
 RETURNS boolean
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(select from public.exp_licenses l where l.id=p_id and l.product_code in (select sku from easy01f.products where approved is not null or adapter='classic')
 and l.status='active' and l.archived_at is null and l.expires_at>clock_timestamp()
 and l.activated_at<=clock_timestamp() and l.activated_by_user_id=p_uid
 and (l.first_user_id is null or l.first_user_id=p_uid) and lower(trim(l.owner_email))=lower(trim(p_mail))
 and nullif(trim(p_device),'') is not null and l.device_limit>0
 and exists(select from public.pc_license_devices where license_id=p_id and device_id=p_device and user_id=p_uid)
 and (select count(*) from public.pc_license_devices where license_id=p_id)<=l.device_limit);
$function$;
CREATE OR REPLACE FUNCTION public.pc_easy01f_gate(p_op text, p_uid uuid, p_session uuid, p_hash text, p_id uuid, p_device text, p_label text, p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare l public.exp_licenses%rowtype; a easy01f.products%rowtype; mail text; started timestamptz; lid uuid; exp timestamptz; issued timestamptz; result jsonb;
begin
 select lower(u.email), s.created_at into mail,started from auth.users u join auth.sessions s on s.user_id=u.id
 where u.id=p_uid and s.id=p_session and u.email_confirmed_at is not null and u.deleted_at is null and not u.is_anonymous
 and (s.not_after is null or s.not_after>clock_timestamp()) and (u.banned_until is null or u.banned_until<clock_timestamp());
 if not found or mail is null then raise exception 'Denied'; end if;
 if p_op in ('issue','can_issue') then
  if not exists(select 1 from easy01f.operators where uid=p_uid) then raise exception 'Denied';end if;
  lid:=p_id;
 elsif p_op='redeem' then
  select license_id,issued_at into lid,issued from easy01f.claims where token_hash=p_hash and revoked_at is null and consumed_at is null and expires_at>clock_timestamp();
  if not found then raise exception 'Denied';end if;
 else raise exception 'Denied';end if;
 select * into l from public.exp_licenses where id=lid for update;
 if not found or l.status is distinct from 'available' or l.archived_at is not null or l.activated_at is not null or l.expires_at is not null or l.first_user_id is not null or l.activated_by_user_id is not null or l.order_ref is null or l.product_code='MASTER-ALL' or exists(select from public.pc_license_devices where license_id=l.id) then raise exception 'Denied';end if;
 select * into a from easy01f.products where sku=l.product_code for update;
 if not found or not exists(select from public.pc_digital_catalog where enabled and product_code=l.product_code) then raise exception 'Denied'; end if;
 if l.product_code not in (select sku from easy01f.products where approved is not null or adapter='classic') then raise exception 'Denied'; end if;
 if a.enabled and not exists(select from easy01f.inventory where sku=l.product_code and eligible) then raise exception 'Not certified';end if;
 if not a.enabled then
  if a.pilot_email_hash is null or encode(sha256(convert_to(lower(trim(l.owner_email)),'UTF8')),'hex') is distinct from a.pilot_email_hash
   or (p_op='redeem' and a.pilot_uid is not null and a.pilot_uid is distinct from p_uid)
   or a.pilot_ref is distinct from l.order_ref or l.source is distinct from 'direct' or (p_op='redeem' and lower(trim(l.owner_email)) is distinct from mail) or l.duration_hours<>8760 or l.device_limit<>2 then raise exception 'Denied';end if;
 elsif coalesce(l.product_code,'') not in (select sku from easy01f.products where approved is not null or adapter='classic') or l.duration_hours is distinct from 8760 or l.device_limit is distinct from 2
 or not exists(select from easy01f.first_sale f where f.license_id=l.id and f.order_ref=l.order_ref
 and f.email_hash=encode(sha256(convert_to(lower(trim(l.owner_email)),'UTF8')),'hex')
 and (p_op<>'redeem' or lower(trim(l.owner_email))=mail))
 or l.source is distinct from 'mercadolibre' or l.order_ref!~'^ML:[A-Za-z0-9-]+:[0-9]{16}$' or split_part(l.order_ref,':',2)<>l.product_code or coalesce(l.notes,'') ilike '%PROMO/PRUEBA%' then raise exception 'Denied';end if;
 if p_op='can_issue' then return jsonb_build_object('ok',true);end if;
 if p_op='issue' then
  exp:=now()+interval '7 days';
  perform easy01f.pc_easy_issue_candidate(lid,p_hash,exp);
  return jsonb_build_object('expires_at',exp);
 end if;
 if not exists(select 1 from easy01f.claims where token_hash=p_hash and requested_at>=issued and requested_at<=started and requested_at>clock_timestamp()-interval '30 minutes' and requested_email_hash=encode(sha256(convert_to(mail,'UTF8')),'hex')) then raise exception 'Fresh confirmation required';end if;
 result:=easy01f.pc_easy_redeem_candidate(p_hash,p_uid,mail,p_device,p_label,p_code);
 if a.enabled and not exists(select from easy01f.inventory where sku=l.product_code and eligible) then raise exception 'Not certified';end if;
 if not a.enabled then update easy01f.products set pilot_uid=p_uid where sku=a.sku;end if;
 return (result-'activation_code')||jsonb_build_object('delivery_type',(select modality from easy01f.inventory where sku=l.product_code));
end;$function$
;
CREATE OR REPLACE FUNCTION public.pc_easy01f_mail(p_hash text, p_mail text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare lid uuid;
begin
 select l.id into lid from easy01f.claims c join public.exp_licenses l on l.id=c.license_id join easy01f.products a on a.sku=l.product_code
 where c.token_hash=p_hash and c.revoked_at is null and c.consumed_at is null and c.expires_at>clock_timestamp() and l.archived_at is null and l.status='available'
 and l.product_code in (select sku from easy01f.products where approved is not null or adapter='classic') and (l.source='direct' or split_part(l.order_ref,':',2)=l.product_code) and (l.owner_email is null or lower(trim(l.owner_email))=p_mail)
 and ((not a.enabled and a.pilot_ref=l.order_ref and l.source='direct' and lower(trim(l.owner_email))=p_mail and a.pilot_email_hash=encode(sha256(convert_to(p_mail,'UTF8')),'hex')) or (a.enabled and exists(select from easy01f.inventory where sku=l.product_code and eligible) and l.source='mercadolibre' and l.product_code in (select sku from easy01f.products where approved is not null or adapter='classic')
 and lower(trim(l.owner_email))=p_mail and l.duration_hours=8760 and l.device_limit=2
 and exists(select from easy01f.first_sale f where f.license_id=l.id and f.order_ref=l.order_ref and f.email_hash=encode(sha256(convert_to(p_mail,'UTF8')),'hex'))));
 if not found then return false;end if;
 if not easy01f.pc_easy_allow_attempt_candidate(lid,'issue') then return false;end if;
 update easy01f.claims set requested_at=clock_timestamp(),requested_email_hash=encode(sha256(convert_to(p_mail,'UTF8')),'hex')
 where token_hash=p_hash and consumed_at is null and revoked_at is null and (requested_at is null or requested_at<clock_timestamp()-interval '60 seconds');
 if not found then return false; end if;
 perform pg_advisory_xact_lock(19307,1);
 delete from easy01f.mail_log where sent_at<=clock_timestamp()-interval '1 hour';
 if (select count(*) from easy01f.mail_log)>=2 then raise exception 'Mail quota';end if;
 insert into easy01f.mail_log default values;
 return true;
end;$function$
;
notify pgrst,'reload schema';
create function public.pc_easy_sale(p_uid uuid,p_session uuid,p_id uuid,p_ref text,p_mail text,p_hash text,p_commit boolean)
returns jsonb language plpgsql security definer set search_path='' as $$
declare l public.exp_licenses%rowtype; h text; addr text:=lower(trim(p_mail));
begin
 if not exists(select from auth.sessions s join auth.users u on s.user_id=u.id join easy01f.operators o on o.uid=u.id
 where s.id=p_session and u.id=p_uid and u.email_confirmed_at is not null and not u.is_anonymous and u.deleted_at is null
 and (s.not_after is null or s.not_after>now()) and (u.banned_until is null or u.banned_until<now())) then raise exception 'Denied';end if;
 select * into strict l from public.exp_licenses where id=p_id for update;
 if l.source is distinct from 'mercadolibre' or l.product_code is null or l.order_ref is distinct from p_ref
 or l.order_ref is null or l.order_ref !~ '^ML:[A-Z0-9-]+:[0-9]{16}$' or split_part(l.order_ref,':',2)<>l.product_code
 or l.status is distinct from 'available' or l.archived_at is not null or l.activation_code is not null
 or l.activated_at is not null or l.activated_by_user_id is not null or l.first_user_id is not null or l.expires_at is not null
 or l.duration_hours is distinct from 8760 or l.device_limit is distinct from 2
 or coalesce(l.notes,'') ilike '%PROMO/PRUEBA%' or exists(select from public.pc_license_devices where license_id=l.id)
 or not exists(select from easy01f.inventory where sku=l.product_code and eligible) then raise exception 'Denied';end if;
 if p_commit is not true then return jsonb_build_object('ok',true);end if;
 if addr is null or addr !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' or length(addr)>254
 or (l.owner_email is not null and lower(trim(l.owner_email)) is distinct from addr) then raise exception 'Denied';end if;
 h:=encode(sha256(convert_to(addr,'UTF8')),'hex');
 insert into easy01f.first_sale(license_id,order_ref,email_hash) values(l.id,l.order_ref,h) on conflict(license_id) do nothing;
 if not exists(select from easy01f.first_sale where license_id=l.id and order_ref=l.order_ref and email_hash=h) then raise exception 'Denied';end if;
 update public.exp_licenses set owner_email=addr where id=l.id and owner_email is null;
 return public.pc_easy01f_gate('issue',p_uid,p_session,p_hash,p_id,null,null,null);
end;$$;
revoke all on function public.pc_easy_sale(uuid,uuid,uuid,text,text,text,boolean) from public,anon,authenticated;
grant execute on function public.pc_easy_sale(uuid,uuid,uuid,text,text,text,boolean) to service_role;
create function easy01f.certify(p_sku text,p_revision text,p_route boolean,p_play boolean)
returns void language plpgsql set search_path='' as $$
declare i easy01f.inventory%rowtype; l easy_g3.exp_licenses%rowtype; required int;
begin
 perform 1 from easy01f.products where sku=p_sku for update;
 select * into strict i from easy01f.inventory where sku=p_sku;
 if i.reason is not null or i.revision is distinct from p_revision or not exists
 (select from easy_g3.inventory q where q.sku=i.sku and q.revision=i.revision and q.approved=q.revision and q.reason is null) then raise exception 'Config changed or unapproved %',p_sku;end if;
 select * into strict l from easy_g3.exp_licenses where product_code=p_sku and status='active' and archived_at is null and source='direct' and
 (order_ref='DIRECT:'||p_sku||':UNIVERSAL-QA' or i.adapter='classic') and expires_at>now();
 if l.first_user_id is distinct from l.activated_by_user_id or l.device_limit<>2 or l.expires_at-l.activated_at is distinct from interval '365 days'
 or not exists(select from easy_g3.pc_license_devices d where d.license_id=l.id and public.pc_g3_cach_delivery(l.id,l.activated_by_user_id,l.owner_email,d.device_id))
 then raise exception 'Internal license incomplete %',p_sku;end if;
 if i.modality='app' and p_route is not true or i.modality='mixed' and p_play is not true then raise exception 'Route or game missing';end if;
 required:=i.pdf+i.packs;
 if (select count(distinct a.id) from public.pc_digital_assets a join easy_g3.pc_digital_download_events ev on ev.asset_id=a.id and ev.license_id=l.id and ev.user_id=l.activated_by_user_id and ev.event_type='received' and ev.created_at>=a.created_at
 where a.product_code=p_sku and a.enabled and a.mime_type in ('application/pdf','application/zip'))<>required then raise exception 'Missing transfers %',p_sku;end if;
 update easy01f.products set approved=i.revision,verified_at=now(),enabled=true where sku=p_sku;
end;$$;
revoke all on function easy01f.certify(text,text,boolean,boolean) from public,anon,authenticated;
