# Full Offline Local-First Cutting Slice Report

Date: 2026-06-20

## Goal

Move the production offline model away from "save an action and replay the RPC later" and toward "the tablet performs the real local transaction, then syncs dirty rows to Supabase."

This first slice focuses on:

- start cutting
- complete cutting
- generate `production_items`
- move items to the next stage
- keep `warehouse_line_jobs` accurate locally
- push dirty production rows to the web as table rows

## Architecture Direction

The tablet is now treated as the source of truth while offline. Operator actions update the Drift tables immediately. Sync is background replication of unsynced rows, not the business operation itself.

The old `production_sync_queue` still exists as a compatibility bridge for legacy flows. For the local-first production slice, dirty table rows are pushed first; if the batch is fully row-syncable, matching old queue items are marked synced so the RPC replay does not duplicate work.

## Implemented Changes

### Local Cutting Start

File: `lib/features/production/0_data/data_sources/production_order_local_data_source.dart`

`queueStartCuttingDetails` now updates `production_order_details` and immediately recomputes the active `warehouse_line_jobs` row for each detail.

Rows touched locally:

- `production_order_details`
- `warehouse_line_jobs`

### Local Cutting Completion

File: `lib/features/production/0_data/data_sources/production_order_local_data_source.dart`

`queueCompleteCuttingItem` now creates real local `production_items` using UUID-style IDs instead of temporary `local_pi_...` IDs.

It also creates local `production_item_stage_events` for the generated items and updates the related `warehouse_line_jobs` state.

Rows touched locally:

- `production_order_details`
- `production_items`
- `production_item_stage_events`
- `warehouse_line_jobs`

### Local Stage Movement

File: `lib/features/production/0_data/data_sources/production_order_local_data_source.dart`

`queueCompleteOrderLinesStage` now writes `production_item_stage_events` for moved/completed items and recomputes line-job occupancy after the move.

Rows touched locally:

- `production_items`
- `production_order_details`
- `production_item_stage_events`
- `warehouse_line_jobs`

### Local Line Occupancy

File: `lib/features/production/0_data/data_sources/production_order_local_data_source.dart`

`_syncLocalWarehouseLineJobForDetail` is the local line-job reconciler. It closes stale active jobs and opens or refreshes the current active job based on the actual local detail/item state.

This is important for single-tablet offline mode because the tablet must know immediately whether a line is free.

### Row-Based Sync Upload

Files:

- `lib/features/production/0_data/data_sources/production_order_local_data_source.dart`
- `lib/features/production/0_data/data_sources/production_order_remote_data_source.dart`

Added dirty-row sync for:

- `production_order_details`
- `production_items`
- `warehouse_line_jobs`
- `production_item_stage_events`

The local data source builds dirty row maps from Drift, then the remote data source upserts them directly to Supabase tables.

### Sync Coordinator Awareness

File: `lib/features/production/1_domain/services/production_sync_coordinator.dart`

The coordinator now counts dirty production rows in addition to pending queue entries. This allows sync to run even when the old action queue is eventually removed for local-first flows.

User-facing sync text now says "offline changes" instead of "offline actions."

## Current Compatibility Behavior

The old queue remains active for now. This is intentional during migration.

For the local-first slice:

1. The tablet writes the real local rows.
2. Sync pushes dirty rows to Supabase.
3. If all dirty rows use syncable UUID-style IDs, matching local-first queue entries are marked synced.
4. Legacy queue replay continues only for flows not yet converted or for older temp-ID leftovers.

## Important Assumptions

- Supabase tables accept direct upsert from the authenticated Flutter client.
- The remote tables have the column names already used by the app, such as `production_order_detail_id`, `current_stage_code`, `warehouse_line_id`, `stage_status`, and related fields.
- RLS policies allow the authenticated tablet user to upsert these rows.
- Existing old rows with temp IDs like `local_pi_...` should still use the legacy queue replay path.

## Remaining Risks

- Direct Supabase row upsert was not verified against a live backend in this pass.
- If any remote table is missing a column included in the row map, Supabase will reject that table sync until the map or schema is adjusted.
- The current first slice does not yet convert every production/warehouse action away from the queue.
- Local conflict handling is still basic. This is acceptable for the stated single-tablet operating model, but future multi-device use would need explicit conflict rules.

## Verification Performed

Ran targeted Dart analysis:

```sh
dart analyze lib/features/production/0_data/data_sources/production_order_local_data_source.dart lib/features/production/0_data/data_sources/production_order_remote_data_source.dart lib/features/production/0_data/repositories/production_order_repository_impl.dart lib/features/production/1_domain/repositories/production_order_repository.dart lib/features/production/1_domain/services/production_order_service.dart lib/features/production/1_domain/services/production_sync_coordinator.dart
```

Result: no issues found.

## Manual Test Scenario

1. Start app online and sync a production snapshot.
2. Turn internet off.
3. Start cutting for one detail.
4. Complete cutting quantity.
5. Confirm generated `production_items` appear locally in the next stage.
6. Confirm the cutting line becomes free locally when the job is complete.
7. Move generated items to the next stage if applicable.
8. Turn internet on.
9. Confirm sync runs as "offline changes."
10. Confirm Supabase has matching rows in `production_order_details`, `production_items`, `warehouse_line_jobs`, and `production_item_stage_events`.

## Next Slice

Convert the next production stage flow the same way:

- line assignment
- stage completion
- QC pass/reject/redo
- packing temp bins
- warehouse bin updates

Each flow should update local rows first, mark rows unsynced, then rely on row-based sync rather than RPC replay.
