# Offline Audit Checklist

## 1. Session restore

- Verify cached-account restore only works for previously synced accounts.
- Verify a selected warehouse snapshot exists before claiming offline entry is possible.
- Verify offline restore sets `activeAccountId`, `selectedWarehouse`, allowed routes, and `isOfflineMode`.
- Verify sign-out clears offline session state cleanly.

## 2. Route access and shell safety

- Check whether route guards use cached permissions while offline.
- Check whether permission failures are distinguished from network failures.
- Check whether offline mode can over-grant CRUD actions from legacy normalization.

## 3. Offline reads

- Production: stage boards, orders, details, queue items, warehouse lines.
- Warehouse: zone groups, bins, bulk entries, pick-zone assignments.
- Inventory: products, variants, stock snapshots, lookups.
- Confirm each offline-capable screen has a local data path and does not require a live RPC for basic rendering.

## 4. Offline writes

- Production actions:
  - start / complete / hold / reject / QC / packing / stain-related flows
- Warehouse actions:
  - edit bin
  - assign pick-zone variant
  - move open bin to bulk
  - replenish pick zone
  - manual add production items
  - manual add bulk entries
- Confirm unsupported writes fail clearly instead of appearing to save.

## 5. Queue integrity

- Verify queued records include account, warehouse, action type, payload, status, and timestamps.
- Verify local optimistic updates match what replay expects on the server.
- Check for duplicate replay risk after app restart or repeated reconnect events.
- Check for failed queue items that can become permanently stuck.

## 6. Reconnect behavior

- Verify sync starts only when account, warehouse, and session context exist.
- Verify reconnect replay handles both production and warehouse queues.
- Verify the app refreshes relevant cached data after successful replay.
- Verify failure messaging is visible and not overwritten too quickly.

## 7. Operator UX

- Offline banner visible after cached restore.
- Last-sync timestamp available where useful.
- Pending and failed sync counts visible.
- Clear indication when data may be stale or only partially synced.

## 8. Test coverage audit

- Existing widget tests for offline shell restore.
- Unit tests for route-access offline fallback.
- Unit tests for queue creation and replay.
- Tests for reconnect after failed sync.
- Tests for validation-error vs network-error behavior.

## 9. Audit output template

Use this structure:

```text
Finding: <short title>
Severity: high|medium|low
Flow: <offline restore | route access | warehouse sync | production sync | inventory read ...>
Why it matters: <1-2 lines>
Evidence: <file or reproduced behavior>
How to verify: <test or manual scenario>
Recommended fix: <smallest safe change>
```
