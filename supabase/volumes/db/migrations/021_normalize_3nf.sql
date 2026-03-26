-- ============================================================================
-- 021_normalize_3nf.sql
-- Full Third Normal Form normalization:
--   • No redundant / derived data
--   • No NULL-able columns (decomposed into separate tables)
--   • Arrays replaced with junction tables
-- ============================================================================

-- ============================================================================
-- A. JUNCTION TABLES  (replace text[] arrays & single-category strings)
-- ============================================================================

-- A1. cabinet_categories
CREATE TABLE public.cabinet_categories (
    cabinet_id  uuid NOT NULL REFERENCES public.cabinets(id) ON DELETE CASCADE,
    category_id uuid NOT NULL REFERENCES public.categories(id) ON DELETE CASCADE,
    PRIMARY KEY (cabinet_id, category_id)
);

INSERT INTO public.cabinet_categories (cabinet_id, category_id)
SELECT DISTINCT c.id, cat.id
FROM   public.cabinets c
       CROSS JOIN LATERAL unnest(c.categories) AS cat_name
       JOIN public.categories cat
         ON cat.household_id = c.household_id AND cat.name = cat_name
ON CONFLICT DO NOTHING;

-- A2. box_categories
CREATE TABLE public.box_categories (
    box_id      uuid NOT NULL REFERENCES public.boxes(id) ON DELETE CASCADE,
    category_id uuid NOT NULL REFERENCES public.categories(id) ON DELETE CASCADE,
    PRIMARY KEY (box_id, category_id)
);

INSERT INTO public.box_categories (box_id, category_id)
SELECT DISTINCT b.id, cat.id
FROM   public.boxes b
       CROSS JOIN LATERAL unnest(b.categories) AS cat_name
       JOIN public.categories cat
         ON cat.household_id = b.household_id AND cat.name = cat_name
ON CONFLICT DO NOTHING;

-- A3. item_categories
CREATE TABLE public.item_categories (
    item_id     uuid NOT NULL REFERENCES public.items(id) ON DELETE CASCADE,
    category_id uuid NOT NULL REFERENCES public.categories(id) ON DELETE CASCADE,
    PRIMARY KEY (item_id, category_id)
);

INSERT INTO public.item_categories (item_id, category_id)
SELECT i.id, cat.id
FROM   public.items i
       JOIN public.categories cat
         ON cat.household_id = i.household_id AND cat.name = i.category
WHERE  i.category IS NOT NULL AND i.category <> ''
ON CONFLICT DO NOTHING;

-- A4. item_tags
CREATE TABLE public.item_tags (
    item_id uuid NOT NULL REFERENCES public.items(id) ON DELETE CASCADE,
    tag_id  uuid NOT NULL REFERENCES public.tags(id) ON DELETE CASCADE,
    PRIMARY KEY (item_id, tag_id)
);

INSERT INTO public.item_tags (item_id, tag_id)
SELECT DISTINCT i.id, t.id
FROM   public.items i
       CROSS JOIN LATERAL unnest(i.tags) AS tag_name
       JOIN public.tags t
         ON t.household_id = i.household_id AND t.name = tag_name
ON CONFLICT DO NOTHING;

-- ============================================================================
-- B. BOX PLACEMENT TABLES  (replace nullable cabinet_id / parent_box_id)
-- ============================================================================

CREATE TABLE public.box_in_cabinet (
    box_id     uuid NOT NULL REFERENCES public.boxes(id) ON DELETE CASCADE PRIMARY KEY,
    cabinet_id uuid NOT NULL REFERENCES public.cabinets(id) ON DELETE CASCADE
);

INSERT INTO public.box_in_cabinet (box_id, cabinet_id)
SELECT id, cabinet_id FROM public.boxes WHERE cabinet_id IS NOT NULL;

CREATE TABLE public.box_in_box (
    box_id        uuid NOT NULL REFERENCES public.boxes(id) ON DELETE CASCADE PRIMARY KEY,
    parent_box_id uuid NOT NULL REFERENCES public.boxes(id) ON DELETE CASCADE
);

INSERT INTO public.box_in_box (box_id, parent_box_id)
SELECT id, parent_box_id FROM public.boxes WHERE parent_box_id IS NOT NULL;

