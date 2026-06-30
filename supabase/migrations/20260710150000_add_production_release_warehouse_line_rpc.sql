create or replace function public.production_release_warehouse_line(
  p_production_order_detail_id uuid,
  p_warehouse_line_id uuid,
  p_context_warehouse_id uuid default null
)
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  v_user_id uuid;
  v_timestamp timestamptz := timezone('utc', now());
  v_detail record;
  v_summary_error text;
begin
  v_user_id := private.production_require_auth();

  if p_production_order_detail_id is null then
    return private.production_response(false, 'PO detail id is invalid.');
  end if;

  if p_warehouse_line_id is null then
    return private.production_response(false, 'Warehouse line is required.');
  end if;

  select
    pod.id,
    pod.production_order_id,
    pod.warehouse_line_id
  into v_detail
  from public.production_order_details pod
  where pod.id = p_production_order_detail_id;

  if not found then
    return private.production_response(false, 'PO detail was not found.');
  end if;

  if v_detail.warehouse_line_id is distinct from p_warehouse_line_id then
    return private.production_response(false, 'This PO detail is not assigned to the selected warehouse line.');
  end if;

  update public.production_order_details
  set
    warehouse_line_id = null,
    updated_at = v_timestamp
  where id = p_production_order_detail_id
    and warehouse_line_id = p_warehouse_line_id;

  update public.production_items
  set
    warehouse_line_id = null,
    updated_at = v_timestamp
  where production_order_detail_id = p_production_order_detail_id
    and warehouse_line_id = p_warehouse_line_id;

  update public.warehouse_line_jobs
  set
    completed_at = v_timestamp,
    status = 'completed',
    updated_at = v_timestamp
  where production_order_detail_id = p_production_order_detail_id
    and warehouse_line_id = p_warehouse_line_id
    and completed_at is null;

  v_summary_error := private.production_sync_order_detail_summary(
    p_production_order_detail_id
  );
  if v_summary_error is not null then
    return private.production_response(false, v_summary_error);
  end if;

  return private.production_response(true, 'Warehouse line released.');
exception
  when others then
    if sqlerrm = 'AUTH_REQUIRED' then
      return private.production_response(false, 'You need to be signed in to release a warehouse line.');
    end if;

    return private.production_response(false, sqlerrm);
end;
$$;

grant execute on function public.production_release_warehouse_line(
  uuid,
  uuid,
  uuid
) to authenticated;
