# Inventory Offline Phase 1 Audit

Date: 2026-06-18

## Goal

Audit the current inventory module to determine what is required to support offline mode.

## Executive Summary

The inventory module is currently mostly online-only.

Compared with production:

- there is no local inventory data source
- there is no inventory offline repository fallback
- there is no inventory snapshot sync flow
- there is no inventory write queue
- one inventory screen bypasses the repository and calls the remote data source directly

The good news:

- the feature surface is relatively small
- there is already some local schema foundation in Drift
- the current inventory module appears limited to:
  - product list
  - product variant list
  - global variant lookup
  - SKU location snapshot
  - product creation
  - variant creation with initial stock

So Phase 2 should be much smaller than production offline.

## Current Inventory Architecture

### Remote-only data source

All inventory reads and writes currently go through:

- [inventory_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/0_data/data_sources/inventory_remote_data_source.dart)

Current remote operations:

- `fetchProducts(...)`
- `fetchProductVariants(...)`
- `fetchAllProductVariants(...)`
- `fetchGlobalProductVariants()`
- `fetchSkuLocationSnapshot(...)`
- `createProduct(...)`
- `createProductVariants(...)`

### Repository is remote pass-through only

- [inventory_repository_impl.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/0_data/repositories/inventory_repository_impl.dart)

Current state:

- no local data source
- no `isOfflineMode` checks
- no local fallback on network failure
- no queued write behavior

### UI direct remote dependency

The SKU locations workspace bypasses repository/service and uses the remote data source directly:

- [inventory_workspace_screen.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/2_presentation/screens/inventory_workspace_screen.dart:7)
- [inventory_workspace_screen.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/2_presentation/screens/inventory_workspace_screen.dart:155)

This is a guaranteed offline gap.

### Service layer only covers enrollment

- [inventory_enrollment_service.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/1_domain/services/inventory_enrollment_service.dart)

It wraps:

- product fetch
- variant fetch
- global variant fetch
- product create
- variant create

But it still relies on the remote-only repository.

## Existing Local Inventory Foundation

There is a Drift table:

- [app_local_database.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/core/local/app_local_database.dart:162)

Current local table:

- `inventory_stock_entries`
  - `id`
  - `variant_id`
  - `warehouse_id`
  - `quantity_on_hand`
  - `created_at`
  - `updated_at`
  - `updated_by`

Important limitation:

- this is not enough by itself to reconstruct the current inventory UI
- the inventory UI also needs:
  - product records
  - product variant records
  - dimensional labels like color and size
  - SKU location data
  - open-bin / bulk / pick grouping context for location view

## Online-only Flows Found

### 1. Product list

Source:

- [inventory_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/0_data/data_sources/inventory_remote_data_source.dart:13)

Reads from:

- `products`
- `product_variants`

Offline status:

- not supported yet

### 2. Product variant list

Source:

- [inventory_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/0_data/data_sources/inventory_remote_data_source.dart:56)

Reads from:

- `product_variants`
- `inventory_stock`

Offline status:

- not supported yet

### 3. All warehouse variants lookup

Source:

- [inventory_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/0_data/data_sources/inventory_remote_data_source.dart:97)

Reads from:

- `inventory_stock`
- `product_variants`
- `products`

Offline status:

- not supported yet

### 4. Global variant lookup

Source:

- [inventory_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/0_data/data_sources/inventory_remote_data_source.dart:165)

Reads from:

- `product_variants`
- `products`

Offline status:

- not supported yet

### 5. SKU location snapshot

Source:

- [inventory_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/0_data/data_sources/inventory_remote_data_source.dart:201)

Reads from:

- `production_items`
- `warehouse_open_bins`
- `warehouse_bulk_entries`
- `product_variants`
- `products`

Offline status:

- not supported yet
- and the screen calls the remote source directly instead of repository/service

### 6. Create product

Source:

- [inventory_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/0_data/data_sources/inventory_remote_data_source.dart:347)

Writes to:

- `products`

Offline status:

