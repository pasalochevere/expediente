create schema easy01f;
revoke all on schema easy01f from public, anon, authenticated;
grant usage on schema easy01f to service_role;
create table easy01f.claims (
 token_hash text primary key check (token_hash ~ '^[0-9a-f]{64}$'),
 license_id uuid not null references public.exp_licenses(id) on delete cascade,
 issued_at timestamptz not null default now(),
 expires_at timestamptz not null,
 consumed_at timestamptz,
 consumed_by uuid,
 revoked_at timestamptz,
 check (expires_at > issued_at),
 check ((consumed_at is null) = (consumed_by is null))
);
alter table easy01f.claims enable row level security;
revoke all on easy01f.claims from public, anon, authenticated;
grant select,insert,update on easy01f.claims to service_role;
create index on easy01f.claims(license_id);
-- Issue only after admin authorization + sale/delivery checks in the Edge handler.
-- Caller generates 32 random bytes (base64url), stores SHA-256 hex only.
create function easy01f.pc_easy_issue_candidate(p_license_id uuid,p_token_hash text,p_expires_at timestamptz)
returns void language plpgsql security invoker set search_path='' as $$
declare l public.exp_licenses%rowtype;
begin
 select * into l from public.exp_licenses where id=p_license_id for update;
 if not found or l.source not in ('mercadolibre','direct') or l.status<>'available' or l.archived_at is not null
 or l.product_code='MASTER-ALL' or l.activated_by_user_id is not null or l.activated_at is not null
 or l.order_ref is null then raise exception 'Acceso no elegible'; end if;
 if p_expires_at is null or p_expires_at<=now() or p_expires_at>now()+interval '7 days' then raise exception 'Plazo inválido'; end if;
 update easy01f.claims set revoked_at=now() where license_id=l.id and consumed_at is null and revoked_at is null;
 insert into easy01f.claims(token_hash,license_id,expires_at) values(p_token_hash,l.id,p_expires_at);
end;$$;
revoke all on function easy01f.pc_easy_issue_candidate(uuid,text,timestamptz) from public,anon,authenticated;
grant execute on function easy01f.pc_easy_issue_candidate(uuid,text,timestamptz) to service_role;
-- Lock the license BEFORE the claim, using the same lock order as issuing.
-- Manual and quick paths enter one service-only transaction. Never accept
-- user identity, mode, product or license ID directly from the browser.
create function easy01f.pc_easy_redeem_candidate(p_token_hash text,p_user_id uuid,p_email text,p_device_id text,p_label text,p_activation_code text,
 p_mode text default 'claim',p_id uuid default null,p_product text default null,p_proof text default null)
returns jsonb language plpgsql security invoker set search_path='' as $$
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
 if p_mode<>'claim' then raise exception 'Invalid mode';end if;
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
 update easy01f.claims set consumed_at=coalesce(consumed_at,stamp),consumed_by=p_user_id where token_hash=p_token_hash;
 select count(*) into used from public.pc_license_devices where license_id=l.id;
 return jsonb_build_object('product_code',l.product_code,'activation_code',l.activation_code,'activated_at',l.activated_at,
 'expires_at',l.expires_at,'duration_hours',l.duration_hours,'device_limit',l.device_limit,'devices_used',used,'status',l.status);
end;$$;
revoke all on function easy01f.pc_easy_redeem_candidate(text,uuid,text,text,text,text,text,uuid,text,text) from public,anon,authenticated;
grant execute on function easy01f.pc_easy_redeem_candidate(text,uuid,text,text,text,text,text,uuid,text,text) to service_role;
create table easy01f.attempts(
 user_id uuid not null, action text not null check(action in ('issue','redeem')),
 window_start timestamptz not null, attempts integer not null check(attempts>0),
 primary key(user_id,action)
);
alter table easy01f.attempts enable row level security;
revoke all on easy01f.attempts from public,anon,authenticated;
grant select,insert,update,delete on easy01f.attempts to service_role;
-- Separate RPC transaction so failures in redeem still count; per-user fixed window.
create function easy01f.pc_easy_allow_attempt_candidate(p_user_id uuid,p_action text)
returns boolean language plpgsql security invoker set search_path='' as $$
declare n integer; bucket timestamptz:=date_trunc('minute',clock_timestamp());
begin
 if p_user_id is null or p_action is null or p_action not in ('issue','redeem') then return false; end if;
 insert into easy01f.attempts as a(user_id,action,window_start,attempts)
 values(p_user_id,p_action,bucket,1)
 on conflict(user_id,action) do update set
 attempts=case when a.window_start<excluded.window_start then 1 else least(a.attempts+1,1000) end,
 window_start=greatest(a.window_start,excluded.window_start)
 returning attempts into n;
 return n<=case when p_action='issue' then 5 else 10 end;
