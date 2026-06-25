# Inventory Offline Phase 2A Report

## Scope

This phase adds offline read support for warehouse storage data used by:

- warehouse storage zone screens
- packing temp-bin to open-bin picker
- warehouse dashboard zone-group section

It does **not** add offline write sync yet for warehouse storage mutations.

## Implemented

### Local cache tables

Added new Drift tables in `app_local_database`:

- `warehouse_storage_zone_groups`
- `warehouse_storage_bins`
- `warehouse_bulk_entries`

Schema version is now `8`.

### Local warehouse storage data source

Added:

- `lib/features/warehouse/0_data/data_sources/warehouse_local_data_source.dart`

This reconstructs:

- zone groups
- bins
- bulk entries
- occupancy counts
- variant display labels from local `product_variants`

### Offline-aware storage service

Added:

- `lib/features/warehouse/1_domain/services/warehouse_storage_service.dart`

Behavior:

- if app is offline: read from Drift
- if app is online: fetch from Supabase, cache locally, then return
- if remote fetch fails: fall back to Drift

### UI/read-path changes

Updated:

- `warehouse_storage_zone_screen.dart`
- `warehouse_dashboard_screen.dart`
- `stage_workspace_row_actions.dart`

These now use `WarehouseStorageService` for storage-zone reads instead of calling Supabase directly.

## Result

If storage zone data was loaded at least once while online, the app can now reopen that storage data while offline for:

- Open Bin
- Pick Zone
- Bulk Zone

The packing flow that needs open-bin selection can also reuse the cached open-bin list offline.

## Current limitation

Warehouse storage **write** actions still require online Supabase calls:

- edit bin
- assign pick-zone variant
- move open bin to bulk
- replenish from bulk
- manual add

So this phase is read/cache only.

## Verification

Completed:

- Drift codegen via `dart run build_runner build --delete-conflicting-outputs`
- static check via `flutter analyze`

Current analyzer output is limited to existing non-blocking lints/warnings outside this patch.

## Suggested test

1. Open warehouse storage screens while online.
2. Open packing temp-bin transfer dialog while online.
3. Turn internet off.
4. Reopen:
   - storage zones
   - warehouse dashboard
   - packing temp-bin open-bin picker
5. Confirm cached groups/bins still appear.

## Next phase

Recommended next step:

- Phase 2B: queue offline warehouse storage actions locally, then sync them when internet returns
