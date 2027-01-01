begin;
select 1 from public.exp_licenses where id in(select license_id from easy01f.first_sale) for update;
update easy01f.products set enabled=false where sku='BINGO-CACH-30';
update easy01f.claims set revoked_at=clock_timestamp() where license_id in(select license_id from easy01f.first_sale) and consumed_at is null and revoked_at is null;
commit;
