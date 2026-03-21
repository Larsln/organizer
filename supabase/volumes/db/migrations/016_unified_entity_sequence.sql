-- Unified entity number sequence across cabinets, boxes, and items.
-- Each alphanumeric code is globally unique within a household.

-- ============================================================================
-- 1. Add unified sequence column
-- ============================================================================

ALTER TABLE public.household_sequences
  ADD COLUMN IF NOT EXISTS last_entity_number int NOT NULL DEFAULT 0;

-- Initialize from the max of existing sequences
UPDATE public.household_sequences
SET last_entity_number = GREATEST(last_container_number, last_item_number);

-- ============================================================================
-- 2. Unified sequence function
-- ============================================================================

CREATE OR REPLACE FUNCTION public.next_entity_number(p_household_id uuid)
RETURNS int LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE v_next int;
BEGIN
    INSERT INTO public.household_sequences (household_id, last_entity_number)
    VALUES (p_household_id, 1)
    ON CONFLICT (household_id)
    DO UPDATE SET last_entity_number = public.household_sequences.last_entity_number + 1
    RETURNING last_entity_number INTO v_next;
    RETURN v_next;
END;
$$;

-- ============================================================================
-- 3. Update trigger functions to use unified sequence
-- ============================================================================

CREATE OR REPLACE FUNCTION public.cabinets_assign_number()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
    IF NEW.container_number IS NULL OR NEW.container_number = '' OR NEW.container_number = '0' THEN
        NEW.container_number := public.next_entity_number(NEW.household_id)::text;
    ELSE
        NEW.container_number := upper(NEW.container_number);
    END IF;
    NEW.qr_code_data := 'ORG:C:' || NEW.container_number;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.boxes_assign_number()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
    IF NEW.container_number IS NULL OR NEW.container_number = '' OR NEW.container_number = '0' THEN
        NEW.container_number := public.next_entity_number(NEW.household_id)::text;
    ELSE
        NEW.container_number := upper(NEW.container_number);
    END IF;
    NEW.qr_code_data := 'ORG:B:' || NEW.container_number;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.items_assign_number()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
    IF NEW.item_number IS NULL OR NEW.item_number = 0 THEN
        NEW.item_number := public.next_entity_number(NEW.household_id);
    END IF;
    NEW.matrix_code_data := 'ORG:I:' || NEW.item_number;
    RETURN NEW;
END;
$$;
