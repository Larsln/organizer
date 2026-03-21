-- Cascade-delete helpers for categories.
-- After deleting a category record the matching value is removed from every
-- entity array in the same household.

CREATE OR REPLACE FUNCTION delete_category_cascade_by_id(p_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_household_id text;
  v_entity_type  text;
  v_name         text;
BEGIN
  SELECT household_id, entity_type, name
    INTO v_household_id, v_entity_type, v_name
    FROM categories WHERE id = p_id;
  IF NOT FOUND THEN RETURN; END IF;

  DELETE FROM categories WHERE id = p_id;

  IF v_entity_type = 'item' THEN
    UPDATE items
       SET tags = array_remove(tags, v_name)
     WHERE household_id = v_household_id;
  ELSIF v_entity_type = 'box' THEN
    UPDATE boxes
       SET categories = array_remove(categories, v_name)
     WHERE household_id = v_household_id;
  ELSIF v_entity_type = 'cabinet' THEN
    UPDATE cabinets
       SET categories = array_remove(categories, v_name)
     WHERE household_id = v_household_id;
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION delete_category_cascade_by_name(
  p_household_id text,
  p_entity_type  text,
  p_name         text
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  DELETE FROM categories
   WHERE household_id = p_household_id
     AND entity_type  = p_entity_type
     AND name         = p_name;

  IF p_entity_type = 'item' THEN
    UPDATE items
       SET tags = array_remove(tags, p_name)
     WHERE household_id = p_household_id;
  ELSIF p_entity_type = 'box' THEN
    UPDATE boxes
       SET categories = array_remove(categories, p_name)
     WHERE household_id = p_household_id;
  ELSIF p_entity_type = 'cabinet' THEN
    UPDATE cabinets
       SET categories = array_remove(categories, p_name)
     WHERE household_id = p_household_id;
  END IF;
END;
$$;
