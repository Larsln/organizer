-- 020: Keep items.cabinet_id/box_id in sync with the primary item_location.
-- After any change to item_locations, update the item's cabinet_id/box_id
-- to match the oldest (primary) location entry.
-- This maintains 3NF consistency: item_locations is the source of truth,
-- and items.cabinet_id/box_id is a derived/cached value.

CREATE OR REPLACE FUNCTION public.sync_item_location_fields()
RETURNS trigger AS $$
DECLARE
  target_item_id uuid;
  loc_cabinet uuid;
  loc_box uuid;
BEGIN
  target_item_id := COALESCE(NEW.item_id, OLD.item_id);

  -- Find the primary (oldest) location
  SELECT il.cabinet_id, il.box_id
    INTO loc_cabinet, loc_box
    FROM public.item_locations il
   WHERE il.item_id = target_item_id
   ORDER BY il.created_at
   LIMIT 1;

  -- Update items to match (NULL if no locations remain)
  UPDATE public.items
     SET cabinet_id = loc_cabinet,
         box_id     = loc_box
   WHERE id = target_item_id
     AND (cabinet_id IS DISTINCT FROM loc_cabinet
       OR box_id IS DISTINCT FROM loc_box);

  RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER sync_item_location_fields_trigger
  AFTER INSERT OR UPDATE OR DELETE ON public.item_locations
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_item_location_fields();

-- Fix any existing inconsistencies
UPDATE public.items i
   SET cabinet_id = sub.cabinet_id,
       box_id     = sub.box_id
  FROM (
    SELECT DISTINCT ON (item_id)
           item_id, cabinet_id, box_id
      FROM public.item_locations
     ORDER BY item_id, created_at
  ) sub
 WHERE i.id = sub.item_id
   AND (i.cabinet_id IS DISTINCT FROM sub.cabinet_id
     OR i.box_id IS DISTINCT FROM sub.box_id);
