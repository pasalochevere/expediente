from pathlib import Path
d=Path(__file__).parent
src=(d.parent/'transactional-claim.candidate.sql').read_text()
quota=(d.parent/'rate-limit.candidate.sql').read_text()
src=src[src.index('create schema'):src.index('commit;')]+quota[quota.index('create table'):quota.index('commit;')]
src=src.replace('create schema if not exists','create schema').replace('pc_easy_private','easy01f').replace('public.pc_easy_', 'easy01f.pc_easy_')
src=src.replace("l.source<>'mercadolibre'","l.source not in ('mercadolibre','direct')").replace("l.source is distinct from 'mercadolibre'","l.source not in ('mercadolibre','direct')")
src=src.replace("if l.product_code='PC-TP-PREMIUM' then","if p_mode<>'claim' then raise exception 'Invalid mode';end if;\n if l.product_code='PC-TP-PREMIUM' then")
src=src.replace("if c.consumed_by", "if c.consumed_by")
src+= (d/'gate.sql').read_text()
(d/'install.sql').write_text(src)
