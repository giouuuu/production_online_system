# Offline Production Phase 2 Roadmap

## Goal

Make the production module usable without internet by moving from cached auth only to a warehouse-scoped local production snapshot in Drift, then layering offline actions and sync conflict handling on top.

## Phase 2A: Read-Only Offline Production

### Objective

Allow the production module to open and display previously synced data when the device is offline.

### Scope

- Sync production data for the selected warehouse into Drift.
- Read production list and stage workspace data from Drift when offline.
- Keep offline production in read-only mode.
- Preserve current online Supabase behavior when internet is available.

### Data Included

- `production_orders`
- `production_order_details`
- `production_items`
- `warehouse_lines`
- `production_stages`
- product and variant display data needed by production lines
- sync checkpoint for the warehouse snapshot

### UX Result

- User selects a warehouse while online.
- App preloads the production snapshot for that warehouse.
- If internet is lost later, the production order list, stage workspace, stage counters, and detail item modal can still read from local data.
- Mutating actions remain online-only for this phase.

### Exit Criteria

- Production order list works from Drift offline.
- Stage workspace summary works from Drift offline.
- Detail items load from Drift offline.
- Stage counters can be derived from local production items offline.

## Phase 2B: Offline Write Queue

### Objective

Allow production actions to be captured offline and replayed to Supabase when internet returns.

### Scope

- Add a local sync queue table for production actions.
- Convert stage actions into queued operations when offline.
- Replay queued actions in order when back online.

### Actions To Queue

- assign line
- start stage
- done / complete line
- hold item
- resolve hold
- redo complete
- QC pass / return / reject
- packing actions

### Exit Criteria

- Offline actions are saved locally instead of failing.
- Queue replay is deterministic and ordered.
- User can see pending sync state.

## Phase 2C: Conflict Handling And Recovery

### Objective

Handle cases where the same production item or line changed on another device before queued actions are replayed.

### Scope

- Detect server-side conflicts during replay.
- Mark failed queue items with reason and payload.
- Provide manual retry and discard flows.
- Refresh local snapshot after replay or conflict resolution.

### Conflict Examples

- item already moved to another stage
- line already assigned to another warehouse line
- quantity no longer available
- open bin already closed or transferred

### Exit Criteria

- Replay failures are visible and actionable.
- Local cache can be refreshed without reinstalling the app.
- Conflicting production records can be retried after operator review.

## Notes

- Phase 2A should stay read-only offline.
- Phase 2B introduces offline writes.
- Phase 2C is required before relying on offline writes in daily production.