-- ============================================================================
-- C. ITEM LOCATION PLACEMENT TABLES  (replace nullable FKs on item_locations)
-- ============================================================================

CREATE TABLE public.item_location_cabinet (
    location_id uuid NOT NULL REFERENCES public.item_locations(id) ON DELETE CASCADE PRIMARY KEY,
    cabinet_id  uuid NOT NULL REFERENCES public.cabinets(id) ON DELETE CASCADE
);

INSERT INTO public.item_location_cabinet (location_id, cabinet_id)
SELECT id, cabinet_id FROM public.item_locations WHERE cabinet_id IS NOT NULL;

CREATE TABLE public.item_location_box (
    location_id uuid NOT NULL REFERENCES public.item_locations(id) ON DELETE CASCADE PRIMARY KEY,
    box_id      uuid NOT NULL REFERENCES public.boxes(id) ON DELETE CASCADE
);

INSERT INTO public.item_location_box (location_id, box_id)
SELECT id, box_id FROM public.item_locations WHERE box_id IS NOT NULL;

-- ============================================================================
-- D. PURCHASE DETAILS & WARRANTY  (replace nullable fields on items)
-- ============================================================================

CREATE TABLE public.item_purchase_details (
    item_id           uuid NOT NULL REFERENCES public.items(id) ON DELETE CASCADE PRIMARY KEY,
    purchase_date     date NOT NULL,
    purchase_price    numeric(12,2) NOT NULL,
    purchase_currency text NOT NULL DEFAULT 'EUR'
);

-- Items with both date and price
INSERT INTO public.item_purchase_details (item_id, purchase_date, purchase_price, purchase_currency)
SELECT id, purchase_date, purchase_price, COALESCE(purchase_currency, 'EUR')
FROM   public.items
WHERE  purchase_date IS NOT NULL AND purchase_price IS NOT NULL
ON CONFLICT DO NOTHING;

-- Items with only date
INSERT INTO public.item_purchase_details (item_id, purchase_date, purchase_price, purchase_currency)
SELECT id, purchase_date, 0, COALESCE(purchase_currency, 'EUR')
FROM   public.items
WHERE  purchase_date IS NOT NULL AND purchase_price IS NULL
ON CONFLICT DO NOTHING;

-- Items with only price
INSERT INTO public.item_purchase_details (item_id, purchase_date, purchase_price, purchase_currency)
SELECT id, CURRENT_DATE, purchase_price, COALESCE(purchase_currency, 'EUR')
FROM   public.items
WHERE  purchase_date IS NULL AND purchase_price IS NOT NULL
ON CONFLICT DO NOTHING;

CREATE TABLE public.item_warranty (
    item_id       uuid NOT NULL REFERENCES public.items(id) ON DELETE CASCADE PRIMARY KEY,
    warranty_until date NOT NULL
);

INSERT INTO public.item_warranty (item_id, warranty_until)
SELECT id, warranty_until FROM public.items WHERE warranty_until IS NOT NULL;

-- ============================================================================
-- E. REMOVAL SOURCE TABLES  (replace nullable from_box_id / from_cabinet_id)
-- ============================================================================

CREATE TABLE public.removal_source_cabinet (
    removal_id uuid NOT NULL REFERENCES public.item_removals(id) ON DELETE CASCADE PRIMARY KEY,
    cabinet_id uuid NOT NULL REFERENCES public.cabinets(id) ON DELETE CASCADE
);

INSERT INTO public.removal_source_cabinet (removal_id, cabinet_id)
SELECT id, from_cabinet_id FROM public.item_removals WHERE from_cabinet_id IS NOT NULL;

CREATE TABLE public.removal_source_box (
    removal_id uuid NOT NULL REFERENCES public.item_removals(id) ON DELETE CASCADE PRIMARY KEY,
    box_id     uuid NOT NULL REFERENCES public.boxes(id) ON DELETE CASCADE
);

INSERT INTO public.removal_source_box (removal_id, box_id)
SELECT id, from_box_id FROM public.item_removals WHERE from_box_id IS NOT NULL;

-- ============================================================================
-- F. ITEM RETURNS  (replace nullable returned_at/returned_by/quantity_returned)
-- ============================================================================

