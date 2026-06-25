alter table public.production_orders
add column if not exists assigned_stage text null;

alter table public.production_orders
drop constraint if exists production_orders_assigned_stage_check;

alter table public.production_orders
add constraint production_orders_assigned_stage_check check (
  assigned_stage is null or assigned_stage in (
    'Cutting',
    'Embroidery',
    'Sewing',
    'QC',
    'Stain',
    'Re-QC',
    'Packing'
  )
);

alter table public.production_order_details
add column if not exists assigned_stage text null;

alter table public.production_order_details
drop constraint if exists production_order_details_assigned_stage_check;

alter table public.production_order_details
add constraint production_order_details_assigned_stage_check check (
  assigned_stage is null or assigned_stage in (
    'Cutting',
    'Embroidery',
    'Sewing',
    'QC',
    'Stain',
    'Re-QC',
    'Packing'
  )
);

create index if not exists production_orders_assigned_stage_idx
on public.production_orders (warehouse_id, assigned_stage);

create index if not exists production_order_details_assigned_stage_idx
on public.production_order_details (assigned_stage, production_order_id);
