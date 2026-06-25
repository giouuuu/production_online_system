# Incremental Pull Sync

## Problem

The current `Sync Device` pull path is a full snapshot refresh.

That means:

- user syncs once
- user syncs again later
- the app still pulls the broad warehouse snapshot again

This is heavier than needed for the current setup.

## Current Behavior

Current sync flow is:

1. push local pending changes
2. fetch a broad warehouse snapshot again
3. replace large parts of local Drift data
4. save the sync checkpoint

This is safe, but expensive.

## Agreed Direction

Use incremental pull after the first successful sync.

Rules:

- first sync for a warehouse can stay as full pull
- later syncs should pull only rows where `created_at` or `updated_at` is newer than the last successful pull checkpoint
- local save should merge changed rows instead of deleting and replacing whole tables

## Delete Handling For Now

For now, delete drift is acceptable because:

- web mutations are not yet active in a way that makes this the main risk
- the bigger pain right now is repeated heavy pull work

This means incremental pull will not try to detect hard deletes yet.

Later, when needed, add delete handling through a shared tombstone table such as:

- `deleted_records`

with columns like:

- `table_name`
- `record_id`
- `warehouse_id`
- `deleted_at`

## Target Sync Behavior

After this change, `Sync Device` should behave like this:

1. push pending local mutations
2. read the last successful pull checkpoint for the warehouse
3. if no checkpoint exists:
   - run the current full snapshot pull
   - replace local snapshot
   - save checkpoint
4. if checkpoint exists:
   - pull only changed rows after that checkpoint
   - upsert changed rows into local Drift
   - save checkpoint
5. refresh UI sync state as usual

## Assumption

This plan assumes the synced tables already maintain `updated_at` correctly.

If any table changes without bumping `updated_at`, incremental pull can miss those changes.

## Files To Change

### `lib/app/services/device_sync_service.dart`

Purpose:

- orchestrates push + pull + save

Changes:

- load last pull checkpoint before the pull step
- keep first-sync full snapshot path
- add later-sync incremental pull path
- call merge save for incremental data instead of full replace
- save checkpoint only after successful apply

Expected flow:

- `push`
- `load checkpoint`
- `if null -> full pull`
- `else -> incremental pull`

### `lib/core/sync/production_inventory_sync_remote_data_source.dart`

Purpose:

- remote pull queries

Changes:

- keep existing `fetchWarehouseSnapshot(...)` for first sync and fallback
- add something like `fetchWarehouseChanges(...)`
- filter each table by:
  - `created_at > checkpoint`
  - or `updated_at > checkpoint`
- keep warehouse scoping where applicable

Suggested query rule:

- pull rows changed since last successful sync

### `lib/core/sync/production_inventory_sync_local_data_source.dart`

Purpose:

- writes pulled data into local Drift

Changes:

- keep existing `replaceWarehouseSnapshot(...)` for first sync
- add something like `mergeWarehouseChanges(...)`
- upsert changed rows only
- do not wipe full warehouse tables during incremental sync
- save checkpoint at the end of a successful transaction

This is the main local persistence change.

### `lib/core/local/app_local_database.dart`

Purpose:

- local database helpers and sync checkpoint access

Changes:

- confirm checkpoint write path already exists
- add checkpoint read helper if missing
- helper should return last successful pull time for:
  - `accountId`
  - `warehouseId`
  - checkpoint key

### `lib/core/sync/production_inventory_sync_snapshot.dart`

Purpose:

- transfer object between remote pull and local save

Changes:

- likely no structural change needed
- the same snapshot type can carry only changed rows during incremental sync

## Tables Affected By Incremental Pull

Warehouse-scoped tables expected to use changed-since filtering:

- `inventory_stock`
- `production_orders`
- `production_order_details`
- `production_items`
- `production_packing_temp_bins`
- `warehouse_lines`
- `warehouse_line_jobs`
- `production_item_stage_events`
- `warehouse_open_bin_groups`
- `warehouse_open_bins`
- `warehouse_bulk_entries`
- `warehouse_inventory_events`

Shared lookup/master tables that can also move to incremental pull:

- `product_categories`
- `products`
- `product_variants`
- `product_category_panels`
- `sizes`
- `colors`
- `fabrics`
- `fabric_types`
- `production_stages`
- `product_production_stages`

## Recommended Implementation Order

1. Add checkpoint read helper
2. Add incremental remote pull method
3. Add incremental local merge method
4. Update `DeviceSyncService` to branch between full and incremental pull
5. Add tests for first sync and later delta sync

## Test Cases

Must verify:

- first sync with no checkpoint still does full pull
- later sync with checkpoint only pulls changed rows
- unchanged local rows remain intact
- changed rows overwrite stale local rows
- empty delta sync still completes cleanly
- warehouse A sync does not mutate warehouse B data

## Later Enhancement

When web-side deletes or broader web mutations become active, add:

- shared `deleted_records` tombstone table
- tombstone pull after last checkpoint
- local delete by `table_name` + `record_id`

That should be a later phase, not a blocker for the current incremental pull optimization.
