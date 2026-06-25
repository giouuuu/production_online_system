# Transfer Workflow Plan

## Goal

Support transfer requests that can consolidate stock from multiple source slots into one destination bulk package, while keeping mutation safety practical for the current app.

This document captures the agreed workflow and implementation direction.

## Final Direction

Use a hybrid model:

- transfer request creation can be local-first
- but the device must be synced first before creating a new transfer request
- warehouse mutations are modeled through `warehouse_inventory_events`
- source slots can be many, but one `transfer_request_item` can represent one grouped destination package

This avoids stale-base mutation problems from starting a new transfer on outdated stock.

## Main Scenario

Source warehouse has:

- `open bin A1 = prodV1 (20)`
- `open bin A2 = prodV1 (20)`
- `pick zone A1 = prodV1 (20)`

Destination should receive:

- `1 bulk package = prodV1 (60)`

## Core Business Rule

When multiple selected source slots share the same:

- `product_variant_id`
- destination intent
- package type

they should be grouped into one `transfer_request_item`.

For the scenario above:

- three source slots
- one grouped transfer item
- one destination bulk package

## Transfer Status Flow

Recommended statuses:

- `draft`
- `approved`
- `in_transit`
- `received`
- `placed`
- `cancelled`

Meaning:

- `approved`: request is valid, no physical transfer yet
- `in_transit`: source stock already left source slots
- `received`: destination warehouse already owns stock in receiving dock
- `placed`: destination stock already put away into final bulk slot

## Table Design

### `transfer_requests`

Business document header.

Key columns:

- `id`
- `request_code`
- `from_warehouse_id`
- `to_warehouse_id`
- `status`
- `created_at`
- `approved_at`
- `dispatched_at`
- `received_at`
- `placed_at`

### `transfer_request_items`

Grouped business line.

One row per grouped package.

Key columns:

- `id`
- `transfer_request_id`
- `product_variant_id`
- `sku`
- `qty_requested`
- `qty_approved`
- `qty_dispatched`
- `qty_received`
- `qty_placed`
- `package_type`

Example for the main scenario:

- one row for `prodV1`
- `qty_requested = 60`
- `package_type = bulk`

### `warehouse_inventory_events`

This is the physical mutation log and slot-level trace.

Keep the current pattern:

- positive `quantity`
- `from_*`
- `to_*`
- `event_type`

Add transfer linkage:

- `transfer_request_id`
- `transfer_request_item_id`

Do not add a separate `transfer_request_item_sources` table for now.

The slot-level source breakdown is represented by multiple inventory event rows linked to the same transfer item.

### `warehouse_bulk_entries`

Used for the final destination bulk package after putaway.

## System Placeholder Locations

To make transfer movements fit the current warehouse schema, add system-managed locations per warehouse.

### New zone types

Add:

- `transfer_hold`
- `receiving_dock`

### Where they live

Use existing tables:

- `warehouse_open_bin_groups`
- `warehouse_open_bins`

Each warehouse should have:

- one system `Transfer Hold` group and bin
- one system `Receiving Dock` group and bin

Suggested system flags:

- `warehouse_open_bin_groups.is_system`
- `warehouse_open_bins.is_system`

Suggested system bins:

- `SYS-TRANSFER-HOLD`
- `SYS-RECEIVING-DOCK`

## Physical Movement Flow

### Step 1: Create transfer request

User selects source slots:

- `open A1 = 20`
- `open A2 = 20`
- `pick A1 = 20`

App creates:

- one `transfer_requests` row
- one `transfer_request_items` row with `qty_requested = 60`

No stock mutation yet.

### Step 2: Dispatch

Create three `warehouse_inventory_events` rows:

- `open_bin_to_transfer_hold` qty `20`
- `open_bin_to_transfer_hold` qty `20`
- `pick_zone_to_transfer_hold` qty `20`

All three point to the same:

- `transfer_request_id`
- `transfer_request_item_id`

Local source bin mutation:

- `open bin A1` becomes `0`
- `open bin A2` becomes `0`
- `pick zone A1` becomes `0`
- source `Transfer Hold` becomes `60`

Update transfer:

- `qty_dispatched = 60`
- request `status = in_transit`

### Step 3: Receive

Create one `warehouse_inventory_events` row:

- `transfer_hold_to_receiving_dock` qty `60`

Mutation:

- source `Transfer Hold` becomes `0`
- destination `Receiving Dock` becomes `60`

Update transfer:

- `qty_received = 60`
- request `status = received`

At this step, destination warehouse already owns the stock.

### Step 4: Putaway

Create one `warehouse_inventory_events` row:

- `receiving_dock_to_bulk_zone` qty `60`

Create one `warehouse_bulk_entries` row:

- `prodV1`
- `quantity = 60`

Mutation:

- destination `Receiving Dock` becomes `0`
- destination bulk slot becomes `60`

Update transfer:

- `qty_placed = 60`
- request `status = placed`

## Example Mutation Summary

### Before dispatch

- `OPA-A1 = 20`
- `OPA-A2 = 20`
- `PZA-A1 = 20`
- `SYS-TRANSFER-HOLD = 0`
- `SYS-RECEIVING-DOCK = 0`

### After dispatch

- `OPA-A1 = 0`
- `OPA-A2 = 0`
- `PZA-A1 = 0`
- `SYS-TRANSFER-HOLD = 60`

### After receive

- `SYS-TRANSFER-HOLD = 0`
- `SYS-RECEIVING-DOCK = 60`

### After putaway

- `SYS-RECEIVING-DOCK = 0`
- destination bulk entry = `60`

## Offline Strategy

### Chosen strategy

Do not allow the user to create a brand-new transfer request from stale device data.

Rule:

- before user can create a new transfer request, the device must sync first

This is the main safety control.

### Why

Stale-base mutation can corrupt quantities.

Example:

1. device syncs and sees `slot A1 = 20`
2. web already transferred that `20`, so real stock is now `0`
3. offline device manually adds `40`
4. stale local base could incorrectly compute `20 + 40 = 60`
5. real answer should be `40`

This same risk applies to:

- transfer create
- temp bin to open bin
- open to bulk
- bulk to pick
- manual add

### Guard rule for transfer create

Before opening or saving a new transfer request:

- device must have no pending sync actions
- device must have completed a recent sync
- local warehouse snapshot must be considered fresh

If not:

- block the action
- show a warning

Suggested message:

`Sync this device first before creating a new transfer to avoid incorrect stock mutation.`

## Recommended UI Behavior

### Create Transfer

Show:

- selected source slots
- grouped transfer item preview
- grouped quantity
- package type = `bulk`

### Transfer Detail

Show:

- request header
- grouped transfer item
- event timeline
- current step:
  - approved
  - in transit
  - received
  - placed

### Operator language

Prefer friendly labels:

- `Transfer Hold`
- `Receiving Dock`

instead of raw database names.

## Suggested Event Types

Reuse current warehouse event vocabulary style and add only what is needed:

- `open_bin_to_transfer_hold`
- `pick_zone_to_transfer_hold`
- `bulk_zone_to_transfer_hold`
- `transfer_hold_to_receiving_dock`
- `receiving_dock_to_bulk_zone`

## What Not To Do For Now

- do not add full offline-first transfer creation from stale stock
- do not depend on local stale quantity as truth for risky warehouse mutation
- do not add a separate `transfer_request_item_sources` table yet
