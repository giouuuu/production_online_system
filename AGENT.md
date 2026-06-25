# AGENT.md

## Purpose

This file defines the non-negotiable architecture, design, naming, and implementation rules for this Flutter project.

The AI agent must follow these rules exactly when generating, editing, or extending the codebase.

This project is a **tablet-first, mobile-supported Manufacturing Execution System (MES) and Warehouse Management System (WMS)** built with Flutter for UA Production. Primary operational flows must be optimized for tablet use on the production floor and in the warehouse, then adapted cleanly for mobile phones without losing functionality. It covers production order management, QR-based stage tracking, stain and re-QC flows, multi-location inventory, warehouse bin logic, fulfillment validation, analytics dashboards, role-based access control, real-time sync, and offline-first capability.

---

# 1. Core Project Objective

Build a **production-ready Flutter application** using **strict Clean Architecture**, **`go_router` for navigation**, and a **tablet-first responsive UI with mobile support**.

The application must support:

- Role-based authentication and access control
- Production order creation and stage progression
- QR/barcode-based batch scanning at every stage
- QC categorization (pass / stain / reject)
- Stain module with re-QC gate before packing
- Multi-location inventory tracking (SKU-based)
- Warehouse bin logic (open bin / bulk / dispatch zones)
- Fulfillment picking, packing confirmation, and dispatch validation
- Analytics dashboards (production output, reject rate, stain rate, stock levels, turnover)
- Offline-first capability with sync queue
- Real-time sync when connectivity is restored

Primary stack:

- Flutter
- `flutter_bloc`
- `go_router`
- `equatable`
- `get_it`
- `supabase_flutter` (Auth + PostgreSQL database + Realtime + Storage)
- Supabase Edge Functions (server-side business logic)
- `drift` (local offline storage with SQLite)
- `mobile_scanner` (QR / barcode scanning)
- `connectivity_plus`

---

# 2. Non-Negotiable Architecture Rules

## 2.1 Exact Layer Order

Every feature must use this exact folder order:

- `0_data`
- `1_domain`
- `2_presentation`

Do not rename these folders.

Do not reorder them.

Do not replace them with another structure.

---

## 2.2 Dependency Direction

Dependency direction must always be:

`2_presentation -> 1_domain -> 0_data`

Never invert this.

### Allowed

- Presentation depends on Domain
- Data depends on Domain contracts

### Not Allowed

- Domain depending on Data
- Domain depending on Presentation
- Presentation directly depending on low-level implementation details unless wired through DI and use cases properly
- Data leaking framework-specific concerns into Domain entities

---

## 2.3 State Management Rule

Use **BLoC only**.

Do **not** use:

- Cubit
- Provider for feature logic
- Riverpod for feature logic
- setState for business workflows
- any alternative state system for core feature architecture

Every important feature flow must use:

- `event`
- `state`
- `bloc`

Example:

- `production_order_bloc.dart`
- `production_order_event.dart`
- `production_order_state.dart`

---

## 2.4 One Repository Contract = One Responsibility

Every repository contract must only represent **one use case responsibility**.

Do **not** create large, grouped repositories that contain many unrelated methods.

### Bad

```dart
abstract class ProductionRepository {
  Future<List<ProductionOrderEntity>> getOrders();
  Future<void> createOrder(ProductionOrderEntity order);
  Future<void> advanceStage(String batchId, Stage stage);
  Future<void> logReject(String batchId, String reason);
}
```

### Good

```dart
abstract class FetchProductionOrdersRepository {
  Future<List<ProductionOrderEntity>> call();
}

abstract class CreateProductionOrderRepository {
  Future<void> call(ProductionOrderEntity order);
}

abstract class AdvanceStageBatchRepository {
  Future<void> call(String batchId, Stage stage);
}

abstract class LogRejectRepository {
  Future<void> call(String batchId, String reason);
}
```

This project must follow the single-contract single-responsibility repository rule at all times.

---

## 2.5 One Use Case = One Repository Contract

Each use case must depend on only one repository contract.

### Example

- `FetchProductionOrders` depends on `FetchProductionOrdersRepository`
- `AdvanceStageBatch` depends on `AdvanceStageBatchRepository`
- `MoveStock` depends on `MoveStockRepository`
- `ValidatePickScan` depends on `ValidatePickScanRepository`

