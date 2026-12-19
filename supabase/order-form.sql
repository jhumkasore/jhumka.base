-- Jhumka Base: ONLY the customer order form function. Safe to run any number of times.
-- Use this if the form says "not switched on yet". It needs the main setup.sql to have been run once before.

-- ---------- public order form (anyone with the link can send an order, nothing else) ----------
-- The form calls this one function. It checks every field, works out the delivery charge and total
-- itself, and saves the order into the Orders list. It cannot read, change or delete anything.
create or replace function public.submit_web_order(p jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare
  nm text := left(trim(coalesce(p->>'name','')), 80);
  ph text := regexp_replace(coalesce(p->>'phone',''), '\D', '', 'g');
  al text := regexp_replace(coalesce(p->>'altPhone',''), '\D', '', 'g');
  pin text := regexp_replace(coalesce(p->>'pincode',''), '\D', '', 'g');
  ad text := left(trim(coalesce(p->>'address','')), 400);
  pay text := coalesce(p->>'payment','');
  od text := coalesce(p->>'orderDate','');
  its jsonb; it jsonb; n int; i int := 0;
  pr text; q numeric; pc numeric; ch numeric; gid text;
  nowms bigint := (extract(epoch from clock_timestamp()) * 1000)::bigint;
begin
  -- products: new form sends a list called items; the old form sent one product
  its := case when jsonb_typeof(p->'items') = 'array' and jsonb_array_length(p->'items') > 0 then p->'items'
              else jsonb_build_array(jsonb_build_object('product', p->>'product', 'qty', p->'qty', 'price', p->'price')) end;
  n := jsonb_array_length(its);
  if n > 10 then raise exception 'BAD_ITEMS'; end if;
  if length(nm) < 2 then raise exception 'BAD_NAME'; end if;
  if ph !~ '^\d{10}$' then raise exception 'BAD_PHONE'; end if;
  if al <> '' and al !~ '^\d{10}$' then raise exception 'BAD_PHONE'; end if;
  if pin !~ '^\d{6}$' then raise exception 'BAD_PIN'; end if;
  if length(ad) < 10 then raise exception 'BAD_ADDRESS'; end if;
  if pay not in ('Prepaid','COD') then raise exception 'BAD_PAYMENT'; end if;
  if od !~ '^\d{4}-\d{2}-\d{2}$' then raise exception 'BAD_DATE'; end if;
  if (select count(*) from public.docs where coll = 'weborders' and data->>'phone' = ph and (data->>'placedMs')::bigint > nowms - 600000) >= 20 then raise exception 'TOO_MANY'; end if;
  if (select count(*) from public.docs where coll = 'weborders' and (data->>'placedMs')::bigint > nowms - 3600000) >= 1000 then raise exception 'BUSY'; end if;
  -- check every product first, so nothing is saved if one is wrong
  for it in select * from jsonb_array_elements(its) loop
    begin q := (it->>'qty')::numeric; pc := (it->>'price')::numeric; exception when others then raise exception 'BAD_NUMBER'; end;
    if length(trim(coalesce(it->>'product',''))) = 0 then raise exception 'BAD_PRODUCT'; end if;
    if q is null or q < 1 or q > 50 or q <> trunc(q) then raise exception 'BAD_QTY'; end if;
    if pc is null or pc <= 0 or pc > 1000000 then raise exception 'BAD_PRICE'; end if;
  end loop;
  gid := 'g' || replace(gen_random_uuid()::text, '-', '');
  for it in select * from jsonb_array_elements(its) loop
    i := i + 1;
    pr := left(trim(it->>'product'), 120); q := (it->>'qty')::numeric; pc := (it->>'price')::numeric;
    -- delivery charge is added once, on the first product only
    ch := case when i > 1 then 0 when pay = 'COD' then 60 else 40 end;
    insert into public.docs(coll, id, data) values ('weborders', 'w' || replace(gen_random_uuid()::text, '-', ''), jsonb_build_object(
      'name', nm, 'phone', ph, 'altPhone', al, 'pincode', pin, 'address', ad, 'product', pr,
      'qty', q, 'price', pc, 'payment', pay, 'orderDate', od, 'charge', ch, 'total', q * pc + ch,
      'placed', to_char(clock_timestamp() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), 'placedMs', nowms + i,
      'status', 'new', 'gotAt', nowms, 'why', '', 'source', 'form', 'group', gid, 'extra', i > 1));
  end loop;
end $$;
revoke all on function public.submit_web_order(jsonb) from public;
grant execute on function public.submit_web_order(jsonb) to anon, authenticated;

notify pgrst, 'reload schema';
