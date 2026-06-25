# Transfer Offline Implementation

## Goal

Implement the agreed transfer workflow safely for offline-capable mobile use.

This doc covers the implementation steps only. The workflow and design reference remain in:

- [transfer_offline_workflow_plan.md](/Users/itdev-mac02/Desktop/UA/production_inventory_system/docs/transfer_offline_workflow_plan.md:1)

## Scope

Build support for:

- grouped transfer request items
- system transfer bins
- warehouse inventory event linkage
- guarded transfer creation
- dispatch
- receive
- putaway to bulk

## Core Rules

- transfer request creation can be local-first
- device must sync first before creating a new transfer request
- warehouse mutations are represented through `warehouse_inventory_events`
- multiple source slots can roll up into one grouped `transfer_request_item`
- do not add `transfer_request_item_sources` yet

## Implementation Order

1. Add system transfer zones:
   - `transfer_hold`
   - `receiving_dock`
2. Seed one system group and bin for each warehouse
3. Add transfer link columns to `warehouse_inventory_events`
4. Extend transfer request UI to support grouped source slots into one item
5. Add create-transfer sync guard
6. Implement dispatch
7. Implement receive
8. Implement putaway to bulk
9. Add tests for grouped item and stock mutation flow

## Existing Supporting Files

Migration already created:

- [20260622140000_add_transfer_system_bins.sql](/Users/itdev-mac02/Desktop/UA/production_inventory_system/supabase/migrations/20260622140000_add_transfer_system_bins.sql:1)

Simulation already created:

- [transfer_flow_simulation.js](/Users/itdev-mac02/Desktop/UA/production_inventory_system/scripts/transfer_flow_simulation.js:1)

The simulation shows:

- before dispatch
- after dispatch
- after receive
- after putaway

and prints the affected table states as JSON.
