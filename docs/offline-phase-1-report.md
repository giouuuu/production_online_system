# Offline Phase 1 Report

Date: 2026-06-17

## Goal

Phase 1 focused on the offline session foundation:

- restore a previously used account without a live Supabase session
- keep a cached warehouse and permission snapshot locally
- allow switching back to a cached account from the entry screen
- show clear offline state in the app shell

This phase does **not** add offline write sync yet. It prepares the app for that later work.

## What Was Implemented

### 1. Local offline session cache in Drift

Added new local tables in [lib/core/local/app_local_database.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/core/local/app_local_database.dart:1):

- `cached_accounts`
- `cached_warehouses`
- `cached_route_access`
- `sync_checkpoints`

These tables store the minimum Phase 1 snapshot needed to reopen the app offline:

- account profile
- selected warehouse
- available warehouses
- route access for the selected warehouse
- last sync timestamp

Schema version was bumped from `2` to `3`, and Drift codegen was regenerated.

### 2. Local auth snapshot orchestration

Extended [lib/features/auth/0_data/data_sources/auth_local_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/auth/0_data/data_sources/auth_local_data_source.dart:1) to:

- save offline session snapshots
- list cached offline-capable accounts
- load the latest cached account snapshot
- load a specific cached account snapshot

Added supporting models:

- [lib/features/auth/0_data/models/offline_cached_account_summary.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/auth/0_data/models/offline_cached_account_summary.dart:1)
- [lib/features/auth/0_data/models/offline_session_snapshot.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/auth/0_data/models/offline_session_snapshot.dart:1)

### 3. Offline restore in auth/session service

Updated [lib/features/auth/1_domain/services/auth_post_login_service.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/auth/1_domain/services/auth_post_login_service.dart:1) so that it now:

- caches profile and warehouse snapshots after successful online session work
- falls back to the latest cached account snapshot when live session recovery fails
- supports explicit offline restore of a selected cached account
- keeps the offline snapshot updated after:
  - profile completion
  - warehouse fetch
  - warehouse select
  - route access refresh

Also hardened sign-out so the local app session still clears even if remote sign-out fails.

### 4. Session state now tracks offline mode

Extended [lib/app/state/app_session_controller.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/app/state/app_session_controller.dart:1) with:

- `activeAccountId`
- `isOfflineMode`
- `lastSyncAt`

This gives the UI and router enough state to know whether the app is running from a cached snapshot.

### 5. Router offline behavior

Updated [lib/app/config/app_router.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/app/config/app_router.dart:1) so protected routes no longer force a live permission refresh when the app is already in offline mode.

Behavior now:

- cached route access is trusted while offline
- cached allowed routes are used for redirects while offline
- admin route guard checks the cached permission snapshot before trying a live RPC

### 6. Offline status banner

Updated [lib/app/app.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/app/app.dart:1) to show a visible offline banner when a cached session is active.

Banner includes:

- offline mode state
- last sync timestamp when available

### 7. Offline account picker on the entry screen

Updated [lib/features/auth/2_presentation/screens/auth_entry_screen.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/auth/2_presentation/screens/auth_entry_screen.dart:1).

New behavior:

- the entry screen now lists cached offline-capable accounts
- each cached account can restore directly into its last known session snapshot
- accounts with no selected warehouse snapshot are shown but disabled

This gives “Switch Account” a real offline landing point instead of forcing a live login every time.

### 8. Supporting test updates

Updated:

- [test/app/app_test.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/test/app/app_test.dart:1)
- [test/main_test.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/test/main_test.dart:1)

The widget tests now register a primed `AppSessionController` instead of relying on the old app bootstrap assumptions.

## User-Facing Result

After this phase:

- a previously used account can reopen the app from cached data
- the app can remember the last selected warehouse and route access snapshot
- the login screen can show cached accounts for offline restore
- the shell clearly indicates when the app is running from offline state

## Current Limitations

Phase 1 intentionally does **not** include:

- offline write queue
- data sync replay after reconnect
- conflict resolution UI
- read-through local repositories for all feature screens
- first-time offline login
- secure offline re-auth with PIN or biometrics

Important limitation:

- offline account restore only works for accounts that have already signed in successfully and already cached a usable warehouse snapshot on this device

## Verification

Completed:

- `dart run build_runner build --delete-conflicting-outputs`
- `dart format` on changed files
- `flutter analyze`

`flutter analyze` still reports 5 existing repo issues outside this Phase 1 work:

- `lib/features/production/2_presentation/screens/stage_workspace/stage_workspace_row_actions.dart`
- `lib/features/transfer/2_presentation/screens/transfer_detail_screen.dart`
- `lib/features/warehouse/2_presentation/screens/warehouse_dashboard_screen.dart`

Test status:

- `flutter test` was run once and exposed outdated widget test assumptions
- those app tests were updated
- a final rerun of `flutter test` was attempted but the approval gate for unsandboxed Flutter test execution was declined, so I could not complete the second verification pass

## Recommended Next Phase

Phase 2 should make feature data read reliably from local storage first:

1. inventory read cache
2. production read cache
3. warehouse read cache
4. transfer read cache
5. per-screen stale-data labels and last-sync indicators

After that, Phase 3 can introduce the outbox and sync replay for offline writes.
