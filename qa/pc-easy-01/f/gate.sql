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
