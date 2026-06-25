# Offline Production Phase 3 Report

## Summary

Phase 3 has been started and the highest-value production sync improvements are now in the app:

- automatic production queue replay
- live sync-state tracking in session state
- operator-visible sync status in the account menu

This moves the production offline flow from manual-only replay toward a background sync model.

## Implemented

### 1. Background Production Sync Coordinator

Added a production sync coordinator that:

- watches connectivity changes
- watches local production refresh signals
- checks for queued production actions
- automatically replays them when the app has connectivity and a live Supabase session

This means queued production actions no longer depend only on tapping `Sync Device`.

### 2. Sync State In App Session

Added production sync state to `AppSessionController`:

- syncing / idle state
- pending action count
- failed action count
- latest sync message

This gives the UI one place to reflect queue health.

### 3. Operator Sync Visibility

Updated the profile/session area so operators can see sync health:

- spinner in the avatar while production sync is running
- small status dot when there are pending or failed actions
- `Sync Status` menu entry
- sync status sheet that shows pending/failed queue items and server errors

### 4. Repository Trigger For Auto Sync

Local-first production mutations now notify the shared session controller after queueing.

That gives the background coordinator an immediate signal to evaluate replay, even when internet was already available.

## Files Changed

- [pubspec.yaml](/Users/itdev-mac02/Desktop/UA/production_inventory_system/pubspec.yaml:1)
- [app.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/app/app.dart:1)
- [app_session_controller.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/app/state/app_session_controller.dart:1)
- [session_action_bar.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/app/widgets/session_action_bar.dart:1)
- [dependencies_injection.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/dependencies_injection.dart:1)
- [production_sync_coordinator.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/1_domain/services/production_sync_coordinator.dart:1)
- [production_sync_queue_entry.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/models/production_sync_queue_entry.dart:1)
- [production_order_local_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/data_sources/production_order_local_data_source.dart:1)
- [production_order_repository.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/1_domain/repositories/production_order_repository.dart:1)
- [production_order_repository_impl.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/0_data/repositories/production_order_repository_impl.dart:1)
- [production_order_service.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/production/1_domain/services/production_order_service.dart:1)

## Verification

Completed:

- ran `flutter pub get`
- ran `dart format` on touched files
- ran `flutter analyze` on the Phase 3 implementation scope

Result:

- no analyzer issues in the Phase 3 changes

## Notes

This Phase 3 pass focuses on automatic replay and visibility.

Still reasonable next improvements:

- retry/discard actions directly from the sync status sheet
- normalized conflict codes instead of raw RPC error text
- incremental snapshot refresh after sync instead of always broad refresh