Do not create bloated use cases with multiple unrelated dependencies unless absolutely required by orchestration at a higher level.

---

## 2.6 Domain Layer Purity

The `1_domain` layer must remain pure.

It must not import:

- `supabase_flutter` or any Supabase package
- Flutter UI packages
- `drift` or any local database package
- `mobile_scanner`
- plugin-specific logic

The domain layer may contain:

- entities
- repository contracts
- use cases
- pure business logic
- stage-order validation rules
- bin assignment rules
- QC classification logic

## 2.7 Domain Entity Naming and Equality Rule

Every entity in `1_domain/entities/` must use the `Entity` suffix and extend `Equatable`.

Rules:

- Entity class names must end with `Entity`
- Entity filenames must end with `_entity.dart`
- Use `Equatable` directly on domain entities
- Override `props` explicitly
- Do not hand-write `==` and `hashCode` for entities unless explicitly justified

### Example

```dart
class ProductionOrderEntity extends Equatable {
  const ProductionOrderEntity({
    required this.id,
    required this.batchNumber,
  });

  final String id;
  final String batchNumber;

  @override
  List<Object?> get props => [id, batchNumber];
}
```

---

## 2.8 Data Layer Responsibility

The `0_data` layer is responsible for:

- remote data sources (Supabase PostgreSQL queries, Supabase Edge Functions)
- local data sources (`drift` for offline SQLite)
- sync queue management
- model classes and DTO mapping
- repository implementations
- QR scan data handling
- Supabase Realtime subscription handling
- backend/Supabase integration

The data layer may depend on external services and packages.

## 2.9 Data Model Equality Rule

Every model or DTO in `0_data/models/` must extend its corresponding domain entity and use `EquatableMixin`.

Rules:

- Extend the matching `*Entity` from `1_domain/entities/`
- Use `with EquatableMixin` on data models
- Forward shared fields through `super(...)`
- Override `props` explicitly
- Keep equality based on model fields, not object identity

### Example

```dart
class ProductionOrderModel extends ProductionOrderEntity with EquatableMixin {
  const ProductionOrderModel({
    required super.id,
    required super.batchNumber,
  });

  @override
  List<Object?> get props => [id, batchNumber];
}
```

---

## 2.10 Presentation Layer Responsibility

The `2_presentation` layer is responsible for:

- pages / screens
- widgets
- blocs, bloc events, bloc states
- QR scanner UI integration
- UI orchestration and loading/error/loaded/empty states

The presentation layer must not contain deep backend logic.

Pages must stay thin.

Reusable UI belongs in `widgets/`.

---

# 3. System Business Rules (Non-Negotiable)

These rules must be enforced in the domain and data layers — never bypassed by UI alone.

## 3.1 Stage Order Enforcement

Production stages must progress in strict order:

`Cutting → Embroidery → Sewing → QC → Stain → Re-QC → Packing`

The system must reject any attempt to skip or reverse a stage.

## 3.2 Output Cannot Exceed Input

At every stage, logged output quantity must not exceed the input quantity received from the prior stage.

## 3.3 Reject Must Have Reason

Any QC reject action must include a documented reason code. The system must refuse to log a reject without it.

## 3.4 Stain Cannot Bypass Re-QC

Items flagged as stain at QC must pass through the stain module and clear Re-QC before they are eligible for packing. This gate is mandatory and cannot be overridden without an admin approval log.

## 3.5 Scan-First Policy

All stage progressions, stock movements, picks, and dispatch actions must be initiated by a scan. Manual overrides require admin approval and must be audit-logged with reason and actor.

## 3.6 No Mixed SKUs Per Location

A warehouse location cannot contain more than one SKU. The system must enforce this at the point of assignment and prevent cross-SKU placements.

## 3.7 Open Bin vs Bulk Rule

- Less than 60 pcs → assign to Open Bin
- 60 pcs or more → assign to Bulk storage

The system must apply this rule automatically during packing assignment.

## 3.8 Dispatch Scan Gate

No outgoing order may move to dispatched status without a validated item scan and packing confirmation. This is a hard system gate.

---

# 4. Required Feature Modules

The codebase must contain these features:

- `auth`
- `production`
- `stain`
- `inventory`
- `warehouse`
- `fulfillment`
- `analytics`

Additional features may be added later, but these are the base modules.

---

# 5. Required Project Structure

Use the current scaffold below as the source of truth for top-level placement:

