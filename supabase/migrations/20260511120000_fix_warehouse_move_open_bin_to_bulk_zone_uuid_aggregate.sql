create or replace function public.warehouse_move_open_bin_to_bulk_zone(
  p_source_bin_id uuid,
  p_target_bin_id uuid
)
returns jsonb
language plpgsql
as $function$
declare
  v_user_id uuid;
  v_source_bin record;
  v_target_bin record;
  v_source_group record;
  v_target_group record;
  v_stored_count integer;
  v_target_detail_id uuid;
  v_entry_id uuid;
  v_entry_code text;
  v_next_target_count integer;
  v_distinct_detail_count integer;
  v_distinct_variant_count integer;
  v_timestamp timestamptz := timezone('utc', now());
begin
  v_user_id := private.warehouse_require_auth();

  select *
  into v_source_bin
  from public.warehouse_open_bins
  where id = p_source_bin_id;

  if not found then
    return private.warehouse_response(false, 'Source open bin was not found.');
  end if;

  select *
  into v_target_bin
  from public.warehouse_open_bins
  where id = p_target_bin_id;

  if not found then
    return private.warehouse_response(false, 'Target bulk-zone slot was not found.');
  end if;

  select id, zone_type, name
  into v_source_group
  from public.warehouse_open_bin_groups
  where id = v_source_bin.group_id;

  if not found then
    return private.warehouse_response(false, 'Source open-bin section was not found.');
  end if;

  select id, zone_type, name
  into v_target_group
  from public.warehouse_open_bin_groups
  where id = v_target_bin.group_id;

  if not found then
    return private.warehouse_response(false, 'Target bulk-zone section was not found.');
  end if;

  if v_source_group.zone_type <> 'open_bin' then
    return private.warehouse_response(false, 'Only open-bin slots can be moved into bulk zone.');
  end if;

  if v_target_group.zone_type <> 'bulk_zone' then
    return private.warehouse_response(false, 'Select a bulk-zone slot as the destination.');
  end if;

  if v_source_bin.warehouse_id <> v_target_bin.warehouse_id then
    return private.warehouse_response(false, 'Source and bulk-zone slot must belong to the same warehouse.');
  end if;

  if coalesce(v_target_bin.is_active, false) = false then
    return private.warehouse_response(false, 'The selected bulk-zone slot is inactive.');
  end if;

  select
    count(*),
    count(distinct product_variant_id),
    count(distinct production_order_detail_id)
  into
    v_stored_count,
    v_distinct_variant_count,
    v_distinct_detail_count
  from public.production_items
  where open_bin_id = v_source_bin.id;

  select production_order_detail_id
  into v_target_detail_id
  from public.production_items
  where open_bin_id = v_source_bin.id
    and production_order_detail_id is not null
  limit 1;

  if coalesce(v_stored_count, 0) = 0 or v_source_bin.current_product_variant_id is null then
    return private.warehouse_response(false, 'This open bin has no packed items to move.');
  end if;

  if coalesce(v_distinct_variant_count, 0) > 1 then
    return private.warehouse_response(false, 'This open bin contains mixed variants and cannot be bulk-moved.');
  end if;

  if v_target_bin.current_product_variant_id is not null
    and v_target_bin.current_product_variant_id <> v_source_bin.current_product_variant_id then
    return private.warehouse_response(false, 'The selected bulk-zone slot already holds a different variant.');
  end if;

  v_next_target_count := coalesce(v_target_bin.packed_item_count, 0) + v_stored_count;

  if v_next_target_count > coalesce(v_target_bin.max_item_count, 0) then
    return private.warehouse_response(false, 'This bulk-zone slot can only hold ' || v_target_bin.max_item_count::text || ' items.');
  end if;

  if coalesce(v_distinct_detail_count, 0) > 1 then
    v_target_detail_id := null;
  end if;

  v_entry_code := private.warehouse_build_bulk_entry_code(v_target_bin.bin_code);

  insert into public.warehouse_bulk_entries (
    warehouse_id,
    bulk_bin_id,
    source_open_bin_id,
    product_variant_id,
    production_order_detail_id,
    entry_code,
    quantity,
    status,
    created_at,
    updated_at,
    created_by
  )
  values (
    v_source_bin.warehouse_id,
    v_target_bin.id,
    v_source_bin.id,
    v_source_bin.current_product_variant_id,
    v_target_detail_id,
    v_entry_code,
    v_stored_count,
    'active',
    v_timestamp,
    v_timestamp,
    v_user_id
  )
  returning id into v_entry_id;

  update public.production_items
  set
    open_bin_id = v_target_bin.id,
    bulk_entry_id = v_entry_id,
    updated_at = v_timestamp
  where open_bin_id = v_source_bin.id;

  update public.warehouse_open_bins
  set
    is_occupied = false,
    packed_item_count = 0,
    current_product_variant_id = null,
    current_production_order_detail_id = null,
    updated_at = v_timestamp
  where id = v_source_bin.id;

  update public.warehouse_open_bins
  set
    is_occupied = true,
    packed_item_count = v_next_target_count,
    current_product_variant_id = v_source_bin.current_product_variant_id,
    current_production_order_detail_id = v_target_detail_id,
    updated_at = v_timestamp
  where id = v_target_bin.id;

  return private.warehouse_response(
    true,
    'Moved ' || v_stored_count::text || ' item' || case when v_stored_count = 1 then '' else 's' end ||
      ' from ' || v_source_group.name || ' ' || v_source_bin.cell_label ||
      ' to ' || v_target_group.name || ' ' || v_target_bin.cell_label ||
      ' as bulk ' || v_entry_code || '.',
    jsonb_build_object(
      'warehouseId', v_source_bin.warehouse_id,
      'sourceBinId', v_source_bin.id,
      'targetBinId', v_target_bin.id,
      'bulkEntryId', v_entry_id
    )
  );
exception
  when unique_violation then
    return private.warehouse_response(false, 'Unable to create a unique bulk tracking record. Please try again.');
  when others then
    if sqlerrm = 'AUTH_REQUIRED' then
      return private.warehouse_response(false, 'You need to be signed in to move stock to bulk zone.');
    end if;

    return private.warehouse_response(false, sqlerrm);
end;
$function$;
