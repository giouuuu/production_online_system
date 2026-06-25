alter table if exists public.warehouse_inventory_events
  add column if not exists production_order_id uuid references public.production_orders(id) on delete set null,
  add column if not exists from_label text,
  add column if not exists to_label text,
  add column if not exists metadata_json jsonb;
