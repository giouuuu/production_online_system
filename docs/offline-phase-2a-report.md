# Offline Production Phase 2A Report

## Summary

Phase 2A has been implemented for the production module.

The app now caches a warehouse-scoped production snapshot in Drift and can read core production data from local storage when Supabase is unavailable or when the session is already in offline mode.

## Implemented

### 1. Local Production Snapshot Store

Added a dedicated local production data source:

- `lib/features/production/0_data/data_sources/production_order_local_data_source.dart`

This data source can:

- store synced production orders, details, items, warehouse lines, stage metadata, and display data
- rebuild production order list data from Drift
- rebuild stage workspace data from Drift
- rebuild detail item lists from Drift
- derive stage counters from local `production_items`

### 2. Warehouse Snapshot Sync

Added a production offline snapshot sync path to the repository/service layer.

When a warehouse is selected online, the app now attempts to preload:

- production orders with details
- production items for all synced details
- warehouse line metadata

The snapshot is saved with a sync checkpoint keyed as:

- `production_phase_2a_snapshot`

### 3. Offline Read Fallbacks

Production repository reads now fall back to Drift when:

- the session is already marked offline
- the remote fetch fails

This fallback now covers:

- production order list
- production order by id
- stage workspace summary
- detail item fetch
- production item stage summary
- warehouse line lookups
- stage queue reconstruction

### 4. Local Schema Upgrade

Drift schema was upgraded to support stage-aware warehouse line reconstruction offline.

Change:

- added `productionStageId` to `warehouse_lines`

## Files Changed

- [app_local_database.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/core/local/app_local_database.dart:1)
- [production_order_local_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_local_data_source.dart:1)
- [production_order_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_remote_data_source.dart:1)
- [production_order_repository_impl.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/repositories/production_order_repository_impl.dart:1)
- [production_order_repository.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/1_domain/repositories/production_order_repository.dart:1)
- [production_order_service.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/1_domain/services/production_order_service.dart:1)
- [auth_post_login_service.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/auth/1_domain/services/auth_post_login_service.dart:1)
- [dependencies_injection.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/dependencies_injection.dart:1)

## Verification

Completed:

- regenerated Drift code with `build_runner`
- ran `flutter analyze` on the touched production/auth/local-db files

Result:

- no analyzer errors in the Phase 2A implementation

Note:

- there are still pre-existing non-blocking analyzer findings in `stage_workspace_row_actions.dart`
- those were not introduced by Phase 2A

## Current Limitations

Phase 2A is intentionally read-only offline.

Not included yet:

- offline queue for production mutations
- replay of queued actions to Supabase
- conflict handling between devices

## Recommended Next Step

Start Phase 2B:

- add a local production action queue
- save mutations locally while offline
- replay them to Supabase when connectivity returns