CREATE TABLE public.item_returns (
    id                uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
    removal_id        uuid NOT NULL REFERENCES public.item_removals(id) ON DELETE CASCADE,
    quantity_returned int  NOT NULL CHECK (quantity_returned >= 1),
    returned_by       uuid NOT NULL REFERENCES auth.users(id),
    returned_at       timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_item_returns_removal ON public.item_returns(removal_id);

INSERT INTO public.item_returns (removal_id, quantity_returned, returned_by, returned_at)
SELECT id, quantity_returned, returned_by, COALESCE(returned_at, removed_at)
FROM   public.item_removals
WHERE  quantity_returned IS NOT NULL AND quantity_returned > 0 AND returned_by IS NOT NULL;

-- ============================================================================
-- G. BOX REMOVAL SOURCE & RETURN TABLES
-- ============================================================================

CREATE TABLE public.box_removal_source_cabinet (
    removal_id uuid NOT NULL REFERENCES public.box_removals(id) ON DELETE CASCADE PRIMARY KEY,
    cabinet_id uuid NOT NULL REFERENCES public.cabinets(id) ON DELETE CASCADE
);

INSERT INTO public.box_removal_source_cabinet (removal_id, cabinet_id)
SELECT id, from_cabinet_id FROM public.box_removals WHERE from_cabinet_id IS NOT NULL;

CREATE TABLE public.box_removal_source_box (
    removal_id    uuid NOT NULL REFERENCES public.box_removals(id) ON DELETE CASCADE PRIMARY KEY,
    parent_box_id uuid NOT NULL REFERENCES public.boxes(id) ON DELETE CASCADE
);

INSERT INTO public.box_removal_source_box (removal_id, parent_box_id)
SELECT id, from_parent_box_id FROM public.box_removals WHERE from_parent_box_id IS NOT NULL;

CREATE TABLE public.box_returns (
    removal_id  uuid NOT NULL REFERENCES public.box_removals(id) ON DELETE CASCADE PRIMARY KEY,
    returned_by uuid NOT NULL REFERENCES auth.users(id),
    returned_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.box_returns (removal_id, returned_by, returned_at)
SELECT id, returned_by, returned_at
FROM   public.box_removals
WHERE  returned_at IS NOT NULL AND returned_by IS NOT NULL;

-- ============================================================================
-- G2. INVITATION RESPONSES  (replace nullable responded_at)
-- ============================================================================

CREATE TABLE public.invitation_responses (
    invitation_id uuid NOT NULL REFERENCES public.household_invitations(id) ON DELETE CASCADE PRIMARY KEY,
    responded_at  timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.invitation_responses (invitation_id, responded_at)
SELECT id, responded_at FROM public.household_invitations WHERE responded_at IS NOT NULL;

-- ============================================================================
-- H. DROP OLD TRIGGERS & FUNCTIONS  (must come before column drops)
-- ============================================================================

-- Sync triggers (derived data – no longer needed)
DROP TRIGGER IF EXISTS sync_item_quantity_trigger          ON public.item_locations;
DROP TRIGGER IF EXISTS sync_item_location_fields_trigger   ON public.item_locations;
DROP TRIGGER IF EXISTS auto_create_item_location_trigger   ON public.items;

DROP FUNCTION IF EXISTS public.sync_item_quantity();
DROP FUNCTION IF EXISTS public.sync_item_location_fields();
DROP FUNCTION IF EXISTS public.auto_create_item_location();

-- Cycle-prevention trigger (will be re-created on box_in_box)
DROP TRIGGER IF EXISTS trg_boxes_prevent_cycle ON public.boxes;

-- Obsolete sequence functions
DROP FUNCTION IF EXISTS public.next_container_number(uuid);
DROP FUNCTION IF EXISTS public.next_item_number(uuid);

-- Views that reference columns we are about to drop
DROP VIEW IF EXISTS public.active_removals CASCADE;
DROP VIEW IF EXISTS public.active_box_removals CASCADE;

-- ============================================================================
-- I. NULL → DEFAULT, then SET NOT NULL  (before dropping columns)
-- ============================================================================

-- items
UPDATE public.items SET description     = '' WHERE description     IS NULL;
UPDATE public.items SET color           = '' WHERE color           IS NULL;
UPDATE public.items SET notes           = '' WHERE notes           IS NULL;
UPDATE public.items SET matrix_code_data = '' WHERE matrix_code_data IS NULL;
UPDATE public.items SET external_barcode = '' WHERE external_barcode IS NULL;

ALTER TABLE public.items
    ALTER COLUMN description      SET DEFAULT '',
    ALTER COLUMN description      SET NOT NULL,
    ALTER COLUMN color            SET DEFAULT '',
    ALTER COLUMN color            SET NOT NULL,
    ALTER COLUMN notes            SET DEFAULT '',
    ALTER COLUMN notes            SET NOT NULL,
    ALTER COLUMN matrix_code_data SET DEFAULT '',
    ALTER COLUMN matrix_code_data SET NOT NULL,
    ALTER COLUMN external_barcode SET DEFAULT '',
    ALTER COLUMN external_barcode SET NOT NULL;

-- cabinets
UPDATE public.cabinets SET description  = '' WHERE description  IS NULL;
UPDATE public.cabinets SET location     = '' WHERE location     IS NULL;
UPDATE public.cabinets SET qr_code_data = '' WHERE qr_code_data IS NULL;

ALTER TABLE public.cabinets
    ALTER COLUMN description  SET DEFAULT '',
    ALTER COLUMN description  SET NOT NULL,
    ALTER COLUMN location     SET DEFAULT '',
    ALTER COLUMN location     SET NOT NULL,
    ALTER COLUMN qr_code_data SET DEFAULT '',
    ALTER COLUMN qr_code_data SET NOT NULL;

-- boxes
UPDATE public.boxes SET description  = '' WHERE description  IS NULL;
UPDATE public.boxes SET color        = '' WHERE color        IS NULL;
UPDATE public.boxes SET qr_code_data = '' WHERE qr_code_data IS NULL;

ALTER TABLE public.boxes
    ALTER COLUMN description  SET DEFAULT '',
    ALTER COLUMN description  SET NOT NULL,
    ALTER COLUMN color        SET DEFAULT '',
    ALTER COLUMN color        SET NOT NULL,
    ALTER COLUMN qr_code_data SET DEFAULT '',
    ALTER COLUMN qr_code_data SET NOT NULL;

-- item_removals
UPDATE public.item_removals SET reason = '' WHERE reason IS NULL;
ALTER TABLE public.item_removals
    ALTER COLUMN reason SET DEFAULT '',
    ALTER COLUMN reason SET NOT NULL;

-- box_removals
UPDATE public.box_removals SET reason = '' WHERE reason IS NULL;
ALTER TABLE public.box_removals
    ALTER COLUMN reason SET DEFAULT '',
    ALTER COLUMN reason SET NOT NULL;

-- ============================================================================
-- J. DROP REDUNDANT / REPLACED COLUMNS
-- ============================================================================

-- items: derived & moved columns
ALTER TABLE public.items
    DROP CONSTRAINT IF EXISTS chk_item_single_location,
    DROP COLUMN IF EXISTS quantity,
    DROP COLUMN IF EXISTS cabinet_id,
    DROP COLUMN IF EXISTS box_id,
    DROP COLUMN IF EXISTS category,
    DROP COLUMN IF EXISTS tags,
    DROP COLUMN IF EXISTS purchase_date,
    DROP COLUMN IF EXISTS purchase_price,
    DROP COLUMN IF EXISTS purchase_currency,
    DROP COLUMN IF EXISTS warranty_until;

-- cabinets: legacy + array
ALTER TABLE public.cabinets
    DROP COLUMN IF EXISTS category,
    DROP COLUMN IF EXISTS categories;

-- boxes: placement + legacy + array
ALTER TABLE public.boxes
    DROP CONSTRAINT IF EXISTS chk_box_single_parent,
    DROP COLUMN IF EXISTS cabinet_id,
    DROP COLUMN IF EXISTS parent_box_id,
    DROP COLUMN IF EXISTS category,
    DROP COLUMN IF EXISTS categories;

-- item_locations: placement FKs
ALTER TABLE public.item_locations
    DROP CONSTRAINT IF EXISTS chk_item_location_single_parent,
    DROP COLUMN IF EXISTS cabinet_id,
    DROP COLUMN IF EXISTS box_id;

-- item_removals: source + return columns
ALTER TABLE public.item_removals
    DROP CONSTRAINT IF EXISTS chk_removal_returned_qty,
    DROP CONSTRAINT IF EXISTS chk_removal_source,
    DROP COLUMN IF EXISTS from_box_id,
    DROP COLUMN IF EXISTS from_cabinet_id,
    DROP COLUMN IF EXISTS returned_at,
    DROP COLUMN IF EXISTS returned_by,
    DROP COLUMN IF EXISTS quantity_returned;

-- box_removals: source + return columns
ALTER TABLE public.box_removals
    DROP COLUMN IF EXISTS from_cabinet_id,
    DROP COLUMN IF EXISTS from_parent_box_id,
    DROP COLUMN IF EXISTS returned_at,
    DROP COLUMN IF EXISTS returned_by;

-- household_invitations: responded_at
ALTER TABLE public.household_invitations
    DROP COLUMN IF EXISTS responded_at;

-- household_sequences: obsolete counters
ALTER TABLE public.household_sequences
    DROP COLUMN IF EXISTS last_container_number,
    DROP COLUMN IF EXISTS last_item_number;

-- categories: entity_type (always 'shared')
ALTER TABLE public.categories
    DROP COLUMN IF EXISTS entity_type;

-- Drop unique constraint that included entity_type (if exists)
-- Re-create as (household_id, name) only  – migration 012 already did this,
-- but ensure it exists:
ALTER TABLE public.categories
    DROP CONSTRAINT IF EXISTS categories_household_id_entity_type_name_key;
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'categories_household_id_name_key'
          AND conrelid = 'public.categories'::regclass
    ) THEN
        ALTER TABLE public.categories ADD CONSTRAINT categories_household_id_name_key UNIQUE (household_id, name);
    END IF;
END $$;

-- Drop obsolete indexes
DROP INDEX IF EXISTS public.idx_items_box;
DROP INDEX IF EXISTS public.idx_items_cabinet;
DROP INDEX IF EXISTS public.idx_items_category;
DROP INDEX IF EXISTS public.idx_items_tags;
DROP INDEX IF EXISTS public.idx_item_locations_cabinet;
DROP INDEX IF EXISTS public.idx_item_locations_box;
DROP INDEX IF EXISTS public.idx_boxes_cabinet;
DROP INDEX IF EXISTS public.idx_boxes_parent;
DROP INDEX IF EXISTS public.idx_item_removals_active;

-- ============================================================================
-- K. RE-CREATE / UPDATE VIEWS
-- ============================================================================

CREATE OR REPLACE VIEW public.active_removals AS
SELECT
    r.id, r.item_id, r.household_id,
    r.removal_type,
    r.quantity_removed,
    COALESCE(ret.total_returned, 0)                          AS quantity_returned,
    r.quantity_removed - COALESCE(ret.total_returned, 0)     AS quantity_out,
    rsc.cabinet_id                                           AS from_cabinet_id,
    rsb.box_id                                               AS from_box_id,
    r.reason, r.removed_by, r.removed_at,
    i.title       AS item_title,
    i.item_number,
    c.title            AS from_cabinet_title,
    c.container_number AS from_cabinet_container_number,
    b.title            AS from_box_title,
    b.container_number AS from_box_container_number
FROM public.item_removals r
JOIN public.items i ON i.id = r.item_id
LEFT JOIN public.removal_source_cabinet rsc ON rsc.removal_id = r.id
LEFT JOIN public.removal_source_box     rsb ON rsb.removal_id = r.id
LEFT JOIN public.cabinets c ON c.id = rsc.cabinet_id
LEFT JOIN public.boxes    b ON b.id = rsb.box_id
LEFT JOIN LATERAL (
    SELECT SUM(quantity_returned) AS total_returned
    FROM   public.item_returns
    WHERE  removal_id = r.id
) ret ON true
WHERE r.removal_type = 'temporary'
  AND r.quantity_removed - COALESCE(ret.total_returned, 0) > 0;

CREATE OR REPLACE VIEW public.active_box_removals AS
SELECT
    r.id, r.box_id, r.household_id,
    brsc.cabinet_id     AS from_cabinet_id,
    brsb.parent_box_id  AS from_parent_box_id,
    r.reason, r.removed_by, r.removed_at,
    b.title            AS box_title,
    b.container_number AS box_number
FROM public.box_removals r
JOIN public.boxes b ON b.id = r.box_id
LEFT JOIN public.box_removal_source_cabinet brsc ON brsc.removal_id = r.id
LEFT JOIN public.box_removal_source_box     brsb ON brsb.removal_id = r.id
WHERE NOT EXISTS (
    SELECT 1 FROM public.box_returns br WHERE br.removal_id = r.id
);

-- ============================================================================
-- L. RE-CREATE CYCLE PREVENTION ON box_in_box
-- ============================================================================

CREATE OR REPLACE FUNCTION public.boxes_prevent_cycle()
RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    v_current uuid;
    v_depth   int := 0;
BEGIN
    IF NEW.parent_box_id = NEW.box_id THEN
        RAISE EXCEPTION 'A box cannot contain itself.';
    END IF;
    v_current := NEW.parent_box_id;
    LOOP
        SELECT bib.parent_box_id INTO v_current
        FROM   public.box_in_box bib
        WHERE  bib.box_id = v_current;
        IF v_current IS NULL THEN EXIT; END IF;
        IF v_current = NEW.box_id THEN
            RAISE EXCEPTION 'Circular nesting detected.';
        END IF;
        v_depth := v_depth + 1;
        IF v_depth > 20 THEN
            RAISE EXCEPTION 'Max nesting depth exceeded.';
        END IF;
    END LOOP;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_box_in_box_prevent_cycle
    BEFORE INSERT OR UPDATE ON public.box_in_box
    FOR EACH ROW EXECUTE FUNCTION public.boxes_prevent_cycle();

-- ============================================================================
-- M. UPDATE CATEGORY CASCADE FUNCTIONS  (junction tables cascade-delete)
-- ============================================================================

CREATE OR REPLACE FUNCTION public.delete_category_cascade_by_id(p_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
    -- Junction rows cascade-delete automatically via FK ON DELETE CASCADE.
    DELETE FROM public.categories WHERE id = p_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.delete_category_cascade_by_name(p_household_id uuid, p_name text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
    DELETE FROM public.categories
    WHERE  household_id = p_household_id AND name = p_name;
END;
$$;

-- ============================================================================
-- N. INDEXES ON NEW TABLES
-- ============================================================================

CREATE INDEX idx_cabinet_categories_category ON public.cabinet_categories(category_id);
CREATE INDEX idx_box_categories_category     ON public.box_categories(category_id);
CREATE INDEX idx_item_categories_category    ON public.item_categories(category_id);
CREATE INDEX idx_item_tags_tag               ON public.item_tags(tag_id);
CREATE INDEX idx_box_in_cabinet_cabinet      ON public.box_in_cabinet(cabinet_id);
CREATE INDEX idx_box_in_box_parent           ON public.box_in_box(parent_box_id);
CREATE INDEX idx_il_cabinet_cabinet          ON public.item_location_cabinet(cabinet_id);
CREATE INDEX idx_il_box_box                  ON public.item_location_box(box_id);
CREATE INDEX idx_removal_src_cab_cabinet     ON public.removal_source_cabinet(cabinet_id);
CREATE INDEX idx_removal_src_box_box         ON public.removal_source_box(box_id);
CREATE INDEX idx_box_rem_src_cab_cabinet     ON public.box_removal_source_cabinet(cabinet_id);
CREATE INDEX idx_box_rem_src_box_parent      ON public.box_removal_source_box(parent_box_id);

-- Active removals index (replaces old partial index on returned_at)
CREATE INDEX idx_item_removals_household ON public.item_removals(household_id);

-- ============================================================================
-- O. RLS POLICIES ON NEW TABLES
-- ============================================================================

-- Helper macro: household membership via parent table
-- cabinet_categories
ALTER TABLE public.cabinet_categories ENABLE ROW LEVEL SECURITY;
CREATE POLICY "cabinet_categories_policy" ON public.cabinet_categories FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.cabinets c WHERE c.id = cabinet_id AND public.is_household_member(c.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.cabinets c WHERE c.id = cabinet_id AND public.is_household_member(c.household_id)));

-- box_categories
ALTER TABLE public.box_categories ENABLE ROW LEVEL SECURITY;
CREATE POLICY "box_categories_policy" ON public.box_categories FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.boxes b WHERE b.id = box_id AND public.is_household_member(b.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.boxes b WHERE b.id = box_id AND public.is_household_member(b.household_id)));

-- item_categories
ALTER TABLE public.item_categories ENABLE ROW LEVEL SECURITY;
CREATE POLICY "item_categories_policy" ON public.item_categories FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.items i WHERE i.id = item_id AND public.is_household_member(i.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.items i WHERE i.id = item_id AND public.is_household_member(i.household_id)));

-- item_tags
ALTER TABLE public.item_tags ENABLE ROW LEVEL SECURITY;
CREATE POLICY "item_tags_policy" ON public.item_tags FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.items i WHERE i.id = item_id AND public.is_household_member(i.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.items i WHERE i.id = item_id AND public.is_household_member(i.household_id)));

