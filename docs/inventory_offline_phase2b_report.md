# Inventory Offline Phase 2B Report

## Scope

This phase finishes the warehouse-storage side of offline inventory by adding:

- local optimistic updates for warehouse storage actions
- queued offline sync for those actions
- automatic replay when internet returns
- cache warmup during warehouse selection

## Implemented

### Offline queue for warehouse storage actions

The following actions now work in offline mode by saving locally first:

- update storage bin
- assign pick-zone variant
- move open bin to bulk zone
- replenish pick zone from bulk
- manual add production items
- manual add bulk entries

These actions are stored in the existing local sync queue and replay automatically later.

### Local optimistic state updates

When the user performs one of the actions above while offline:

- the local Drift cache is updated immediately
- the screen refreshes from local cache
- the action is added to the sync queue

This prevents the UI from looking frozen or unchanged while offline.

### Auto sync on reconnect

The existing sync coordinator now also flushes queued warehouse storage actions.

Result:

- when internet returns, queued warehouse actions sync automatically
- inventory refresh is triggered after successful sync

### Warehouse login/selection warmup

When a warehouse is selected online, the app now preloads:

- production offline snapshot
- global inventory variants
- warehouse storage zone data

This makes offline inventory much more ready immediately after login.

## Updated files

Main changes:

- `lib/features/warehouse/0_data/data_sources/warehouse_local_data_source.dart`
- `lib/features/warehouse/1_domain/services/warehouse_storage_service.dart`
- `lib/features/warehouse/2_presentation/screens/warehouse_storage_zone_screen.dart`
- `lib/features/production/1_domain/services/production_sync_coordinator.dart`
- `lib/features/auth/1_domain/services/auth_post_login_service.dart`
- `lib/app/widgets/session_action_bar.dart`

## User-facing result

The warehouse storage workflow can now:

- read from local cache offline
- accept storage mutations offline
- show those changes immediately
- sync them automatically when connection returns

## Remaining assumptions

- conflict handling is still simple and assumes a controlled device workflow
- local move/replenish simulation is best-effort and intended to match the main single-tablet offline workflow
- analyzer still shows a few pre-existing non-blocking lints outside this patch

## Verification

Completed:

- `dart run build_runner build --delete-conflicting-outputs`
- `flutter analyze`

Analyzer result after patch:

- no new blocking errors from this work
- only pre-existing warnings/info remain

## Recommended offline test

1. Login online and select the warehouse.
2. Wait for the warehouse loading overlay to finish.
3. Open storage zones once.
4. Turn internet off.
5. Test:
   - edit bin
   - assign pick-zone variant
   - manual add
   - move open bin to bulk
   - replenish pick zone
6. Confirm the UI updates immediately.
7. Turn internet back on.
8. Open sync status and confirm queued actions clear automatically.