- not supported yet
- no local queue

### 7. Create product variants and initial stock

Source:

- [inventory_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/0_data/data_sources/inventory_remote_data_source.dart:377)

Writes to:

- `product_variants`
- `inventory_stock`

Offline status:

- not supported yet
- no local queue

## UI Surfaces Affected

### Item Enrollment

- [item_enrollment_screen.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/2_presentation/screens/item_enrollment_screen.dart)

Current behavior:

- fetch products remotely
- fetch variants remotely
- create product remotely
- create variants remotely

Offline status:

- no read fallback
- no queued writes

### Inventory Workspace SKU Locations

- [inventory_workspace_screen.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/2_presentation/screens/inventory_workspace_screen.dart)

Current behavior:

- directly fetches remote snapshot

Offline status:

- fully blocked offline

## Main Gaps To Patch

### Gap 1. No local inventory data source

Needed:

- `InventoryLocalDataSource`

It should support:

- local product list
- local variant list
- local stock entries
- local SKU location snapshot or enough local inputs to build it
- local snapshot replacement
- local queued inventory actions if write support is added

### Gap 2. No repository offline logic

Needed in:

- [inventory_repository_impl.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/0_data/repositories/inventory_repository_impl.dart)

It should:

- use local data when offline
- fall back to local on remote failure
- optionally queue inventory writes

### Gap 3. Missing local schema for full inventory UI

Current local schema is insufficient for the current inventory features.

Likely needed locally:

- products
- product variants
- inventory stock
- possibly open-bin / bulk-entry location snapshot data

Some of this already exists in shared tables:

- `products`
- `product_variants`

But there is no dedicated local inventory sync logic using them yet.

### Gap 4. No inventory sync snapshot

Needed:

- online inventory snapshot fetch
- replace local inventory snapshot in Drift
- trigger on warehouse select and/or manual refresh

### Gap 5. Direct remote usage in UI

Needed:

- SKU locations screen should stop calling `InventoryRemoteDataSource` directly
- it should go through repository/service

## Risk Assessment

### Low-risk offline reads

These are good candidates for Phase 2A:

- product list
- variant list
- all-variant lookup
- global-variant lookup

Reason:

- mostly catalog + stock reads
- limited write-side coupling

### Medium-risk offline read

- SKU location snapshot

Reason:

- depends on packed/completed production inventory location state
- aggregates across multiple warehouse storage structures

Still feasible, but needs more careful local snapshot modeling.

### Medium-risk offline writes

- create product
- create variants

Reason:

- affects catalog integrity
- can be queued, but duplicate/conflict handling should be considered

Because of that, Phase 2 can either:

- support offline read first
- or support write queue with simple constraints and clear operator guidance

## Recommended Phase 2 Scope

### Phase 2A

Inventory offline reads only:

- build local data source
- add repository fallback
- sync product / variant / stock snapshot
- patch SKU locations screen to stop calling remote directly

### Phase 2B

Inventory offline writes:

- queue create product
- queue create variants + stock seed
- sync on reconnect

### Phase 2C

Inventory UX hardening:

- sync indicator
- blocking dialog for large snapshot
- explicit unsupported-action messaging

## Concrete Patch Targets

1. Add `InventoryLocalDataSource`
2. Extend `InventoryRepository` with SKU snapshot access if needed
3. Update `InventoryRepositoryImpl` to support local-first behavior
4. Register the local inventory source in [dependencies_injection.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/dependencies_injection.dart)
5. Refactor [inventory_workspace_screen.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/inventory/2_presentation/screens/inventory_workspace_screen.dart) to use repository/service instead of direct remote data source
6. Add inventory snapshot sync flow
7. Optionally add queued inventory write actions

## Phase 1 Result

Phase 1 is complete.

Conclusion:

- inventory offline support is not implemented yet in any substantial way
- current inventory is mostly remote-only
- there is enough schema foundation to start, but it still needs a real local data source and sync strategy
- the fastest valuable next step is `Phase 2A`: offline inventory reads
