-- Writes everything the Supabase version of Organizer stored as one JSON
-- document, for `php artisan organizer:import`. Run it as a role that may
-- read all rows, and pipe the output straight into the import (see README):
-- the document contains the password hashes of the accounts.
\pset tuples_only on
\pset format unaligned
select json_build_object(
  'users', (select coalesce(json_agg(t), '[]'::json) from (select id, lower(email) as email, encrypted_password, coalesce(raw_user_meta_data->>'display_name', raw_user_meta_data->>'name') as name, created_at from auth.users where email is not null) t),
  'households', (select coalesce(json_agg(t), '[]'::json) from (select id, name, created_by, created_at, updated_at from public.households) t),
  'members', (select coalesce(json_agg(t), '[]'::json) from (select household_id, user_id, role, joined_at from public.household_members) t),
  'invitations', (select coalesce(json_agg(t), '[]'::json) from (select id, household_id, lower(invited_email) as email, invited_by, status, created_at from public.household_invitations) t),
  'categories', (select coalesce(json_agg(t), '[]'::json) from (select id, household_id, name, created_at from public.categories) t),
  'tags', (select coalesce(json_agg(t), '[]'::json) from (select id, household_id, name, created_at from public.tags) t),
  'cabinets', (select coalesce(json_agg(t), '[]'::json) from (select id, household_id, container_number, title, description, location, created_at, updated_at from public.cabinets) t),
  'boxes', (select coalesce(json_agg(t), '[]'::json) from (select b.id, b.household_id, b.container_number, b.title, b.description, b.created_at, b.updated_at, (select cabinet_id from public.box_in_cabinet c where c.box_id = b.id limit 1) as cabinet_id, (select parent_box_id from public.box_in_box p where p.box_id = b.id limit 1) as parent_box_id from public.boxes b) t),
  'items', (select coalesce(json_agg(t), '[]'::json) from (select id, household_id, item_number, title, description, notes, external_barcode, created_at, updated_at from public.items) t),
  'item_locations', (select coalesce(json_agg(t), '[]'::json) from (select l.id, l.item_id, l.quantity, l.created_at, l.updated_at, (select cabinet_id from public.item_location_cabinet c where c.location_id = l.id limit 1) as cabinet_id, (select box_id from public.item_location_box b where b.location_id = l.id limit 1) as box_id from public.item_locations l) t),
  'cabinet_categories', (select coalesce(json_agg(t), '[]'::json) from (select cabinet_id, category_id from public.cabinet_categories) t),
  'box_categories', (select coalesce(json_agg(t), '[]'::json) from (select box_id, category_id from public.box_categories) t),
  'item_categories', (select coalesce(json_agg(t), '[]'::json) from (select item_id, category_id from public.item_categories) t),
  'item_tags', (select coalesce(json_agg(t), '[]'::json) from (select item_id, tag_id from public.item_tags) t),
  'item_photos', (select coalesce(json_agg(t), '[]'::json) from (select id, item_id, storage_path, created_at from public.item_photos) t),
  'removals', (select coalesce(json_agg(t), '[]'::json) from (select r.id, r.item_id, r.removal_type, r.quantity_removed, r.reason, r.removed_by, r.removed_at, (select cabinet_id from public.removal_source_cabinet c where c.removal_id = r.id limit 1) as cabinet_id, (select box_id from public.removal_source_box b where b.removal_id = r.id limit 1) as box_id from public.item_removals r) t),
  'returns', (select coalesce(json_agg(t), '[]'::json) from (select removal_id, quantity_returned, returned_by, returned_at from public.item_returns) t),
  'box_removals', (select coalesce(json_agg(t), '[]'::json) from (select r.id, r.box_id, r.reason, r.removed_by, r.removed_at, (select returned_at from public.box_returns b where b.removal_id = r.id limit 1) as returned_at from public.box_removals r) t),
  'field_definitions', (select coalesce(json_agg(t), '[]'::json) from (select id, household_id, name, kind, unit, role, created_at from public.field_definitions) t),
  'field_values', (select coalesce(json_agg(t), '[]'::json) from (select item_id, field_id, value_text, value_number, value_date, value_bool, updated_at from public.item_field_values) t),
  'category_fields', (select coalesce(json_agg(t), '[]'::json) from (select category_id, field_id from public.category_fields) t)
);