-- box_in_cabinet
ALTER TABLE public.box_in_cabinet ENABLE ROW LEVEL SECURITY;
CREATE POLICY "box_in_cabinet_policy" ON public.box_in_cabinet FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.boxes b WHERE b.id = box_id AND public.is_household_member(b.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.boxes b WHERE b.id = box_id AND public.is_household_member(b.household_id)));

-- box_in_box
ALTER TABLE public.box_in_box ENABLE ROW LEVEL SECURITY;
CREATE POLICY "box_in_box_policy" ON public.box_in_box FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.boxes b WHERE b.id = box_id AND public.is_household_member(b.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.boxes b WHERE b.id = box_id AND public.is_household_member(b.household_id)));

-- item_location_cabinet
ALTER TABLE public.item_location_cabinet ENABLE ROW LEVEL SECURITY;
CREATE POLICY "il_cabinet_policy" ON public.item_location_cabinet FOR ALL
    USING  (EXISTS (
        SELECT 1 FROM public.item_locations il
        JOIN public.items i ON i.id = il.item_id
        WHERE il.id = location_id AND public.is_household_member(i.household_id)
    ))
    WITH CHECK (EXISTS (
        SELECT 1 FROM public.item_locations il
        JOIN public.items i ON i.id = il.item_id
        WHERE il.id = location_id AND public.is_household_member(i.household_id)
    ));

