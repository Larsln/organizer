-- 022: free item properties, household-scoped photos
--
-- A. Properties: a household defines fields ("Volumen", "Haltbar bis") once
--    and items carry values for them. A field may have a role the app
--    understands; today that is 'expiry', which feeds "expires soon".
-- C. Photos are private to the household they belong to.
--
-- Runs as the `postgres` role.

BEGIN;

-- ── A. Properties ─────────────────────────────────────────────────────────

DO $$ BEGIN
    CREATE TYPE public.field_kind AS ENUM ('text', 'number', 'date', 'boolean');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE TABLE IF NOT EXISTS public.field_definitions (
    id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id uuid NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
    name         text NOT NULL CHECK (length(btrim(name)) > 0),
    kind         public.field_kind NOT NULL,
    unit         text NOT NULL DEFAULT '',
    -- Meaning the app attaches to the field; NULL for plain fields.
    role         text CHECK (role IN ('expiry')),
    created_at   timestamptz NOT NULL DEFAULT now(),
    UNIQUE (household_id, name)
);

CREATE TABLE IF NOT EXISTS public.item_field_values (
    item_id      uuid NOT NULL REFERENCES public.items(id) ON DELETE CASCADE,
    field_id     uuid NOT NULL REFERENCES public.field_definitions(id) ON DELETE CASCADE,
    value_text   text,
    value_number numeric,
    value_date   date,
    value_bool   boolean,
    updated_at   timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (item_id, field_id),
    CONSTRAINT chk_one_value
        CHECK (num_nonnulls(value_text, value_number, value_date, value_bool) = 1)
);

CREATE INDEX IF NOT EXISTS idx_item_field_values_date
    ON public.item_field_values (value_date) WHERE value_date IS NOT NULL;

-- Fields the app asks for on every item of a category.
CREATE TABLE IF NOT EXISTS public.category_fields (
    category_id uuid NOT NULL REFERENCES public.categories(id) ON DELETE CASCADE,
    field_id    uuid NOT NULL REFERENCES public.field_definitions(id) ON DELETE CASCADE,
    PRIMARY KEY (category_id, field_id)
);

ALTER TABLE public.field_definitions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.item_field_values ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.category_fields   ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "field_definitions_policy" ON public.field_definitions;
CREATE POLICY "field_definitions_policy" ON public.field_definitions FOR ALL
    USING (public.is_household_member(household_id))
    WITH CHECK (public.is_household_member(household_id));

DROP POLICY IF EXISTS "item_field_values_policy" ON public.item_field_values;
CREATE POLICY "item_field_values_policy" ON public.item_field_values FOR ALL
    USING (EXISTS (
        SELECT 1 FROM public.items i
        WHERE i.id = item_field_values.item_id
          AND public.is_household_member(i.household_id)))
    WITH CHECK (EXISTS (
        SELECT 1 FROM public.items i
        JOIN public.field_definitions f ON f.id = item_field_values.field_id
        WHERE i.id = item_field_values.item_id
          AND f.household_id = i.household_id
          AND public.is_household_member(i.household_id)));

DROP POLICY IF EXISTS "category_fields_policy" ON public.category_fields;
CREATE POLICY "category_fields_policy" ON public.category_fields FOR ALL
    USING (EXISTS (
        SELECT 1 FROM public.field_definitions f
        WHERE f.id = category_fields.field_id
          AND public.is_household_member(f.household_id)))
    WITH CHECK (EXISTS (
        SELECT 1 FROM public.field_definitions f
        JOIN public.categories c ON c.id = category_fields.category_id
        WHERE f.id = category_fields.field_id
          AND c.household_id = f.household_id
          AND public.is_household_member(f.household_id)));

GRANT SELECT, INSERT, UPDATE, DELETE
    ON public.field_definitions, public.item_field_values, public.category_fields
    TO authenticated;

-- ── C. Photos ─────────────────────────────────────────────────────────────
-- Objects are stored as <household_id>/<item_id>/<file>. The bucket is no
-- longer public; the app reads photos through signed URLs.


CREATE OR REPLACE FUNCTION public.is_member_of_photo_household(object_name text)
RETURNS boolean
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
DECLARE
    v_household uuid;
BEGIN
    BEGIN
        v_household := split_part(object_name, '/', 1)::uuid;
    EXCEPTION WHEN others THEN
        RETURN false;
    END;
    RETURN public.is_household_member(v_household);
END;
$$;

-- storage.objects belongs to the storage role.
SET LOCAL ROLE supabase_storage_admin;

UPDATE storage.buckets SET public = false WHERE id = 'item-photos';

DROP POLICY IF EXISTS "authenticated upload item photos" ON storage.objects;
DROP POLICY IF EXISTS "authenticated view item photos"   ON storage.objects;
DROP POLICY IF EXISTS "authenticated delete item photos" ON storage.objects;
DROP POLICY IF EXISTS "household members upload item photos" ON storage.objects;
DROP POLICY IF EXISTS "household members view item photos"   ON storage.objects;
DROP POLICY IF EXISTS "household members delete item photos" ON storage.objects;
DROP POLICY IF EXISTS "household members update item photos" ON storage.objects;

CREATE POLICY "household members upload item photos"
    ON storage.objects FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'item-photos'
                AND public.is_member_of_photo_household(name));

CREATE POLICY "household members view item photos"
    ON storage.objects FOR SELECT TO authenticated
    USING (bucket_id = 'item-photos'
           AND public.is_member_of_photo_household(name));

CREATE POLICY "household members update item photos"
    ON storage.objects FOR UPDATE TO authenticated
    USING (bucket_id = 'item-photos'
           AND public.is_member_of_photo_household(name));

CREATE POLICY "household members delete item photos"
    ON storage.objects FOR DELETE TO authenticated
    USING (bucket_id = 'item-photos'
           AND public.is_member_of_photo_household(name));

RESET ROLE;

COMMIT;
