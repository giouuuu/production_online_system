create or replace function public.func_start_production_stage_lines(
  p_order_id uuid,
  p_stage text,
  p_line_ids uuid[] default null
)
returns integer
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_selected_count integer;
  v_invalid_count integer;
  v_updated_count integer;
begin
  if p_stage not in ('Cutting', 'Embroidery', 'Sewing', 'QC') then
    raise exception 'Unsupported production stage: %', p_stage;
  end if;

  select count(*)
  into v_selected_count
  from public.production_order_details pod
  where pod.production_order_id = p_order_id
    and (p_line_ids is null or pod.id = any(p_line_ids));

  if v_selected_count = 0 then
    raise exception 'No production order lines were selected for stage %.', p_stage;
  end if;

  select count(*)
  into v_invalid_count
  from public.production_order_details pod
  where pod.production_order_id = p_order_id
    and (p_line_ids is null or pod.id = any(p_line_ids))
    and (
      case
        when p_stage = 'Cutting' then
          pod.assigned_stage is not null or pod.stage_status is not null
        else
          pod.assigned_stage is distinct from p_stage or pod.stage_status is not null
      end
    );

  if v_invalid_count > 0 then
    raise exception 'Some selected lines are not ready to start in %.', p_stage;
  end if;

  update public.production_order_details pod
  set stage_status = case p_stage
    when 'Cutting' then 'cutting'
    when 'Embroidery' then 'embroidering'
    when 'Sewing' then 'sewing'
    when 'QC' then 'qc'
    else null
  end
  where pod.production_order_id = p_order_id
    and (p_line_ids is null or pod.id = any(p_line_ids));

  get diagnostics v_updated_count = row_count;

  update public.production_orders po
  set status = 'in_progress'
  where po.id = p_order_id
    and exists (
      select 1
      from public.production_order_details pod
      where pod.production_order_id = po.id
        and pod.stage_status in ('cutting', 'embroidering', 'sewing', 'qc')
    );

  return v_updated_count;
end;
$$;

create or replace function public.func_complete_production_stage_lines(
  p_order_id uuid,
  p_stage text,
  p_line_ids uuid[] default null
)
returns integer
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_active_status text;
  v_next_stage text;
  v_selected_count integer;
  v_invalid_count integer;
  v_updated_count integer;
begin
  if p_stage not in ('Cutting', 'Embroidery', 'Sewing', 'QC') then
    raise exception 'Unsupported production stage: %', p_stage;
  end if;

  v_active_status := case p_stage
    when 'Cutting' then 'cutting'
    when 'Embroidery' then 'embroidering'
    when 'Sewing' then 'sewing'
    when 'QC' then 'qc'
    else null
  end;

  v_next_stage := case p_stage
    when 'Cutting' then 'Embroidery'
    when 'Embroidery' then 'Sewing'
    when 'Sewing' then 'QC'
    when 'QC' then 'Packing'
    else null
  end;

  select count(*)
  into v_selected_count
  from public.production_order_details pod
  where pod.production_order_id = p_order_id
    and (p_line_ids is null or pod.id = any(p_line_ids));

  if v_selected_count = 0 then
    raise exception 'No production order lines were selected for completion in %.', p_stage;
  end if;

  select count(*)
  into v_invalid_count
  from public.production_order_details pod
  where pod.production_order_id = p_order_id
    and (p_line_ids is null or pod.id = any(p_line_ids))
    and (
      pod.assigned_stage is distinct from p_stage
      or pod.stage_status is distinct from v_active_status
    );

  if v_invalid_count > 0 then
    raise exception 'Some selected lines are not actively running in %.', p_stage;
  end if;

  update public.production_order_details pod
  set
    assigned_stage = v_next_stage,
    stage_status = null,
    warehouse_line_id = null
  where pod.production_order_id = p_order_id
    and (p_line_ids is null or pod.id = any(p_line_ids));

  get diagnostics v_updated_count = row_count;

  return v_updated_count;
end;
$$;

update public.production_order_details
set
  assigned_stage = case stage_status
    when 'cutted' then 'Embroidery'
    when 'embroidered' then 'Sewing'
    when 'sewed' then 'QC'
    when 'qc_done' then 'Packing'
    else assigned_stage
  end,
  stage_status = null,
  warehouse_line_id = null
where stage_status in ('cutted', 'embroidered', 'sewed', 'qc_done');
