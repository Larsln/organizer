-- Consolidate categories from separate entity_types ('item', 'box', 'cabinet')
-- into a single shared list per household.
--
-- After this migration every category row has entity_type = 'shared' and the
-- unique constraint is (household_id, name) instead of (household_id, entity_type, name).

BEGIN;

-- ============================================================================
-- 1. Insert missing category names
-- ============================================================================
-- For each household, ensure every distinct category name that exists under
-- any entity_type also exists as entity_type = 'item'.  We pick 'item' as the
-- survivor type so the dedup step below keeps one consistent row.

INSERT INTO public.categories (household_id, name, entity_type)
SELECT DISTINCT c.household_id, c.name, 'item'
FROM   public.categories c
WHERE  c.entity_type IN ('box', 'cabinet')
  AND  NOT EXISTS (
        SELECT 1
        FROM   public.categories c2
        WHERE  c2.household_id = c.household_id
          AND  c2.name         = c.name
          AND  c2.entity_type  = 'item'
       )
ON CONFLICT (household_id, entity_type, name) DO NOTHING;

-- ============================================================================
-- 2. Delete duplicates, keeping only the 'item' row for each name
-- ============================================================================
-- Every name now has at least one 'item' row.  Remove the 'box' and 'cabinet'
-- duplicates.

DELETE FROM public.categories
WHERE  entity_type IN ('box', 'cabinet');

-- ============================================================================
-- 3. Update the entity_type check constraint to allow 'shared'
-- ============================================================================

ALTER TABLE public.categories
  DROP CONSTRAINT IF EXISTS categories_entity_type_check;

ALTER TABLE public.categories
  ADD CONSTRAINT categories_entity_type_check
  CHECK (entity_type IN ('item', 'box', 'cabinet', 'shared'));

-- ============================================================================
-- 4. Set all remaining rows to 'shared'
-- ============================================================================

UPDATE public.categories
SET    entity_type = 'shared';

-- ============================================================================
-- 5. Replace the unique constraint
-- ============================================================================
-- Drop the old three-column unique and add a two-column one.

ALTER TABLE public.categories
  DROP CONSTRAINT IF EXISTS categories_household_id_entity_type_name_key;

ALTER TABLE public.categories
  ADD CONSTRAINT categories_household_id_name_key
  UNIQUE (household_id, name);

-- ============================================================================
-- 6. Tighten the check constraint to only allow 'shared' going forward
-- ============================================================================

ALTER TABLE public.categories
  DROP CONSTRAINT IF EXISTS categories_entity_type_check;

ALTER TABLE public.categories
  ADD CONSTRAINT categories_entity_type_check
  CHECK (entity_type = 'shared');

-- ============================================================================
-- 7. Update cascade-delete functions to remove from ALL entity tables
-- ============================================================================

CREATE OR REPLACE FUNCTION delete_category_cascade_by_id(p_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_household_id text;
  v_name         text;
BEGIN
  SELECT household_id, name
    INTO v_household_id, v_name
    FROM categories WHERE id = p_id;
  IF NOT FOUND THEN RETURN; END IF;

  DELETE FROM categories WHERE id = p_id;

  -- Remove from all entity types since categories are now shared.
  UPDATE items
     SET tags = array_remove(tags, v_name)
   WHERE household_id = v_household_id;

  UPDATE boxes
     SET categories = array_remove(categories, v_name)
   WHERE household_id = v_household_id;

  UPDATE cabinets
     SET categories = array_remove(categories, v_name)
   WHERE household_id = v_household_id;
END;
$$;

CREATE OR REPLACE FUNCTION delete_category_cascade_by_name(
  p_household_id text,
  p_name         text
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  DELETE FROM categories
   WHERE household_id = p_household_id
     AND name         = p_name;

  UPDATE items
     SET tags = array_remove(tags, p_name)
   WHERE household_id = p_household_id;

  UPDATE boxes
     SET categories = array_remove(categories, p_name)
   WHERE household_id = p_household_id;

  UPDATE cabinets
     SET categories = array_remove(categories, p_name)
   WHERE household_id = p_household_id;
END;
$$;

COMMIT;
