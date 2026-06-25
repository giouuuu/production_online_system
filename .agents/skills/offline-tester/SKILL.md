---
name: offline-tester
description: Audit and test the Flutter app's offline-first behavior, especially cached session restore, local-first reads, queued offline mutations, reconnect replay, and operator-visible sync state. Use when the user asks for offline testing, reconnect testing, sync-risk review, or an audit of where offline flows may fail.
---

# Offline Tester

Use this skill when the task is to evaluate whether the app behaves safely and predictably without internet, and to report where that behavior may break down.

This project already has offline-first building blocks:

- cached account and route-access restore in Drift
- local-first production reads
- queued offline production actions
- queued offline warehouse storage actions
- background replay on reconnect
- operator-visible offline and sync status in session state

Start with a repo audit before suggesting code changes.

## What to inspect first

Read these files first because they define the offline contract:

- `lib/app/state/app_session_controller.dart`
- `lib/core/local/app_local_database.dart`
- `lib/features/auth/1_domain/services/auth_post_login_service.dart`
- `lib/core/rbac/route_access_service.dart`
- `lib/features/production/1_domain/services/production_sync_coordinator.dart`
- `lib/features/production/0_data/repositories/production_order_repository_impl.dart`
- `lib/features/warehouse/1_domain/services/warehouse_storage_service.dart`
- `test/app/app_test.dart`
- the latest offline reports in `docs/`

Then read feature-specific local and remote data sources only for the flow being audited.

## Audit goals

Check whether the app can:

1. restore a previously cached account offline
2. keep the user inside permitted routes while offline
3. read meaningful cached production, inventory, and warehouse data offline
4. queue supported offline mutations instead of failing silently
5. replay queued work safely when connectivity returns
6. show enough UI state for operators to understand whether data is stale, pending, or failed

## Failure patterns to look for

- offline reads that fall back to empty local tables without a stale-data warning
- writes that catch all remote errors and queue locally even when the failure is validation or permission related
- reconnect logic that depends only on `connectivity_plus` network presence instead of confirming backend reachability
- partial sync success where one queue is cleared and another remains stale without obvious UI feedback
- route access or warehouse context mismatches after offline restore
- screens that still require remote-only lookups while the shell claims offline support
- missing tests around queue failure, reconnect replay, and cold-start restore

## How to test

Use the checklist in `references/offline-audit-checklist.md`.

Prefer this order:

1. static code audit
2. existing tests review
3. targeted `flutter test` or `flutter analyze` if available in the environment
4. manual scenario audit for device-only behavior that cannot be simulated here

## Reporting format

When giving the audit, lead with findings, highest risk first.

For each finding include:

- severity: `high`, `medium`, or `low`
- affected flow
- why it can fail offline
- the code path or file that creates the risk
- how to verify it
- the safest next fix

If no bug is proven, call it a `risk` or `gap`, not a confirmed defect.

## Scope guardrails

- Do not assume every feature is offline-safe just because the shell restores offline.
- Separate `supported offline writes` from `read-only offline fallback`.
- Separate `network unavailable` from `server rejected request`.
- Be explicit when a conclusion is inferred from code review rather than reproduced in a running app.
