-- 017_item_locations.sql
-- Tracks item quantity distribution across multiple locations.
-- Items without entries here use items.cabinet_id/box_id as their single location.

create table public.item_locations (
    id          uuid primary key default gen_random_uuid(),
    item_id     uuid not null references public.items(id) on delete cascade,
    cabinet_id  uuid references public.cabinets(id) on delete set null,
    box_id      uuid references public.boxes(id) on delete set null,
    quantity    int not null default 1 check (quantity >= 1),
    created_at  timestamptz not null default now(),
    updated_at  timestamptz not null default now(),
    constraint chk_item_location_single_parent check (num_nonnulls(cabinet_id, box_id) <= 1)
);

create trigger handle_item_locations_updated_at
    before update on public.item_locations
    for each row execute function extensions.moddatetime('updated_at');

create index idx_item_locations_item on public.item_locations(item_id);
create index idx_item_locations_cabinet on public.item_locations(cabinet_id) where cabinet_id is not null;
create index idx_item_locations_box on public.item_locations(box_id) where box_id is not null;

alter table public.item_locations enable row level security;

create policy "select_item_locations" on public.item_locations for select
    using (exists (select 1 from public.items i where i.id = item_id and public.is_household_member(i.household_id)));
create policy "insert_item_locations" on public.item_locations for insert
    with check (exists (select 1 from public.items i where i.id = item_id and public.is_household_member(i.household_id)));
create policy "update_item_locations" on public.item_locations for update
    using (exists (select 1 from public.items i where i.id = item_id and public.is_household_member(i.household_id)));
create policy "delete_item_locations" on public.item_locations for delete
    using (exists (select 1 from public.items i where i.id = item_id and public.is_household_member(i.household_id)));