```
lib/
├── main.dart
├── dependencies_injection.dart
├── app/
│   ├── app.dart
│   ├── config/
│   └── router/
├── core/
│   ├── config/
│   ├── di/
│   ├── error/
│   ├── network/
│   ├── offline/        # sync queue, connectivity watcher
│   ├── scanner/        # QR/barcode scanner service
│   ├── services/
│   ├── shared/
│   │   ├── enums/
│   │   ├── models/
│   │   └── widgets/
│   ├── use_cases/
│   ├── utils/
│   └── widgets/
└── features/
    ├── analytics/
    ├── auth/
    ├── fulfillment/
    ├── inventory/
    ├── production/
    ├── stain/
    └── warehouse/

test/
├── main_test.dart
├── dependencies_injection.dart
├── app/
│   ├── app_test.dart
│   ├── router/
│   ├── screens/
│   ├── theme/
│   └── widgets/
├── core/
│   ├── config/
│   ├── di/
│   ├── error/
│   ├── network/
│   ├── offline/
│   ├── scanner/
│   ├── services/
│   ├── shared/
│   │   ├── enums/
│   │   ├── models/
│   │   └── widgets/
│   ├── use_cases/
│   ├── utils/
│   └── widgets/
└── features/
    ├── analytics/
    ├── auth/
    ├── fulfillment/
    ├── inventory/
    ├── production/
    ├── stain/
    └── warehouse/
```

`test/` must preserve the same relative path as implemented source files in `lib/`. Placeholder test folders may exist ahead of the corresponding source implementation.

Each feature must follow:

```
feature_name/
├── 0_data/
│   ├── data_sources/
│   │   ├── *_remote_data_source.dart
│   │   └── *_local_data_source.dart
│   ├── models/
│   └── repositories/
├── 1_domain/
│   ├── entities/
│   ├── repositories/
│   └── use_cases/
└── 2_presentation/
    ├── bloc/
    │   ├── *_bloc.dart
    │   ├── *_event.dart
    │   └── *_state.dart
    └── screens/
        ├── *_screen.dart
        └── view_states/
            ├── *_screen_loading.dart
            ├── *_screen_loaded.dart
            ├── *_screen_error.dart
            └── *_screen_empty.dart
```

---

# 6. Screen Architecture Pattern

## 6.1 Two-Class Screen Rule

Every screen file must contain exactly two classes:

1. `{Screen}Provider` — owns `BlocProvider`, gets BLoC from GetIt, fires the initial event.
2. `{Screen}` — owns `BlocConsumer`, uses `switch(state.runtimeType)` with `const (StateType)` cases, delegates rendering to `view_states/`.

### Example

```dart
class ProductionOrderListScreenProvider extends StatelessWidget {
  const ProductionOrderListScreenProvider({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<ProductionOrderListBloc>()
        ..add(const FetchProductionOrdersEvent()),
      child: const ProductionOrderListScreen(),
    );
  }
}

class ProductionOrderListScreen extends StatelessWidget {
  const ProductionOrderListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProductionOrderListBloc, ProductionOrderListState>(
      listener: (context, state) { /* side effects */ },
      builder: (context, state) {
        return switch (state.runtimeType) {
          const (ProductionOrderListLoadingState) =>
            const ProductionOrderListScreenLoading(),
          const (ProductionOrderListLoadedState) =>
            ProductionOrderListScreenLoaded(state: state as ProductionOrderListLoadedState),
          const (ProductionOrderListErrorState) =>
            ProductionOrderListScreenError(state: state as ProductionOrderListErrorState),
          const (ProductionOrderListEmptyState) =>
            const ProductionOrderListScreenEmpty(),
          _ => const SizedBox.shrink(),
        };
      },
    );
  }
}
```

## 6.2 Router Rule

Use `go_router` as the only app navigation solution.

All route definitions, redirects, and route guard logic must be centralized in `lib/app/router/`.

The router must always navigate to `{Screen}Provider`, never directly to `{Screen}`.

## 6.3 GoRouter Guard Rule

Authentication, role checks, and default redirects must be implemented through `go_router` redirect/guard orchestration.

Do not scatter navigation rules across individual screens or widgets.

## 6.4 State Switch Rule

`{Screen}` must always use `switch (state.runtimeType)` with `const (StateType)` syntax.

Never use `if (state is ...)` chains.

## 6.5 View States Rule