-- item_location_box
ALTER TABLE public.item_location_box ENABLE ROW LEVEL SECURITY;
CREATE POLICY "il_box_policy" ON public.item_location_box FOR ALL
    USING  (EXISTS (
        SELECT 1 FROM public.item_locations il
        JOIN public.items i ON i.id = il.item_id
        WHERE il.id = location_id AND public.is_household_member(i.household_id)
    ))
    WITH CHECK (EXISTS (
        SELECT 1 FROM public.item_locations il
        JOIN public.items i ON i.id = il.item_id
        WHERE il.id = location_id AND public.is_household_member(i.household_id)
    ));

-- item_purchase_details
ALTER TABLE public.item_purchase_details ENABLE ROW LEVEL SECURITY;
CREATE POLICY "purchase_details_policy" ON public.item_purchase_details FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.items i WHERE i.id = item_id AND public.is_household_member(i.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.items i WHERE i.id = item_id AND public.is_household_member(i.household_id)));

-- item_warranty
ALTER TABLE public.item_warranty ENABLE ROW LEVEL SECURITY;
CREATE POLICY "warranty_policy" ON public.item_warranty FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.items i WHERE i.id = item_id AND public.is_household_member(i.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.items i WHERE i.id = item_id AND public.is_household_member(i.household_id)));

