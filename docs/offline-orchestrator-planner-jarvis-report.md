# Offline Orchestrator Planner-Jarvis Report

## Date

2026-06-21

## Objective

Use the Planner and Jarvis workflow to start converting remaining remote-dependent screens toward a full offline-first implementation.

## Planner Outcome

Planner split the remaining work into two groups:

- Screens that can be made offline-first now using existing local tables and cached data
- Screens that still need new local schema, cache layers, or queue support

### Safe now with existing local data

- `lib/features/stain/2_presentation/screens/stain_workspace_screen.dart`
- `lib/features/production/2_presentation/screens/production_workspace_screen.dart`
- `lib/features/warehouse/2_presentation/screens/warehouse_dashboard_screen.dart`
- QC return-stage lookup in `lib/features/production/2_presentation/screens/stage_workspace/stage_workspace_row_actions.dart`

### Still needs new local schema or queue work

- Transfer screens
- Admin users and admin roles screens
- Auth warehouse selection device-assignment behavior
- Item enrollment writes

## Jarvis Implementation Slice Completed

This pass focused on the first safe slice only.

### New local-first services and data sources

- Added `lib/features/warehouse/0_data/data_sources/warehouse_dashboard_local_data_source.dart`
- Added `lib/features/warehouse/1_domain/services/warehouse_dashboard_service.dart`
- Added `lib/features/stain/0_data/data_sources/stain_local_data_source.dart`
- Added `lib/features/stain/1_domain/services/stain_service.dart`

### Screens updated

- Updated `lib/features/warehouse/2_presentation/screens/warehouse_dashboard_screen.dart`
- Updated `lib/features/production/2_presentation/screens/production_workspace_screen.dart`
- Updated `lib/features/stain/2_presentation/screens/stain_workspace_screen.dart`
- Updated `lib/features/production/2_presentation/screens/production_stage_workspace_screen.dart`
- Updated dependency wiring in `lib/dependencies_injection.dart`

## What Changed

### Warehouse dashboard

- Reads now go through a local-first dashboard service instead of relying only on direct remote calls
- Cached warehouse lines, line jobs, stage options, and simple warehouse metrics can now be used when offline or when remote fetch fails
- Admin create/update/delete actions for warehouse lines and storage groups remain remote-only, but are now explicitly blocked offline instead of failing late

### Production dashboard

- The production overview screen now uses the warehouse dashboard service for warehouse lines and line jobs
- Production order and stage summary reads continue to use existing local-first production services

### Stain workspace

- The stain screen no longer depends directly on `StainRemoteDataSource`
- Offline stain items are derived from cached production item state already stored in Drift

### Stage return lookup

- QC return-stage options now use the cached warehouse stage source through the shared dashboard service path

## Current Status

### Completed in this slice

- Local-first reads for the main warehouse dashboard
- Local-first reads for the production dashboard line/job sections
- Local-first stain workspace
- Offline-safe stage option lookup
- Explicit offline blocking for unsupported warehouse admin writes

## Transfer Offline Read Slice Completed

This pass used Planner first and then Jarvis again for the transfer feature.

### Planner outcome

Planner recommended a read-only offline cache first, before any transfer outbox or queued mutations.

The transfer cache now supports:

- transfer list
- transfer detail
- inventory movement history

### New transfer offline layer

- Added transfer cache tables in `lib/core/local/app_local_database.dart`
- Added `lib/features/transfer/0_data/data_sources/transfer_local_data_source.dart`
- Updated transfer repository and service wiring to use local-first or local-fallback reads
- Updated transfer screens to distinguish cold-cache offline states from real empty or not-found states

### Transfer behavior now

- Offline transfer reads come from local cache only
- Online reads refresh remote data, cache it, then return local-shaped data
- Transfer mutations still remain online-only
- Offline mutation attempts now fail fast with explicit reconnect messaging

### Important safety fix applied

The transfer cache was tightened so UI filters do not poison the offline cache.

- Online transfer list refresh now caches a canonical warehouse snapshot, then applies filters locally
- Online movement refresh now caches the full warehouse movement slice, then applies filters locally

The transfer cache was also tightened to avoid shared-device leakage between accounts.

- Transfer cache ownership is tied to the currently refreshed account through sync metadata
- If a different account becomes the transfer cache owner, the old transfer cache is cleared before new transfer data is written

### Not completed yet

- Transfer offline mutations and outbox queue
- Offline admin user/role management
- Offline warehouse-device assignment selection
- Offline item enrollment writes and queueing

## Risks And Limitations

- Warehouse dashboard local snapshot metrics use cached local warehouse data only, so notification count and device count remain degraded offline
- If a warehouse has never been synced locally, the new offline paths can still show an unavailable or empty cached-data state
- This slice intentionally does not queue warehouse line or storage-group admin mutations
- Transfer offline support currently covers reads only, not create/update/approve/cancel/in-transit/receive flows
- Transfer cache ownership is single-account-at-a-time on one device; this is a deliberate safety tradeoff until a full account-scoped transfer schema is introduced

## Verification Status

Static wiring was checked by code inspection.

I could not run:

- `dart analyze`
- `flutter analyze`
- automated tests

Reason:

- `dart` and `flutter` are not installed in the current shell environment

Jarvis reported targeted verification from its implementation branch for the transfer slice:

- `dart analyze lib/features/transfer lib/core/local/app_local_database.dart lib/dependencies_injection.dart test/features/transfer/transfer_local_data_source_test.dart`
- `flutter test test/features/transfer/transfer_local_data_source_test.dart`

I was not able to rerun those commands directly in this shell because the local environment here still does not expose `dart` or `flutter` on `PATH`.

## Recommended Next Slice

1. Build offline read cache for transfer list, transfer detail, and movement history
2. Add transfer outbox or queue only after read cache is stable
3. Decide whether admin screens truly need offline support or should stay online-only with explicit messaging
4. Add cold-cache UI states and tests for newly converted dashboard and stain flows
