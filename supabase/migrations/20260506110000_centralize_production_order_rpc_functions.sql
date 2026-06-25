create or replace function public.production_get_order_by_id(
  p_order_id uuid
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_order jsonb;
begin
  select jsonb_build_object(
    'id', po.id,
    'po_number', po.po_number,
    'customer_reference', po.customer_reference,
    'customer_name', po.customer_name,
    'priority', po.priority,
    'status', po.status,
    'due_date', po.due_date,
    'notes', po.notes,
    'total_quantity', po.total_quantity
  )
  into v_order
  from public.production_orders po
  where po.id = p_order_id;

  if v_order is null then
    raise exception 'Production order % was not found.', p_order_id;
  end if;

  return v_order;
end;
$$;

grant execute on function public.production_get_order_by_id(uuid) to authenticated;

create or replace function public.production_get_warehouse_lines_for_stage(
  p_warehouse_id uuid,
  p_stage text
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_records jsonb;
begin
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', wl.id,
        'warehouse_id', wl.warehouse_id,
        'name', wl.name,
        'created_at', wl.created_at,
        'updated_at', wl.updated_at,
        'created_by', wl.created_by
      )
      order by wl.name
    ),
    '[]'::jsonb
  )
  into v_records
  from public.warehouse_lines wl
  join public.production_stages ps
    on ps.id = wl.production_stage_id
  where wl.warehouse_id = p_warehouse_id
    and ps.name = p_stage;

  return jsonb_build_object('records', v_records);
end;
$$;

grant execute on function public.production_get_warehouse_lines_for_stage(uuid, text) to authenticated;

create or replace function public.production_get_warehouse_line(
  p_warehouse_line_id uuid
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_line jsonb;
begin
  select jsonb_build_object(
    'id', wl.id,
    'warehouseId', wl.warehouse_id,
    'name', wl.name,
    'productionStageId', wl.production_stage_id,
    'stageCode', ps.code,
    'stageName', ps.name
  )
  into v_line
  from public.warehouse_lines wl
  left join public.production_stages ps
    on ps.id = wl.production_stage_id
  where wl.id = p_warehouse_line_id;

  if v_line is null then
    raise exception 'Warehouse line % was not found.', p_warehouse_line_id;
  end if;

  return v_line;
end;
$$;

grant execute on function public.production_get_warehouse_line(uuid) to authenticated;

create or replace function public.production_order_number_exists(
  p_warehouse_id uuid,
  p_po_number text,
  p_exclude_order_id uuid default null
)
returns boolean
language sql
security invoker
set search_path = ''
as $$
  select exists(
    select 1
    from public.production_orders po
    where po.warehouse_id = p_warehouse_id
      and po.po_number = btrim(p_po_number)
      and (p_exclude_order_id is null or po.id <> p_exclude_order_id)
  );
$$;

grant execute on function public.production_order_number_exists(uuid, text, uuid) to authenticated;

create or replace function public.production_upsert_order(
  p_order_id uuid default null,
  p_warehouse_id uuid default null,
  p_po_number text default null,
  p_customer_reference text default null,
  p_customer_name text default null,
  p_priority text default null,
  p_status text default null,
  p_due_date date default null,
  p_notes text default null,
  p_lines jsonb default '[]'::jsonb
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_order_id uuid;
  v_line jsonb;
begin
  if jsonb_typeof(coalesce(p_lines, '[]'::jsonb)) <> 'array' then
    raise exception 'p_lines must be a JSON array.';
  end if;

  if p_order_id is null then
    insert into public.production_orders (
      warehouse_id,
      po_number,
      customer_reference,
      customer_name,
      priority,
      status,
      due_date,
      notes
    )
    values (
      p_warehouse_id,
      btrim(coalesce(p_po_number, '')),
      nullif(btrim(coalesce(p_customer_reference, '')), ''),
      coalesce(p_customer_name, ''),
      coalesce(p_priority, 'Normal'),
      coalesce(p_status, 'draft'),
      p_due_date,
      nullif(btrim(coalesce(p_notes, '')), '')
    )
    returning id into v_order_id;
  else
    update public.production_orders po
    set
      warehouse_id = coalesce(p_warehouse_id, po.warehouse_id),
      po_number = btrim(coalesce(p_po_number, po.po_number)),
      customer_reference = nullif(
        btrim(coalesce(p_customer_reference, po.customer_reference, '')),
        ''
      ),
      customer_name = coalesce(p_customer_name, po.customer_name),
      priority = coalesce(p_priority, po.priority),
      status = coalesce(p_status, po.status),
      due_date = coalesce(p_due_date, po.due_date),
      notes = nullif(btrim(coalesce(p_notes, po.notes, '')), '')
    where po.id = p_order_id
    returning po.id into v_order_id;

    if v_order_id is null then
      raise exception 'Production order % was not found.', p_order_id;
    end if;
  end if;

  delete from public.production_order_details pod
  where pod.production_order_id = v_order_id;

  for v_line in
    select value
    from jsonb_array_elements(coalesce(p_lines, '[]'::jsonb))
  loop
    insert into public.production_order_details (
      production_order_id,
      line_number,
      product_variant_id,
      quantity,
      notes
    )
    values (
      v_order_id,
      coalesce((v_line->>'lineNumber')::integer, 0),
      (v_line->>'productVariantId')::uuid,
      coalesce((v_line->>'quantity')::integer, 0),
      nullif(btrim(coalesce(v_line->>'notes', '')), '')
    );
  end loop;

  return jsonb_build_object(
    'success', true,
    'orderId', v_order_id
  );
end;
$$;

grant execute on function public.production_upsert_order(uuid, uuid, text, text, text, text, text, date, text, jsonb) to authenticated;

create or replace function public.production_delete_order(
  p_order_id uuid
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_deleted_count integer;
begin
  delete from public.production_orders po
  where po.id = p_order_id;

  get diagnostics v_deleted_count = row_count;

  if v_deleted_count = 0 then
    raise exception 'Production order % was not found.', p_order_id;
  end if;

  return jsonb_build_object(
    'success', true,
    'deletedCount', v_deleted_count
  );
end;
$$;

grant execute on function public.production_delete_order(uuid) to authenticated;

create or replace function public.production_start_stage_lines(
  p_order_id uuid,
  p_stage text,
  p_line_ids uuid[] default null
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_updated_count integer;
begin
  v_updated_count := public.func_start_production_stage_lines(
    p_order_id => p_order_id,
    p_stage => p_stage,
    p_line_ids => p_line_ids
  );

  return jsonb_build_object(
    'success', true,
    'updatedCount', v_updated_count
  );
end;
$$;

grant execute on function public.production_start_stage_lines(uuid, text, uuid[]) to authenticated;

create or replace function public.production_complete_stage_lines(
  p_order_id uuid,
  p_stage text,
  p_line_ids uuid[] default null
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_updated_count integer;
begin
  v_updated_count := public.func_complete_production_stage_lines(
    p_order_id => p_order_id,
    p_stage => p_stage,
    p_line_ids => p_line_ids
  );

  return jsonb_build_object(
    'success', true,
    'updatedCount', v_updated_count
  );
end;
$$;

grant execute on function public.production_complete_stage_lines(uuid, text, uuid[]) to authenticated;