Every screen must have a `view_states/` subfolder containing:

- `*_screen_loading.dart`
- `*_screen_loaded.dart`
- `*_screen_error.dart`
- `*_screen_empty.dart`

Inline loading, error, empty, or loaded UI directly inside the screen file is not allowed.

---

# 7. Offline-First Architecture Rules

## 7.1 Sync Queue

All write operations performed while offline must be queued locally and synced when connectivity is restored.

The sync queue must be implemented in `core/offline/` and is a shared cross-feature concern.

## 7.2 Audit Trail Integrity

Every action (scan, stage advance, stock move, reject, dispatch) must produce an audit log entry. Offline actions must be logged locally and synced with timestamps preserved from the device at the time of action.

## 7.3 Conflict Resolution

Conflict rules must be defined before module development begins. The default strategy is last-write-wins with server timestamp authority. Any deviation must be documented in the decision log.

## 7.4 Offline Indicators

The UI must always display a visible offline/online indicator when the device is disconnected. Scan flows must remain operational offline. Dashboard and analytics screens may degrade gracefully but must not crash.

---

# 8. QR / Barcode Scanning Rules

## 8.1 Scan Service Location

All scanner logic must be encapsulated in `core/scanner/`. Feature layers interact with scanning through the service abstraction — never by directly calling `mobile_scanner` plugin APIs inside feature code.

## 8.2 Scan Validation

Every scan result must be validated against the expected entity type (batch, SKU, location, order) before the action is executed. Invalid scans must produce a visible error message and must not advance state.

## 8.3 No Manual Override Without Approval

If a scan fails and a manual entry override is attempted, it must require admin confirmation and must be written to the audit log with the actor's ID, reason, and timestamp.

---

# 9. Role-Based Access Rules

The following roles are defined. Role enforcement must happen at the domain and data layers — not only at the UI layer.

| Role | Access Level |
|---|---|
| Admin | Full system access; can approve manual overrides; manage users and settings |
| Production Supervisor | Create and manage production orders; monitor stage progress |
| Operator (Cutting / Embroidery / Sewing / QC) | Scan and log output at their assigned stage only |
| Stain Department | Process stain batches; log cleaning and rejections |
| Packing Staff | Pack items; assign to inventory locations |
| Inventory Staff | Manage stock movements and location assignments |
| Fulfillment Team | Pick, pack, and dispatch outgoing orders |

## 9.1 Role Guard Rule

Screens and actions must check role permissions before rendering or executing. Route guards must be applied at the router level. API calls must validate role server-side.

---

# 10. Dependency Injection (GetIt)

All dependencies must be registered through `lib/dependencies_injection.dart`.

If the DI setup grows, supporting registration helpers may be organized under `lib/core/di/`, but `lib/dependencies_injection.dart` remains the entry point. Test-specific DI helpers should live in `test/dependencies_injection.dart`.

Registration rules:

- Supabase client → singleton
- Local database (`drift`) → singleton
- Scanner service → singleton
- Sync queue → singleton
- Data sources → lazy singletons
- Repository implementations → lazy singletons
- Use cases → lazy singletons
- BLoCs → factories (fresh instance per screen)

---

# 11. Shared Enums

The following enums must be defined in `lib/core/shared/enums/` and used consistently across all layers:

```dart
enum ProductionStage {
  cutting,
  embroidery,
  sewing,
  qc,
  stain,
  reQc,
  packing,
}

enum StockCondition {
  available,
  reserved,
  hold,
  stain,
}

enum WarehouseZone {
  packing,
  openBin,
  bulk,
  picking,
  dispatch,
}

enum UserRole {
  admin,
  productionSupervisor,
  operator,
  stainDepartment,
  packingStaff,
  inventoryStaff,
  fulfillmentTeam,
}

enum QcOutcome {
  pass,
  stain,
  reject,
}
```

Domain entities must use these enums — never raw strings for status or stage values.

---

# 12. Key Module Contracts

## 12.1 Production Module

Core repository contracts (each has a single `call()` method):

- `FetchProductionOrdersRepository`
- `CreateProductionOrderRepository`
- `FetchProductionOrderDetailRepository`
- `AdvanceStageBatchRepository`
- `LogStageOutputRepository`
- `LogRejectRepository`
- `LogPartialCompletionRepository`
- `TriggerReworkLoopRepository`
- `FetchProductionHistoryRepository`

