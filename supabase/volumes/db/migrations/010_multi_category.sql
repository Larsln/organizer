-- Add categories TEXT[] to boxes and cabinets for multi-select support.
-- Existing single 'category' value is migrated into the new array.

ALTER TABLE public.boxes
  ADD COLUMN IF NOT EXISTS categories TEXT[] NOT NULL DEFAULT '{}';

UPDATE public.boxes
  SET categories = ARRAY[category]
  WHERE category IS NOT NULL AND categories = '{}';

ALTER TABLE public.cabinets
  ADD COLUMN IF NOT EXISTS categories TEXT[] NOT NULL DEFAULT '{}';

UPDATE public.cabinets
  SET categories = ARRAY[category]
  WHERE category IS NOT NULL AND categories = '{}';

-- Allow 'cabinet' as entity_type so cabinets can have their own category pool.
ALTER TABLE public.categories
  DROP CONSTRAINT IF EXISTS categories_entity_type_check;

ALTER TABLE public.categories
  ADD CONSTRAINT categories_entity_type_check
  CHECK (entity_type IN ('item', 'box', 'cabinet'));
