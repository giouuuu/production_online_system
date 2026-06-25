# Offline Production Phase 3 Plan

## Goal

Make offline production safe enough for daily operations by adding stronger sync automation, conflict recovery, and operator visibility around queued actions.

## Phase 3A: Background Sync Engine

### Objective

Stop relying only on manual sync and make replay more automatic when connectivity returns.

### Scope

- watch connectivity changes
- auto-trigger production queue replay when the device comes back online
- throttle repeated retries
- keep the blocking sync overlay only for full snapshot refreshes, not every small replay
- surface a compact syncing state in the UI

### Exit Criteria

- queued production actions auto-replay when internet returns
- operators can still trigger manual sync if needed
- app avoids duplicate replay storms

## Phase 3B: Conflict Visibility And Recovery

### Objective

Make replay failures understandable and recoverable without needing SQL inspection.

### Scope

- store normalized replay failure codes and messages
- add a pending/failed sync screen
- allow retry for failed queue items
- allow discard for clearly obsolete queue items
- refresh the affected warehouse snapshot after retry/discard

### Typical Conflicts

- item already moved by another device
- hold already resolved on server
- open bin already closed or transferred
- item already rejected or packed
- QC return target no longer valid

### Exit Criteria

- failed sync items are visible in-app
- operators can retry or discard from the UI
- replay failures no longer feel like silent data loss

## Phase 3C: Snapshot Efficiency And Scope Control

### Objective

Reduce sync weight so production preload stays responsive as data grows.

### Scope

- incremental snapshot refresh by warehouse and updated timestamp
- stage-aware sync options
- optional delayed item hydration for low-priority stages
- snapshot health metadata such as last successful sync, row counts, and queue age

### Exit Criteria

- warehouse preload is faster on repeat syncs
- large warehouses do not require a full item refetch every time
- operators can see if local data is stale

## Recommended Order

1. Build Phase 3A first so replay happens automatically.
2. Add Phase 3B next so operators can recover from failed replays safely.
3. Finish with Phase 3C to optimize preload and long-term scale.

## Recommendation For Your Current Setup

Because your team is intentionally using one tablet as the offline source of truth, the best next step is Phase 3A first.

That gives you the biggest immediate gain:

- operators keep working offline
- queued actions replay automatically when internet returns
- fewer manual recovery steps are needed during the day
