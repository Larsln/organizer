-- ============================================================================
-- Home Inventory Organizer - Database Schema
-- Target: Supabase self-hosted (PostgreSQL 15)
-- ============================================================================

create extension if not exists "pgcrypto";
create extension if not exists "moddatetime" schema extensions;

-- ============================================================================
-- 1. HOUSEHOLDS
-- ============================================================================

create table public.households (
    id          uuid primary key default gen_random_uuid(),
    name        text not null,
    created_by  uuid not null references auth.users(id) on delete restrict,
    created_at  timestamptz not null default now(),
    updated_at  timestamptz not null default now()
);

create trigger handle_households_updated_at
    before update on public.households
    for each row execute function extensions.moddatetime('updated_at');

-- ============================================================================
-- 2. HOUSEHOLD MEMBERS
-- ============================================================================

create type public.household_role as enum ('admin', 'member');

create table public.household_members (
    household_id  uuid not null references public.households(id) on delete cascade,
    user_id       uuid not null references auth.users(id) on delete cascade,
    role          public.household_role not null default 'member',
    joined_at     timestamptz not null default now(),
    primary key (household_id, user_id)
);

create index idx_household_members_user on public.household_members(user_id);

-- ============================================================================
-- 3. HOUSEHOLD INVITATIONS
-- ============================================================================

create type public.invitation_status as enum ('pending', 'accepted', 'declined', 'expired');

create table public.household_invitations (
    id              uuid primary key default gen_random_uuid(),
    household_id    uuid not null references public.households(id) on delete cascade,
    invited_email   text not null,
    invited_by      uuid not null references auth.users(id) on delete cascade,
    role            public.household_role not null default 'member',
    status          public.invitation_status not null default 'pending',
    token           text not null unique default encode(gen_random_bytes(32), 'hex'),
    expires_at      timestamptz not null default (now() + interval '7 days'),
    created_at      timestamptz not null default now(),
    responded_at    timestamptz
);

create index idx_invitations_email on public.household_invitations(invited_email) where status = 'pending';
create index idx_invitations_token on public.household_invitations(token) where status = 'pending';
create index idx_invitations_household on public.household_invitations(household_id);

-- ============================================================================
-- 4. CONTAINER NUMBER SEQUENCE (shared per household for cabinets + boxes)
-- ============================================================================

create table public.household_sequences (
    household_id           uuid primary key references public.households(id) on delete cascade,
    last_container_number  int not null default 0,
    last_item_number       int not null default 0
);

create or replace function public.next_container_number(p_household_id uuid)
returns int language plpgsql security definer as $$
declare v_next int;
begin
    insert into public.household_sequences (household_id, last_container_number)
    values (p_household_id, 1)
    on conflict (household_id)
    do update set last_container_number = public.household_sequences.last_container_number + 1
    returning last_container_number into v_next;
    return v_next;
end;
$$;

create or replace function public.next_item_number(p_household_id uuid)
returns int language plpgsql security definer as $$
declare v_next int;
begin
    insert into public.household_sequences (household_id, last_item_number)
    values (p_household_id, 1)
    on conflict (household_id)
    do update set last_item_number = public.household_sequences.last_item_number + 1
    returning last_item_number into v_next;
    return v_next;
end;
$$;

-- ============================================================================
-- 5. CABINETS (Schraenke)
-- ============================================================================

create table public.cabinets (
    id                uuid primary key default gen_random_uuid(),
    household_id      uuid not null references public.households(id) on delete cascade,
    container_number  int not null,
    title             text not null,
    description       text,
    location          text,
    qr_code_data      text,
    created_by        uuid not null references auth.users(id) on delete set null,
    created_at        timestamptz not null default now(),
    updated_at        timestamptz not null default now(),
    unique (household_id, container_number)
);

create trigger handle_cabinets_updated_at
    before update on public.cabinets for each row execute function extensions.moddatetime('updated_at');
create index idx_cabinets_household on public.cabinets(household_id);

create or replace function public.cabinets_assign_number()
returns trigger language plpgsql security definer as $$
begin
    if new.container_number is null or new.container_number = 0 then
        new.container_number := public.next_container_number(new.household_id);
    end if;
    new.qr_code_data := 'ORG:C:' || new.container_number;
    return new;
end;
$$;

create trigger trg_cabinets_assign_number
    before insert on public.cabinets for each row execute function public.cabinets_assign_number();

-- ============================================================================
-- 6. BOXES (Kisten)
-- ============================================================================

