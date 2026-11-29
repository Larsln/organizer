-- 023: an item may have a stock of zero at a place
--
-- Using up the last piece then keeps the item, its place and its history
-- instead of deleting it. Until this is applied the app falls back to
-- deleting the item, as before.
--
-- Must run as the owner of item_locations (supabase_admin).

BEGIN;

ALTER TABLE public.item_locations
    DROP CONSTRAINT IF EXISTS item_locations_quantity_check;
ALTER TABLE public.item_locations
    ADD CONSTRAINT item_locations_quantity_check CHECK (quantity >= 0);

COMMIT;