## 12.2 Stain Module

- `LogStainQuantityFromQcRepository`
- `LogCleaningBatchRepository`
- `LogStainRejectionRepository`
- `ValidateReQcGateRepository`
- `FetchStainBatchDetailRepository`

## 12.3 Inventory Module

- `FetchStockBySkuRepository`
- `FetchStockByLocationRepository`
- `MoveStockRepository`
- `AdjustStockRepository`
- `FetchStockMovementHistoryRepository`
- `ValidateLocationConstraintRepository`
- `AssignBinTypeRepository`

## 12.4 Warehouse Module

- `AssignStorageLocationRepository`
- `FetchBinConsolidationSuggestionsRepository`
- `TriggerReplenishmentAlertRepository`
- `FetchPickingShelfStockRepository`

## 12.5 Fulfillment Module

- `FetchOutgoingOrdersRepository`
- `ValidatePickScanRepository`
- `ConfirmPackingRepository`
- `ValidateDispatchScanRepository`
- `UpdateOrderStatusRepository`

## 12.6 Analytics Module

- `FetchProductionOutputMetricsRepository`
- `FetchRejectRateMetricsRepository`
- `FetchStainRateMetricsRepository`
- `FetchStockLevelMetricsRepository`
- `FetchInventoryTurnoverMetricsRepository`

---

# 13. Key Locations

| Concern | Path |
|---|---|
| App entry | `lib/main.dart` |
| App shell | `lib/app/app.dart` |
| App config scaffold | `lib/app/config/` |
| App router (`go_router`) | `lib/app/router/` |
| DI bootstrap | `lib/dependencies_injection.dart` |
| Test DI bootstrap | `test/dependencies_injection.dart` |
| DI support folder | `lib/core/di/` |
| Offline / sync queue | `lib/core/offline/` |
| QR scanner service | `lib/core/scanner/` |
| Shared core assets | `lib/core/shared/` |
| Architecture rules | `AGENT.md` |

---

# 14. Testing Rules

## 14.1 Test Folder Structure

The current `test/` scaffold is:

```
test/
├── main_test.dart
├── dependencies_injection.dart
├── app/
│   ├── app_test.dart
│   ├── router/
│   ├── screens/
│   ├── theme/
│   └── widgets/
├── core/
│   ├── config/
│   ├── di/
│   ├── error/
│   ├── network/
│   ├── offline/
│   ├── scanner/
│   ├── services/
│   ├── shared/
│   │   ├── enums/
│   │   ├── models/
│   │   └── widgets/
│   ├── use_cases/
│   ├── utils/
│   └── widgets/
└── features/
    ├── analytics/
    │   ├── 0_data/
    │   ├── 1_domain/
    │   └── 2_presentation/
    ├── auth/
    │   ├── 0_data/
    │   ├── 1_domain/
    │   └── 2_presentation/
    ├── fulfillment/
    │   ├── 0_data/
    │   ├── 1_domain/
    │   └── 2_presentation/
    ├── inventory/
    │   ├── 0_data/
    │   ├── 1_domain/
    │   └── 2_presentation/
    ├── production/
    │   ├── 0_data/
    │   ├── 1_domain/
    │   └── 2_presentation/
    ├── stain/
    │   ├── 0_data/
    │   ├── 1_domain/
    │   └── 2_presentation/
    └── warehouse/
        ├── 0_data/
        ├── 1_domain/
        └── 2_presentation/
```

Every implemented source file must have a corresponding test file in the same relative path under `test/`, with the suffix `_test.dart`.

### Example mapping

| Source file | Test file |
|---|---|
| `lib/features/production/1_domain/use_cases/advance_stage_batch_use_case.dart` | `test/features/production/1_domain/use_cases/advance_stage_batch_use_case_test.dart` |
| `lib/features/inventory/0_data/repositories/move_stock_repository_impl.dart` | `test/features/inventory/0_data/repositories/move_stock_repository_impl_test.dart` |
| `lib/features/fulfillment/2_presentation/bloc/fulfillment_bloc.dart` | `test/features/fulfillment/2_presentation/bloc/fulfillment_bloc_test.dart` |

## 14.2 What to Test Per Layer

### 0_data — Data Layer

