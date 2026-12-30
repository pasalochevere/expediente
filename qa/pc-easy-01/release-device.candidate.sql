-- Candidate for the standard access handler. Not installed in production.
begin;
create function public.pc_easy_release_candidate(p_id uuid,p_uid uuid,p_code text,p_current text,p_target text)
returns integer language plpgsql security invoker set search_path='' as $$
declare l public.exp_licenses%rowtype;
begin
 select * into l from public.exp_licenses where id=p_id for update;
 if not found or l.archived_at is not null or l.status is distinct from 'active'
 or l.expires_at is null or l.expires_at<=clock_timestamp()
 or p_uid is null or p_uid is distinct from l.activated_by_user_id
 or p_code is null or p_code is distinct from l.activation_code
 or coalesce(trim(p_current),'')='' or coalesce(trim(p_target),'')='' or p_current=p_target
 then raise exception 'Liberación no disponible'; end if;
 delete from public.pc_license_devices where license_id=l.id and user_id=p_uid and device_id=p_target;
 if not found then raise exception 'Dispositivo no registrado';end if;
 return (select count(*)::integer from public.pc_license_devices where license_id=l.id);
end;$$;
revoke all on function public.pc_easy_release_candidate(uuid,uuid,text,text,text) from public,anon,authenticated;
grant execute on function public.pc_easy_release_candidate(uuid,uuid,text,text,text) to service_role;
commit;
