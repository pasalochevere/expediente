-- PC-EASY-01G.1: read-only check before restricted release.
-- No emails, codes, sales IDs, token hashes, or storage paths in output.
select count(*) as total_cumbia,
 count(*) filter(where l.status='active' and l.expires_at>now() and l.archived_at is null) as current_active,
 count(*) filter(where l.status='active' and l.expires_at>now() and l.archived_at is null and
 (l.activated_by_user_id is null or l.first_user_id is distinct from l.activated_by_user_id or u.email_confirmed_at is null
 or lower(trim(l.owner_email)) is distinct from lower(trim(u.email)))) as active_identity_review,
 count(*) filter(where l.status='active' and l.expires_at>now() and l.archived_at is null and not exists(
 select 1 from public.pc_license_devices d where d.license_id=l.id and d.user_id=l.activated_by_user_id)) as active_without_registered_owner_device,
 count(*) filter(where l.status='active' and l.expires_at>now() and l.archived_at is null and
 (select count(*) from public.pc_license_devices d where d.license_id=l.id)>l.device_limit) as active_over_limit,
 count(*) filter(where l.status='available' and l.archived_at is null and l.source='mercadolibre' and l.owner_email is null) as ml_pending_without_email
from public.exp_licenses l left join auth.users u on u.id=l.activated_by_user_id
where l.product_code='BINGO-CACH-30';

-- Compare catalog metadata with actual private Storage object metadata.
select a.file_name,a.file_size,o.metadata->>'size' as stored_size,
 case when o.metadata->>'size' ~ '^[0-9]+$' then (o.metadata->>'size')::bigint=a.file_size else false end as exact_size,
 b.public
from public.pc_digital_assets a
left join storage.objects o on o.name=a.object_path
left join storage.buckets b on b.id=o.bucket_id
where a.product_code='BINGO-CACH-30' and a.enabled;
-- Require exactly two expected PDFs, one matching private object each.
-- This is metadata verification; not a new download or rendering test.
