-- Jhumka Base: health check. Paste into Supabase > SQL Editor > Run. It changes nothing.
-- Every row should say OK. Any MISSING row means setup.sql (or order-form.sql) still needs to be run.
select 'order form function' as what, case when to_regprocedure('public.submit_web_order(jsonb)') is not null then 'OK' else 'MISSING' end as status
union all select 'order form can be used by customers', case when has_function_privilege('anon','public.submit_web_order(jsonb)','execute') then 'OK' else 'MISSING' end
  where to_regprocedure('public.submit_web_order(jsonb)') is not null
union all select 'add people function', case when to_regprocedure('public.invite_member(text,text)') is not null then 'OK' else 'MISSING' end
union all select 'members table', case when to_regclass('public.members') is not null then 'OK' else 'MISSING' end
union all select 'data table', case when to_regclass('public.docs') is not null then 'OK' else 'MISSING' end;
-- Then run this second part on its own to list the owners (it errors only if setup.sql was never run):
-- select email, role from public.members order by role, email;
