\set ON_ERROR_STOP on
\prompt 'SKU a suspender ' sku
begin;
select set_config('easy.sku', :'sku', true) is not null;
do $$
declare item text:=current_setting('easy.sku');
begin
 if item !~ '^BINGO-(HIT|CACH|ROCK|2000|URB)-30$' then raise exception 'SKU inválido'; end if;
 perform 1 from public.exp_licenses where product_code=item and id in(select license_id from easy01f.first_sale) order by id for update;
 update easy01f.products set enabled=false where sku=item;
 if not found then raise exception 'SKU ausente';end if;
 update easy01f.claims set revoked_at=clock_timestamp() where license_id in(select license_id from easy01f.first_sale where split_part(order_ref,':',2)=item) and consumed_at is null and revoked_at is null;
end;$$;
commit;
