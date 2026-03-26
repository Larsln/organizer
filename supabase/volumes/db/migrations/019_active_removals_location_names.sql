-- 019: Add cabinet/box titles to active_removals view for location display.

CREATE OR REPLACE VIEW public.active_removals AS
SELECT
    r.id, r.item_id, r.household_id,
    r.removal_type,
    r.quantity_removed, r.quantity_returned,
    (r.quantity_removed - COALESCE(r.quantity_returned, 0)) AS quantity_out,
    r.from_box_id, r.from_cabinet_id,
    r.reason, r.removed_by, r.removed_at,
    r.returned_at, r.returned_by,
    i.title AS item_title, i.item_number,
    c.title AS from_cabinet_title, c.container_number AS from_cabinet_container_number,
    b.title AS from_box_title, b.container_number AS from_box_container_number
FROM public.item_removals r
JOIN public.items i ON i.id = r.item_id
LEFT JOIN public.cabinets c ON c.id = r.from_cabinet_id
LEFT JOIN public.boxes b ON b.id = r.from_box_id
WHERE r.removal_type = 'temporary'
  AND (r.quantity_removed - COALESCE(r.quantity_returned, 0)) > 0;
