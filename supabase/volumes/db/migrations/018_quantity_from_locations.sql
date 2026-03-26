-- 018_quantity_from_locations.sql
-- Make item_locations the single source of truth for quantity.
-- items.quantity is kept in sync via trigger (derived, not authoritative).

-- 1. Seed: create an item_locations row for every item that doesn't have one yet.
INSERT INTO public.item_locations (item_id, cabinet_id, box_id, quantity)
SELECT i.id, i.cabinet_id, i.box_id, i.quantity
FROM public.items i
WHERE NOT EXISTS (
    SELECT 1 FROM public.item_locations il WHERE il.item_id = i.id
);

-- 2. Trigger function: keep items.quantity = SUM(item_locations.quantity).
CREATE OR REPLACE FUNCTION public.sync_item_quantity()
RETURNS trigger AS $$
DECLARE
    target_item_id uuid;
BEGIN
    target_item_id := COALESCE(NEW.item_id, OLD.item_id);
    UPDATE public.items
    SET quantity = COALESCE(
        (SELECT SUM(quantity) FROM public.item_locations WHERE item_id = target_item_id),
        0
    )
    WHERE id = target_item_id;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER sync_item_quantity_trigger
AFTER INSERT OR UPDATE OR DELETE ON public.item_locations
FOR EACH ROW EXECUTE FUNCTION public.sync_item_quantity();

-- 3. Auto-create an item_locations row when a new item is inserted.
CREATE OR REPLACE FUNCTION public.auto_create_item_location()
RETURNS trigger AS $$
BEGIN
    INSERT INTO public.item_locations (item_id, cabinet_id, box_id, quantity)
    VALUES (NEW.id, NEW.cabinet_id, NEW.box_id, NEW.quantity);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER auto_create_item_location_trigger
AFTER INSERT ON public.items
FOR EACH ROW EXECUTE FUNCTION public.auto_create_item_location();
