# Delete Tombstone Sync

## Goal

Add delete propagation for incremental sync so mobile can remove rows that were deleted remotely.

This is the follow-up phase after incremental pull is working for create/update changes.

## Why

Incremental pull based only on `created_at` and `updated_at` cannot detect hard deletes.

Without tombstones:

- web deletes a row
- the row disappears from the source table
- mobile never sees a changed row for it
- stale local data remains forever

## Scope

Build a shared delete log flow that:

1. records remote deletes in Supabase
2. lets mobile pull delete records after the last sync checkpoint
3. removes matching local rows
4. surfaces conflicts when a deleted row still has unsynced local changes

## Non-Goals For First Version

- do not add one tombstone table per domain table
- do not solve every conflict automatically
- do not add global delete support for every reference table on day one

## Recommended Design

Use one shared tombstone table:

- `public.deleted_records`

Suggested columns:

- `id uuid primary key default gen_random_uuid()`
- `table_name text not null`
- `record_id text not null`
- `warehouse_id uuid null`
- `deleted_at timestamptz not null default now()`
- `metadata jsonb null`

Suggested indexes:

- `(deleted_at)`
- `(warehouse_id, deleted_at)`
- `(table_name, record_id)`

## First Tables To Support

Start with warehouse-scoped operational tables that mobile actively caches:

- `production_orders`
- `production_order_details`
- `production_items`
- `production_packing_temp_bins`
- `warehouse_lines`
- `warehouse_line_jobs`
- `warehouse_open_bin_groups`
- `warehouse_open_bins`
- `warehouse_bulk_entries`
- `warehouse_inventory_events`
- `inventory_stock`

Do not start with all global reference tables unless there is a proven need.

## Important Warehouse Context Rules

Not every table has `warehouse_id` directly.

That means trigger strategy must handle three cases:

### Direct warehouse ownership

Tables that already have `warehouse_id`:

- use `OLD.warehouse_id`

### Parent-derived warehouse ownership

Tables that need warehouse resolved through a parent:

- `production_order_details` through `production_orders`
- `warehouse_open_bins` through `warehouse_open_bin_groups`

### Global/shared rows

Rows with no warehouse scope:

- store `warehouse_id = null`

## Implementation Phases

## Phase 1: Supabase Table

Create the shared tombstone table and indexes.

Deliverables:

- migration for `deleted_records`
- indexes for pull performance

Supabase mutation needed:

- `yes`

Build impact:

- `low`

## Phase 2: Trigger Functions

Create reusable trigger functions to write tombstones on delete.

Recommended approach:

- one generic insert function for tables with direct `warehouse_id`
- one or more table-specific trigger functions where warehouse must be derived

Deliverables:

- trigger function(s)
- delete triggers on the first supported operational tables

Supabase mutation needed:

- `yes`

Build impact:

- `low to medium`

## Phase 3: Mobile Tombstone Pull

Add Flutter pull support for tombstones after the last successful checkpoint.

Recommended flow:

1. push local pending actions
2. pull changed rows since checkpoint
3. pull tombstones since checkpoint
4. apply changed-row merges
5. apply tombstone deletes
6. save checkpoint

Deliverables:

- remote data source method to fetch tombstones
- local data source method to apply tombstones
- sync orchestration update

Supabase mutation needed:

- `no additional schema beyond Phase 1/2`

Build impact:

- `medium`

## Phase 4: Conflict Handling

Define what happens when:

- mobile has unsynced local changes
- web deletes the same row

Recommended first-version rule:

- do not silently discard local unsynced work
- mark sync as failed for that row
- surface operator-visible error

Possible first-version behavior:

- keep tombstone unapplied for that conflicting row
- report conflict in sync status
- let operator retry after review

Deliverables:

- conflict detection during tombstone apply
- sync failure message strategy

Supabase mutation needed:

- `no`

Build impact:

- `medium`

## Flutter Implementation Flow

### `lib/core/sync/production_inventory_sync_remote_data_source.dart`

Add something like:

- `fetchDeletedRecords({ required DateTime since, String? warehouseId })`

Behavior:

- fetch tombstones where `deleted_at > since`
- optionally scope by `warehouse_id = currentWarehouseId` or `warehouse_id is null`
- sort by `deleted_at`

### `lib/core/sync/production_inventory_sync_local_data_source.dart`

Add something like:

- `applyDeletedRecords(...)`

Behavior:

- group tombstones by `table_name`
- delete matching local rows by `record_id`
- if row is missing locally, ignore safely
- if row has unsynced local changes, raise conflict

### `lib/app/services/device_sync_service.dart`

Update sync orchestration:

- after incremental row pull, also pull tombstones
- apply merges first
- apply deletes next
- only save checkpoint after both succeed

### `lib/core/local/app_local_database.dart`

May need:

- helper methods for grouped deletes
- helper to inspect whether a row is unsynced before deletion

## Supabase Implementation Flow

### Migration 1

Create:

- `deleted_records`

### Migration 2

Create trigger functions.

Suggested split:

- direct warehouse trigger function
- parent-derived trigger function(s)

### Migration 3

Attach triggers to first supported tables.

Recommended order:

1. `production_items`
2. `production_orders`
3. `production_order_details`
4. `warehouse_bulk_entries`
5. `warehouse_inventory_events`
6. `warehouse_open_bin_groups`
7. `warehouse_open_bins`
8. `production_packing_temp_bins`
9. `warehouse_lines`
10. `warehouse_line_jobs`

## Conflict Policy

First version should treat these as sync conflicts:

- local row is unsynced and remote tombstone arrives
- local row was modified after last sync and remote tombstone arrives

Do not:

- silently delete the local row
- silently discard the queued local mutation

Recommended operator message:

`A synced record was deleted remotely while this device still had local changes. Review and resolve before retrying sync.`

## Retention Policy

Tombstones should not grow forever.

Recommended first policy:

- retain tombstones for `90 days`

Later:

- add scheduled cleanup job

## Test Cases

Must verify:

- remote delete produces a tombstone
- mobile pulls tombstones after checkpoint
- local matching row is deleted
- missing local row is ignored safely
- warehouse-scoped tombstones do not delete rows from another warehouse
- global tombstones still apply when `warehouse_id` is null
- conflict row is not silently removed
- checkpoint only advances after tombstone apply succeeds

## Previous Build Impact

### Database impact

- adds a new table
- adds delete triggers on selected operational tables

### App impact

- local rows may disappear after sync where they previously lingered as stale data
- stale-reference bugs may become visible in screens that assumed deleted rows would still exist locally

Risk level:

- `medium`

## Recommended Order Relative To Other Work

1. `device_assigned_sync_warehouse`
2. `incremental_pull_sync`
3. `delete_tombstone_sync`
4. `transfer_offline_implementation`

Reason:

- tombstones are the cleanup/reconciliation layer for incremental sync
- they should not block the first incremental rollout

## Questions For Clarification

These should be answered before implementation starts:

1. Should tombstones be recorded only for warehouse-scoped operational tables in v1, or also for global reference tables?
2. Should conflicting tombstones block the whole sync, or only mark specific rows as failed while the rest of sync succeeds?
3. What retention window do you want for `deleted_records`: `30`, `60`, or `90` days?