- Repository implementations return correct mapped entities on success
- Repository implementations throw or return failure on error
- Model `fromMap` / `toMap` / `fromJson` / `toJson` correctness
- Model equality via `EquatableMixin` props on entity-extending models
- Data source method calls are made with correct arguments
- Sync queue entries are created for offline writes

### 1_domain — Domain Layer

- Use case `call()` returns correct result when repository succeeds
- Use case `call()` returns correct failure when repository fails
- Entity equality via `Equatable` props
- Stage-order enforcement rules reject invalid progressions
- Bin assignment rules apply the correct zone (open bin vs bulk)

### 2_presentation — Presentation Layer

- BLoC emits correct state sequence for each event
- BLoC handles errors and emits failure state
- BLoC initial state is correct

## 14.3 Test File Rules

- Every test file must use `flutter_test` and `bloc_test` where applicable
- Use `mocktail` for mocking — never use real Supabase, network, or database calls in tests
- Each test file must only test the single corresponding source file
- Tests must be deterministic — no random data, no real device scanning
- Mock all repository contracts at the use case layer
- Mock all use cases at the BLoC layer
- Mock all data sources at the repository implementation layer
- Add router tests under `test/app/router/` for `go_router` path resolution, redirects, and role guards

## 14.4 Required Test File Naming

Test files must follow the same naming as the source file with `_test.dart` appended:

- `advance_stage_batch_use_case.dart` → `advance_stage_batch_use_case_test.dart`
- `production_order_bloc.dart` → `production_order_bloc_test.dart`
- `move_stock_repository_impl.dart` → `move_stock_repository_impl_test.dart`
- `production_order_model.dart` → `production_order_model_test.dart`

## 14.5 Minimum Test Coverage Per Feature

When scaffolding or generating a feature, the agent must generate test files for:

- all use cases
- all repository implementations
- all BLoCs (event → state sequences)
- all models (serialization round-trips)

Skipping test files when generating source files is not allowed.

---

# 15. UI Design System

## 15.1 Design Language

The application targets floor workers, warehouse staff, supervisors, and management. The UI must be:

- **Operational** — clarity over decoration; every screen must communicate its purpose within one second
- **High-contrast** — readable under warehouse lighting, sunlight, and glare
- **Scan-centric** — QR/barcode scanning actions must be the largest, most accessible interactive elements on operational screens
- **Role-aware** — the UI must visually reflect the user's role and only expose actions permitted for that role
- **Tablet-first** — primary workflows must be designed for tablet layouts first, then collapsed for mobile without removing core actions or information

## 15.2 Color System

| Token | Use |
|---|---|
| `colorPrimary` | Navy `#0D1B2A` — primary background, app bars |
| `colorAccent` | Teal `#1B8CA6` — active states, scan buttons, interactive elements |
| `colorGold` | Gold `#C9A84C` — status highlights, alerts, badges |
| `colorSurface` | Dark slate `#1E2D3D` — cards, panels |
| `colorError` | Red `#D32F2F` — reject states, errors, gates blocked |
| `colorSuccess` | Green `#388E3C` — pass states, scan confirmed, dispatch cleared |
| `colorText` | White `#FFFFFF` — primary text |
| `colorTextMuted` | `#9EAABF` — secondary labels, timestamps |

## 15.3 Typography

- Primary font: `Inter` or `Roboto`
- Scan confirmation labels: large, bold, high-contrast
- Stage badges and status chips: semi-bold, color-coded by state
- Dashboard metrics: large numeral display with muted subtitles

## 15.4 Scan Button Standard

Every screen that requires a scan action must have:

- A full-width or prominent floating scan button
- Icon: QR/barcode symbol
- Color: `colorAccent` background with white icon
- Minimum tap target: 56dp height
- Label: explicit action text (e.g., "Scan Batch", "Scan Item", "Scan Location")

## 15.5 Stage Progress Indicator

Every screen within the production or stain module that relates to a batch must display a horizontal stage progress bar showing the current stage, completed stages, and pending stages using the defined `ProductionStage` enum order.

## 15.6 Status Chip Standard

Stock conditions, QC outcomes, and order statuses must be rendered as chips with color-coded backgrounds:

| Status | Color |
|---|---|
| Available / Pass / Dispatched | `colorSuccess` |
| Stain / Hold / Pending | `colorGold` |
| Reject / Blocked / Error | `colorError` |
| Reserved / In Progress | `colorAccent` |

## 15.7 Dashboard Design

