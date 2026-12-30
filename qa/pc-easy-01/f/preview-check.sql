-- Run in one transaction after install.sql and before any configuration.
-- Read-only eligibility check, never locks or updates a commercial license.
select count(*) pending,count(*) filter (where p.sku is not null) catalog_matches,
 count(*) filter(where p.enabled or (p.pilot_ref=l.order_ref and p.pilot_uid is not null)) authorized,
 not exists(select from easy01f.claims) no_tokens,
 not exists(select from pg_proc where proname like 'pc_easy01f_%' and (has_function_privilege('anon',oid,'execute') or has_function_privilege('authenticated',oid,'execute'))) browser_roles_denied
from public.exp_licenses l left join easy01f.products p on l.product_code=p.sku
where l.source='mercadolibre' and l.status='available' and l.archived_at is null and l.activated_at is null;
rollback;
