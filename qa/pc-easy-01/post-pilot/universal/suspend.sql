-- psql. Suspender la emisión Easy de un producto. No modifica licencias ni borra reservas.
\set ON_ERROR_STOP on
\prompt 'SKU ' item
begin;
select set_config('easy.sku',:'item',true);
do $$
declare v text:=current_setting('easy.sku');
begin
 perform 1 from public.exp_licenses where product_code=v and id in(select license_id from easy01f.first_sale) order by id for update;
 update easy01f.products set enabled=false where sku=v;
 if not found then raise exception 'Producto inexistente';end if;
 update easy01f.claims c set revoked_at=clock_timestamp() from easy01f.first_sale f
 where c.license_id=f.license_id and split_part(f.order_ref,':',2)=v and c.consumed_at is null and c.revoked_at is null;
end;$$;
commit;
