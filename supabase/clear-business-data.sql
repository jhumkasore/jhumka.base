-- Jhumka Base: START FRESH. Removes all test / demo business data and keeps only your BARCODES.
--
-- IT DELETES (cannot be undone):  customers, sales (orders), deliveries, products, purchases, expenses,
-- returns, collaborations, web orders (the order-form inbox), goals, activity log.
-- IT KEEPS: barcodes, the list of people with access (members), and your settings and label design.
--
-- BEFORE YOU RUN IT: in Jhumka Base open Profile > Backup and download a backup file, so nothing is lost for good.
-- Run it ONCE in Supabase > SQL Editor > New query > paste > Run.

-- 1) What will be deleted (just a count, nothing is changed by this):
select coll as collection, count(*) as rows_to_delete
from public.docs
where coll in ('customers','sales','products','purchases','expenses','returns','collabs','weborders','goals','activity')
group by coll order by coll;

-- 2) Delete it:
delete from public.docs
where coll in ('customers','sales','products','purchases','expenses','returns','collabs','weborders','goals','activity');

-- 3) Proof that only barcodes and settings are left:
select coll as collection, count(*) as rows_left from public.docs group by coll order by coll;

-- OPTIONAL: if every barcode that was used so far was only for test labels, this makes them all available again.
-- Do NOT run it if any of them went on a real parcel. Remove the two dashes at the start of the line to use it.
-- update public.docs set data = jsonb_set(data, '{used}', '0'::jsonb) where coll = 'barcodes';