-- removal_source_cabinet
ALTER TABLE public.removal_source_cabinet ENABLE ROW LEVEL SECURITY;
CREATE POLICY "rem_src_cab_policy" ON public.removal_source_cabinet FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.item_removals r WHERE r.id = removal_id AND public.is_household_member(r.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.item_removals r WHERE r.id = removal_id AND public.is_household_member(r.household_id)));

-- removal_source_box
ALTER TABLE public.removal_source_box ENABLE ROW LEVEL SECURITY;
CREATE POLICY "rem_src_box_policy" ON public.removal_source_box FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.item_removals r WHERE r.id = removal_id AND public.is_household_member(r.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.item_removals r WHERE r.id = removal_id AND public.is_household_member(r.household_id)));

-- item_returns
ALTER TABLE public.item_returns ENABLE ROW LEVEL SECURITY;
CREATE POLICY "item_returns_policy" ON public.item_returns FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.item_removals r WHERE r.id = removal_id AND public.is_household_member(r.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.item_removals r WHERE r.id = removal_id AND public.is_household_member(r.household_id)));

-- box_removal_source_cabinet
ALTER TABLE public.box_removal_source_cabinet ENABLE ROW LEVEL SECURITY;
CREATE POLICY "box_rem_src_cab_policy" ON public.box_removal_source_cabinet FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.box_removals r WHERE r.id = removal_id AND public.is_household_member(r.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.box_removals r WHERE r.id = removal_id AND public.is_household_member(r.household_id)));

