-- Fix: active_removals view filtered by returned_at IS NULL, which caused partial
-- returns to vanish from the view (because returnItem always sets returned_at).
-- The quantity_out > 0 check is sufficient to identify active removals.

CREATE OR REPLACE VIEW public.active_removals AS
SELECT
    r.id, r.item_id, r.household_id,
    r.removal_type,
    r.quantity_removed, r.quantity_returned,
    (r.quantity_removed - COALESCE(r.quantity_returned, 0)) AS quantity_out,
    r.from_box_id, r.from_cabinet_id,
    r.reason, r.removed_by, r.removed_at,
    r.returned_at, r.returned_by,
    i.title AS item_title, i.item_number
FROM public.item_removals r
JOIN public.items i ON i.id = r.item_id
WHERE r.removal_type = 'temporary'
  AND (r.quantity_removed - COALESCE(r.quantity_returned, 0)) > 0;
