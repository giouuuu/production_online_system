# Inventory Operations Offline Phase 1 Audit

Date: 2026-06-18

## Scope

This audit intentionally excludes:

- product creation
- variant creation
- catalog enrollment

This audit only covers operational inventory flows:

- inventory in bins
- SKU location visibility
- open-bin / bulk / pick-zone operations
- inventory movement visibility

## Executive Summary

The real operational inventory surface is split across three areas:

1. inventory location visibility
2. warehouse storage zone actions
3. transfer / movement history

Current offline status:

- SKU location visibility: partially patched for local read fallback
- warehouse storage zone actions: still fully remote-only
- inventory movement history: still fully remote-only

So the next offline work should focus on:

- storage zone read snapshot
- storage zone action queue
- transfer/movement local cache and read fallback

## Actual Operational Modules

### 1. Inventory SKU Locations

Screen:

- [inventory_workspace_screen.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/2_presentation/screens/inventory_workspace_screen.dart)

Current purpose:

- view finished inventory by SKU
- inspect where finished units are sitting
- split by:
  - open bin
  - bulk
  - pick

Current data source:

- repository/service path now exists
- remote source still derives this from:
  - `production_items`
  - `warehouse_open_bins`
  - `warehouse_bulk_entries`
  - `product_variants`
  - `products`

Offline state:

- local fallback exists now
- but local warehouse bin/group metadata is not mirrored yet
- current offline labels are approximate, not warehouse-structure-accurate

### 2. Warehouse Storage Zone Operations

Primary source:

- [warehouse_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart:342)

Current reads:

- `fetchStorageZoneGroups(...)`
  - loads:
    - `warehouse_open_bin_groups`
    - `warehouse_open_bins`
    - `warehouse_bulk_entries`
    - variant labels

Current writes:

- `updateStorageBin(...)`
- `assignPickZoneVariant(...)`
- `moveOpenBinToBulkZone(...)`
- `replenishPickZoneFromBulk(...)`
- `manualAddProductionItems(...)`
- `manualAddBulkEntries(...)`

These are the real operational inventory actions.

Offline state:

- no local data source for warehouse storage zones
- no offline cache of zone groups/bins/bulk entries
- no queued write support
- therefore the warehouse storage zone screens are still online-only

### 3. Inventory Movement History

Screen:

- [inventory_movements_screen.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/transfer/2_presentation/screens/inventory_movements_screen.dart)

Back-end service path:

- `TransferService`
- `TransferRepository`
- `TransferRemoteDataSource`

Current role:

- shows movement history such as transfer in/out

Offline state:

- appears remote-only
- no local cache
- no local movement snapshot

## Current Operational Gaps

### Gap 1. No local warehouse storage dataset

What is missing locally:

- zone groups
- bins
- bulk entries
- current occupancy/variant assignment state

Without this, true offline inventory-in-bins behavior is incomplete.

### Gap 2. No local storage action queue

The warehouse operations below still need remote RPCs:

- move open bin to bulk zone
- replenish pick zone from bulk
- manual add production items
- manual add bulk entries
- assign pick-zone variant
- update bin capacity/note

These need local-first queueing if you want them usable offline.

### Gap 3. No local transfer/movement cache

Inventory movement history still needs:

- local snapshot table(s)
- repository fallback
- optional write queue if transfer creation/update should work offline

### Gap 4. Inventory local read support is still incomplete

We already added local-first reads for:

- product labels
- variant labels
- stock lookup
- SKU location summary

But warehouse structural inventory data is still missing locally.

## Risk Ranking

### Low-risk offline reads

- storage zone group read cache
- bin read cache
- bulk entry read cache
- transfer history read cache

These are good next candidates because they are read-side.

### Medium-risk offline writes

- update bin note / capacity
- assign pick-zone variant

These are localized actions with narrower blast radius.

### Higher-risk offline writes

- move open bin to bulk zone
- replenish pick zone from bulk
- manual add production items
- manual add bulk entries

Reason:

- they mutate warehouse inventory placement/state
- they can conflict with other devices or stale bin state

That said, your single-tablet offline rule reduces operational conflict risk.

## Recommended Phase 2B Scope

For the narrowed operational inventory roadmap:

### Phase 2B. Warehouse storage read snapshot

Add local support for:

- zone groups
- bins
- bulk entries

Patch:

- local warehouse data source or local inventory-operations data source
- repository fallback for storage zone reads

### Phase 2C. Movement history offline reads

Add:

- local transfer/movement cache
- repository fallback for movement history screen

### Phase 2D. Offline queue for storage actions

Queue local-first actions for:

- assign pick-zone variant
- manual add production items
- manual add bulk entries
- move open bin to bulk zone
- replenish pick zone from bulk

## Concrete Patch Targets

### Read-side

- [warehouse_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart)
- warehouse storage zone repository/service path
- [inventory_movements_screen.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/transfer/2_presentation/screens/inventory_movements_screen.dart)
- transfer repository/data source

### Write-side

- `warehouse_update_open_bin`
- `warehouse_assign_pick_zone_variant`
- `warehouse_move_open_bin_to_bulk_zone`
- `warehouse_replenish_pick_zone_from_bulk`
- `warehouse_manual_add_production_items`
- `warehouse_manual_add_bulk_entries`

## Phase 1 Result

Phase 1 for operational inventory is complete.

Conclusion:

- the important offline inventory work is not in product enrollment
- it is in warehouse storage zone data and transfer/movement history
- SKU location visibility has started moving toward offline support
- the next meaningful implementation step is warehouse storage read caching and fallback
