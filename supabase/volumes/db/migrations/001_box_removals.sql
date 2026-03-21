-- Migration: Add box_removals table and active_box_removals view
-- Run via: docker exec supabase-db psql -U supabase_admin -d postgres -f /path/to/this/file
-- Or paste into Supabase Studio SQL editor

create table if not exists public.box_removals (
    id                  uuid primary key default gen_random_uuid(),
    box_id              uuid not null references public.boxes(id) on delete cascade,
    household_id        uuid not null references public.households(id) on delete cascade,
    from_cabinet_id     uuid references public.cabinets(id) on delete set null,
    from_parent_box_id  uuid references public.boxes(id) on delete set null,
    reason              text,
    removed_by          uuid not null references auth.users(id) on delete set null,
    removed_at          timestamptz not null default now(),
    returned_at         timestamptz,
    returned_by         uuid references auth.users(id) on delete set null
);

create index if not exists idx_box_removals_box on public.box_removals(box_id);
create index if not exists idx_box_removals_household on public.box_removals(household_id);
create index if not exists idx_box_removals_active on public.box_removals(household_id)
    where returned_at is null;

create or replace view public.active_box_removals as
select
    r.id, r.box_id, r.household_id,
    r.from_cabinet_id, r.from_parent_box_id,
    r.reason, r.removed_by, r.removed_at,
    r.returned_at, r.returned_by,
    b.title as box_title, b.container_number as box_number
from public.box_removals r
join public.boxes b on b.id = r.box_id
where r.returned_at is null;

alter table public.box_removals enable row level security;
create policy "select_box_removals" on public.box_removals for select using (public.is_household_member(household_id));
create policy "insert_box_removals" on public.box_removals for insert with check (public.is_household_member(household_id));
create policy "update_box_removals" on public.box_removals for update using (public.is_household_member(household_id));
