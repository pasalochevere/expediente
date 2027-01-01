-- PC-EASY-01G.2: strict read-only gate immediately BEFORE installation.
-- Not a migration. A PASS does not authorize production or certify browser/SMTP.
with checks as (
 select 'F.1 schema present, G.1 not installed' as check_name,
 to_regclass('easy01f.products') is not null and to_regclass('easy01f.first_sale') is null
 and to_regclass('easy01f.mail_log') is null as passed
 union all select 'all commercial flags closed',not exists(select 1 from easy01f.products where enabled)
 union all select 'restricted pilot exists',exists(select 1 from easy01f.products where sku='BINGO-CACH-30' and pilot_ref is not null and pilot_uid is not null)
 union all select 'F.1 pilot email hash column exists',exists(select 1 from information_schema.columns where table_schema='easy01f' and table_name='products' and column_name='pilot_email_hash')
 union all select 'all six F.1 RPCs deny browser roles',(
 select count(*)=6 and coalesce(bool_and(not has_function_privilege('anon',p.oid,'EXECUTE') and not has_function_privilege('authenticated',p.oid,'EXECUTE')),false)
 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where (n.nspname='easy01f' and p.proname in ('pc_easy_issue_candidate','pc_easy_redeem_candidate','pc_easy_allow_attempt_candidate'))
 or (n.nspname='public' and p.proname in ('pc_easy01f_gate','pc_easy01f_limit','pc_easy01f_mail')))
 union all select 'Cumbia catalog enabled',exists(select 1 from public.pc_digital_catalog where product_code='BINGO-CACH-30' and delivery_type='download' and enabled)
 union all select 'two exact PDF assets in private storage',(
 select count(*)=2 and count(distinct a.file_name)=2 and coalesce(bool_and(a.mime_type='application/pdf' and b.public=false and case when o.metadata->>'size'~'^[0-9]+$' then (o.metadata->>'size')::bigint=a.file_size else false end),false)
 from public.pc_digital_assets a left join storage.objects o on o.name=a.object_path left join storage.buckets b on b.id=o.bucket_id
 where a.product_code='BINGO-CACH-30' and a.enabled and a.file_name in ('BINGO-CACH-30_BN_V4_1.pdf','BINGO-CACH-30_COLOR_V4_1.pdf'))
 union all select 'exactly two enabled Cumbia assets',(select count(*)=2 from public.pc_digital_assets where product_code='BINGO-CACH-30' and enabled)
)
select check_name,coalesce(passed,false) as passed from checks order by check_name;
-- Abort on ANY false result. Separately verify exact source versions and hashes,
-- actual current SMTP allowance, isolated authenticated end-to-end and rollback exports.
