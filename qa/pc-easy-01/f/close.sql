-- Only when stopping 01F. No writes to public licenses or devices.
begin;
update easy01f.products set enabled=false,pilot_ref=null,pilot_uid=null;
delete from easy01f.operators;
update easy01f.claims set revoked_at=clock_timestamp() where consumed_at is null and revoked_at is null;
commit;
