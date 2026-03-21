-- Fix category cascade functions:
-- 1. Drop stale overloads of delete_category_cascade_by_name that cause
--    PostgREST ambiguity errors (3-param text from 011, 2-param text from 012).
-- 2. Fix delete_category_cascade_by_id to update items.category (text)
--    instead of items.tags (text[]).

BEGIN;

-- ============================================================================
-- 1. Drop ALL overloads so we start clean
-- ============================================================================

DROP FUNCTION IF EXISTS public.delete_category_cascade_by_name(text, text, text);
DROP FUNCTION IF EXISTS public.delete_category_cascade_by_name(text, text);
DROP FUNCTION IF EXISTS public.delete_category_cascade_by_name(uuid, text);

DROP FUNCTION IF EXISTS public.delete_category_cascade_by_id(uuid);

-- ============================================================================
-- 2. Recreate delete_category_cascade_by_id with correct item handling
-- ============================================================================

CREATE FUNCTION public.delete_category_cascade_by_id(p_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_household_id uuid;
  v_name         text;
BEGIN
  SELECT household_id, name
    INTO v_household_id, v_name
    FROM public.categories WHERE id = p_id;
  IF NOT FOUND THEN RETURN; END IF;

  DELETE FROM public.categories WHERE id = p_id;

  -- items store category as a single text column
  UPDATE public.items
     SET category = NULL
   WHERE household_id = v_household_id
     AND category = v_name;

  -- boxes & cabinets use a categories text[] array
  UPDATE public.boxes
     SET categories = array_remove(categories, v_name)
   WHERE household_id = v_household_id;

  UPDATE public.cabinets
     SET categories = array_remove(categories, v_name)
   WHERE household_id = v_household_id;
END;
$$;

-- ============================================================================
-- 3. Recreate delete_category_cascade_by_name (single overload, uuid param)
-- ============================================================================

CREATE FUNCTION public.delete_category_cascade_by_name(
  p_household_id uuid,
  p_name         text
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  DELETE FROM public.categories
   WHERE household_id = p_household_id
     AND name         = p_name;

  UPDATE public.items
     SET category = NULL
   WHERE household_id = p_household_id
     AND category = p_name;

  UPDATE public.boxes
     SET categories = array_remove(categories, p_name)
   WHERE household_id = p_household_id;

  UPDATE public.cabinets
     SET categories = array_remove(categories, p_name)
   WHERE household_id = p_household_id;
END;
$$;

COMMIT;
