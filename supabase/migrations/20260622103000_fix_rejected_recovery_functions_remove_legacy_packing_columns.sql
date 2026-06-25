create or replace function public.production_recut_rejected_item(
  p_production_item_id uuid,
  p_return_stage_id uuid,
  p_required_stage_ids uuid[] default array[]::uuid[]
)
returns jsonb
language plpgsql
as $function$
declare
  v_user_id uuid;
  v_item record;
  v_return_stage record;
  v_target_status text;
  v_timestamp timestamptz := timezone('utc', now());
  v_summary_error text;
  v_rejected_panels jsonb := '[]'::jsonb;
begin
  v_user_id := private.production_require_auth();

  select
    pi.id,
    pi.unit_number,
    pi.production_order_id,
    pi.production_order_detail_id,
    pi.product_variant_id,
    pi.current_stage_id,
    pi.current_stage_code,
    pi.current_stage_name,
    pi.warehouse_id,
    pi.warehouse_line_id,
    pi.status,
    pv.product_id
  into v_item
  from public.production_items pi
  join public.product_variants pv on pv.id = pi.product_variant_id
  where pi.id = p_production_item_id
  limit 1;

  if not found then
    return private.production_response(false, 'Rejected item was not found.');
  end if;

  if v_item.status <> 'rejected' then
    return private.production_response(false, 'Only rejected items can be returned for recut.');
  end if;

  select
    pps.stage_id,
    ps.code,
    ps.name,
    pps.sort_order
  into v_return_stage
  from public.product_production_stages pps
  join public.production_stages ps on ps.id = pps.stage_id
  where pps.product_id = v_item.product_id
    and pps.stage_id = p_return_stage_id
  limit 1;

  if not found then
    return private.production_response(false, 'Select a valid return stage for this product.');
  end if;

  if p_required_stage_ids is not null and array_length(p_required_stage_ids, 1) > 0 then
    if not p_return_stage_id = any(p_required_stage_ids) then
      return private.production_response(false, 'The return stage must be included in the selected stages.');
    end if;
  end if;

  v_target_status := private.production_resolve_active_detail_stage_status(v_return_stage.code);

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', rejected_panel.id,
    'productCategoryPanelId', rejected_panel.product_category_panel_id,
    'panelCode', rejected_panel.panel_code,
    'panelName', rejected_panel.panel_name,
    'problemNote', rejected_panel.problem_note
  )), '[]'::jsonb)
  into v_rejected_panels
  from public.production_item_rejected_panels rejected_panel
  where rejected_panel.production_item_id = v_item.id;

  update public.production_items
  set
    current_stage_id = v_return_stage.stage_id,
    current_stage_code = v_return_stage.code,
    current_stage_name = v_return_stage.name,
    current_stage_sort_order = v_return_stage.sort_order,
    status = coalesce(v_target_status, 'pending'),
    is_hold = false,
    is_redo = false,
    is_stain = false,
    stain_reason = null,
    stain_tagged_at = null,
    warehouse_line_id = null,
    completed_at = null,
    rejected_by = v_user_id,
    rejection_status = 'returned_to_production',
    rejection_resolution_note = format(
      'Recut requested for all faulty panels and returned to %s.',
      v_return_stage.name
    ),
    updated_at = v_timestamp
  where id = v_item.id;

  perform private.production_insert_stage_events(jsonb_build_array(jsonb_build_object(
    'production_item_id', v_item.id,
    'production_order_id', v_item.production_order_id,
    'production_order_detail_id', v_item.production_order_detail_id,
    'warehouse_id', v_item.warehouse_id,
    'warehouse_line_id', v_item.warehouse_line_id,
    'from_stage_id', v_item.current_stage_id,
    'from_stage_code', v_item.current_stage_code,
    'from_stage_name', v_item.current_stage_name,
    'to_stage_id', v_return_stage.stage_id,
    'to_stage_code', v_return_stage.code,
    'to_stage_name', v_return_stage.name,
    'event_type', 'sent_back',
    'event_result', 'recut_returned',
    'reason', 'Returned for recut after rejection.',
    'actor_user_id', v_user_id,
    'metadata', jsonb_build_object(
      'unitNumber', v_item.unit_number,
      'requiredStageIds', coalesce(to_jsonb(p_required_stage_ids), '[]'::jsonb),
      'rejectedPanels', coalesce(v_rejected_panels, '[]'::jsonb)
    )
  )));

  v_summary_error := private.production_sync_order_detail_summary(v_item.production_order_detail_id);
  if v_summary_error is not null then
    return private.production_response(false, v_summary_error);
  end if;

  return private.production_response(
    true,
    format('Item %s was returned to %s for recut.', v_item.unit_number, v_return_stage.name)
  );
