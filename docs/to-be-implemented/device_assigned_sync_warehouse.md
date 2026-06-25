# Device Assigned Sync Warehouse

## Problem

`Sync Device` currently resolves `warehouseId` from the session-selected warehouse.

That is the wrong source of truth for device-scoped sync.

Current behavior is effectively:

- user selects a warehouse in session
- sync reads `selectedWarehouse.id`
- sync pulls and pushes data for that warehouse

This is risky because device sync should be tied to the warehouse assigned to the physical device, not to the currently selected user context.

## Agreed Rule

For device sync, the `warehouseId` must come from the device assignment.

Source of truth:

1. identify the current device
2. find its active row in `warehouse_devices`
3. use that row's `warehouse_id`

Do not use:

- `AppSessionController.selectedWarehouse.id`

as the primary source for device sync.

## Why

The application already treats device assignment as a restriction in other areas:

- warehouse switching is blocked when the selected warehouse does not match the device-assigned warehouse
- route guards also clear invalid warehouse selections

So sync should follow the same rule.

If sync still uses `selectedWarehouse`, it can become inconsistent with the device assignment model.

## Current State In The App

Current sync entry points use session selection:

- [session_action_bar.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/app/widgets/session_action_bar.dart:476)
- [mobile_sync_status_screen.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/app/screens/mobile_sync_status_screen.dart:51)

Current sync service accepts `warehouseId` from the caller:

- [device_sync_service.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/app/services/device_sync_service.dart:32)

The app already has device-assignment support:

- session stores `deviceAssignedWarehouseId`
  - [app_session_controller.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/app/state/app_session_controller.dart:9)
- remote lookup for assigned warehouse exists via `warehouse_devices`
  - [warehouse_remote_data_source.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart:151)
- warehouse switching already respects device assignment
  - [auth_post_login_service.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/features/auth/1_domain/services/auth_post_login_service.dart:467)
- route protection also respects device assignment
  - [app_router.dart](/Users/itdev-mac02/Desktop/UA/production_inventory_system/lib/app/config/app_router.dart:407)

## Target Behavior

When the user triggers `Sync Device`:

1. resolve the current device local identifier
2. load the active `warehouse_devices` assignment
3. resolve `warehouse_id`
4. run push and pull for that warehouse only

If the device has no active warehouse assignment:

- block sync
- show a clear operator message

Suggested message:

`This device is not assigned to a warehouse yet. Sync is unavailable until an active warehouse assignment exists.`

## Implementation Direction

### Option A

Use `AppSessionController.deviceAssignedWarehouseId` as the sync warehouse source.

This is the smallest change if session hydration already keeps it accurate.

Flow:

- UI no longer reads `selectedWarehouse?.id` for sync
- UI reads `deviceAssignedWarehouseId`
- service receives that warehouse ID

### Option B

Resolve the warehouse assignment again right before sync from `warehouse_devices`.

This is stricter and reduces stale session risk, but adds one extra lookup.

Flow:

- UI calls sync without warehouse ID
- sync service resolves current device assignment itself
- sync proceeds only if assignment exists

## Recommended Direction

Recommended first step:

- switch sync to use `deviceAssignedWarehouseId` instead of `selectedWarehouse?.id`

Then, if needed later:

- tighten further by resolving from `warehouse_devices` immediately before sync

## Files Likely To Change

### `lib/app/widgets/session_action_bar.dart`

Current:

- reads `session.selectedWarehouse?.id`

Change:

- use `session.deviceAssignedWarehouseId`
- block sync if device assignment is missing

### `lib/app/screens/mobile_sync_status_screen.dart`

Current:

- reads `selectedWarehouse?.id`

Change:

- use `deviceAssignedWarehouseId`
- show device-assignment-specific error when missing

### `lib/app/services/device_sync_service.dart`

Current:

- trusts caller-supplied `warehouseId`

Change:

- either continue receiving warehouse ID but require device-assigned source
- or move assignment resolution into the service itself

### `lib/features/auth/1_domain/services/auth_post_login_service.dart`

Check:

- ensure `deviceAssignedWarehouseId` is always hydrated early and reliably

### `lib/features/warehouse/0_data/data_sources/warehouse_remote_data_source.dart`

Already contains:

- `findAssignedWarehouseIdForDevice(...)`

May be reused directly if sync resolves assignment at runtime.

## Follow-Up Question

Decide whether sync should:

1. trust session-cached `deviceAssignedWarehouseId`
2. or re-check `warehouse_devices` every time `Sync Device` runs

Recommended:

- start with session-cached value
- add runtime revalidation later if needed

## Test Cases

Must verify:

- sync uses device-assigned warehouse even if selected warehouse differs
- sync is blocked when no device assignment exists
- route guard and sync behavior stay aligned
- changing selected warehouse does not change the warehouse used for device sync