Analytics and supervisor dashboards must use:

- Large metric cards (number + label + trend indicator)
- Charts only where data shape requires it — avoid chart overuse
- Minimal header, maximum data density
- Muted backgrounds with bright metric numerals

## 15.8 Design Consistency Rule

All generated UI must follow this same design language.

The agent must not produce one screen that matches the system and another that looks like a generic Material starter UI.

Consistency is required across colors, spacing, chips, cards, buttons, typography, navigation, and scan flows.

## 15.9 Tablet-First Responsive Rule

- Tablet layouts are the primary target and must be designed first
- Mobile layouts are required and must preserve the same workflows in a compact format
- Treat widths `>= 600` as tablet-oriented layouts and widths `< 600` as mobile-oriented layouts unless a feature has a justified alternative breakpoint
- Tablet screens should take advantage of available width with split views, multi-panel layouts, wider data tables, or persistent action areas where useful
- Mobile screens must collapse to single-column or compact stacked layouts without hiding critical actions
- Tablet screens must remain usable in both portrait and landscape; landscape-friendly layouts are preferred for dashboards, scanning flows, and operational workstations
- Avoid hard-coded dimensions that only fit phones or only fit tablets; use responsive sizing in presentation code

---

# 16. Implemented vs Scaffolded

| Feature | Status |
|---|---|
| `auth` | Structure only (logic pending) |
| `production` | Structure only (logic pending) |
| `stain` | Structure only (logic pending) |
| `inventory` | Structure only (logic pending) |
| `warehouse` | Structure only (logic pending) |
| `fulfillment` | Structure only (logic pending) |
| `analytics` | Structure only (logic pending) |

---

# 17. Commands

```bash
flutter pub get          # Install dependencies
flutter run              # Run on connected device
flutter analyze          # Lint
flutter test             # All tests
flutter test test/path/to/file_test.dart  # Single test file
flutter build apk        # Android release
flutter build ipa        # iOS release
```

---

# 18. Forbidden Patterns

The following are not allowed unless explicitly approved:

- Cubit for core feature logic
- Any router other than `go_router` for primary app navigation
- Grouped mega repositories with multiple unrelated responsibilities
- Domain entities that do not extend `Equatable`
- Domain entity classes that do not end with `Entity`
- Domain entity files that do not end with `_entity.dart`
- Data models/DTOs that do not extend their corresponding entity
- Data models/DTOs that do not use `EquatableMixin`
- Domain importing Supabase packages, drift, or any plugin package
- Pages with direct Supabase or database logic
- Giant all-purpose blocs that handle multiple unrelated events
- Random folder naming outside the standard
- Building screens only for phone-sized layouts or shipping tablet layouts that do not adapt down to mobile
- Advancing a production stage without a scan
- Skipping the re-QC gate for stain items before packing
- Assigning mixed SKUs to a single warehouse location
- Dispatching an order without a validated scan and packing confirmation
- Logging a reject without a reason code
- Using `if (state is ...)` chains instead of `switch (state.runtimeType)` with `const (StateType)` syntax
- Merging `{Screen}Provider` and `{Screen}` into a single class
- Navigating directly to `{Screen}` instead of `{Screen}Provider`
- Inlining loading, error, empty, or loaded UI directly inside a screen file instead of using `view_states/`
- Omitting the `view_states/` subfolder for any screen
- Generating source files without their corresponding `_test.dart` files
- Placing test files outside the matching relative `test/` path for the source file
- Writing tests that use real network calls, real Supabase, or real data sources
- Naming data source folders `datasources/` instead of `data_sources/`
- Naming use case folders `usecases/` instead of `use_cases/`
- Naming use case files without the `_use_case` suffix
- Using raw strings instead of enums for stage, condition, zone, or role values

---

# 19. Agent Behavior Rule

Before generating a new feature, the agent must mentally validate:

