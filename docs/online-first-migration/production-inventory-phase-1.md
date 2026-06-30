# Production and Inventory Online-First Migration Phase 1

## Scope

This note covers the first online-first migration slice for:

- `lib/features/inventory`
- `lib/features/production`
- shared session, router, and sync behavior that currently assumes broad offline mode

The goal of this phase is to make remote data the default source of truth for `inventory` and `production`, while keeping local storage as cache and degraded-read fallback only.

## Current Audit Summary

### Session and routing

- `lib/app/state/app_session_controller.dart` stores a broad `isOfflineMode` flag and several parts of the app use it as a general behavior switch.
- `lib/features/auth/1_domain/services/auth_post_login_service.dart` restores cached offline sessions and sets `isOfflineMode = true`.
- `lib/core/rbac/route_access_service.dart` and `lib/app/config/app_router.dart` treat offline mode as a broad fallback path for authorization and route checks.
- `lib/features/production/1_domain/services/production_sync_coordinator.dart` flips the session into offline mode directly from device connectivity changes, which is weaker than actual backend reachability.

### Inventory

- `lib/features/inventory/0_data/repositories/inventory_repository_impl.dart` is mostly local-first today.
- `fetchProducts`, `fetchProductVariants`, `fetchAllProductVariants`, and `fetchGlobalProductVariants` read only from local cache.
- `fetchSkuLocationSnapshot` prefers local data when local data exists or the session is in offline mode.
- `lib/features/inventory/0_data/data_sources/inventory_local_data_source.dart` already has cache helpers that can support online-first reads cleanly.
- `lib/features/inventory/2_presentation/screens/inventory_workspace_screen.dart` only shows loading or generic error state and does not distinguish live versus stale cached data.
- `lib/features/inventory/2_presentation/screens/item_enrollment_screen.dart` also treats reads as plain success/failure and does not surface stale-cache state.

### Production

- `lib/features/production/0_data/repositories/production_order_repository_impl.dart` mixes local-first reads, remote reads with local fallback, and many queued local writes.
- Read paths such as `fetchProductionOrdersWithDetails`, `fetchProductionStageBoardSummary`, `fetchProductionItemStageSummaries`, `fetchWarehouseLinesForStage`, and `getStageQueue` currently fall back to local data, but they do not consistently expose whether the data is live or stale.
- The repository already has `syncOfflineSnapshot(...)`, which can fetch a remote production snapshot and refresh local cache through `ProductionOrderLocalDataSource.replaceOfflineSnapshot(...)`.
- Many production writes still queue into local storage first and rely on manual/device sync. This is the main offline-first behavior that must be reduced in this phase.
- `lib/features/production/2_presentation/bloc/production_order_list_state.dart`, `production_stage_workspace_state.dart`, and `production_workspace_screen.dart` currently do not model live versus cached data separately.

### Sync

- `lib/app/services/device_sync_service.dart` still acts as both upload path and warehouse snapshot refresh path.
- `lib/app/widgets/session_action_bar.dart` and `lib/app/screens/mobile_sync_status_screen.dart` still present sync as a major workflow instead of a recovery/cache refresh tool.

## Phase 1 Implementation Plan

1. Introduce a more precise session backend-access model and feature read-status model so the app can represent:
   - live backend access
   - degraded cached read-only access
   - explicit no-data error
2. Replace inventory local-first reads with remote-first reads that:
   - fetch remote first
   - refresh local cache on success
   - fall back to cached local data only when remote fails
   - throw explicit errors when remote fails and cache is empty
3. Update inventory UI to show:
   - live data state
   - stale cached warning state
   - explicit error state when neither remote nor cache is available
4. Convert core production reads to remote-first and reuse the existing production snapshot refresh path to keep cache usable for degraded reads.
5. Update production screens and bloc state to surface live versus stale cached data.
6. Block degraded/offline writes for inventory and production, and switch queue-based production writes to direct remote mutations where remote methods already exist.
7. Keep manual sync visible only as a recovery/cache refresh tool for this phase.

## Notes

- This phase intentionally does not preserve old offline-first behavior as the default.
- Cached session restore remains allowed for read-only degraded access.
- If additional production mutation paths still lack a remote implementation after this slice, they should fail fast instead of silently queueing offline.