end;$$;
revoke all on function easy01f.pc_easy_allow_attempt_candidate(uuid,text) from public,anon,authenticated;
grant execute on function easy01f.pc_easy_allow_attempt_candidate(uuid,text) to service_role;
-- Default closed. Pilot rules and administrators are populated privately.
alter table easy01f.claims add column requested_at timestamptz, add column requested_email_hash text;
create table easy01f.operators(uid uuid primary key);
create table easy01f.products(sku text primary key, enabled boolean not null default false, pilot_ref text unique, pilot_uid uuid, pilot_email_hash text);
alter table easy01f.operators enable row level security;
alter table easy01f.products enable row level security;
revoke all on all tables in schema easy01f from public,anon,authenticated;
insert into easy01f.products(sku) select product_code from public.pc_digital_catalog where enabled and product_code<>'MASTER-ALL';
create function public.pc_easy01f_gate(p_op text,p_uid uuid,p_session uuid,p_hash text,p_id uuid,p_device text,p_label text,p_code text)
returns jsonb language plpgsql security definer set search_path='' as $$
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
 if not a.enabled then
  if a.pilot_email_hash is null or encode(extensions.digest(lower(trim(l.owner_email)),'sha256'),'hex') is distinct from a.pilot_email_hash
   or (p_op='redeem' and a.pilot_uid is not null and a.pilot_uid is distinct from p_uid)
   or a.pilot_ref is distinct from l.order_ref or l.source is distinct from 'direct' or (p_op='redeem' and lower(trim(l.owner_email)) is distinct from mail) or l.duration_hours<>8760 or l.device_limit<>2 then raise exception 'Denied';end if;
 elsif l.source is distinct from 'mercadolibre' or l.order_ref!~'^ML:[A-Za-z0-9-]+:[0-9]{16}$' or split_part(l.order_ref,':',2)<>l.product_code or coalesce(l.notes,'') ilike '%PROMO/PRUEBA%' then raise exception 'Denied';end if;
 if p_op='can_issue' then return jsonb_build_object('ok',true);end if;
 if p_op='issue' then
  exp:=now()+interval '7 days';
  perform easy01f.pc_easy_issue_candidate(lid,p_hash,exp);
  return jsonb_build_object('expires_at',exp);
 end if;
 if not exists(select 1 from easy01f.claims where token_hash=p_hash and requested_at>=issued and requested_at<=started and requested_at>clock_timestamp()-interval '30 minutes' and requested_email_hash=encode(extensions.digest(mail,'sha256'),'hex')) then raise exception 'Fresh confirmation required';end if;
 result:=easy01f.pc_easy_redeem_candidate(p_hash,p_uid,mail,p_device,p_label,p_code);
 if not a.enabled then update easy01f.products set pilot_uid=p_uid where sku=a.sku;end if;
 return result-'activation_code';
end;$$;
revoke all on function public.pc_easy01f_gate(text,uuid,uuid,text,uuid,text,text,text) from public,anon,authenticated;
grant execute on function public.pc_easy01f_gate(text,uuid,uuid,text,uuid,text,text,text) to service_role;
create function public.pc_easy01f_limit(p_user_id uuid,p_action text) returns boolean language sql security definer set search_path='' as $$
 select easy01f.pc_easy_allow_attempt_candidate(p_user_id,p_action)
$$;
revoke all on function public.pc_easy01f_limit(uuid,text) from public,anon,authenticated;
grant execute on function public.pc_easy01f_limit(uuid,text) to service_role;
create function public.pc_easy01f_mail(p_hash text,p_mail text) returns boolean language plpgsql security definer set search_path='' as $$
declare lid uuid;
begin
 select l.id into lid from easy01f.claims c join public.exp_licenses l on l.id=c.license_id join easy01f.products a on a.sku=l.product_code
 where c.token_hash=p_hash and c.revoked_at is null and c.consumed_at is null and c.expires_at>clock_timestamp() and l.archived_at is null and l.status='available'
 and (l.owner_email is null or lower(trim(l.owner_email))=p_mail)
 and ((not a.enabled and a.pilot_ref=l.order_ref and l.source='direct' and lower(trim(l.owner_email))=p_mail and a.pilot_email_hash=encode(extensions.digest(p_mail,'sha256'),'hex')) or (a.enabled and l.source='mercadolibre'));
 if not found then return false;end if;
 if not easy01f.pc_easy_allow_attempt_candidate(lid,'issue') then return false;end if;
 update easy01f.claims set requested_at=clock_timestamp(),requested_email_hash=encode(extensions.digest(p_mail,'sha256'),'hex')
 where token_hash=p_hash and consumed_at is null and revoked_at is null and (requested_at is null or requested_at<clock_timestamp()-interval '60 seconds');
 return found;
end;$$;
revoke all on function public.pc_easy01f_mail(text,text) from public,anon,authenticated;
grant execute on function public.pc_easy01f_mail(text,text) to service_role;
