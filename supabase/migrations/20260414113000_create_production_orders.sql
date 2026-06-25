create table if not exists public.production_orders (
  id uuid primary key default gen_random_uuid(),
  warehouse_id uuid not null references public."Warehouses"(id) on delete cascade,
  po_number text not null,
  customer_reference text null,
  customer_name text not null,
  style_code text not null,
  priority text not null default 'Normal',
  status text not null default 'draft',
  due_date date not null,
  notes text null,
  total_quantity integer not null default 0,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  created_by uuid null default auth.uid() references auth.users(id),
  unique (warehouse_id, po_number),
  constraint production_orders_priority_check check (
    priority in ('Low', 'Normal', 'High', 'Urgent')
  ),
  constraint production_orders_status_check check (
    status in ('draft', 'released', 'in_progress', 'completed', 'cancelled')
  ),
  constraint production_orders_total_quantity_check check (total_quantity >= 0)
);

create index if not exists production_orders_warehouse_id_idx
on public.production_orders (warehouse_id, due_date, created_at desc);

create or replace function public.set_production_orders_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists set_production_orders_updated_at on public.production_orders;

create trigger set_production_orders_updated_at
before update on public.production_orders
for each row
execute function public.set_production_orders_updated_at();

create table if not exists public.production_order_details (
  id uuid primary key default gen_random_uuid(),
  production_order_id uuid not null references public.production_orders(id) on delete cascade,
  line_number integer not null,
  product_variant_id uuid not null references public.product_variants(id) on delete restrict,
  start_stage text not null default 'Cutting',
  quantity integer not null,
  notes text null,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  created_by uuid null default auth.uid() references auth.users(id),
  unique (production_order_id, line_number),
  constraint production_order_details_quantity_check check (quantity > 0),
  constraint production_order_details_stage_check check (
    start_stage in (
      'Cutting',
      'Embroidery',
      'Sewing',
      'QC',
      'Stain',
      'Re-QC',
      'Packing'
    )
  )
);

create index if not exists production_order_details_po_id_idx
on public.production_order_details (production_order_id, line_number);

create index if not exists production_order_details_variant_id_idx
on public.production_order_details (product_variant_id);

create or replace function public.set_production_order_details_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists set_production_order_details_updated_at on public.production_order_details;

create trigger set_production_order_details_updated_at
before update on public.production_order_details
for each row
execute function public.set_production_order_details_updated_at();

create or replace function public.validate_production_order_detail_variant()
returns trigger
language plpgsql
as $$
declare
  po_warehouse_id uuid;
  variant_warehouse_id uuid;
begin
  select po.warehouse_id
  into po_warehouse_id
  from public.production_orders po
  where po.id = new.production_order_id;

  if po_warehouse_id is null then
    raise exception 'Production order % does not exist.', new.production_order_id;
  end if;

  select p.warehouse_id
  into variant_warehouse_id
  from public.product_variants pv
  join public.products p
    on p.id = pv.product_id
  where pv.id = new.product_variant_id;

  if variant_warehouse_id is null then
    return new;
  end if;

  if variant_warehouse_id <> po_warehouse_id then
    raise exception 'Product variant % does not belong to the same warehouse as production order %.',
      new.product_variant_id,
      new.production_order_id;
  end if;

  return new;
end;
$$;

drop trigger if exists validate_production_order_detail_variant on public.production_order_details;

create trigger validate_production_order_detail_variant
before insert or update on public.production_order_details
for each row
execute function public.validate_production_order_detail_variant();

create or replace function public.sync_production_order_total_quantity()
returns trigger
language plpgsql
as $$
declare
  target_production_order_id uuid;
begin
  target_production_order_id := coalesce(new.production_order_id, old.production_order_id);

  update public.production_orders po
  set total_quantity = coalesce((
    select sum(pod.quantity)
    from public.production_order_details pod
    where pod.production_order_id = target_production_order_id
  ), 0)
  where po.id = target_production_order_id;

  return coalesce(new, old);
end;
$$;

drop trigger if exists sync_production_order_total_quantity on public.production_order_details;

create trigger sync_production_order_total_quantity
after insert or update or delete on public.production_order_details
for each row
execute function public.sync_production_order_total_quantity();

alter table public.production_orders enable row level security;
alter table public.production_order_details enable row level security;

create policy "Authenticated users can view production orders"
on public.production_orders
for select
to authenticated
using (true);

create policy "Authenticated users can create production orders"
on public.production_orders
for insert
to authenticated
with check (true);

create policy "Authenticated users can update production orders"
on public.production_orders
for update
to authenticated
using (true)
with check (true);

create policy "Authenticated users can delete production orders"
on public.production_orders
for delete
to authenticated
using (true);

create policy "Authenticated users can view production order details"
on public.production_order_details
for select
to authenticated
using (true);

create policy "Authenticated users can create production order details"
on public.production_order_details
for insert
to authenticated
with check (true);

create policy "Authenticated users can update production order details"
on public.production_order_details
for update
to authenticated
using (true)
with check (true);

create policy "Authenticated users can delete production order details"
on public.production_order_details
for delete
to authenticated
using (true);