-- box_removal_source_box
ALTER TABLE public.box_removal_source_box ENABLE ROW LEVEL SECURITY;
CREATE POLICY "box_rem_src_box_policy" ON public.box_removal_source_box FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.box_removals r WHERE r.id = removal_id AND public.is_household_member(r.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.box_removals r WHERE r.id = removal_id AND public.is_household_member(r.household_id)));

-- box_returns
ALTER TABLE public.box_returns ENABLE ROW LEVEL SECURITY;
CREATE POLICY "box_returns_policy" ON public.box_returns FOR ALL
    USING  (EXISTS (SELECT 1 FROM public.box_removals r WHERE r.id = removal_id AND public.is_household_member(r.household_id)))
    WITH CHECK (EXISTS (SELECT 1 FROM public.box_removals r WHERE r.id = removal_id AND public.is_household_member(r.household_id)));

-- invitation_responses
ALTER TABLE public.invitation_responses ENABLE ROW LEVEL SECURITY;
CREATE POLICY "inv_responses_policy" ON public.invitation_responses FOR ALL
    USING  (EXISTS (
        SELECT 1 FROM public.household_invitations hi
        WHERE hi.id = invitation_id
          AND (public.is_household_admin(hi.household_id)
               OR hi.invited_email = (SELECT email FROM auth.users WHERE id = auth.uid()))
    ))
    WITH CHECK (EXISTS (
        SELECT 1 FROM public.household_invitations hi
        WHERE hi.id = invitation_id
          AND (public.is_household_admin(hi.household_id)
               OR hi.invited_email = (SELECT email FROM auth.users WHERE id = auth.uid()))
    ));

