-- PC-EASY-01D | CANDIDATE ONLY. Do not apply to production.
-- Requires isolated QA and migration review. Edge must authenticate with auth.getUser()
-- and pass only server-derived user ID/email. Never expose service_role to browser.
begin;
create schema if not exists pc_easy_private;
revoke all on schema pc_easy_private from public, anon, authenticated;
grant usage on schema pc_easy_private to service_role;
create table pc_easy_private.claims (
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
alter table pc_easy_private.claims enable row level security;
revoke all on pc_easy_private.claims from public, anon, authenticated;
grant select,insert,update on pc_easy_private.claims to service_role;
create index on pc_easy_private.claims(license_id);
-- Issue only after admin authorization + sale/delivery checks in the Edge handler.
-- Caller generates 32 random bytes (base64url), stores SHA-256 hex only.
create function public.pc_easy_issue_candidate(p_license_id uuid,p_token_hash text,p_expires_at timestamptz)
returns void language plpgsql security invoker set search_path='' as $$
declare l public.exp_licenses%rowtype;
begin
 select * into l from public.exp_licenses where id=p_license_id for update;
 if not found or l.source<>'mercadolibre' or l.status<>'available' or l.archived_at is not null
 or l.product_code='MASTER-ALL' or l.activated_by_user_id is not null or l.activated_at is not null
 or l.order_ref is null then raise exception 'Acceso no elegible'; end if;
 if p_expires_at is null or p_expires_at<=now() or p_expires_at>now()+interval '7 days' then raise exception 'Plazo inválido'; end if;
 update pc_easy_private.claims set revoked_at=now() where license_id=l.id and consumed_at is null and revoked_at is null;
 insert into pc_easy_private.claims(token_hash,license_id,expires_at) values(p_token_hash,l.id,p_expires_at);
end;$$;
revoke all on function public.pc_easy_issue_candidate(uuid,text,timestamptz) from public,anon,authenticated;
grant execute on function public.pc_easy_issue_candidate(uuid,text,timestamptz) to service_role;
-- Lock the license BEFORE the claim, using the same lock order as issuing.
-- Manual and quick paths enter one service-only transaction. Never accept
-- user identity, mode, product or license ID directly from the browser.
create function public.pc_easy_redeem_candidate(p_token_hash text,p_user_id uuid,p_email text,p_device_id text,p_label text,p_activation_code text,
 p_mode text default 'claim',p_id uuid default null,p_product text default null,p_proof text default null)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare l public.exp_licenses%rowtype; c pc_easy_private.claims%rowtype; lid uuid; used integer; stamp timestamptz;
begin
 if p_user_id is null or coalesce(trim(p_email),'')='' or coalesce(trim(p_device_id),'')='' or length(p_device_id)>120 then raise exception 'Identidad o dispositivo inválido'; end if;
 if p_mode='claim' then
  select license_id into lid from pc_easy_private.claims where token_hash=p_token_hash;
 elsif p_mode in ('purchase','owned','device') and p_token_hash is null then
  lid:=p_id;
 else raise exception 'Modo inválido'; end if;
 select * into l from public.exp_licenses where id=lid for update;
 if not found then raise exception 'Acceso no disponible'; end if;
 if p_mode='claim' then
  select * into c from pc_easy_private.claims where token_hash=p_token_hash and license_id=lid for update;
  if not found or c.revoked_at is not null or c.expires_at<=clock_timestamp()
   or l.source is distinct from 'mercadolibre' or l.order_ref is null or l.product_code='MASTER-ALL'
   or (c.consumed_by is not null and c.consumed_by<>p_user_id) then raise exception 'Enlace no disponible'; end if;
 elsif l.product_code is distinct from p_product
  or (p_mode='purchase' and (p_proof is null or l.license_key is distinct from p_proof))
  or (p_mode='owned' and lower(trim(l.owner_email)) is distinct from lower(trim(p_email)))
  or (p_mode='device' and (l.status<>'active' or p_proof is null or l.activation_code is distinct from p_proof))
 then raise exception 'Acceso no disponible'; end if;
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
 update pc_easy_private.claims set consumed_at=coalesce(consumed_at,stamp),consumed_by=p_user_id where token_hash=p_token_hash;
 select count(*) into used from public.pc_license_devices where license_id=l.id;
 return jsonb_build_object('product_code',l.product_code,'activation_code',l.activation_code,'activated_at',l.activated_at,
 'expires_at',l.expires_at,'duration_hours',l.duration_hours,'device_limit',l.device_limit,'devices_used',used,'status',l.status);
end;$$;
revoke all on function public.pc_easy_redeem_candidate(text,uuid,text,text,text,text,text,uuid,text,text) from public,anon,authenticated;
grant execute on function public.pc_easy_redeem_candidate(text,uuid,text,text,text,text,text,uuid,text,text) to service_role;
commit;
-- No grants to browser roles. No license rows inserted or updated on installation.
-- Do not run on live DB: integration, role, concurrency, rollback tests required.
