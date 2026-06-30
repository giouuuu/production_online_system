-- Combines the live 3-step PO create flow into one transaction:
--   1) create order header
--   2) create order details
--   3) assign warehouse
-- Also adds production_order_number_exists for the online app duplicate check.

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
      and lower(btrim(po.po_number)) = lower(btrim(p_po_number))
      and (p_exclude_order_id is null or po.id <> p_exclude_order_id)
  );
$$;

grant execute on function public.production_order_number_exists(uuid, text, uuid) to authenticated;

create or replace function public.production_upsert_order(
  p_order_id uuid default null,
  p_context_warehouse_id uuid default null,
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
  v_user_id uuid;
  v_order_id uuid;
  v_scope_warehouse_id uuid;
  v_target_warehouse_id uuid;
  v_line jsonb;
  v_line_number integer;
  v_variant_id uuid;
  v_quantity integer;
  v_existing_warehouse_id uuid;
begin
  v_user_id := private.production_require_auth();
  v_scope_warehouse_id := coalesce(p_context_warehouse_id, p_warehouse_id);
  v_target_warehouse_id := coalesce(p_warehouse_id, p_context_warehouse_id);

  if v_scope_warehouse_id is null then
    return jsonb_build_object(
      'success', false,
      'message', 'Select a warehouse before saving a production order.'
    );
  end if;

  if jsonb_typeof(coalesce(p_lines, '[]'::jsonb)) <> 'array' then
    return jsonb_build_object(
      'success', false,
      'message', 'Order lines must be provided as a JSON array.'
    );
  end if;

  if jsonb_array_length(coalesce(p_lines, '[]'::jsonb)) = 0 then
    return jsonb_build_object(
      'success', false,
      'message', 'Add at least one PO line before saving.'
    );
  end if;

  if btrim(coalesce(p_po_number, '')) = '' then
    return jsonb_build_object(
      'success', false,
      'message', 'PO number is required.'
    );
  end if;

  if btrim(coalesce(p_customer_name, '')) = '' then
    return jsonb_build_object(
      'success', false,
      'message', 'Customer name is required.'
    );
  end if;

  if p_due_date is null then
    return jsonb_build_object(
      'success', false,
      'message', 'Due date is required.'
    );
  end if;

  if not exists (
    select 1
    from public."Warehouses" w
    where w.id = v_target_warehouse_id
      and w.is_active = true
  ) then
    return jsonb_build_object(
      'success', false,
      'message', 'Select an active warehouse before saving this PO.'
    );
  end if;

  if p_order_id is null then
    if not private.admin_has_route_capability(
      '/production/orders',
      'create',
      v_scope_warehouse_id
    ) then
      return jsonb_build_object(
        'success', false,
        'message', 'You do not have permission to create production orders.'
      );
    end if;

    if public.production_order_number_exists(
      v_target_warehouse_id,
      p_po_number,
      null
    ) then
      return jsonb_build_object(
        'success', false,
        'message', 'PO number already exists in this warehouse.'
      );
    end if;

    insert into public.production_orders (
      po_number,
      customer_name,
      customer_reference,
      priority,
      status,
      due_date,
      total_quantity,
      assigned_stage,
      notes,
      created_by
    )
    values (
      btrim(p_po_number),
      btrim(p_customer_name),
      nullif(btrim(coalesce(p_customer_reference, '')), ''),
      coalesce(nullif(btrim(coalesce(p_priority, '')), ''), 'Normal'),
      coalesce(nullif(btrim(coalesce(p_status, '')), ''), 'draft'),
      p_due_date,
      0,
      null,
      nullif(btrim(coalesce(p_notes, '')), ''),
      v_user_id
    )
    returning id into v_order_id;
  else
    v_order_id := p_order_id;

    select po.warehouse_id
    into v_existing_warehouse_id
    from public.production_orders po
    where po.id = v_order_id;

    if not found then
      return jsonb_build_object(
        'success', false,
        'message', 'Production order was not found.'
      );
    end if;

    if v_existing_warehouse_id is not null
      and v_existing_warehouse_id <> v_target_warehouse_id then
      return jsonb_build_object(
        'success', false,
        'message', 'This production order is already assigned to a different warehouse.'
      );
    end if;

    if not private.admin_has_route_capability(
      '/production/orders',
      'update',
      v_scope_warehouse_id
    ) then
      return jsonb_build_object(
        'success', false,
        'message', 'You do not have permission to update production orders.'
      );
    end if;

    if public.production_order_number_exists(
      v_target_warehouse_id,
      p_po_number,
      v_order_id
    ) then
      return jsonb_build_object(
        'success', false,
        'message', 'PO number already exists in this warehouse.'
      );
    end if;

    update public.production_orders po
    set
      po_number = btrim(p_po_number),
      customer_name = btrim(p_customer_name),
      customer_reference = nullif(btrim(coalesce(p_customer_reference, '')), ''),
      priority = coalesce(nullif(btrim(coalesce(p_priority, '')), ''), po.priority),
      status = coalesce(nullif(btrim(coalesce(p_status, '')), ''), po.status),
      due_date = p_due_date,
      notes = nullif(btrim(coalesce(p_notes, '')), ''),
      updated_at = timezone('utc', now())
    where po.id = v_order_id;

    delete from public.production_order_details pod
    where pod.production_order_id = v_order_id;
  end if;

  for v_line in
    select value
    from jsonb_array_elements(coalesce(p_lines, '[]'::jsonb))
  loop
    v_line_number := coalesce((v_line->>'lineNumber')::integer, 0);
    v_variant_id := nullif(btrim(coalesce(v_line->>'productVariantId', '')), '')::uuid;
    v_quantity := coalesce((v_line->>'quantity')::integer, 0);

    if v_variant_id is null then
      return jsonb_build_object(
        'success', false,
        'message', 'Each PO line must include a product variant.'
      );
    end if;

    if v_quantity <= 0 then
      return jsonb_build_object(
        'success', false,
        'message', 'Each PO line must have a quantity greater than zero.'
      );
    end if;

    if exists (
      select 1
      from public.production_order_details pod
      where pod.production_order_id = v_order_id
        and pod.product_variant_id = v_variant_id
    ) then
      return jsonb_build_object(
        'success', false,
        'message', 'This variant is already added to the selected production order.'
      );
    end if;

    if v_line_number <= 0 then
      select coalesce(max(pod.line_number), 0) + 1
      into v_line_number
      from public.production_order_details pod
      where pod.production_order_id = v_order_id;
    end if;

    insert into public.production_order_details (
      production_order_id,
      line_number,
      product_variant_id,
      requested_quantity,
      notes,
      created_by
    )
    values (
      v_order_id,
      v_line_number,
      v_variant_id,
      v_quantity,
      nullif(btrim(coalesce(v_line->>'notes', '')), ''),
      v_user_id
    );
  end loop;

  perform private.production_sync_order_summary(v_order_id);

  if v_existing_warehouse_id is null then
    if not private.admin_has_route_capability(
      '/production/orders',
      'update',
      v_scope_warehouse_id
    ) then
      return jsonb_build_object(
        'success', false,
        'message', 'You do not have permission to assign this production order to a warehouse.'
      );
    end if;

    update public.production_orders po
    set
      warehouse_id = v_target_warehouse_id,
      updated_at = timezone('utc', now())
    where po.id = v_order_id
      and po.warehouse_id is null;
  end if;

  return jsonb_build_object(
    'success', true,
    'message', 'Production order saved successfully.',
    'orderId', v_order_id
  );
exception
  when unique_violation then
    return jsonb_build_object(
      'success', false,
      'message', 'PO number already exists.'
    );
  when others then
    if sqlerrm = 'AUTH_REQUIRED' then
      return jsonb_build_object(
        'success', false,
        'message', 'You need to be signed in to save a production order.'
      );
    end if;

    return jsonb_build_object(
      'success', false,
      'message', sqlerrm
    );
end;
$$;

grant execute on function public.production_upsert_order(
  uuid,
  uuid,
  uuid,
  text,
  text,
  text,
  text,
  text,
  date,
  text,
  jsonb
) to authenticated;
