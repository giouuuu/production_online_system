# Production Items Phase 1 Audit

Date: 2026-06-18

## Goal

Audit the dependency surface of `public.production_items` before altering or removing columns in Supabase.

## Executive Summary

`production_items` is not just a storage table. It is currently the runtime source of truth for all post-cutting production stages, packing/bin workflows, rejection/redo/hold flows, stage summaries, and the offline Drift mirror.

Because of that, changing the table directly will affect:

- stage workspace RPCs
- production item stage summary view
- packing bin transfer logic
- Flutter remote item mapping
- Flutter offline snapshot storage
- offline queue action replay

The riskiest columns are not the IDs themselves. The riskiest columns are the denormalized runtime columns that drive stage state and UI behavior:

- `current_stage_id`
- `current_stage_code`
- `current_stage_name`
- `warehouse_line_id`
- `status`
- `is_hold`
- `hold_reason`
- `is_redo`
- `is_stain`
- `open_bin_id`
- `bulk_entry_id`

## Current Dependency Map

### 1. SQL objects that read or write `production_items`

High impact:

- [20260617022634_production_stage_workspace_summary_rpc.sql](/Users/itdev-mac02/Desktop/UA/production_inventory_system/supabase/migrations/20260617022634_production_stage_workspace_summary_rpc.sql:219)
  - item-based stage workspace summary for Embroidery, Sewing, QC, and Packing
  - depends on:
    - `production_order_detail_id`
    - `warehouse_id`
    - `current_stage_code`
    - `current_stage_name`
    - `warehouse_line_id`
    - `is_hold`
    - `is_stain`
    - `status`

- [20260617110000_add_production_item_stage_summary_view.sql](/Users/itdev-mac02/Desktop/UA/production_inventory_system/supabase/migrations/20260617110000_add_production_item_stage_summary_view.sql:192)
  - aggregates per-detail counts by stage
  - powers dashboard/sidebar summary counts and newer workspace summary behavior
  - depends on:
    - `production_order_detail_id`
    - `production_order_id`
    - `warehouse_id`
    - `current_stage_code`
    - `current_stage_name`
    - `warehouse_line_id`
    - `is_hold`
    - `is_stain`
    - `status`

- [20260511120000_fix_warehouse_move_open_bin_to_bulk_zone_uuid_aggregate.sql](/Users/itdev-mac02/Desktop/UA/production_inventory_system/supabase/migrations/20260511120000_fix_warehouse_move_open_bin_to_bulk_zone_uuid_aggregate.sql:148)
  - packing transfer flow updates item bin placement
  - depends on:
    - `open_bin_id`
    - `bulk_entry_id`
    - `production_order_detail_id`
    - likely variant/detail grouping assumptions

### 2. Flutter remote model contract

Primary item model:

- [production_unit_item.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/models/production_unit_item.dart:1)

The app currently expects these fields from Supabase item reads:

- `id`
- `production_order_detail_id`
- `unit_number`
- `serial_code`
- `status`
- `is_hold`
- `hold_reason`
- `current_stage_id`
- `current_stage_code`
- `current_stage_name`
- `warehouse_line_id`
- `is_stain`
- `is_redo`
- `open_bin_id`
- `bulk_entry_id`

If any of those fields disappear or are renamed, item modal loading and stage behavior will break unless every RPC and mapping is updated together.

### 3. Direct remote reads against `production_items`

- [production_order_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_remote_data_source.dart:252)
  - `production_get_order_detail_items` maps Supabase rows into `ProductionUnitItem`

- [production_order_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_remote_data_source.dart:1081)
  - direct `.from('production_items').select('production_order_detail_id')`
  - used to count generated items by detail

- [production_order_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_remote_data_source.dart:365)
  - reads `production_item_stage_summary`
  - indirect dependency on `production_items`

### 4. Offline Drift mirror depends on almost the same shape

Local table:

- [app_local_database.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/core/local/app_local_database.dart:262)

Mirrored local columns include:

- `productionOrderId`
- `productionOrderDetailId`
- `productVariantId`
- `unitNumber`
- `currentStageId`
- `currentStageCode`
- `currentStageName`
- `warehouseLineId`
- `status`
- `isHold`
- `holdReason`
- `heldAt`
- `completedAt`
- `warehouseId`
- `currentStageSortOrder`
- `serialCode`
- `isRedo`
- `redoCount`
- `lastQcResult`
- `rejectedAt`
- `openBinId`
- `packedIntoOpenBinAt`
- `bulkEntryId`
- `isStain`
- `stainReason`
- `stainTaggedAt`

Snapshot import path:

- [production_order_local_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_local_data_source.dart:118)

This means even if Supabase is simplified, local storage and offline replay still currently assume a rich item record.