exception
  when others then
    if sqlerrm = 'AUTH_REQUIRED' then
      return private.production_response(false, 'You need to be signed in to recut a rejected item.');
    end if;

    return private.production_response(false, sqlerrm);
end;
$function$;

create or replace function public.production_resize_rejected_item(
  p_production_item_id uuid,
  p_target_product_variant_id uuid,
  p_return_stage_id uuid,
  p_required_stage_ids uuid[] default array[]::uuid[]
)
returns jsonb
language plpgsql
set search_path to ''
as $function$
declare
  v_user_id uuid;
  v_item record;
  v_source_detail record;
  v_target_variant record;
  v_target_detail_id uuid;
  v_next_line_number integer;
  v_next_unit_number integer;
  v_return_stage record;
  v_target_status text;
  v_timestamp timestamptz := timezone('utc', now());
  v_summary_error text;
  v_new_item_id uuid;
begin
  v_user_id := private.production_require_auth();

  select
    pi.id,
    pi.unit_number,
    pi.production_order_id,
    pi.production_order_detail_id,
    pi.product_variant_id,
    pi.current_stage_id,
    pi.current_stage_code,
    pi.current_stage_name,
    pi.current_stage_sort_order,
    pi.warehouse_id,
    pi.warehouse_line_id,
    pi.status,
    pv.product_id
  into v_item
  from public.production_items pi
  join public.product_variants pv on pv.id = pi.product_variant_id
  where pi.id = p_production_item_id
  limit 1;

  if not found then
    return private.production_response(false, 'Rejected item was not found.');
  end if;

  if v_item.status <> 'rejected' then
    return private.production_response(false, 'Only rejected items can be resized or mutated.');
  end if;

  select
    id,
    requested_quantity
  into v_source_detail
  from public.production_order_details
  where id = v_item.production_order_detail_id
  limit 1;

  if not found then
    return private.production_response(false, 'Original PO detail was not found.');
  end if;

  select
    pv.id,
    pv.product_id,
    pv.sku,
    s.prefix as size_prefix
  into v_target_variant
  from public.product_variants pv
  left join public.sizes s on s.id = pv.size_id
  where pv.id = p_target_product_variant_id
    and pv.is_active = true
  limit 1;

  if not found then
    return private.production_response(false, 'Select an active target size variant.');
  end if;

  if v_target_variant.product_id <> v_item.product_id then
    return private.production_response(false, 'Target size must belong to the same product.');
  end if;

  select
    pps.stage_id,
    ps.code,
    ps.name,
    pps.sort_order
  into v_return_stage
  from public.product_production_stages pps
  join public.production_stages ps on ps.id = pps.stage_id
  where pps.product_id = v_item.product_id
    and pps.stage_id = p_return_stage_id
  limit 1;

  if not found then
    return private.production_response(false, 'Select a valid return stage for this product.');
  end if;

  if p_required_stage_ids is not null and array_length(p_required_stage_ids, 1) > 0 then
    if not p_return_stage_id = any(p_required_stage_ids) then
      return private.production_response(false, 'The return stage must be included in the selected stages.');
    end if;
  end if;

  v_target_status := private.production_resolve_active_detail_stage_status(v_return_stage.code);

  select id
  into v_target_detail_id
  from public.production_order_details
  where production_order_id = v_item.production_order_id
    and product_variant_id = v_target_variant.id
  limit 1;

  if v_target_detail_id is null then
    select coalesce(max(line_number), 0) + 1
    into v_next_line_number
    from public.production_order_details
    where production_order_id = v_item.production_order_id;

    insert into public.production_order_details (
      production_order_id,
      line_number,
      product_variant_id,
      requested_quantity,
      assigned_stage,
      stage_status,
      current_stage_id,
      current_stage_code,
      current_stage_status,
      notes,
      created_by
    )
    values (
      v_item.production_order_id,
      v_next_line_number,
      v_target_variant.id,
      1,
      private.production_normalize_assigned_stage(v_return_stage.name),
      v_target_status,
      v_return_stage.stage_id,
      v_return_stage.code,
      v_target_status,
      format(
        'Recovered from rejected item %s on source detail %s.',
        v_item.unit_number,
        v_item.production_order_detail_id
      ),
      v_user_id
    )
    returning id into v_target_detail_id;
  else
    update public.production_order_details
    set
      requested_quantity = requested_quantity + 1,
      assigned_stage = private.production_normalize_assigned_stage(v_return_stage.name),
      stage_status = v_target_status,
      current_stage_id = v_return_stage.stage_id,
      current_stage_code = v_return_stage.code,
      current_stage_status = v_target_status,
      updated_at = v_timestamp
    where id = v_target_detail_id;
  end if;

  update public.production_order_details
  set
    requested_quantity = greatest(requested_quantity - 1, 0),
    updated_at = v_timestamp
  where id = v_item.production_order_detail_id;

  select coalesce(max(unit_number), 0) + 1
  into v_next_unit_number
  from public.production_items
  where production_order_detail_id = v_target_detail_id;

  insert into public.production_items (
    production_order_id,
    production_order_detail_id,
    product_variant_id,
    unit_number,
    current_stage_id,
    current_stage_code,
    current_stage_name,
    current_stage_sort_order,
    warehouse_id,
    warehouse_line_id,
    status,
    is_hold,
    hold_reason,
    held_at,
    is_redo,
    is_stain,
    stain_reason,
    stain_tagged_at,
    completed_at,
    rejected_at,
    reject_reason,
    rejected_stage_id,
    rejected_stage_code,
    rejected_stage_name,
    rejected_by,
    rejection_status,
    rejection_resolution_note,
    created_by,
    updated_at,
    source_production_item_id
  )
  values (
    v_item.production_order_id,
    v_target_detail_id,
    v_target_variant.id,
    v_next_unit_number,
    v_return_stage.stage_id,
    v_return_stage.code,
    v_return_stage.name,
    v_return_stage.sort_order,
    v_item.warehouse_id,
    null,
    coalesce(v_target_status, 'pending'),
    false,
    null,
    null,
    false,
    false,
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    format(
      'Recovered from rejected item %s and returned to %s.',
      v_item.unit_number,
      v_return_stage.name
    ),
    v_user_id,
    v_timestamp,
    v_item.id
  )
  returning id into v_new_item_id;

  update public.production_items
  set
    rejection_status = 'mutated',
    rejection_resolution_note = concat(
      'Mutated to ',
      coalesce(v_target_variant.size_prefix, v_target_variant.sku, 'target variant'),
      ' as unit ',
      v_next_unit_number,
      ' and returned to ',
      v_return_stage.name,
      '.'
    ),
    rejected_by = v_user_id,
    updated_at = v_timestamp
  where id = v_item.id;

  perform private.production_insert_stage_events(jsonb_build_array(
    jsonb_build_object(
      'production_item_id', v_item.id,
      'production_order_id', v_item.production_order_id,
      'production_order_detail_id', v_item.production_order_detail_id,
      'warehouse_id', v_item.warehouse_id,
      'warehouse_line_id', v_item.warehouse_line_id,
      'from_stage_id', v_item.current_stage_id,
      'from_stage_code', v_item.current_stage_code,
      'from_stage_name', v_item.current_stage_name,
      'to_stage_id', v_return_stage.stage_id,
      'to_stage_code', v_return_stage.code,
      'to_stage_name', v_return_stage.name,
      'event_type', 'rejected',
      'event_result', 'mutated_into_new_item',
      'reason', 'Rejected item was mutated into a new production item.',
      'actor_user_id', v_user_id,
      'metadata', jsonb_build_object(
        'unitNumber', v_item.unit_number,
        'newProductionItemId', v_new_item_id,
        'newUnitNumber', v_next_unit_number,
        'previousProductionOrderDetailId', v_item.production_order_detail_id,
        'targetProductionOrderDetailId', v_target_detail_id,
        'previousProductVariantId', v_item.product_variant_id,
        'targetProductVariantId', v_target_variant.id,
        'targetSku', v_target_variant.sku,
        'targetSize', v_target_variant.size_prefix,
        'requiredStageIds', coalesce(to_jsonb(p_required_stage_ids), '[]'::jsonb)
      )
    ),
    jsonb_build_object(
      'production_item_id', v_new_item_id,
      'production_order_id', v_item.production_order_id,
      'production_order_detail_id', v_target_detail_id,
      'warehouse_id', v_item.warehouse_id,
      'warehouse_line_id', null,
      'from_stage_id', v_item.current_stage_id,
      'from_stage_code', v_item.current_stage_code,
      'from_stage_name', v_item.current_stage_name,
      'to_stage_id', v_return_stage.stage_id,
      'to_stage_code', v_return_stage.code,
      'to_stage_name', v_return_stage.name,
      'event_type', 'created',
      'event_result', 'resized_mutation_returned',
      'reason', 'Created from rejected item mutation.',
      'actor_user_id', v_user_id,
      'metadata', jsonb_build_object(
        'sourceProductionItemId', v_item.id,
        'sourceUnitNumber', v_item.unit_number,
        'unitNumber', v_next_unit_number,
        'targetProductionOrderDetailId', v_target_detail_id,
        'targetProductVariantId', v_target_variant.id,
        'targetSku', v_target_variant.sku,
        'targetSize', v_target_variant.size_prefix,
        'requiredStageIds', coalesce(to_jsonb(p_required_stage_ids), '[]'::jsonb)
      )
    )
  ));

  v_summary_error := private.production_sync_order_detail_summary(v_item.production_order_detail_id);
  if v_summary_error is not null then
    return private.production_response(false, v_summary_error);
  end if;

  if v_target_detail_id <> v_item.production_order_detail_id then
    v_summary_error := private.production_sync_order_detail_summary(v_target_detail_id);
    if v_summary_error is not null then
      return private.production_response(false, v_summary_error);
    end if;
  end if;

  return private.production_response(
    true,
    format(
      'Item %s was mutated into unit %s and returned to %s.',
      v_item.unit_number,
      v_next_unit_number,
      v_return_stage.name
    )
  );
