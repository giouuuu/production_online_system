update public.production_order_details pod
set assigned_stage = po.assigned_stage
from public.production_orders po
where po.id = pod.production_order_id
  and po.assigned_stage is not null
  and pod.assigned_stage is null;

drop index if exists production_orders_assigned_stage_idx;

alter table public.production_orders
drop constraint if exists production_orders_assigned_stage_check;

alter table public.production_orders
drop column if exists assigned_stage;
