create schema easy01e;
revoke all on schema easy01e from public,anon,authenticated;
create table easy01e.exp_licenses (like public.exp_licenses including defaults including constraints including indexes);
create table easy01e.pc_license_devices (like public.pc_license_devices including defaults including constraints including indexes);
alter table easy01e.pc_license_devices add foreign key(license_id) references easy01e.exp_licenses(id);
create table easy01e.pilot(singleton boolean primary key default true check(singleton),uid uuid not null,license_id uuid references easy01e.exp_licenses(id),proof text not null,enabled boolean not null default true);
alter table easy01e.exp_licenses enable row level security;
alter table easy01e.pc_license_devices enable row level security;
alter table easy01e.pilot enable row level security;
create table easy01e.claims (
 token_hash text primary key check (token_hash ~ '^[0-9a-f]{64}$'),
 license_id uuid not null references easy01e.exp_licenses(id) on delete cascade,
 issued_at timestamptz not null default now(),
 expires_at timestamptz not null,
 consumed_at timestamptz,
 consumed_by uuid,
 revoked_at timestamptz,
 check (expires_at > issued_at),
 check ((consumed_at is null) = (consumed_by is null))
);
alter table easy01e.claims enable row level security;
revoke all on easy01e.claims from public, anon, authenticated;
grant select,insert,update on easy01e.claims to service_role;
create index on easy01e.claims(license_id);
-- Issue only after admin authorization + sale/delivery checks in the Edge handler.
-- Caller generates 32 random bytes (base64url), stores SHA-256 hex only.
create function easy01e.pc_easy_issue_candidate(p_license_id uuid,p_token_hash text,p_expires_at timestamptz)
returns void language plpgsql security invoker set search_path='' as $$
declare l easy01e.exp_licenses%rowtype;
begin
 select * into l from easy01e.exp_licenses where id=p_license_id for update;
 if not found or l.source<>'qa01e' or l.status<>'available' or l.archived_at is not null
 or l.product_code='MASTER-ALL' or l.activated_by_user_id is not null or l.activated_at is not null
 or l.order_ref is null then raise exception 'Acceso no elegible'; end if;
 if p_expires_at is null or p_expires_at<=now() or p_expires_at>now()+interval '7 days' then raise exception 'Plazo inválido'; end if;
 update easy01e.claims set revoked_at=now() where license_id=l.id and consumed_at is null and revoked_at is null;
 insert into easy01e.claims(token_hash,license_id,expires_at) values(p_token_hash,l.id,p_expires_at);
end;$$;
revoke all on function easy01e.pc_easy_issue_candidate(uuid,text,timestamptz) from public,anon,authenticated;
grant execute on function easy01e.pc_easy_issue_candidate(uuid,text,timestamptz) to service_role;
-- Lock the license BEFORE the claim, using the same lock order as issuing.
-- Manual and quick paths enter one service-only transaction. Never accept
-- user identity, mode, product or license ID directly from the browser.
create function easy01e.pc_easy_redeem_candidate(p_token_hash text,p_user_id uuid,p_email text,p_device_id text,p_label text,p_activation_code text,
 p_mode text default 'claim',p_id uuid default null,p_product text default null,p_proof text default null)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare l easy01e.exp_licenses%rowtype; c easy01e.claims%rowtype; lid uuid; used integer; stamp timestamptz;
