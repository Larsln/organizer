-- Change container_number from int to text for alphanumeric support.
-- Display is always uppercase (A-Z, 0-9). Auto-generated numbers keep
-- working via the existing integer sequence, cast to text.

-- 1. Drop dependent view
DROP VIEW IF EXISTS public.active_box_removals;

-- 2. Change column types
ALTER TABLE public.cabinets
  ALTER COLUMN container_number TYPE text USING container_number::text;

ALTER TABLE public.boxes
  ALTER COLUMN container_number TYPE text USING container_number::text;

-- 3. Recreate the view with text column
CREATE OR REPLACE VIEW public.active_box_removals AS
SELECT
    r.id, r.box_id, r.household_id,
    r.from_cabinet_id, r.from_parent_box_id,
    r.reason, r.removed_by, r.removed_at,
    r.returned_at, r.returned_by,
    b.title AS box_title, b.container_number AS box_number
FROM public.box_removals r
JOIN public.boxes b ON b.id = r.box_id
WHERE r.returned_at IS NULL;

-- 4. Update trigger functions to handle text and force uppercase
CREATE OR REPLACE FUNCTION public.cabinets_assign_number()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
    IF NEW.container_number IS NULL OR NEW.container_number = '' OR NEW.container_number = '0' THEN
        NEW.container_number := public.next_container_number(NEW.household_id)::text;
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
        NEW.container_number := public.next_container_number(NEW.household_id)::text;
    ELSE
        NEW.container_number := upper(NEW.container_number);
    END IF;
    NEW.qr_code_data := 'ORG:B:' || NEW.container_number;
    RETURN NEW;
END;
$$;

-- 5. Add uppercase enforcement trigger for updates
CREATE OR REPLACE FUNCTION public.uppercase_container_number()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    NEW.container_number := upper(NEW.container_number);
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_cabinets_uppercase_number
    BEFORE UPDATE ON public.cabinets
    FOR EACH ROW EXECUTE FUNCTION public.uppercase_container_number();

CREATE TRIGGER trg_boxes_uppercase_number
    BEFORE UPDATE ON public.boxes
    FOR EACH ROW EXECUTE FUNCTION public.uppercase_container_number();
