-- PC-EASY-01C candidate; apply only with reviewed claim migration in isolated QA.
begin;
create table pc_easy_private.attempts(
 user_id uuid not null, action text not null check(action in ('issue','redeem')),
 window_start timestamptz not null, attempts integer not null check(attempts>0),
 primary key(user_id,action)
);
alter table pc_easy_private.attempts enable row level security;
revoke all on pc_easy_private.attempts from public,anon,authenticated;
grant select,insert,update,delete on pc_easy_private.attempts to service_role;
-- Separate RPC transaction so failures in redeem still count; per-user fixed window.
create function public.pc_easy_allow_attempt_candidate(p_user_id uuid,p_action text)
returns boolean language plpgsql security invoker set search_path='' as $$
declare n integer; bucket timestamptz:=date_trunc('minute',clock_timestamp());
begin
 if p_user_id is null or p_action is null or p_action not in ('issue','redeem') then return false; end if;
 insert into pc_easy_private.attempts as a(user_id,action,window_start,attempts)
 values(p_user_id,p_action,bucket,1)
 on conflict(user_id,action) do update set
 attempts=case when a.window_start<excluded.window_start then 1 else least(a.attempts+1,1000) end,
 window_start=greatest(a.window_start,excluded.window_start)
 returning attempts into n;
 return n<=case when p_action='issue' then 5 else 10 end;
end;$$;
revoke all on function public.pc_easy_allow_attempt_candidate(uuid,text) from public,anon,authenticated;
grant execute on function public.pc_easy_allow_attempt_candidate(uuid,text) to service_role;
commit;
-- Add retention cleanup and monitoring before production. Per-user only, not IP/global.
