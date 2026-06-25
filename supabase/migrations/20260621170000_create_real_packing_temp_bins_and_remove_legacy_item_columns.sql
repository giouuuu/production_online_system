create table if not exists public.production_packing_temp_bins (
  id uuid primary key,
  warehouse_id uuid not null references public."Warehouses"(id) on delete cascade,
  production_order_id uuid null references public.production_orders(id) on delete set null,
  production_order_detail_id uuid not null references public.production_order_details(id) on delete cascade,
  product_variant_id uuid not null references public.product_variants(id) on delete restrict,
  temp_bin_code text not null,
  quantity integer not null default 0,
  status text not null default 'active',
  last_scanned_at timestamptz null,
  last_scanned_by uuid null references auth.users(id) on delete set null,
  transferred_open_bin_id uuid null references public.warehouse_open_bins(id) on delete set null,
  transferred_at timestamptz null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists production_packing_temp_bins_warehouse_idx
  on public.production_packing_temp_bins (warehouse_id);

create index if not exists production_packing_temp_bins_detail_idx
  on public.production_packing_temp_bins (production_order_detail_id);

create index if not exists production_packing_temp_bins_variant_idx
  on public.production_packing_temp_bins (product_variant_id);

create index if not exists production_packing_temp_bins_active_idx
  on public.production_packing_temp_bins (warehouse_id, status, updated_at desc);

alter table public.production_packing_temp_bins enable row level security;

grant select, insert, update, delete on public.production_packing_temp_bins to authenticated;
grant select, insert, update, delete on public.production_packing_temp_bins to service_role;

drop policy if exists "Authenticated users can view production packing temp bins" on public.production_packing_temp_bins;
create policy "Authenticated users can view production packing temp bins"
on public.production_packing_temp_bins
for select
to authenticated
using ((select auth.uid()) is not null);

drop policy if exists "Authenticated users can create production packing temp bins" on public.production_packing_temp_bins;
create policy "Authenticated users can create production packing temp bins"
on public.production_packing_temp_bins
for insert
to authenticated
with check ((select auth.uid()) is not null);

drop policy if exists "Authenticated users can update production packing temp bins" on public.production_packing_temp_bins;
create policy "Authenticated users can update production packing temp bins"
on public.production_packing_temp_bins
for update
to authenticated
using ((select auth.uid()) is not null)
with check ((select auth.uid()) is not null);

drop policy if exists "Authenticated users can delete production packing temp bins" on public.production_packing_temp_bins;
create policy "Authenticated users can delete production packing temp bins"
on public.production_packing_temp_bins
for delete
to authenticated
using ((select auth.uid()) is not null);

drop policy if exists "Authenticated users can delete staged packing items" on public.production_items;

do $$
begin
  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'production_items'
      and column_name = 'packing_staging_key'
  ) then
    alter table public.production_items drop column packing_staging_key;
  end if;

  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'production_items'
      and column_name = 'packing_staging_code'
  ) then
    alter table public.production_items drop column packing_staging_code;
  end if;

  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'production_items'
      and column_name = 'packing_staged_at'
  ) then
    alter table public.production_items drop column packing_staged_at;
  end if;

  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'production_items'
      and column_name = 'packing_staged_by'
  ) then
    alter table public.production_items drop column packing_staged_by;
  end if;

  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'production_items'
      and column_name = 'open_bin_id'
  ) then
    alter table public.production_items drop column open_bin_id;
  end if;

  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'production_items'
      and column_name = 'packed_into_open_bin_at'
  ) then
    alter table public.production_items drop column packed_into_open_bin_at;
  end if;

  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'production_items'
      and column_name = 'bulk_entry_id'
  ) then
    alter table public.production_items drop column bulk_entry_id;
  end if;
end $$;

drop table if exists public.production_packing_temp_bin_items;
