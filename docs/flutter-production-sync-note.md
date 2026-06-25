# Flutter Production Sync Note

The web app changed the production flow in several important ways. Flutter should follow these rules so both apps behave the same.

## Core Rules

- `production_items` is the operational source of truth for queue behavior.
- `production_order_details` stage fields are useful summaries, but Flutter should not rely on them alone for item actions.
- Redo queue is now per item, not per PO detail aggregate row.
- Hold release and redo completion are item-driven.
- If a released or returned item joins a stage where another item from the same PO detail is already active on a line, it should reuse that same `warehouse_line_id`.

## Queue Building

For stage queues:

- Build the normal queue from active `production_items` grouped by PO detail.
- Build the redo queue as one row per redo item.
- Keep the hold table as one row per held item.

Suggested redo row model:

```dart
class RedoQueueRow {
  final String queueRowId;
  final String productionItemId;
  final String productionOrderDetailId;
  final int unitNumber;
  final String stageCode;
  final String stageName;
  final String poNumber;
  final String customerName;
  final String productName;
  final String? sku;
  final String? warehouseLineId;
}
```

Important:

- UI row id for redo should be item-level.
- Action payloads should use `productionItemId` for redo done.
- Keep `productionOrderDetailId` too for other item actions if needed.

## Redo Done

Old behavior:

- Redo done used PO detail plus stage and could complete multiple redo items.

New behavior:

- Redo done is item-specific.

Use this RPC:

```text
production_complete_redo_item
```

Payload:

```json
{
  "p_production_item_id": "ITEM_UUID"
}
```

Behavior:

- Only completes that one redo item.
- Returns it to `redo_return_target_*` if set.
- Otherwise returns it to the next stage in product flow.
- If a sibling item in the same PO detail is already active in the target stage with a line, reuse that line.

Flutter UI:

- Redo queue row action `Done` must call `production_complete_redo_item`.
- Do not call the old stage-wide redo completion for row-level done.

## Redo Reject Item

Use:

```text
production_reject_stage_item
```

Payload:

```json
{
  "p_production_order_detail_id": "DETAIL_UUID",
  "p_item_identifier": "ITEM_UUID_OR_UNIT_NUMBER",
  "p_reason": "optional"
}
```

This is already item-level.

## QC Pass Remaining

Use:

```text
production_pass_remaining_qc_stage
```

Payload:

```json
{
  "p_production_order_detail_id": "DETAIL_UUID"
}
```

Rules:

- Passes only items currently in QC.
- Ignores `assigned_stage`.
- Works even when the detail stage summary is `null`.

## QC Inspect Item

Use:

```text
production_inspect_qc_item
```

Payload for pass:

```json
{
  "p_production_order_detail_id": "DETAIL_UUID",
  "p_item_identifier": "ITEM_UUID_OR_UNIT_NUMBER",
  "p_resolution": "pass"
}
```

Payload for send back:

```json
{
  "p_production_order_detail_id": "DETAIL_UUID",
  "p_item_identifier": "ITEM_UUID_OR_UNIT_NUMBER",
  "p_resolution": "send_back",
  "p_return_stage_id": "EARLIER_STAGE_UUID"
}
```

Rules:

- QC inspect is item-driven.
- Do not gate this using `assigned_stage`.
- Use the selected item's actual stage.

## Hold Release

Use:

```text
production_resolve_held_item
```

Payload:

```json
{
  "p_production_item_id": "ITEM_UUID",
  "p_resolution": "proceed",
  "p_reason": "optional"
}
```

Rules now:

- Release is item-level.
- The function uses item stage history and fallback routing.
- If another item from the same PO detail is already active in the same target stage on a warehouse line, the released item reuses that line.
- If no active sibling line exists, it may come back as `pending`.

For reject from hold:

```json
{
  "p_production_item_id": "ITEM_UUID",
  "p_resolution": "reject",
  "p_reason": "optional"
}
```

## Why `warehouse_line_jobs_active_detail_idx` Was Duplicated

There can only be one active `warehouse_line_jobs` row per `production_order_detail_id`.

Web fix:

- Assignment and start now update the existing active line job for the PO detail.
- A new row is inserted only if no active row exists.

Flutter implication:

- Do not assume every start creates a brand-new line job record.
- If Flutter shows job status, expect one active job per PO detail.

## Line Reuse Rules

Flutter should expect these backend behaviors:

- Releasing a held item into a stage with an active sibling item on the same PO detail reuses the same line.
- Returning a redo item into a stage with an active sibling item on the same PO detail reuses the same line.

After each mutation:

- Refetch queue rows.
- Do not locally guess line assignment.
- Trust the returned backend state.

## Recommended Flutter Repository Methods

```dart
Future<Map<String, dynamic>> completeRedoItem({
  required String productionItemId,
});

Future<Map<String, dynamic>> rejectProductionStageItem({
  required String productionOrderDetailId,
  required String itemIdentifier,
  String? reason,
});

Future<Map<String, dynamic>> passRemainingQcStage({
  required String productionOrderDetailId,
});

Future<Map<String, dynamic>> inspectProductionQcItem({
  required String productionOrderDetailId,
  required String itemIdentifier,
  required String resolution,
  String? returnStageId,
});

Future<Map<String, dynamic>> resolveHeldItem({
  required String productionItemId,
  required String resolution,
  String? reason,
});
```

## Most Important Flutter Changes

1. Make the redo queue per item.
2. Change redo done to use `production_complete_redo_item`.
3. Keep QC inspect item-level.
4. Keep hold release item-level.
5. Refresh from backend after every mutation and trust the returned item state.