### 5. Offline actions mutate `production_items` heavily

Key local-first mutations:

- [queueCompleteOrderLinesStage](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_local_data_source.dart:1336)
  - writes `status`, `currentStageCode`, `currentStageName`, `warehouseLineId`

- [queueAssignWarehouseLine](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_local_data_source.dart:1463)
  - writes `warehouseLineId`

- [queueHoldProductionItem](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_local_data_source.dart:1538)
  - writes `isHold`, `holdReason`, `heldAt`

- [queueSendProductionItemToStain](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_local_data_source.dart:1575)
  - writes `isStain`, `stainReason`, `stainTaggedAt`, `status`

- [queueInspectProductionQcItem](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_local_data_source.dart:1613)
  - writes `isRedo`, `status`, `currentStageId`, `currentStageCode`, `currentStageName`, `lastQcResult`

- [queueCompleteRedoProductionItem](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_local_data_source.dart:1671)
  - writes `isRedo`, `status`, `currentStageId`, `currentStageCode`, `currentStageName`

- [queueRejectProductionStageItem](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_local_data_source.dart:1709)
  - writes `status`, `rejectedAt`

- [queueResolveHeldItem](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_local_data_source.dart:1822)
  - writes `isHold`, `holdReason`, `heldAt`, `status`, `rejectedAt`

- [queuePackProductionItemIntoOpenBin](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_local_data_source.dart:1872)
  - writes `openBinId`, `packedIntoOpenBinAt`, `status`, `currentStageCode`, `currentStageName`

This confirms the current architecture treats `production_items` as a workflow state machine, not just a unit table.

## Column Risk Classification

### Critical runtime columns

Removing or normalizing these too early will break SQL, UI, and offline flow:

- `current_stage_id`
- `current_stage_code`
- `current_stage_name`
- `warehouse_line_id`
- `status`

Reason:

- they drive stage routing, queue membership, working-line detection, and next-step behavior

### Critical issue-state columns

- `is_hold`
- `hold_reason`
- `is_redo`
- `is_stain`

Reason:

- they drive issue tabs, filters, counters, and action availability

### Critical packing-location columns

- `open_bin_id`
- `bulk_entry_id`

Reason:

- they power packing temp bin/open bin/bulk transfer flows

### Moderate-risk identity/display columns

- `serial_code`
- `unit_number`

Reason:

- strongly used in UI selection and item lookup
- probably not redundant even if they feel simpler

### Lower-risk audit/history columns

Potentially easier to move later if a history/event model replaces them:

- `held_at`
- `completed_at`
- `rejected_at`
- `packed_into_open_bin_at`
- `stain_tagged_at`
- `redo_count`
- `last_qc_result`
- `created_at`
- `updated_at`
- `created_by`

These are still used locally, but they are more likely to be replaceable after compatibility work.

## What Looks Redundant

The most likely redundancy candidates are:

- `current_stage_code` and `current_stage_name`
  - both represent the same conceptual thing
  - but both are actively consumed today

- item timestamps spread across many action-specific columns
  - could eventually move to an event/history table

- some denormalized display/audit fields in local storage
  - but not safe to remove yet because offline logic depends on them

## What Does Not Look Safe To Remove First

Do not drop these first:

- `current_stage_code`
- `current_stage_name`
- `warehouse_line_id`
- `status`
- `is_hold`
- `is_redo`
- `is_stain`
- `open_bin_id`
- `bulk_entry_id`

## Recommended Refactor Strategy

### Phase 2

Create a compatibility view instead of altering the table first.

Suggested direction:

- keep `production_items` as the write table
- create a new read view such as:
  - `production_item_runtime_view`
  - or `production_item_display_view`

Use that view to present the future cleaned shape while leaving old columns intact underneath.

### Phase 3

Move SQL readers first:

- `production_get_order_detail_items`
- `production_item_stage_summary`
- stage workspace RPCs
- packing/bin summary RPCs

### Phase 4

Move Flutter readers:

- `ProductionUnitItem`
- remote data source mapping
- local snapshot import/export
- local queue replay assumptions

### Phase 5

Only after no active SQL/Dart code reads the old columns:

- add migration to backfill the new structure
- cut over RPCs
- remove dead columns

## Recommendation

Do not alter `production_items` destructively yet.

The safest next step is:

1. define your target cleaned schema
2. create a compatibility view for reads
3. migrate RPCs/view logic onto that compatibility layer
4. then remove columns in a later migration

## Phase 1 Result

Phase 1 is complete.

Conclusion:

- `production_items` is a high-coupling table
- it is safe to refactor, but not safe to shrink directly
- a compatibility-view strategy is strongly recommended before any column removal
