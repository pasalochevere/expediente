-- Solo lectura. Ejecución privada por el operador. No exportar referencias.
with queue as (
select case when l.created_at < timestamptz '2026-12-29 17:20-03' then '01E' else 'NUEVA' end cohorte, l.product_code, l.created_at, l.order_ref,
 case when left(l.order_ref,length(l.product_code)+4)='ML:'||l.product_code||':' then split_part(l.order_ref,':',3) end sale,
 case when l.activated_by_user_id is not null or l.first_user_id is not null or l.expires_at is not null
      or l.owner_email is not null or exists(select from public.pc_license_devices d where d.license_id=l.id) then 'REVISAR'
      when l.created_at>=now()-interval '24 hours' then 'ESPERAR'
      when l.created_at>=now()-interval '7 days' then 'REVISAR ENTREGA'
      when l.product_code='BINGO-CACH-30' then 'PRIORIDAD BINGO'
      else 'REVISAR PRODUCTO' end as etapa
from public.exp_licenses l
where source='mercadolibre' and status='available' and archived_at is null and activated_at is null
)
select cohorte,sale, product_code, created_at at time zone 'America/Argentina/Buenos_Aires' as emitida,
case when sale is null or sale !~ '^[0-9]{10,}$' or count(*) over(partition by sale)>1 then 'REVISAR REFERENCIA' else etapa end as etapa
from queue order by etapa,created_at;
