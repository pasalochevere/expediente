-- PC-EASY-01G: read-only preflight. Never enables commercial products.
-- Run privately against expediente-dev. No tokens, emails, device IDs or sales IDs.
with coverage as (
 select p.sku,p.enabled,p.pilot_ref is not null as restricted,
 c.enabled as catalog_enabled,c.delivery_type,
 (select count(*) from public.pc_digital_assets a where a.product_code=p.sku and a.enabled) as assets
 from easy01f.products p left join public.pc_digital_catalog c on c.product_code=p.sku
), canje as (
 select l.status,l.activated_at,l.expires_at,l.duration_hours,l.device_limit,
 u.id=l.activated_by_user_id and lower(trim(u.email))=lower(trim(l.owner_email))
 and u.email_confirmed_at is not null as verified_owner,
 (select count(*) from public.pc_license_devices d where d.license_id=l.id and d.user_id=u.id) as devices
 from easy01f.claims cl join public.exp_licenses l on l.id=cl.license_id
 join auth.users u on u.id=cl.consumed_by where cl.consumed_at is not null
), grants as (
 select count(*) filter (where has_function_privilege('anon',p.oid,'EXECUTE') or has_function_privilege('authenticated',p.oid,'EXECUTE')) as exposed
 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='easy01f' or (n.nspname='public' and p.proname like 'pc_easy01f%')
)
select
 (select count(*) from coverage) as prepared_skus,
 (select count(*) from coverage where enabled) as enabled_skus,
 (select count(*) from coverage where restricted) as restricted_pilots,
 (select count(*) from coverage where catalog_enabled is distinct from true) as catalog_disabled_or_missing,
 (select count(*) from coverage where delivery_type in ('download','mixed') and assets=0) as downloads_without_assets,
 (select count(*) from canje where status='active' and verified_owner and expires_at>now() and duration_hours=8760 and device_limit=2 and devices between 1 and 2) as valid_email_claims,
 (select exposed from grants) as exposed_rpc,
 (select count(*) from public.exp_licenses where source='mercadolibre' and status='available' and archived_at is null) as pending_ml;
-- Output is necessary but NOT sufficient for launch: browser library, storage,
-- cross-route atomicity and mail rate limits must be verified separately.
