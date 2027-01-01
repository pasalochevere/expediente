do $$begin
if exists(select from easy01f.products where enabled) or exists(select from easy01f.first_sale) then raise exception 'Active rollout';end if;
end;$$;
alter table easy01f.products drop constraint only_cach,add constraint only_classic check(not enabled or sku in ('BINGO-CACH-30','BINGO-HIT-30','BINGO-ROCK-30','BINGO-2000-30','BINGO-URB-30'));
alter table easy01f.first_sale drop constraint first_sale_order_ref_check, drop constraint first_sale_pkey,
 add primary key(license_id), add unique(order_ref),
 add check(order_ref ~ '^ML:BINGO-(CACH|HIT|ROCK|2000|URB)-30:[0-9]{16}$');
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
 if coalesce(l.product_code,'') not in ('BINGO-CACH-30','BINGO-HIT-30','BINGO-ROCK-30','BINGO-2000-30','BINGO-URB-30') then raise exception 'Invalid mode';end if;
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
 select * into l from public.exp_licenses where id=p_id and product_code in ('BINGO-CACH-30','BINGO-HIT-30','BINGO-ROCK-30','BINGO-2000-30','BINGO-URB-30') for update;
 if not found then raise exception 'Producto inválido';end if;
 if p_mode in ('purchase','owned','device') then
  return easy01f.pc_easy_redeem_candidate(null,p_uid,p_mail,p_device,p_label,p_code,p_mode,p_id,l.product_code,p_proof);
 end if;
 if p_mode is distinct from 'release' or nullif(trim(p_device),'') is null or p_device=p_target then raise exception 'Acción inválida';end if;
 select * into l from public.exp_licenses where id=p_id and product_code in ('BINGO-CACH-30','BINGO-HIT-30','BINGO-ROCK-30','BINGO-2000-30','BINGO-URB-30') and archived_at is null and activated_by_user_id=p_uid and (first_user_id is null or first_user_id=p_uid) and lower(trim(owner_email))=p_mail and activation_code=p_proof and status='active' and expires_at>clock_timestamp() for update;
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
 select exists(select from public.exp_licenses l where l.id=p_id and l.product_code in ('BINGO-CACH-30','BINGO-HIT-30','BINGO-ROCK-30','BINGO-2000-30','BINGO-URB-30')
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
 if l.product_code not in ('BINGO-CACH-30','BINGO-HIT-30','BINGO-ROCK-30','BINGO-2000-30','BINGO-URB-30') then raise exception 'Denied'; end if;
 if not a.enabled then
  if a.pilot_email_hash is null or encode(sha256(convert_to(lower(trim(l.owner_email)),'UTF8')),'hex') is distinct from a.pilot_email_hash
   or (p_op='redeem' and a.pilot_uid is not null and a.pilot_uid is distinct from p_uid)
   or a.pilot_ref is distinct from l.order_ref or l.source is distinct from 'direct' or (p_op='redeem' and lower(trim(l.owner_email)) is distinct from mail) or l.duration_hours<>8760 or l.device_limit<>2 then raise exception 'Denied';end if;
 elsif coalesce(l.product_code,'') not in ('BINGO-CACH-30','BINGO-HIT-30','BINGO-ROCK-30','BINGO-2000-30','BINGO-URB-30') or l.duration_hours is distinct from 8760 or l.device_limit is distinct from 2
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
 if not a.enabled then update easy01f.products set pilot_uid=p_uid where sku=a.sku;end if;
 return result-'activation_code';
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
 and l.product_code in ('BINGO-CACH-30','BINGO-HIT-30','BINGO-ROCK-30','BINGO-2000-30','BINGO-URB-30') and (l.source='direct' or split_part(l.order_ref,':',2)=l.product_code) and (l.owner_email is null or lower(trim(l.owner_email))=p_mail)
 and ((not a.enabled and a.pilot_ref=l.order_ref and l.source='direct' and lower(trim(l.owner_email))=p_mail and a.pilot_email_hash=encode(sha256(convert_to(p_mail,'UTF8')),'hex')) or (a.enabled and l.source='mercadolibre' and l.product_code in ('BINGO-CACH-30','BINGO-HIT-30','BINGO-ROCK-30','BINGO-2000-30','BINGO-URB-30')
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