begin
 if p_user_id is null or coalesce(trim(p_email),'')='' or coalesce(trim(p_device_id),'')='' or length(p_device_id)>120 then raise exception 'Identidad o dispositivo inválido'; end if;
 if p_mode='claim' then
  select license_id into lid from easy01e.claims where token_hash=p_token_hash;
 elsif p_mode in ('purchase','owned','device') and p_token_hash is null then
  lid:=p_id;
 else raise exception 'Modo inválido'; end if;
 select * into l from easy01e.exp_licenses where id=lid for update;
 if not found then raise exception 'Acceso no disponible'; end if;
 if p_mode='claim' then
  select * into c from easy01e.claims where token_hash=p_token_hash and license_id=lid for update;
  if not found or c.revoked_at is not null or c.expires_at<=clock_timestamp()
   or l.source is distinct from 'qa01e' or l.order_ref is null or l.product_code='MASTER-ALL'
   or (c.consumed_by is not null and c.consumed_by<>p_user_id) then raise exception 'Enlace no disponible'; end if;
 elsif l.product_code is distinct from p_product
  or (p_mode='purchase' and (p_proof is null or l.license_key is distinct from p_proof))
  or (p_mode='owned' and lower(trim(l.owner_email)) is distinct from lower(trim(p_email)))
  or (p_mode='device' and (l.status<>'active' or p_proof is null or l.activation_code is distinct from p_proof))
 then raise exception 'Acceso no disponible'; end if;
 if l.product_code is distinct from 'BINGO-CACH-30' or l.duration_hours<>8760 or l.device_limit<>2 then raise exception 'Producto no disponible'; end if;
 stamp:=clock_timestamp();
 if p_mode='claim' and c.expires_at<=stamp then raise exception 'Enlace no disponible'; end if;
 if coalesce(l.device_limit,0)<1 or l.duration_hours is null or exists(
   select 1 from easy01e.pc_license_devices where license_id=l.id and user_id is distinct from p_user_id
 ) then raise exception 'Acceso requiere revisión'; end if;
 if l.archived_at is not null or l.status not in ('available','active')
 or (l.activated_by_user_id is not null and l.activated_by_user_id<>p_user_id)
 or (l.first_user_id is not null and l.first_user_id<>p_user_id)
 or (l.owner_email is not null and lower(trim(l.owner_email))<>lower(trim(p_email)))
 or (l.expires_at is not null and l.expires_at<=stamp) then raise exception 'Acceso no disponible para esta cuenta'; end if;
 if l.status='active' and (l.activated_by_user_id is distinct from p_user_id or l.activated_at is null or l.expires_at is null or l.activation_code is null) then raise exception 'Acceso requiere revisión'; end if;
 if not exists(select 1 from easy01e.pc_license_devices where license_id=l.id and device_id=p_device_id) then
  select count(*) into used from easy01e.pc_license_devices where license_id=l.id;
  if used>=l.device_limit then raise exception 'Límite de dispositivos alcanzado'; end if;
 end if;
 if l.status='available' then
  if l.activated_at is not null or l.expires_at is not null or l.duration_hours<=0 or coalesce(trim(p_activation_code),'')='' then raise exception 'Acceso requiere revisión'; end if;
  update easy01e.exp_licenses set activation_code=coalesce(activation_code,p_activation_code),
   activated_by_user_id=p_user_id,first_user_id=p_user_id,owner_email=lower(trim(p_email)),activated_at=stamp,
   expires_at=stamp+make_interval(hours=>l.duration_hours),status='active'
   where id=l.id returning * into l;
 end if;
 insert into easy01e.pc_license_devices(license_id,user_id,device_id,label,last_seen_at)
 values(l.id,p_user_id,p_device_id,left(p_label,160),stamp)
 on conflict(license_id,device_id) do update set last_seen_at=excluded.last_seen_at,label=coalesce(excluded.label,easy01e.pc_license_devices.label);
 update easy01e.claims set consumed_at=coalesce(consumed_at,stamp),consumed_by=p_user_id where token_hash=p_token_hash;
 select count(*) into used from easy01e.pc_license_devices where license_id=l.id;
 return jsonb_build_object('product_code',l.product_code,'activation_code',l.activation_code,'activated_at',l.activated_at,
 'expires_at',l.expires_at,'duration_hours',l.duration_hours,'device_limit',l.device_limit,'devices_used',used,'status',l.status);
end;$$;
revoke all on function easy01e.pc_easy_redeem_candidate(text,uuid,text,text,text,text,text,uuid,text,text) from public,anon,authenticated;
grant execute on function easy01e.pc_easy_redeem_candidate(text,uuid,text,text,text,text,text,uuid,text,text) to service_role;

revoke all on all tables in schema easy01e from public,anon,authenticated;
create function public.pc_easy01e_server(proof_key text,op text,dev text,verified_uid uuid default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare p easy01e.pilot%rowtype; l easy01e.exp_licenses%rowtype; mail text; r jsonb; used int;
begin
 select * into p from easy01e.pilot where enabled and proof=encode(extensions.digest(proof_key,'sha256'),'hex') for share;
 if not found then raise exception 'QA denied'; end if;
 select lower(email) into mail from auth.users where id=p.uid and email_confirmed_at is not null and deleted_at is null and (banned_until is null or banned_until<clock_timestamp());
 if mail is null then raise exception 'Auth denied'; end if;
 if op='identity' then return jsonb_build_object('uid',p.uid,'mail',mail); end if;
 if p.uid is distinct from verified_uid or dev is null or dev !~ '^[0-9a-f]{64}$' then raise exception 'Identity denied'; end if;
 select * into strict l from easy01e.exp_licenses where id=p.license_id for update;
 if l.product_code is distinct from 'BINGO-CACH-30' or l.owner_email is distinct from mail or l.archived_at is not null or l.status not in ('available','active') or l.expires_at<=clock_timestamp() then raise exception 'License denied';end if;
 if op='activate' then
  if l.status='available' then
   r:=easy01e.pc_easy_redeem_candidate(p.proof,p.uid,mail,dev,'Piloto',gen_random_uuid()::text);
  else
   r:=easy01e.pc_easy_redeem_candidate(null,p.uid,mail,dev,'Piloto',null,'device',l.id,l.product_code,l.activation_code);
  end if;
  select * into strict l from easy01e.exp_licenses where id=p.license_id;
 end if;
 select count(*) into used from easy01e.pc_license_devices where license_id=l.id;
 if op='status' or op='activate' then
  return jsonb_build_object('status',l.status,'until',l.expires_at,'used',used,'registered',exists(select from easy01e.pc_license_devices where license_id=l.id and device_id=dev and user_id=p.uid),'reference',left(l.id::text,8));
 end if;
 if l.status<>'active' or l.activated_by_user_id is distinct from p.uid or l.expires_at is null or not exists(select from easy01e.pc_license_devices where license_id=l.id and device_id=dev and user_id=p.uid) then raise exception 'Device denied'; end if;
 if op not in ('game','color','eco') or not exists(select from public.pc_digital_catalog where product_code=l.product_code and enabled) then raise exception 'Catalog denied'; end if;
 return jsonb_build_object('allowed',true);
end;$$;
revoke all on function public.pc_easy01e_server(text,text,text,uuid) from public,anon,authenticated;
grant execute on function public.pc_easy01e_server(text,text,text,uuid) to service_role;
