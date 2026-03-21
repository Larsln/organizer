-- Add category column to cabinets table
ALTER TABLE cabinets ADD COLUMN IF NOT EXISTS category TEXT;
