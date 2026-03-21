-- Fix type mismatch: household_id is uuid, not text.
-- The cascade-delete functions declared the variable / parameter as text,
-- causing "operator does not exist: uuid = text" at runtime.

CREATE OR REPLACE FUNCTION public.delete_category_cascade_by_id(p_id uuid)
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

  UPDATE public.items
     SET tags = array_remove(tags, v_name)
   WHERE household_id = v_household_id;

  UPDATE public.boxes
     SET categories = array_remove(categories, v_name)
   WHERE household_id = v_household_id;

  UPDATE public.cabinets
     SET categories = array_remove(categories, v_name)
   WHERE household_id = v_household_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.delete_category_cascade_by_name(
  p_household_id uuid,
  p_name         text
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  DELETE FROM public.categories
   WHERE household_id = p_household_id
     AND name         = p_name;

  UPDATE public.items
     SET tags = array_remove(tags, p_name)
   WHERE household_id = p_household_id;

  UPDATE public.boxes
     SET categories = array_remove(categories, p_name)
   WHERE household_id = p_household_id;

  UPDATE public.cabinets
     SET categories = array_remove(categories, p_name)
   WHERE household_id = p_household_id;
END;
$$;