-- ============================================================================
-- P. GRANTS FOR NEW TABLES
-- ============================================================================

GRANT SELECT ON public.cabinet_categories, public.box_categories,
    public.item_categories, public.item_tags,
    public.box_in_cabinet, public.box_in_box,
    public.item_location_cabinet, public.item_location_box,
    public.item_purchase_details, public.item_warranty,
    public.removal_source_cabinet, public.removal_source_box,
    public.item_returns,
    public.box_removal_source_cabinet, public.box_removal_source_box,
    public.box_returns,
    public.invitation_responses
TO anon, authenticated;

GRANT INSERT, UPDATE, DELETE ON public.cabinet_categories, public.box_categories,
    public.item_categories, public.item_tags,
    public.box_in_cabinet, public.box_in_box,
    public.item_location_cabinet, public.item_location_box,
    public.item_purchase_details, public.item_warranty,
    public.removal_source_cabinet, public.removal_source_box,
    public.item_returns,
    public.box_removal_source_cabinet, public.box_removal_source_box,
    public.box_returns,
    public.invitation_responses
TO authenticated;

-- ============================================================================
-- Q. FIX accept_invitation FUNCTION (responded_at moved to invitation_responses)
-- ============================================================================

CREATE OR REPLACE FUNCTION public.accept_invitation(p_invitation_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_inv public.household_invitations;
BEGIN
  SELECT * INTO v_inv
  FROM public.household_invitations
  WHERE id = p_invitation_id
    AND invited_email = auth.email()
    AND status = 'pending';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Invitation not found, already used, or does not belong to you';
  END IF;

  UPDATE public.household_invitations
  SET status = 'accepted'
  WHERE id = p_invitation_id;

  INSERT INTO public.invitation_responses (invitation_id)
  VALUES (p_invitation_id)
  ON CONFLICT (invitation_id) DO NOTHING;

  INSERT INTO public.household_members (household_id, user_id, role)
  VALUES (v_inv.household_id, auth.uid(), v_inv.role)
  ON CONFLICT (household_id, user_id) DO NOTHING;
END;
$$;

-- ============================================================================
-- R. RELOAD POSTGREST SCHEMA CACHE
-- ============================================================================
NOTIFY pgrst, 'reload schema';