create table public.boxes (
    id                uuid primary key default gen_random_uuid(),
    household_id      uuid not null references public.households(id) on delete cascade,
    container_number  int not null,
    cabinet_id        uuid references public.cabinets(id) on delete set null,
    parent_box_id     uuid references public.boxes(id) on delete set null,
    title             text not null,
    category          text,
    description       text,
    color             text,
    qr_code_data      text,
    created_by        uuid not null references auth.users(id) on delete set null,
    created_at        timestamptz not null default now(),
    updated_at        timestamptz not null default now(),
    unique (household_id, container_number),
    constraint chk_box_single_parent check (num_nonnulls(cabinet_id, parent_box_id) <= 1)
);

create trigger handle_boxes_updated_at
    before update on public.boxes for each row execute function extensions.moddatetime('updated_at');
create index idx_boxes_household on public.boxes(household_id);
create index idx_boxes_cabinet on public.boxes(cabinet_id) where cabinet_id is not null;
create index idx_boxes_parent on public.boxes(parent_box_id) where parent_box_id is not null;

create or replace function public.boxes_assign_number()
returns trigger language plpgsql security definer as $$
begin
    if new.container_number is null or new.container_number = 0 then
        new.container_number := public.next_container_number(new.household_id);
    end if;
    new.qr_code_data := 'ORG:B:' || new.container_number;
    return new;
end;
$$;

create trigger trg_boxes_assign_number
    before insert on public.boxes for each row execute function public.boxes_assign_number();

create or replace function public.boxes_prevent_cycle()
returns trigger language plpgsql as $$
declare v_current uuid; v_depth int := 0;
begin
    if new.parent_box_id is null then return new; end if;
    if new.parent_box_id = new.id then raise exception 'A box cannot contain itself.'; end if;
    v_current := new.parent_box_id;
    loop
        select parent_box_id into v_current from public.boxes where id = v_current;
        if v_current is null then exit; end if;
        if v_current = new.id then raise exception 'Circular nesting detected.'; end if;
        v_depth := v_depth + 1;
        if v_depth > 20 then raise exception 'Max nesting depth exceeded.'; end if;
    end loop;
    return new;
end;
$$;

create trigger trg_boxes_prevent_cycle
    before insert or update on public.boxes for each row execute function public.boxes_prevent_cycle();

-- ============================================================================
-- 7. ITEMS (Gegenstaende)
-- ============================================================================

create table public.items (
    id                uuid primary key default gen_random_uuid(),
    household_id      uuid not null references public.households(id) on delete cascade,
    item_number       int not null,
    box_id            uuid references public.boxes(id) on delete set null,
    cabinet_id        uuid references public.cabinets(id) on delete set null,
    title             text not null,
    description       text,
    category          text,
    tags              text[] default '{}',
    quantity          int not null default 1 check (quantity >= 1),
    color             text,
    purchase_date     date,
    purchase_price    numeric(12, 2),
    purchase_currency text default 'EUR',
    warranty_until    date,
    notes             text,
    matrix_code_data  text,
    external_barcode  text,
    created_by        uuid not null references auth.users(id) on delete set null,
    created_at        timestamptz not null default now(),
    updated_at        timestamptz not null default now(),
    unique (household_id, item_number),
    constraint chk_item_single_location check (num_nonnulls(box_id, cabinet_id) <= 1)
);

create trigger handle_items_updated_at
    before update on public.items for each row execute function extensions.moddatetime('updated_at');
create index idx_items_household on public.items(household_id);
create index idx_items_box on public.items(box_id) where box_id is not null;
create index idx_items_cabinet on public.items(cabinet_id) where cabinet_id is not null;
create index idx_items_category on public.items(household_id, category) where category is not null;
create index idx_items_tags on public.items using gin(tags);
create index idx_items_external_barcode on public.items(household_id, external_barcode) where external_barcode is not null;

create or replace function public.items_assign_number()
returns trigger language plpgsql security definer as $$
begin
    if new.item_number is null or new.item_number = 0 then
        new.item_number := public.next_item_number(new.household_id);
    end if;
    new.matrix_code_data := 'ORG:I:' || new.item_number;
    return new;
end;
$$;

create trigger trg_items_assign_number
    before insert on public.items for each row execute function public.items_assign_number();

-- ============================================================================
-- 8. ITEM PHOTOS
-- ============================================================================

create table public.item_photos (
    id           uuid primary key default gen_random_uuid(),
    item_id      uuid not null references public.items(id) on delete cascade,
    storage_path text not null,
    file_name    text not null,
    sort_order   int not null default 0,
    created_at   timestamptz not null default now()
);

create index idx_item_photos_item on public.item_photos(item_id);

-- ============================================================================
-- 9. ITEM REMOVALS
-- ============================================================================

create type public.removal_type as enum ('temporary', 'permanent');

