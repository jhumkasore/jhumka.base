-- Jhumka Base: remove sample (demo) entries from the shared database.
-- Only rows marked as samples are deleted. Your real products, orders and expenses are not touched.
delete from public.docs where data->>'sample' = 'true';