- Is the feature using `0_data`, `1_domain`, `2_presentation`?
- Are data source files inside `data_sources/` (not `datasources/`)?
- Are use case files inside `use_cases/` (not `usecases/`) and do they all end with `_use_case.dart`?
- Is BLoC used instead of Cubit?
- Does each repository contract have only one responsibility?
- Is the domain layer pure (no Supabase, drift, or plugin imports)?
- Do all domain entity classes end with `Entity` and live in `*_entity.dart` files?
- Do all domain entities extend `Equatable` with explicit `props`?
- Do all data models extend their corresponding entity and use `EquatableMixin` with explicit `props`?
- Are pages thin and delegating to `view_states/`?
- Does each screen have a `view_states/` folder with `_empty`, `_error`, `_loaded`, and `_loading` files?
- Does the screen file contain both `{Screen}Provider` and `{Screen}` as separate classes?
- Does `{Screen}Provider` own the `BlocProvider` and fire the initial event?
- Does `{Screen}` use `switch (state.runtimeType)` with `const (StateType)` syntax?
- Is `go_router` used for navigation, redirects, and route guards?
- Does the router point to `{Screen}Provider`, not `{Screen}`?
- Is the screen/layout tablet-first while still fully usable on mobile?
- Are all business rules (stage order, re-QC gate, bin assignment, scan-first) enforced at the domain/data layer?
- Are enums used instead of raw strings for stage, condition, zone, and role values?
- Does every generated source file have a matching `_test.dart` file in the corresponding relative `test/` path?
- Are all use cases, repository implementations, BLoCs, and models covered by tests?
- Do all tests mock their dependencies — no real Supabase, network, or scanner in unit tests?

If any answer is no, the generation must be corrected before final output.

---

# 20. Short Rule Block for Reuse

Use this as the quick reminder block when extending the project:

**Project rules:**

- Clean Architecture only
- Folder order must be: `0_data`, `1_domain`, `2_presentation`
- Data source folder must be named `data_sources/` — never `datasources/`
- Use case folder must be named `use_cases/` — never `usecases/`
- Every use case file must end with `_use_case.dart`
- Every test file name is the full source filename with `_test` appended before `.dart`
- Use BLoC, never Cubit
- Use `go_router` for all navigation and route guards
- Domain entity classes/files must use the `Entity` / `_entity.dart` suffix
- Domain entities must extend `Equatable`
- Data models must extend their corresponding entity and use `EquatableMixin`
- One repository contract = one responsibility only
- Never combine multiple unrelated operations into one repository
- Domain must stay framework-agnostic — no Supabase, drift, or plugin imports
- Every screen file contains two classes: `{Screen}Provider` (BLoC wiring) and `{Screen}` (BlocConsumer + switch)
- Router always navigates to `{Screen}Provider`, never directly to `{Screen}`
- `{Screen}` must use `switch (state.runtimeType)` with `const (StateType)` cases — never `if (state is ...)` chains
- Every screen must have a `view_states/` folder with `_empty`, `_error`, `_loaded`, and `_loading` widgets
- Design tablet-first, then collapse cleanly to mobile without losing workflow capability
- Stage order enforcement is a domain rule — never rely on UI alone
- Stain items must clear re-QC before packing — this gate is mandatory
- All writes must be scan-initiated; manual overrides require admin approval and audit logging
- Location assignments must enforce single-SKU-per-location rule
- Dispatch is blocked without validated item scan and packing confirmation
- Use enums for all stage, condition, zone, and role values — never raw strings
- Offline-first: all write operations must be queued locally and synced on reconnect
- Every source file must have a parallel `_test.dart` in the matching relative `test/` path
- Placeholder test folders are allowed, but implemented source files must keep path parity with `lib/`
- Tests must cover all use cases, BLoCs, repository implementations, and models
- All test dependencies must be mocked — never use real Supabase or device scanner in tests
- UI must follow the operational high-contrast navy, teal, and gold design system

---

# 21. Supabase rule

This section is the reference for all future Supabase database functions and remote data source write flows.

- If a single remote data source method performs multiple dependent data mutations such as `insert`, `update`, `upsert`, or `delete`, move that orchestration into a Supabase RPC/database function instead of executing the full sequence from Flutter.
- Multi-step write operations must be handled server-side so they execute as one database transaction and do not leave partial data behind when one step fails.
- Flutter remote data sources should prefer calling one Supabase RPC for multi-step write workflows rather than chaining several direct table mutations in the client.
- New Supabase table names must use lowercase `snake_case` such as `devices` or `production_orders`; do not create new quoted PascalCase table names such as `"Devices"`.
- All generated Supabase database function names must start with `func_` for easier search, discovery, and future maintenance.
- When adding a new Supabase function, treat this rule as the default unless there is a documented reason not to.

# 22. Final Instruction

These rules are mandatory.

If a generated output conflicts with this file, this file wins.