create table public.item_removals (
    id                  uuid primary key default gen_random_uuid(),
    item_id             uuid not null references public.items(id) on delete cascade,
    household_id        uuid not null references public.households(id) on delete cascade,
    removal_type        public.removal_type not null default 'temporary',
    quantity_removed    int not null default 1 check (quantity_removed >= 1),
    from_box_id         uuid references public.boxes(id) on delete set null,
    from_cabinet_id     uuid references public.cabinets(id) on delete set null,
    reason              text,
    removed_by          uuid not null references auth.users(id) on delete set null,
    removed_at          timestamptz not null default now(),
    returned_at         timestamptz,
    returned_by         uuid references auth.users(id) on delete set null,
    quantity_returned   int default 0 check (quantity_returned >= 0),
    constraint chk_removal_returned_qty check (quantity_returned <= quantity_removed),
    constraint chk_removal_source check (num_nonnulls(from_box_id, from_cabinet_id) <= 1)
);

create index idx_item_removals_item on public.item_removals(item_id);
create index idx_item_removals_household on public.item_removals(household_id);
create index idx_item_removals_active on public.item_removals(household_id)
    where removal_type = 'temporary' and returned_at is null;

-- ============================================================================
-- 10. BOX REMOVALS
-- ============================================================================

create table public.box_removals (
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

create index idx_box_removals_box on public.box_removals(box_id);
create index idx_box_removals_household on public.box_removals(household_id);
create index idx_box_removals_active on public.box_removals(household_id)
    where returned_at is null;

-- ============================================================================
-- 10b. ACTIVE REMOVALS VIEWS
-- ============================================================================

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

-- ============================================================================
-- 10c. ACTIVE ITEM REMOVALS VIEW
-- ============================================================================

create or replace view public.active_removals as
select
    r.id, r.item_id, r.household_id,
    r.removal_type,
    r.quantity_removed, r.quantity_returned,
    (r.quantity_removed - coalesce(r.quantity_returned, 0)) as quantity_out,
    r.from_box_id, r.from_cabinet_id,
    r.reason, r.removed_by, r.removed_at,
    r.returned_at, r.returned_by,
    i.title as item_title, i.item_number
from public.item_removals r
join public.items i on i.id = r.item_id
where r.removal_type = 'temporary'
  and r.returned_at is null
  and (r.quantity_removed - coalesce(r.quantity_returned, 0)) > 0;

-- ============================================================================
-- 11. AUTO-ADD CREATOR AS ADMIN
-- ============================================================================

create or replace function public.handle_new_household()
returns trigger language plpgsql security definer as $$
begin
    insert into public.household_members (household_id, user_id, role)
    values (new.id, new.created_by, 'admin');
    insert into public.household_sequences (household_id) values (new.id);
    return new;
end;
$$;

create trigger trg_new_household
    after insert on public.households for each row execute function public.handle_new_household();

-- ============================================================================
-- 12. ROW LEVEL SECURITY
-- ============================================================================

create or replace function public.is_household_member(p_household_id uuid)
returns boolean language sql stable security definer as $$
    select exists (
        select 1 from public.household_members
        where household_id = p_household_id and user_id = auth.uid()
    );
$$;

create or replace function public.is_household_admin(p_household_id uuid)
returns boolean language sql stable security definer as $$
    select exists (
        select 1 from public.household_members
        where household_id = p_household_id and user_id = auth.uid() and role = 'admin'
    );
$$;

-- Households
alter table public.households enable row level security;
create policy "select_households" on public.households for select using (public.is_household_member(id) or auth.uid() = created_by);
create policy "insert_households" on public.households for insert with check (auth.uid() = created_by);
create policy "update_households" on public.households for update using (public.is_household_admin(id));
create policy "delete_households" on public.households for delete using (public.is_household_admin(id));

-- Household Members
alter table public.household_members enable row level security;
create policy "select_members" on public.household_members for select using (public.is_household_member(household_id));
create policy "insert_members" on public.household_members for insert with check (public.is_household_admin(household_id));
create policy "update_members" on public.household_members for update using (public.is_household_admin(household_id));
create policy "delete_members" on public.household_members for delete using (public.is_household_admin(household_id));

-- Invitations
alter table public.household_invitations enable row level security;
create policy "select_invitations_admin" on public.household_invitations for select using (public.is_household_admin(household_id));
create policy "select_invitations_user" on public.household_invitations for select using (invited_email = (select email from auth.users where id = auth.uid()));
create policy "insert_invitations" on public.household_invitations for insert with check (public.is_household_admin(household_id) and auth.uid() = invited_by);
create policy "update_invitations_admin" on public.household_invitations for update using (public.is_household_admin(household_id));
create policy "update_invitations_user" on public.household_invitations for update using (invited_email = (select email from auth.users where id = auth.uid()) and status = 'pending');

-- Sequences
alter table public.household_sequences enable row level security;
create policy "select_sequences" on public.household_sequences for select using (public.is_household_member(household_id));

-- Cabinets
alter table public.cabinets enable row level security;
create policy "select_cabinets" on public.cabinets for select using (public.is_household_member(household_id));
create policy "insert_cabinets" on public.cabinets for insert with check (public.is_household_member(household_id));
create policy "update_cabinets" on public.cabinets for update using (public.is_household_member(household_id));
create policy "delete_cabinets" on public.cabinets for delete using (public.is_household_admin(household_id));

-- Boxes
alter table public.boxes enable row level security;
create policy "select_boxes" on public.boxes for select using (public.is_household_member(household_id));
create policy "insert_boxes" on public.boxes for insert with check (public.is_household_member(household_id));
create policy "update_boxes" on public.boxes for update using (public.is_household_member(household_id));
create policy "delete_boxes" on public.boxes for delete using (public.is_household_admin(household_id));

-- Items
alter table public.items enable row level security;
create policy "select_items" on public.items for select using (public.is_household_member(household_id));
create policy "insert_items" on public.items for insert with check (public.is_household_member(household_id));
create policy "update_items" on public.items for update using (public.is_household_member(household_id));
create policy "delete_items" on public.items for delete using (public.is_household_admin(household_id));

-- Item Photos
alter table public.item_photos enable row level security;
create policy "select_photos" on public.item_photos for select using (exists (select 1 from public.items i where i.id = item_id and public.is_household_member(i.household_id)));
create policy "insert_photos" on public.item_photos for insert with check (exists (select 1 from public.items i where i.id = item_id and public.is_household_member(i.household_id)));
create policy "delete_photos" on public.item_photos for delete using (exists (select 1 from public.items i where i.id = item_id and public.is_household_member(i.household_id)));

-- Item Removals
alter table public.item_removals enable row level security;
create policy "select_removals" on public.item_removals for select using (public.is_household_member(household_id));
create policy "insert_removals" on public.item_removals for insert with check (public.is_household_member(household_id));
create policy "update_removals" on public.item_removals for update using (public.is_household_member(household_id));

-- Box Removals
alter table public.box_removals enable row level security;
create policy "select_box_removals" on public.box_removals for select using (public.is_household_member(household_id));
create policy "insert_box_removals" on public.box_removals for insert with check (public.is_household_member(household_id));
create policy "update_box_removals" on public.box_removals for update using (public.is_household_member(household_id));

-- ============================================================================
-- 13. CATEGORIES & TAGS
-- ============================================================================

create table if not exists public.categories (
    id uuid primary key default gen_random_uuid(),
    household_id uuid not null references public.households(id) on delete cascade,
    name text not null,
    entity_type text not null check (entity_type in ('item', 'box')),
    created_at timestamptz not null default now(),
    unique (household_id, entity_type, name)
);

create table if not exists public.tags (
    id uuid primary key default gen_random_uuid(),
    household_id uuid not null references public.households(id) on delete cascade,
    name text not null,
    created_at timestamptz not null default now(),
    unique (household_id, name)
);

alter table public.categories enable row level security;
alter table public.tags enable row level security;

create policy "household members can manage categories"
    on public.categories for all
    using (is_household_member(household_id))
    with check (is_household_member(household_id));

create policy "household members can manage tags"
    on public.tags for all
    using (is_household_member(household_id))
    with check (is_household_member(household_id));

-- ============================================================================
-- 15. STORAGE BUCKET
-- ============================================================================

insert into storage.buckets (id, name, public, file_size_limit)
values ('item-photos', 'item-photos', true, 10485760)
on conflict (id) do nothing;

-- Allow authenticated users to upload, view, and delete item photos.
create policy "authenticated upload item photos"
    on storage.objects for insert to authenticated
    with check (bucket_id = 'item-photos');

create policy "authenticated view item photos"
    on storage.objects for select to authenticated
    using (bucket_id = 'item-photos');

create policy "authenticated delete item photos"
    on storage.objects for delete to authenticated
    using (bucket_id = 'item-photos');

-- ============================================================================
-- 16. GRANTS
-- ============================================================================

grant usage on schema public to anon, authenticated;
grant select on all tables in schema public to anon, authenticated;
grant insert, update, delete on all tables in schema public to authenticated;
grant execute on all functions in schema public to anon, authenticated;

alter default privileges in schema public grant select on tables to anon, authenticated;
alter default privileges in schema public grant insert, update, delete on tables to authenticated;
alter default privileges in schema public grant execute on functions to anon, authenticated;
