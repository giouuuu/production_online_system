alter table public.production_order_details
add column if not exists stage_status text null;

alter table public.production_order_details
drop constraint if exists production_order_details_stage_status_check;

alter table public.production_order_details
add constraint production_order_details_stage_status_check check (
  stage_status is null or stage_status in (
    'cutting',
    'cutted',
    'embroidering',
    'embroidered',
    'sewing',
    'sewed'
  )
);

create index if not exists production_order_details_stage_status_idx
on public.production_order_details (stage_status, production_order_id);

update public.production_order_details
set stage_status = case assigned_stage
  when 'Cutting' then 'cutting'
  when 'Embroidery' then 'embroidering'
  when 'Sewing' then 'sewing'
  else stage_status
end
where assigned_stage is not null
  and stage_status is null;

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
  v_required_status text;
  v_active_status text;
  v_selected_count integer;
  v_invalid_count integer;
  v_updated_count integer;
begin
  if p_stage not in ('Cutting', 'Embroidery', 'Sewing') then
    raise exception 'Unsupported production stage: %', p_stage;
  end if;

  v_required_status := case p_stage
    when 'Cutting' then null
    when 'Embroidery' then 'cutted'
    when 'Sewing' then 'embroidered'
    else null
  end;

  v_active_status := case p_stage
    when 'Cutting' then 'cutting'
    when 'Embroidery' then 'embroidering'
    when 'Sewing' then 'sewing'
    else null
  end;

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
        when p_stage = 'Cutting' then pod.stage_status is not null
        else pod.stage_status is distinct from v_required_status
      end
    );

  if v_invalid_count > 0 then
    raise exception 'Some selected lines are not ready to start in %.', p_stage;
  end if;

  update public.production_order_details pod
  set
    assigned_stage = p_stage,
    stage_status = v_active_status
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
        and pod.stage_status in ('cutting', 'embroidering', 'sewing')
    );

  return v_updated_count;
end;
$$;

grant execute on function public.func_start_production_stage_lines(uuid, text, uuid[]) to authenticated;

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
  v_completed_status text;
  v_selected_count integer;
  v_invalid_count integer;
  v_updated_count integer;
begin
  if p_stage not in ('Cutting', 'Embroidery', 'Sewing') then
    raise exception 'Unsupported production stage: %', p_stage;
  end if;

  v_active_status := case p_stage
    when 'Cutting' then 'cutting'
    when 'Embroidery' then 'embroidering'
    when 'Sewing' then 'sewing'
    else null
  end;

  v_completed_status := case p_stage
    when 'Cutting' then 'cutted'
    when 'Embroidery' then 'embroidered'
    when 'Sewing' then 'sewed'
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
  set stage_status = v_completed_status
  where pod.production_order_id = p_order_id
    and (p_line_ids is null or pod.id = any(p_line_ids));

  get diagnostics v_updated_count = row_count;

  return v_updated_count;
end;
$$;

grant execute on function public.func_complete_production_stage_lines(uuid, text, uuid[]) to authenticated;
