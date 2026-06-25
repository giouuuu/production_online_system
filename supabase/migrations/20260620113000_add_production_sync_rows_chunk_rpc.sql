create or replace function public.production_sync_rows_chunk(
  p_table_name text,
  p_rows jsonb,
  p_request_id text default null,
  p_chunk_index integer default 0,
  p_warehouse_id uuid default null
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_table_regclass pg_catalog.regclass;
  v_table_reference text;
  v_insert_columns text;
  v_update_assignments text;
  v_accepted_ids text[];
  v_applied_ids text[];
  v_sql text;
begin
  if p_table_name not in (
    'production_orders',
    'production_order_details',
    'production_items',
    'warehouse_line_jobs',
    'production_item_stage_events'
  ) then
    raise exception 'Unsupported production sync table: %', p_table_name;
  end if;

  if p_rows is null or pg_catalog.jsonb_typeof(p_rows) <> 'array' then
    raise exception 'Production sync rows must be a JSON array.';
  end if;

  select pg_catalog.array_agg(element.value ->> 'id' order by element.ordinality)
  into v_accepted_ids
  from pg_catalog.jsonb_array_elements(p_rows) with ordinality as element(value, ordinality);

  if coalesce(pg_catalog.array_length(v_accepted_ids, 1), 0) = 0 then
    return pg_catalog.jsonb_build_object(
      'success', true,
      'table_name', p_table_name,
      'chunk_index', p_chunk_index,
      'request_id', p_request_id,
      'accepted_count', 0,
      'accepted_ids', '[]'::jsonb
    );
  end if;

  if exists (
    select 1
    from pg_catalog.unnest(v_accepted_ids) as accepted_id
    where accepted_id is null or pg_catalog.btrim(accepted_id) = ''
  ) then
    raise exception 'Production sync rows must all include a non-empty id.';
  end if;

  if p_warehouse_id is not null and exists (
    select 1
    from pg_catalog.jsonb_array_elements(p_rows) as element(value)
    where element.value ? 'warehouse_id'
      and pg_catalog.nullif(element.value ->> 'warehouse_id', '') is not null
      and (element.value ->> 'warehouse_id')::uuid <> p_warehouse_id
  ) then
    raise exception
      'Production sync chunk warehouse mismatch for table %.',
      p_table_name;
  end if;

  v_table_reference := pg_catalog.format('public.%I', p_table_name);
  v_table_regclass := pg_catalog.to_regclass(v_table_reference);

  if v_table_regclass is null then
    raise exception 'Production sync table % does not exist.', v_table_reference;
  end if;

  select pg_catalog.string_agg(
           pg_catalog.format('%I', attribute.attname),
           ', '
           order by attribute.attnum
         )
  into v_insert_columns
  from pg_catalog.pg_attribute as attribute
  where attribute.attrelid = v_table_regclass
    and attribute.attnum > 0
    and not attribute.attisdropped;

  select pg_catalog.string_agg(
           pg_catalog.format(
             '%1$I = excluded.%1$I',
             attribute.attname
           ),
           ', '
           order by attribute.attnum
         )
  into v_update_assignments
  from pg_catalog.pg_attribute as attribute
  where attribute.attrelid = v_table_regclass
    and attribute.attnum > 0
    and not attribute.attisdropped
    and attribute.attname <> 'id';

  if v_insert_columns is null or v_update_assignments is null then
    raise exception 'Unable to derive production sync columns for table %.', p_table_name;
  end if;

  v_sql := pg_catalog.format(
    $sql$
      with payload as (
        select *
        from pg_catalog.jsonb_populate_recordset(null::%1$s, $1)
      ),
      upserted as (
        insert into %2$s (%3$s)
        select %3$s
        from payload
        on conflict (id) do update
        set %4$s
        returning id
      )
      select pg_catalog.array_agg(upserted.id::text)
      from upserted
    $sql$,
    v_table_reference,
    v_table_reference,
    v_insert_columns,
    v_update_assignments
  );

  execute v_sql into v_applied_ids using p_rows;

  return pg_catalog.jsonb_build_object(
    'success', true,
    'table_name', p_table_name,
    'chunk_index', p_chunk_index,
    'request_id', p_request_id,
    'accepted_count', coalesce(pg_catalog.array_length(v_applied_ids, 1), 0),
    'accepted_ids', pg_catalog.to_jsonb(coalesce(v_applied_ids, array[]::text[]))
  );
end;
$$;

grant execute on function public.production_sync_rows_chunk(text, jsonb, text, integer, uuid)
to authenticated;