exception
  when others then
    if sqlerrm = 'AUTH_REQUIRED' then
      return private.production_response(false, 'You need to be signed in to resize a rejected item.');
    end if;

    return private.production_response(false, sqlerrm);
end;
$function$;

create or replace function public.production_combine_rejected_items(
  p_primary_production_item_id uuid,
  p_donor_production_item_id uuid,
  p_return_stage_id uuid,
  p_required_stage_ids uuid[] default array[]::uuid[],
  p_donor_panel_keys text[] default array[]::text[]
)
returns jsonb
language plpgsql
set search_path to ''
as $function$
declare
  v_user_id uuid;
  v_primary_item record;
  v_donor_item record;
  v_return_stage record;
  v_target_status text;
  v_timestamp timestamptz := timezone('utc', now());
  v_summary_error text;
  v_donor_panel_keys text[];
  v_missing_primary_panel_count integer := 0;
  v_donor_problem_panel_count integer := 0;
  v_consumed_donor_panel_count integer := 0;
begin
  v_user_id := private.production_require_auth();

  if p_primary_production_item_id = p_donor_production_item_id then
    return private.production_response(false, 'Choose two different rejected items to combine.');
  end if;

  select
    pi.id,
    pi.unit_number,
    pi.production_order_id,
    pi.production_order_detail_id,
    pi.product_variant_id,
    pi.current_stage_id,
    pi.current_stage_code,
    pi.current_stage_name,
    pi.warehouse_id,
    pi.warehouse_line_id,
    pi.status,
    pv.product_id
  into v_primary_item
  from public.production_items pi
  join public.product_variants pv on pv.id = pi.product_variant_id
  where pi.id = p_primary_production_item_id
  limit 1;

  if not found then
    return private.production_response(false, 'Primary rejected item was not found.');
  end if;

  select
    pi.id,
    pi.unit_number,
    pi.production_order_id,
    pi.production_order_detail_id,
    pi.product_variant_id,
    pi.current_stage_id,
    pi.current_stage_code,
    pi.current_stage_name,
    pi.warehouse_id,
    pi.warehouse_line_id,
    pi.status,
    pv.product_id
  into v_donor_item
  from public.production_items pi
  join public.product_variants pv on pv.id = pi.product_variant_id
  where pi.id = p_donor_production_item_id
  limit 1;

  if not found then
    return private.production_response(false, 'Second rejected item was not found.');
  end if;

  if v_primary_item.status <> 'rejected' or v_donor_item.status <> 'rejected' then
    return private.production_response(false, 'Only rejected items can be combined.');
  end if;

  if v_primary_item.product_id <> v_donor_item.product_id then
    return private.production_response(false, 'Combine requires rejected items from the same product.');
  end if;

  select coalesce(array_agg(distinct normalized_key), array[]::text[])
  into v_donor_panel_keys
  from (
    select nullif(lower(trim(panel_key)), '') as normalized_key
    from unnest(coalesce(p_donor_panel_keys, array[]::text[])) as selected_panel(panel_key)
  ) normalized
  where normalized_key is not null;

  if array_length(v_donor_panel_keys, 1) is null then
    return private.production_response(false, 'Choose at least one clean donor panel.');
  end if;

  select count(*)::integer
  into v_missing_primary_panel_count
  from public.production_item_rejected_panels rejected_panel
  where rejected_panel.production_item_id = v_primary_item.id
    and not (
      coalesce(
        rejected_panel.product_category_panel_id::text,
        nullif(lower(trim(rejected_panel.panel_code)), ''),
        nullif(lower(trim(rejected_panel.panel_name)), '')
      ) = any(v_donor_panel_keys)
    );

  if v_missing_primary_panel_count > 0 then
    return private.production_response(false, 'Swap every rejected panel on the recovered item before combining.');
  end if;

  select count(*)::integer
  into v_donor_problem_panel_count
  from public.production_item_rejected_panels rejected_panel
  where rejected_panel.production_item_id = v_donor_item.id
    and coalesce(
      rejected_panel.product_category_panel_id::text,
      nullif(lower(trim(rejected_panel.panel_code)), ''),
      nullif(lower(trim(rejected_panel.panel_name)), '')
    ) = any(v_donor_panel_keys);

  if v_donor_problem_panel_count > 0 then
    return private.production_response(false, 'Selected donor panels must be clean.');
  end if;

  select count(*)::integer
  into v_consumed_donor_panel_count
  from public.production_item_panel_repairs repair
  where repair.donor_production_item_id = v_donor_item.id
    and repair.panel_key = any(v_donor_panel_keys);

  if v_consumed_donor_panel_count > 0 then
    return private.production_response(false, 'One or more selected donor panels were already used in another repair.');
  end if;

  select
    pps.stage_id,
    ps.code,
    ps.name,
    pps.sort_order
  into v_return_stage
  from public.product_production_stages pps
  join public.production_stages ps on ps.id = pps.stage_id
  where pps.product_id = v_primary_item.product_id
    and pps.stage_id = p_return_stage_id
  limit 1;

  if not found then
    return private.production_response(false, 'Select a valid return stage for this product.');
  end if;

  if p_required_stage_ids is not null and array_length(p_required_stage_ids, 1) > 0 then
    if not p_return_stage_id = any(p_required_stage_ids) then
      return private.production_response(false, 'The return stage must be included in the selected stages.');
    end if;
  end if;

  v_target_status := private.production_resolve_active_detail_stage_status(v_return_stage.code);

  update public.production_items
  set
    current_stage_id = v_return_stage.stage_id,
    current_stage_code = v_return_stage.code,
    current_stage_name = v_return_stage.name,
    current_stage_sort_order = v_return_stage.sort_order,
    status = coalesce(v_target_status, 'pending'),
    is_hold = false,
    is_redo = false,
    is_stain = false,
    stain_reason = null,
    stain_tagged_at = null,
    warehouse_line_id = null,
    completed_at = null,
    rejected_by = v_user_id,
    rejection_status = 'returned_to_production',
    rejection_resolution_note = format(
      'Combined with rejected item unit %s and returned to %s.',
      v_donor_item.unit_number,
      v_return_stage.name
    ),
    updated_at = v_timestamp
  where id = v_primary_item.id;

  update public.production_item_rejected_panels
  set production_item_id = v_donor_item.id
  where production_item_id = v_primary_item.id;

  insert into public.production_item_panel_repairs (
    recovered_production_item_id,
    donor_production_item_id,
    product_category_panel_id,
    panel_key,
    panel_code,
    panel_name,
    created_by
  )
  select
    v_primary_item.id,
    v_donor_item.id,
    pcp.id,
    selected_panel.panel_key,
    coalesce(pcp.panel_code, selected_panel.panel_key),
    coalesce(pcp.panel_name, selected_panel.panel_key),
    v_user_id
  from unnest(v_donor_panel_keys) as selected_panel(panel_key)
  left join public.product_category_panels pcp
    on pcp.id::text = selected_panel.panel_key;

  update public.production_items
  set
    rejection_status = 'pending_review',
    rejection_resolution_note = format(
      'Donated clean panel(s) to recovered item unit %s. Review, mutate, or scrap this donor manually.',
      v_primary_item.unit_number
    ),
    rejected_by = v_user_id,
    updated_at = v_timestamp
  where id = v_donor_item.id;

  perform private.production_insert_stage_events(jsonb_build_array(
    jsonb_build_object(
      'production_item_id', v_primary_item.id,
      'production_order_id', v_primary_item.production_order_id,
      'production_order_detail_id', v_primary_item.production_order_detail_id,
      'warehouse_id', v_primary_item.warehouse_id,
      'warehouse_line_id', v_primary_item.warehouse_line_id,
      'from_stage_id', v_primary_item.current_stage_id,
      'from_stage_code', v_primary_item.current_stage_code,
      'from_stage_name', v_primary_item.current_stage_name,
      'to_stage_id', v_return_stage.stage_id,
      'to_stage_code', v_return_stage.code,
      'to_stage_name', v_return_stage.name,
      'event_type', 'sent_back',
      'event_result', 'combined_returned',
      'reason', 'Combined with another rejected item.',
      'actor_user_id', v_user_id,
      'metadata', jsonb_build_object(
        'unitNumber', v_primary_item.unit_number,
        'donorProductionItemId', v_donor_item.id,
        'donorUnitNumber', v_donor_item.unit_number,
        'donorPanelKeys', coalesce(to_jsonb(v_donor_panel_keys), '[]'::jsonb),
        'requiredStageIds', coalesce(to_jsonb(p_required_stage_ids), '[]'::jsonb)
      )
    ),
    jsonb_build_object(
      'production_item_id', v_donor_item.id,
      'production_order_id', v_donor_item.production_order_id,
      'production_order_detail_id', v_donor_item.production_order_detail_id,
      'warehouse_id', v_donor_item.warehouse_id,
      'warehouse_line_id', v_donor_item.warehouse_line_id,
      'from_stage_id', v_donor_item.current_stage_id,
      'from_stage_code', v_donor_item.current_stage_code,
      'from_stage_name', v_donor_item.current_stage_name,
      'to_stage_id', v_primary_item.current_stage_id,
      'to_stage_code', v_primary_item.current_stage_code,
      'to_stage_name', v_primary_item.current_stage_name,
      'event_type', 'rejected',
      'event_result', 'combined_into_recovered_item',
      'reason', 'Combined into another recovered item.',
      'actor_user_id', v_user_id,
      'metadata', jsonb_build_object(
        'unitNumber', v_donor_item.unit_number,
        'primaryProductionItemId', v_primary_item.id,
        'primaryUnitNumber', v_primary_item.unit_number
      )
    )
  ));

  v_summary_error := private.production_sync_order_detail_summary(v_primary_item.production_order_detail_id);
  if v_summary_error is not null then
    return private.production_response(false, v_summary_error);
  end if;

  if v_donor_item.production_order_detail_id <> v_primary_item.production_order_detail_id then
    v_summary_error := private.production_sync_order_detail_summary(v_donor_item.production_order_detail_id);
    if v_summary_error is not null then
      return private.production_response(false, v_summary_error);
    end if;
  end if;

  return private.production_response(
    true,
    format('Items %s and %s were combined and returned to %s.', v_primary_item.unit_number, v_donor_item.unit_number, v_return_stage.name)
  );
exception
  when others then
    if sqlerrm = 'AUTH_REQUIRED' then
      return private.production_response(false, 'You need to be signed in to combine rejected items.');
    end if;

    return private.production_response(false, sqlerrm);
end;
$function$;
