create or replace function public.production_get_cutting_workspace_summary(
  p_warehouse_id uuid,
  p_stage text
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_stage_normalized text := 'cutting';
  v_access_payload jsonb := jsonb_build_object(
    'can_view', false,
    'can_create', false,
    'can_update', false,
    'can_delete', false
  );
  v_can_view boolean := false;
  v_can_update boolean := false;
  v_orders jsonb := '[]'::jsonb;
  v_warehouse_lines jsonb := '[]'::jsonb;
  v_warehouse_line_records jsonb := '[]'::jsonb;
  v_variant_display_relation text;
  v_variant_display_schema text;
  v_variant_display_name text;
  v_variant_display_id_column text;
  v_variant_sku_expr text := '''''';
  v_variant_color_expr text := '''''';
  v_variant_size_expr text := '''''';
  v_variant_unit_expr text := '''pcs''';
  v_variant_product_code_expr text := '''''';
  v_variant_product_name_expr text := '''Unnamed Product''';
begin
  if to_regprocedure('public.admin_get_route_access(text,uuid,text)') is not null then
    execute
      'select to_jsonb(public.admin_get_route_access($1, $2, $3))'
      into v_access_payload
      using '/production/orders', p_warehouse_id, null;
  end if;

  v_can_view := coalesce((v_access_payload ->> 'can_view')::boolean, false);
  v_can_update := coalesce((v_access_payload ->> 'can_update')::boolean, false);

  if not v_can_view then
    return jsonb_build_object(
      'canView', false,
      'canUpdate', false,
      'orders', '[]'::jsonb,
      'warehouseLines', '[]'::jsonb,
      'warehouseLineRecords', '[]'::jsonb
    );
  end if;

  select candidate.relation_name
  into v_variant_display_relation
  from (
    values
      ('public.product_variant_display_v2'),
      ('public.product_variant_display'),
      ('public.product_variant_display_view'),
      ('public.v_product_variant_display')
  ) as candidate(relation_name)
  where to_regclass(candidate.relation_name) is not null
  limit 1;

  if v_variant_display_relation is not null then
    v_variant_display_schema := split_part(v_variant_display_relation, '.', 1);
    v_variant_display_name := split_part(v_variant_display_relation, '.', 2);

    select case
      when exists (
        select 1
        from information_schema.columns
        where table_schema = v_variant_display_schema
          and table_name = v_variant_display_name
          and column_name = 'id'
      ) then 'id'
      when exists (
        select 1
        from information_schema.columns
        where table_schema = v_variant_display_schema
          and table_name = v_variant_display_name
          and column_name = 'product_variant_id'
      ) then 'product_variant_id'
      else null
    end
    into v_variant_display_id_column;

    if exists (
      select 1
      from information_schema.columns
      where table_schema = v_variant_display_schema
        and table_name = v_variant_display_name
        and column_name = 'sku'
    ) then
      v_variant_sku_expr := 'coalesce(pvd.sku, '''')';
    end if;

    if exists (
      select 1
      from information_schema.columns
      where table_schema = v_variant_display_schema
        and table_name = v_variant_display_name
        and column_name = 'color'
    ) then
      v_variant_color_expr := 'coalesce(pvd.color, '''')';
    elsif exists (
      select 1
      from information_schema.columns
      where table_schema = v_variant_display_schema
        and table_name = v_variant_display_name
        and column_name = 'color_name'
    ) then
      v_variant_color_expr := 'coalesce(pvd.color_name, '''')';
    end if;

    if exists (
      select 1
      from information_schema.columns
      where table_schema = v_variant_display_schema
        and table_name = v_variant_display_name
        and column_name = 'size'
    ) then
      v_variant_size_expr := 'coalesce(pvd.size, '''')';
    elsif exists (
      select 1
      from information_schema.columns
      where table_schema = v_variant_display_schema
        and table_name = v_variant_display_name
        and column_name = 'size_prefix'
    ) then
      v_variant_size_expr := 'coalesce(pvd.size_prefix, '''')';
    elsif exists (
      select 1
      from information_schema.columns
      where table_schema = v_variant_display_schema
        and table_name = v_variant_display_name
        and column_name = 'size_name'
    ) then
      v_variant_size_expr := 'coalesce(pvd.size_name, '''')';
    end if;

    if exists (
      select 1
      from information_schema.columns
      where table_schema = v_variant_display_schema
        and table_name = v_variant_display_name
        and column_name = 'unit'
    ) then
      v_variant_unit_expr := 'coalesce(pvd.unit, ''pcs'')';
    end if;

    if exists (
      select 1
      from information_schema.columns
      where table_schema = v_variant_display_schema
        and table_name = v_variant_display_name
        and column_name = 'product_code'
    ) then
      v_variant_product_code_expr := 'coalesce(pvd.product_code, '''')';
    end if;

    if exists (
      select 1
      from information_schema.columns
      where table_schema = v_variant_display_schema
        and table_name = v_variant_display_name
        and column_name = 'product_name'
    ) then
      v_variant_product_name_expr :=
        'coalesce(pvd.product_name, ''Unnamed Product'')';
    end if;
  end if;

  if v_variant_display_relation is not null
    and v_variant_display_id_column is not null then
    execute format(
      $sql$
        with matching_details as (
          select
            pod.id,
            pod.production_order_id,
            pod.line_number,
            pod.product_variant_id,
            pod.current_stage_id,
            pod.warehouse_line_id,
            pod.assigned_stage,
            pod.stage_status,
            pod.requested_quantity,
            pod.actual_quantity,
            pod.packed_quantity,
            pod.notes
          from public.production_order_details pod
          left join public.production_stages current_stage
            on current_stage.id = pod.current_stage_id
          where (
            (
              pod.current_stage_id is null
              and regexp_replace(lower(coalesce(pod.stage_status, '')), '\s+', '_', 'g')
                in ('', 'cutting')
            )
            or regexp_replace(lower(coalesce(current_stage.code, '')), '\s+', '_', 'g') = 'cutting'
            or regexp_replace(lower(coalesce(current_stage.name, '')), '\s+', '_', 'g') = 'cutting'
            or regexp_replace(lower(coalesce(pod.stage_status, '')), '\s+', '_', 'g') = 'cutting'
          )
        )
        select coalesce(
          jsonb_agg(order_row order by order_due_date, order_po_number),
          '[]'::jsonb
        )
        from (
          select
            po.due_date as order_due_date,
            po.po_number as order_po_number,
            jsonb_build_object(
              'id', po.id,
              'po_number', po.po_number,
              'customer_reference', po.customer_reference,
              'customer_name', po.customer_name,
              'priority', po.priority,
              'status', po.status,
              'due_date', po.due_date,
              'notes', po.notes,
              'total_quantity', po.total_quantity,
              'lines', coalesce(
                jsonb_agg(
                  jsonb_build_object(
                    'id', pod.id,
                    'line_number', pod.line_number,
                    'product_variant_id', pod.product_variant_id,
                    'warehouse_id', po.warehouse_id,
                    'production_stage_id', pod.current_stage_id,
                    'fabric_id', null,
                    'fabric_name', null,
                    'warehouse_line_id', pod.warehouse_line_id,
                    'assigned_stage', pod.assigned_stage,
                    'stage_status', pod.stage_status,
                    'next_stage_assigned_line_id', null,
                    'next_stage_assigned_line_name', null,
                    'next_stage_assigned_quantity', 0,
                    'next_stage_name', null,
                    'requested_quantity', coalesce(pod.requested_quantity, 0),
                    'actual_quantity', coalesce(pod.actual_quantity, pod.requested_quantity, 0),
                    'packed_quantity', coalesce(pod.packed_quantity, 0),
                    'generated_item_count', 0,
                    'held_quantity', 0,
                    'total_quantity', coalesce(pod.requested_quantity, 0),
                    'quantity', coalesce(pod.requested_quantity, 0),
                    'notes', pod.notes,
                    'product_variants', jsonb_build_object(
                      'id', pod.product_variant_id,
                      'sku', %1$s,
                      'color', %2$s,
                      'size', %3$s,
                      'unit', %4$s,
                      'products', jsonb_build_object(
                        'product_code', %5$s,
                        'product_name', %6$s
                      )
                    )
                  )
                  order by pod.line_number
                ) filter (where pod.id is not null),
                '[]'::jsonb
              )
            ) as order_row
          from public.production_orders po
          join matching_details pod
            on pod.production_order_id = po.id
          where po.warehouse_id = $1
          group by
            po.id,
            po.po_number,
            po.customer_reference,
            po.customer_name,
            po.priority,
            po.status,
            po.due_date,
            po.notes,
            po.total_quantity
        ) stage_orders
      $sql$,
      v_variant_sku_expr,
      v_variant_color_expr,
      v_variant_size_expr,
      v_variant_unit_expr,
      v_variant_product_code_expr,
      v_variant_product_name_expr
    )
    into v_orders
    using p_warehouse_id;
  else
    execute
      $sql$
        with matching_details as (
          select
            pod.id,
            pod.production_order_id,
            pod.line_number,
            pod.product_variant_id,
            pod.current_stage_id,
            pod.warehouse_line_id,
            pod.assigned_stage,
            pod.stage_status,
            pod.requested_quantity,
            pod.actual_quantity,
            pod.packed_quantity,
            pod.notes
          from public.production_order_details pod
          left join public.production_stages current_stage
            on current_stage.id = pod.current_stage_id
          where (
            (
              pod.current_stage_id is null
              and regexp_replace(lower(coalesce(pod.stage_status, '')), '\s+', '_', 'g')
                in ('', 'cutting')
            )
            or regexp_replace(lower(coalesce(current_stage.code, '')), '\s+', '_', 'g') = 'cutting'
            or regexp_replace(lower(coalesce(current_stage.name, '')), '\s+', '_', 'g') = 'cutting'
            or regexp_replace(lower(coalesce(pod.stage_status, '')), '\s+', '_', 'g') = 'cutting'
          )
        )
        select coalesce(
          jsonb_agg(order_row order by order_due_date, order_po_number),
          '[]'::jsonb
        )
        from (
          select
            po.due_date as order_due_date,
            po.po_number as order_po_number,
            jsonb_build_object(
              'id', po.id,
              'po_number', po.po_number,
              'customer_reference', po.customer_reference,
              'customer_name', po.customer_name,
              'priority', po.priority,
              'status', po.status,
              'due_date', po.due_date,
              'notes', po.notes,
              'total_quantity', po.total_quantity,
              'lines', coalesce(
                jsonb_agg(
                  jsonb_build_object(
                    'id', pod.id,
                    'line_number', pod.line_number,
                    'product_variant_id', pod.product_variant_id,
                    'warehouse_id', po.warehouse_id,
                    'production_stage_id', pod.current_stage_id,
                    'fabric_id', null,
                    'fabric_name', null,
                    'warehouse_line_id', pod.warehouse_line_id,
                    'assigned_stage', pod.assigned_stage,
                    'stage_status', pod.stage_status,
                    'next_stage_assigned_line_id', null,
                    'next_stage_assigned_line_name', null,
                    'next_stage_assigned_quantity', 0,
                    'next_stage_name', null,
                    'requested_quantity', coalesce(pod.requested_quantity, 0),
                    'actual_quantity', coalesce(pod.actual_quantity, pod.requested_quantity, 0),
                    'packed_quantity', coalesce(pod.packed_quantity, 0),
                    'generated_item_count', 0,
                    'held_quantity', 0,
                    'total_quantity', coalesce(pod.requested_quantity, 0),
                    'quantity', coalesce(pod.requested_quantity, 0),
                    'notes', pod.notes,
                    'product_variants', jsonb_build_object(
                      'id', pv.id,
                      'sku', coalesce(pv.sku, ''),
                      'color', '',
                      'size', '',
                      'unit', coalesce(pv.unit, 'pcs'),
                      'products', jsonb_build_object(
                        'product_code', coalesce(prod.product_code, ''),
                        'product_name', coalesce(prod.product_name, 'Unnamed Product')
                      )
                    )
                  )
                  order by pod.line_number
                ) filter (where pod.id is not null),
                '[]'::jsonb
              )
            ) as order_row
          from public.production_orders po
          join matching_details pod
            on pod.production_order_id = po.id
          left join public.product_variants pv
            on pv.id = pod.product_variant_id
          left join public.products prod
            on prod.id = pv.product_id
          where po.warehouse_id = $1
          group by
            po.id,
            po.po_number,
            po.customer_reference,
            po.customer_name,
            po.priority,
            po.status,
            po.due_date,
            po.notes,
            po.total_quantity
        ) stage_orders
      $sql$
    into v_orders
    using p_warehouse_id;
  end if;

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
  into v_warehouse_lines
  from public.warehouse_lines wl
  left join public.production_stages ps
    on ps.id = wl.production_stage_id
  where wl.warehouse_id = p_warehouse_id
    and (
      wl.production_stage_id is null
      or lower(coalesce(ps.code, '')) = v_stage_normalized
      or lower(coalesce(ps.name, '')) = v_stage_normalized
    );

  execute
    $sql$
      with stage_working_lines as (
        select distinct pod.warehouse_line_id
        from public.production_order_details pod
        join public.production_orders po
          on po.id = pod.production_order_id
        left join public.production_stages current_stage
          on current_stage.id = pod.current_stage_id
        where po.warehouse_id = $1
          and pod.warehouse_line_id is not null
          and (
            regexp_replace(lower(coalesce(pod.stage_status, '')), '\s+', '_', 'g') = 'cutting'
            or regexp_replace(lower(coalesce(current_stage.code, '')), '\s+', '_', 'g') = 'cutting'
            or regexp_replace(lower(coalesce(current_stage.name, '')), '\s+', '_', 'g') = 'cutting'
          )
      )
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'id', wl.id,
            'warehouse_id', wl.warehouse_id,
            'name', wl.name,
            'production_stage_id', wl.production_stage_id,
            'stage_code', ps.code,
            'stage_name', ps.name,
            'created_at', wl.created_at,
            'updated_at', wl.updated_at,
            'created_by', wl.created_by,
            'is_working', exists(
              select 1
              from stage_working_lines swl
              where swl.warehouse_line_id = wl.id
            )
          )
          order by wl.name
        ),
        '[]'::jsonb
      )
      from public.warehouse_lines wl
      left join public.production_stages ps
        on ps.id = wl.production_stage_id
      where wl.warehouse_id = $1
        and (
          wl.production_stage_id is null
          or lower(coalesce(ps.code, '')) = 'cutting'
          or lower(coalesce(ps.name, '')) = 'cutting'
        )
    $sql$
  into v_warehouse_line_records
  using p_warehouse_id;

  return jsonb_build_object(
    'canView', v_can_view,
    'canUpdate', v_can_update,
    'orders', v_orders,
    'warehouseLines', v_warehouse_lines,
    'warehouseLineRecords', v_warehouse_line_records
  );
end;
$$;

grant execute on function public.production_get_cutting_workspace_summary(uuid, text)
to authenticated;
