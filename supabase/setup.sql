-- Jhumka Base: Supabase setup. Paste this whole file into Supabase > SQL Editor > Run.
-- Before running: change the owner email on the line marked  <<< YOUR EMAIL.

create table if not exists public.members (
  email     text primary key,
  role      text not null default 'staff' check (role in ('owner','manager','staff')),
  added_at  timestamptz not null default now(),
  added_by  text
);

-- Upgrading from an earlier version of this file? These lines are safe to run again.
alter table public.members drop constraint if exists members_role_check;
update public.members set role = 'staff' where role = 'member';
alter table public.members add constraint members_role_check check (role in ('owner','manager','staff'));
alter table public.members alter column role set default 'staff';

create table if not exists public.docs (
  coll        text not null,
  id          text not null,
  data        jsonb not null default '{}'::jsonb,
  updated_at  timestamptz not null default now(),
  primary key (coll, id)
);

-- The first owner. Only this email can create the first account.
insert into public.members(email, role) values (lower('shibliiiparamban@gmail.com'), 'owner')  -- <<< YOUR EMAIL
on conflict (email) do nothing;

-- ---------- helpers ----------
create or replace function public.my_email() returns text
language sql stable as $$ select lower(coalesce(auth.jwt() ->> 'email','')) $$;

create or replace function public.is_member() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.members m where m.email = public.my_email())
$$;

create or replace function public.is_owner() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.members m where m.email = public.my_email() and m.role = 'owner')
$$;

-- ---------- only invited emails can create an account ----------
create or replace function public.only_invited() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from public.members m where m.email = lower(new.email)) then
    raise exception 'NOT_INVITED';
  end if;
  return new;
end $$;

do $$ begin
  if to_regclass('auth.users') is not null then
    drop trigger if exists only_invited on auth.users;
    create trigger only_invited before insert on auth.users
      for each row execute function public.only_invited();
  end if;
end $$;

-- ---------- owner actions ----------
drop function if exists public.invite_member(text);
create or replace function public.invite_member(p_email text, p_role text default 'staff') returns void
language plpgsql security definer set search_path = public as $$
declare e text := lower(trim(p_email));
begin
  if not public.is_owner() then raise exception 'OWNER_ONLY'; end if;
  if e !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'BAD_EMAIL'; end if;
  if p_role not in ('owner','manager','staff') then raise exception 'BAD_ROLE'; end if;
  insert into public.members(email, role, added_by) values (e, p_role, public.my_email())
  on conflict (email) do update set role = excluded.role where public.members.role <> 'owner';  -- never downgrades an existing owner
end $$;

-- Change what someone can do (owner, manager or staff). You cannot change your own role.
create or replace function public.set_member_role(p_email text, p_role text) returns void
language plpgsql security definer set search_path = public as $$
declare e text := lower(trim(p_email));
begin
  if not public.is_owner() then raise exception 'OWNER_ONLY'; end if;
  if p_role not in ('owner','manager','staff') then raise exception 'BAD_ROLE'; end if;
  if e = public.my_email() then raise exception 'CANNOT_CHANGE_SELF'; end if;
  update public.members set role = p_role where email = e;
end $$;

-- Removes access for good: deletes the member and the login, so the email must be invited again.
create or replace function public.remove_member(p_email text) returns void
language plpgsql security definer set search_path = public as $$
declare e text := lower(trim(p_email));
begin
  if not public.is_owner() then raise exception 'OWNER_ONLY'; end if;
  if e = public.my_email() then raise exception 'CANNOT_REMOVE_SELF'; end if;
  delete from public.members where email = e;
  if to_regclass('auth.users') is not null then
    execute 'delete from auth.users where lower(email) = $1' using e;
  end if;
end $$;

-- Owner list with sign-up status.
create or replace function public.list_members() returns table(email text, role text, added_at timestamptz, joined boolean)
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_owner() then raise exception 'OWNER_ONLY'; end if;
  if to_regclass('auth.users') is null then
    return query select m.email, m.role, m.added_at, false from public.members m order by m.added_at;
  else
    return query execute 'select m.email, m.role, m.added_at, exists(select 1 from auth.users u where lower(u.email)=m.email) from public.members m order by m.added_at';
  end if;
end $$;

-- Lets the sign-up screen say "not invited" before sending a code. Returns true/false only.
create or replace function public.is_invited(p_email text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.members where email = lower(trim(p_email)))
$$;

revoke all on function public.invite_member(text,text), public.set_member_role(text,text), public.remove_member(text), public.list_members() from public, anon;
grant execute on function public.invite_member(text,text), public.set_member_role(text,text), public.remove_member(text), public.list_members() to authenticated;
grant execute on function public.is_invited(text) to anon, authenticated;
grant execute on function public.is_member(), public.is_owner(), public.my_email() to anon, authenticated;

-- ---------- row level security ----------
alter table public.members enable row level security;
alter table public.docs    enable row level security;

drop policy if exists members_self on public.members;
create policy members_self on public.members for select to authenticated
  using (email = public.my_email() or public.is_owner());

drop policy if exists docs_read on public.docs;
create policy docs_read on public.docs for select to authenticated using (public.is_member() and (coll <> 'expenses' or public.is_owner()));

-- Everyone invited can add and change entries. Expenses, settings, roles and goals are owner only.
-- Each person writes only their own profile (team/<their id>); the owner can change any.
create or replace function public.can_write(p_coll text, p_id text) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_member() and (
    p_coll in ('products','purchases','customers','sales','returns','barcodes','activity','collabs','weborders')
    or (p_coll = 'config' and p_id = 'backup')
    or (p_coll = 'team' and p_id = auth.uid()::text)
    or public.is_owner()
  )
$$;

drop policy if exists docs_ins on public.docs;
create policy docs_ins on public.docs for insert to authenticated with check (public.can_write(coll, id));
drop policy if exists docs_upd on public.docs;
create policy docs_upd on public.docs for update to authenticated using (public.can_write(coll, id)) with check (public.can_write(coll, id));
drop policy if exists docs_del on public.docs;
create policy docs_del on public.docs for delete to authenticated using (public.can_write(coll, id));

grant select, insert, update, delete on public.docs to authenticated;
grant select on public.members to authenticated;

-- live updates between phones
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    begin alter publication supabase_realtime add table public.docs; exception when duplicate_object then null; end;
  end if;
end $$;
alter table public.docs replica identity full;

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
