alter table public.production_order_details
drop constraint if exists production_order_details_stage_check;

alter table public.production_order_details
drop column if exists start_stage;
